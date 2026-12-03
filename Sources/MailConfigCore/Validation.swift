import Foundation

public struct ValidationIssue: Identifiable, Equatable, Sendable {
    public enum Severity: Sendable {
        case error
        case warning
    }

    public let severity: Severity
    public let message: String

    public var id: String { message }

    public init(_ severity: Severity, _ message: String) {
        self.severity = severity
        self.message = message
    }
}

public enum AccountValidator {

    public static func validate(_ c: AccountConfig) -> [ValidationIssue] {
        var issues: [ValidationIssue] = []

        // Użytkownik
        if c.displayName.trimmed.isEmpty {
            issues.append(.init(.error, "Podaj imię i nazwisko (nazwę wyświetlaną)."))
        }
        if c.trimmedEmail.isEmpty {
            issues.append(.init(.error, "Podaj adres e-mail."))
        } else if !isValidEmail(c.trimmedEmail) {
            issues.append(.init(.error, "Adres e-mail „\(c.trimmedEmail)” jest niepoprawny."))
        }
        if !c.replyToAddress.trimmed.isEmpty && !isValidEmail(c.replyToAddress.trimmed) {
            issues.append(.init(.error, "Adres „Odpowiedz do” jest niepoprawny."))
        }

        // Poczta przychodząca
        let inLabel = "Serwer \(c.incomingProtocol.displayName)"
        if c.incomingServer.trimmed.isEmpty {
            issues.append(.init(.error, "\(inLabel): podaj adres serwera."))
        } else if !isValidHost(c.incomingServer.trimmed) {
            issues.append(.init(.error, "\(inLabel): adres może zawierać tylko litery a–z, cyfry, kropki i myślniki."))
        }
        if !(1...65535).contains(c.incomingPort) {
            issues.append(.init(.error, "\(inLabel): port musi być liczbą od 1 do 65535."))
        }

        // Poczta wychodząca
        if c.smtpServer.trimmed.isEmpty {
            issues.append(.init(.error, "Serwer SMTP: podaj adres serwera."))
        } else if !isValidHost(c.smtpServer.trimmed) {
            issues.append(.init(.error, "Serwer SMTP: adres może zawierać tylko litery a–z, cyfry, kropki i myślniki."))
        }
        if !(1...65535).contains(c.smtpPort) {
            issues.append(.init(.error, "Serwer SMTP: port musi być liczbą od 1 do 65535."))
        }
        if c.smtpAuth == .separateCredentials && c.smtpUsername.trimmed.isEmpty {
            issues.append(.init(.error, "Serwer SMTP: podaj nazwę użytkownika do wysyłki."))
        }

        // Profil
        if c.profileMode == .newProfile && c.profileName.trimmed.isEmpty {
            issues.append(.init(.error, "Podaj nazwę nowego profilu Outlooka."))
        }

        // Ostrzeżenia
        if c.incomingSecurity == .unencrypted {
            issues.append(.init(.warning, "\(inLabel) bez szyfrowania – hasło będzie przesyłane jawnym tekstem."))
        }
        if c.smtpSecurity == .unencrypted && c.smtpAuth != .disabled {
            issues.append(.init(.warning, "SMTP bez szyfrowania – hasło będzie przesyłane jawnym tekstem."))
        }
        switch (c.incomingProtocol, c.incomingSecurity, c.incomingPort) {
        case (.imap, .sslTLS, 143), (.pop3, .sslTLS, 110):
            issues.append(.init(.warning, "\(inLabel): port \(c.incomingPort) zwykle działa bez SSL/TLS (lub ze STARTTLS)."))
        case (.imap, .startTLS, 993), (.pop3, .startTLS, 995):
            issues.append(.init(.warning, "\(inLabel): port \(c.incomingPort) zwykle wymaga SSL/TLS, a nie STARTTLS."))
        default:
            break
        }
        switch (c.smtpSecurity, c.smtpPort) {
        case (.sslTLS, 587), (.sslTLS, 25):
            issues.append(.init(.warning, "SMTP: port \(c.smtpPort) zwykle używa STARTTLS. SSL/TLS działa najczęściej na porcie 465."))
        case (.startTLS, 465):
            issues.append(.init(.warning, "SMTP: port 465 zwykle wymaga SSL/TLS, a nie STARTTLS."))
        default:
            break
        }
        if c.profileMode == .newProfile {
            issues.append(.init(.warning, "Profil „\(c.effectiveProfileName)” zostanie nadpisany, jeśli już istnieje na komputerze użytkownika."))
        }

        return issues
    }

    public static func hasErrors(_ c: AccountConfig) -> Bool {
        validate(c).contains { $0.severity == .error }
    }

    // MARK: - Reguły

    public static func isValidEmail(_ s: String) -> Bool {
        guard !s.contains(where: { $0.isWhitespace }) else { return false }
        let parts = s.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return false }
        let local = parts[0], domain = parts[1]
        guard !local.isEmpty, domain.contains("."), !domain.hasPrefix("."), !domain.hasSuffix(".") else { return false }
        return domain.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }
    }

    public static func isValidHost(_ s: String) -> Bool {
        guard !s.isEmpty, !s.hasPrefix("."), !s.hasSuffix("."), !s.hasPrefix("-") else { return false }
        return s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }
    }
}
