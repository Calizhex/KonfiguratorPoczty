import AppKit
import CoreText
import MailConfigCore

/// Renderuje instrukcję do PDF (A4) za pomocą Core Text – z podziałem na strony i stopką.
enum InstructionPDFRenderer {

    static let pageSize = CGSize(width: 595.28, height: 841.89) // A4 w punktach
    static let margin: CGFloat = 56
    static let footerHeight: CGFloat = 28

    static let accent = NSColor(srgbRed: 0.0, green: 0.37, blue: 0.72, alpha: 1)
    static let textColor = NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
    static let secondary = NSColor(srgbRed: 0.42, green: 0.42, blue: 0.45, alpha: 1)

    private static let colorKey = NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String)
    private static let paragraphKey = NSAttributedString.Key(rawValue: kCTParagraphStyleAttributeName as String)

    // MARK: - Renderowanie

    static func render(_ doc: InstructionDocument) -> Data {
        let text = attributedString(for: doc)
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return Data() }

        var mediaBox = CGRect(origin: .zero, size: pageSize)
        let info: [String: Any] = [
            kCGPDFContextTitle as String: "\(doc.title) – \(doc.subtitle)",
            kCGPDFContextCreator as String: "Konfigurator Poczty"
        ]
        guard let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, info as CFDictionary) else { return Data() }

        let framesetter = CTFramesetterCreateWithAttributedString(text as CFAttributedString)
        let textRect = CGRect(
            x: margin,
            y: margin + footerHeight,
            width: pageSize.width - 2 * margin,
            height: pageSize.height - 2 * margin - footerHeight
        )

        // Najpierw podział na strony, żeby znać ich liczbę w stopce.
        var frames: [CTFrame] = []
        var location = 0
        while location < text.length {
            let path = CGPath(rect: textRect, transform: nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: location, length: 0), path, nil)
            let visible = CTFrameGetVisibleStringRange(frame)
            guard visible.length > 0 else { break }
            frames.append(frame)
            location += visible.length
        }
        if frames.isEmpty {
            let path = CGPath(rect: textRect, transform: nil)
            frames.append(CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil))
        }

        for (index, frame) in frames.enumerated() {
            ctx.beginPDFPage(nil)
            ctx.textMatrix = .identity

            // Pasek akcentu u góry strony
            ctx.setFillColor(accent.cgColor)
            ctx.fill(CGRect(x: 0, y: pageSize.height - 10, width: pageSize.width, height: 10))

            CTFrameDraw(frame, ctx)
            drawFooter(in: ctx, text: doc.footer, page: index + 1, of: frames.count)
            ctx.endPDFPage()
        }
        ctx.closePDF()
        return data as Data
    }

    private static func drawFooter(in ctx: CGContext, text: String, page: Int, of total: Int) {
        let font = NSFont.systemFont(ofSize: 8)
        let y = margin - 6

        ctx.setStrokeColor(NSColor(white: 0.85, alpha: 1).cgColor)
        ctx.setLineWidth(0.5)
        ctx.move(to: CGPoint(x: margin, y: y + 14))
        ctx.addLine(to: CGPoint(x: pageSize.width - margin, y: y + 14))
        ctx.strokePath()

        let left = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .font: font, colorKey: secondary.cgColor
        ]) as CFAttributedString)
        ctx.textPosition = CGPoint(x: margin, y: y)
        CTLineDraw(left, ctx)

        let pageText = "Strona \(page) z \(total)"
        let right = CTLineCreateWithAttributedString(NSAttributedString(string: pageText, attributes: [
            .font: font, colorKey: secondary.cgColor
        ]) as CFAttributedString)
        let width = CGFloat(CTLineGetTypographicBounds(right, nil, nil, nil))
        ctx.textPosition = CGPoint(x: pageSize.width - margin - width, y: y)
        CTLineDraw(right, ctx)
    }

    // MARK: - Budowanie tekstu

    static func attributedString(for doc: InstructionDocument) -> NSAttributedString {
        let out = NSMutableAttributedString()

        func append(_ string: String, font: NSFont, color: NSColor, style: CTParagraphStyle) {
            out.append(NSAttributedString(string: string + "\n", attributes: [
                .font: font,
                colorKey: color.cgColor,
                paragraphKey: style
            ]))
        }

        let body = NSFont.systemFont(ofSize: 10.5)
        let bodyBold = NSFont.systemFont(ofSize: 10.5, weight: .semibold)

        append(doc.title, font: .systemFont(ofSize: 22, weight: .bold), color: textColor,
               style: paragraph(after: 2))
        append(doc.subtitle, font: .systemFont(ofSize: 12), color: secondary,
               style: paragraph(after: 14))

        for block in doc.blocks {
            switch block {
            case .heading(let title):
                append(title, font: .systemFont(ofSize: 14, weight: .bold), color: accent,
                       style: paragraph(before: 14, after: 6))

            case .subheading(let title):
                append(title, font: .systemFont(ofSize: 11.5, weight: .semibold), color: textColor,
                       style: paragraph(before: 8, after: 4))

            case .paragraph(let text):
                append(text, font: body, color: textColor, style: paragraph(after: 5))

            case .steps(let steps):
                let style = paragraph(after: 4, headIndent: 22, firstLineHeadIndent: 4, tabs: [22])
                for (i, step) in steps.enumerated() {
                    let line = NSMutableAttributedString(string: "\(i + 1).\t", attributes: [
                        .font: bodyBold, colorKey: accent.cgColor, paragraphKey: style
                    ])
                    line.append(NSAttributedString(string: step + "\n", attributes: [
                        .font: body, colorKey: textColor.cgColor, paragraphKey: style
                    ]))
                    out.append(line)
                }

            case .keyValues(let rows):
                let column: CGFloat = 190
                let style = paragraph(after: 3, headIndent: column, firstLineHeadIndent: 8, tabs: [column])
                for row in rows {
                    let line = NSMutableAttributedString(string: row.key + "\t", attributes: [
                        .font: body, colorKey: secondary.cgColor, paragraphKey: style
                    ])
                    line.append(NSAttributedString(string: row.value + "\n", attributes: [
                        .font: bodyBold, colorKey: textColor.cgColor, paragraphKey: style
                    ]))
                    out.append(line)
                }

            case .note(let text):
                let style = paragraph(before: 4, after: 8, headIndent: 14, firstLineHeadIndent: 0, tabs: [14])
                let line = NSMutableAttributedString(string: "!\t", attributes: [
                    .font: NSFont.systemFont(ofSize: 10.5, weight: .heavy), colorKey: accent.cgColor, paragraphKey: style
                ])
                line.append(NSAttributedString(string: text + "\n", attributes: [
                    .font: NSFont.systemFont(ofSize: 10.5, weight: .medium), colorKey: accent.cgColor, paragraphKey: style
                ]))
                out.append(line)

            case .spacer:
                append(" ", font: body, color: textColor, style: paragraph(after: 4))
            }
        }
        return out
    }

    // MARK: - Styl akapitu (CTParagraphStyle)

    private static func paragraph(
        before: CGFloat = 0,
        after: CGFloat = 0,
        headIndent: CGFloat = 0,
        firstLineHeadIndent: CGFloat = 0,
        tabs: [CGFloat] = []
    ) -> CTParagraphStyle {
        let builder = ParagraphStyleBuilder()
        builder.add(.paragraphSpacingBefore, before)
        builder.add(.paragraphSpacing, after)
        builder.add(.headIndent, headIndent)
        builder.add(.firstLineHeadIndent, firstLineHeadIndent)
        builder.add(.lineSpacingAdjustment, CGFloat(1.5))
        if !tabs.isEmpty {
            let stops = tabs.map { CTTextTabCreate(.left, Double($0), nil) } as CFArray
            builder.add(.tabStops, stops)
        }
        return builder.make()
    }
}

/// Pomocnik do bezpiecznego tworzenia CTParagraphStyleSetting (wskaźniki muszą żyć do CTParagraphStyleCreate).
private final class ParagraphStyleBuilder {
    private var settings: [CTParagraphStyleSetting] = []
    private var cleanups: [() -> Void] = []

    func add<T>(_ spec: CTParagraphStyleSpecifier, _ value: T) {
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
        pointer.initialize(to: value)
        cleanups.append {
            pointer.deinitialize(count: 1)
            pointer.deallocate()
        }
        settings.append(CTParagraphStyleSetting(spec: spec, valueSize: MemoryLayout<T>.size, value: UnsafeRawPointer(pointer)))
    }

    func make() -> CTParagraphStyle {
        let style = CTParagraphStyleCreate(settings, settings.count)
        cleanups.forEach { $0() }
        cleanups.removeAll()
        settings.removeAll()
        return style
    }
}
