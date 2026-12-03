import SwiftUI
import PDFKit
import MailConfigCore

struct PreviewPane: View {
    @EnvironmentObject private var model: AppModel

    enum Tab: Hashable {
        case pdf, prf, cmd, email
    }

    @State private var tab: Tab = .pdf

    var body: some View {
        VStack(spacing: 0) {
            Picker("Podgląd", selection: $tab) {
                Text("Instrukcja PDF").tag(Tab.pdf)
                Text("Plik PRF").tag(Tab.prf)
                Text("Skrypt CMD").tag(Tab.cmd)
                Text("Treść e-maila").tag(Tab.email)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(12)

            Divider()

            switch tab {
            case .pdf:
                PDFPreview(data: InstructionPDFRenderer.render(model.instruction))
            case .prf:
                CodePreview(
                    title: model.fileNames.prf,
                    subtitle: "Import: outlook.exe /importprf – hasło nie jest zapisane",
                    text: model.prfText,
                    copyLabel: "plik PRF"
                )
            case .cmd:
                CodePreview(
                    title: model.fileNames.cmd,
                    subtitle: "Szuka klasycznego Outlooka i importuje plik PRF",
                    text: model.cmdText,
                    copyLabel: "skrypt CMD"
                )
            case .email:
                CodePreview(
                    title: model.emailSubject,
                    subtitle: "Do: \(model.account.trimmedEmail)",
                    text: model.emailBody,
                    copyLabel: "treść e-maila",
                    monospaced: false
                )
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - Podgląd tekstu

struct CodePreview: View {
    @EnvironmentObject private var model: AppModel

    let title: String
    let subtitle: String
    let text: String
    let copyLabel: String
    var monospaced = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).lineLimit(1).truncationMode(.middle)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button {
                    model.copyToPasteboard(text.replacingOccurrences(of: "\r\n", with: "\n"), label: copyLabel)
                } label: {
                    Label("Kopiuj", systemImage: "doc.on.doc")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            ScrollView([.vertical, .horizontal]) {
                Text(text.replacingOccurrences(of: "\r\n", with: "\n"))
                    .font(monospaced ? .system(size: 11.5, design: .monospaced) : .system(size: 13))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(14)
            }
        }
    }
}

// MARK: - Podgląd PDF

struct PDFPreview: NSViewRepresentable {
    let data: Data

    final class Coordinator {
        var lastData: Data?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displaysPageBreaks = true
        view.backgroundColor = .underPageBackgroundColor
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        guard context.coordinator.lastData != data else { return }
        context.coordinator.lastData = data
        view.document = PDFDocument(data: data)
        view.autoScales = true
    }
}
