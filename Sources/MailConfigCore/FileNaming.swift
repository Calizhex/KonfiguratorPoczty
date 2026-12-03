import Foundation

/// Nazwy plików w paczce. Zawsze ASCII – skrypt .cmd i Eksplorator Windows nie lubią polskich znaków w nazwach.
public struct PackageFileNames: Equatable, Sendable {
    public let baseName: String
    public let folder: String
    public let zip: String
    public let prf: String
    public let cmd: String
    public let pdf: String

    public init(account: AccountConfig) {
        let base = PackageFileNames.sanitize(account.trimmedEmail.replacingOccurrences(of: "@", with: "_"))
        baseName = base.isEmpty ? "konto" : base
        folder = "Poczta_\(baseName)"
        zip = "Poczta_\(baseName).zip"
        prf = "\(baseName).prf"
        cmd = "Konfiguruj-Outlook.cmd"
        pdf = "Instrukcja_\(baseName).pdf"
    }

    /// Zostawia tylko [A-Za-z0-9._-], polskie litery zamienia na łacińskie odpowiedniki.
    public static func sanitize(_ s: String) -> String {
        let folded = s.applyingTransform(.stripDiacritics, reverse: false) ?? s
        let mapped = folded
            .replacingOccurrences(of: "ł", with: "l")
            .replacingOccurrences(of: "Ł", with: "L")
        var out = ""
        for scalar in mapped.unicodeScalars {
            let ch = Character(scalar)
            if scalar.isASCII && (ch.isLetter || ch.isNumber || ch == "." || ch == "-" || ch == "_") {
                out.append(ch)
            } else {
                out.append("_")
            }
        }
        return out
    }
}
