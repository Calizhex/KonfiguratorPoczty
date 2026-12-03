import Foundation

// MARK: - Typy pomocnicze

public enum IncomingProtocol: String, Codable, CaseIterable, Identifiable, Sendable {
    case imap
    case pop3

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .imap: return "IMAP"
        case .pop3: return "POP3"
        }
    }

    public func defaultPort(for security: ConnectionSecurity) -> Int {
        switch (self, security) {
        case (.imap, .sslTLS): return 993
        case (.imap, _): return 143
        case (.pop3, .sslTLS): return 995
        case (.pop3, _): return 110
        }
    }
}

/// Rodzaj szyfrowania połączenia. Wartości PRF odpowiadają stałym ENCRYPT_CONN_* z Outlook Account Management API.
public enum ConnectionSecurity: String, Codable, CaseIterable, Identifiable, Sendable {
    case unencrypted
    case sslTLS
    case startTLS
    case auto

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .unencrypted: return "Brak"
        case .sslTLS: return "SSL/TLS"
        case .startTLS: return "STARTTLS"
        case .auto: return "Automatycznie"
        }
    }

    /// 0 = brak, 1 = SSL/TLS, 2 = STARTTLS (TLS), 3 = automatycznie
    public var prfValue: Int {
        switch self {
        case .unencrypted: return 0
        case .sslTLS: return 1
        case .startTLS: return 2
        case .auto: return 3
        }
    }

    public static func defaultSMTPPort(for security: ConnectionSecurity) -> Int {
        switch security {
        case .sslTLS: return 465
        case .startTLS, .auto: return 587
        case .unencrypted: return 25
        }
    }
}

/// Uwierzytelnianie SMTP. Wartości PRF odpowiadają stałym SMTP_AUTH_*.
public enum SMTPAuthMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case disabled
    case sameAsIncoming
    case separateCredentials

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .disabled: return "Bez uwierzytelniania"
        case .sameAsIncoming: return "Te same dane co poczta przychodząca"
        case .separateCredentials: return "Osobna nazwa użytkownika"
        }
    }
}

public enum ProfileMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case addToDefault
    case newProfile

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .addToDefault: return "Dodaj konto do domyślnego profilu"
        case .newProfile: return "Utwórz osobny profil"
        }
    }
}

// MARK: - Konfiguracja konta

public struct AccountConfig: Codable, Equatable, Sendable {
    // Użytkownik
    public var displayName: String = ""
    public var emailAddress: String = ""
    /// Nazwa konta widoczna w Outlooku. Pusta = adres e-mail.
    public var accountName: String = ""
    public var replyToAddress: String = ""
    public var organization: String = ""

    // Poczta przychodząca
    public var incomingProtocol: IncomingProtocol = .imap
    public var incomingServer: String = ""
    public var incomingPort: Int = 993
    public var incomingSecurity: ConnectionSecurity = .sslTLS
    /// Pusta = adres e-mail.
    public var incomingUsername: String = ""
    public var incomingUseSPA: Bool = false
    /// Tylko IMAP – ścieżka folderu głównego (np. "INBOX"). Zwykle pusta.
    public var imapRootFolder: String = ""

    // Tylko POP3
    public var popLeaveOnServer: Bool = true
    /// 0 = nie usuwaj automatycznie
    public var popRemoveAfterDays: Int = 14
    public var popRemoveWhenDeleted: Bool = true

    // Poczta wychodząca
    public var smtpServer: String = ""
    public var smtpPort: Int = 465
    public var smtpSecurity: ConnectionSecurity = .sslTLS
    public var smtpAuth: SMTPAuthMode = .sameAsIncoming
    public var smtpUsername: String = ""
    public var smtpUseSPA: Bool = false

    // Profil Outlooka
    public var profileMode: ProfileMode = .addToDefault
    public var profileName: String = "Outlook"
    public var setAsDefaultProfile: Bool = true

    public init() {}

    // MARK: Wartości efektywne

    public var trimmedEmail: String { emailAddress.trimmed }

    public var effectiveAccountName: String {
        accountName.trimmed.isEmpty ? trimmedEmail : accountName.trimmed
    }

    public var effectiveIncomingUsername: String {
        incomingUsername.trimmed.isEmpty ? trimmedEmail : incomingUsername.trimmed
    }

    public var effectiveSMTPUsername: String? {
        switch smtpAuth {
        case .disabled: return nil
        case .sameAsIncoming: return effectiveIncomingUsername
        case .separateCredentials: return smtpUsername.trimmed
        }
    }

    public var effectiveProfileName: String {
        let name = profileName.trimmed
        return name.isEmpty ? "Outlook" : name
    }

    public var emailDomain: String? {
        let parts = trimmedEmail.split(separator: "@")
        guard parts.count == 2, !parts[1].isEmpty else { return nil }
        return parts[1].lowercased()
    }

    /// Flagi LeaveOnServer (stałe LEAVE_ON_SERVER / REMOVE_AFTER / REMOVE_ON_NUKE).
    public var popLeaveOnServerFlags: Int {
        guard popLeaveOnServer else { return 0 }
        var flags = 0x1
        if popRemoveAfterDays > 0 {
            flags |= 0x2
            flags |= (popRemoveAfterDays << 16)
        }
        if popRemoveWhenDeleted { flags |= 0x4 }
        return flags
    }
}

// MARK: - Dane administratora (stopka instrukcji)

public struct AdminInfo: Codable, Equatable, Sendable {
    public var name: String = ""
    public var company: String = ""
    public var phone: String = ""
    public var email: String = ""

    public init(name: String = "", company: String = "", phone: String = "", email: String = "") {
        self.name = name
        self.company = company
        self.phone = phone
        self.email = email
    }

    public var isEmpty: Bool {
        [name, company, phone, email].allSatisfy { $0.trimmed.isEmpty }
    }
}

// MARK: - Szablon serwera (np. dla jednej domeny / klienta)

public struct ServerPreset: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    /// Domena, dla której szablon jest proponowany automatycznie (np. "firma.pl"). Może być pusta.
    public var domain: String

    public var incomingProtocol: IncomingProtocol
    public var incomingServer: String
    public var incomingPort: Int
    public var incomingSecurity: ConnectionSecurity
    public var incomingUseSPA: Bool
    public var imapRootFolder: String

    public var smtpServer: String
    public var smtpPort: Int
    public var smtpSecurity: ConnectionSecurity
    public var smtpAuth: SMTPAuthMode
    public var smtpUseSPA: Bool

    public var organization: String

    public init(id: UUID = UUID(), name: String, domain: String, from config: AccountConfig) {
        self.id = id
        self.name = name
        self.domain = domain.trimmed.lowercased()
        incomingProtocol = config.incomingProtocol
        incomingServer = config.incomingServer.trimmed
        incomingPort = config.incomingPort
        incomingSecurity = config.incomingSecurity
        incomingUseSPA = config.incomingUseSPA
        imapRootFolder = config.imapRootFolder.trimmed
        smtpServer = config.smtpServer.trimmed
        smtpPort = config.smtpPort
        smtpSecurity = config.smtpSecurity
        smtpAuth = config.smtpAuth
        smtpUseSPA = config.smtpUseSPA
        organization = config.organization.trimmed
    }

    public func apply(to config: inout AccountConfig) {
        config.incomingProtocol = incomingProtocol
        config.incomingServer = incomingServer
        config.incomingPort = incomingPort
        config.incomingSecurity = incomingSecurity
        config.incomingUseSPA = incomingUseSPA
        config.imapRootFolder = imapRootFolder
        config.smtpServer = smtpServer
        config.smtpPort = smtpPort
        config.smtpSecurity = smtpSecurity
        config.smtpAuth = smtpAuth
        config.smtpUseSPA = smtpUseSPA
        if !organization.isEmpty { config.organization = organization }
    }
}

// MARK: - Pomocnicze

public extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Wartość bezpieczna do wpisania w jedną linię pliku INI/PRF.
    var singleLine: String {
        trimmed
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
    }
}
