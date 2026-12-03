import Foundation

/// Kodowanie pliku PRF, gdy dane zawierają znaki spoza ASCII (np. „Paweł Żak”).
public enum PRFTextEncoding: String, Codable, CaseIterable, Identifiable, Sendable {
    case utf16LE
    case windows1250

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .utf16LE: return "Unicode (UTF-16 LE z BOM)"
        case .windows1250: return "ANSI (Windows-1250, polski Windows)"
        }
    }
}

/// Generuje plik profilu Outlooka (.prf) dla klasycznego Outlooka na Windows.
/// Import: `outlook.exe /importprf "plik.prf"` (Outlook musi być zamknięty).
/// Hasło celowo NIE jest zapisywane – Outlook poprosi o nie przy pierwszym połączeniu.
public enum PRFGenerator {

    public static let lineBreak = "\r\n"

    public static func generate(_ c: AccountConfig, fileNames: PackageFileNames? = nil, generatedAt: Date = Date()) -> String {
        let names = fileNames ?? PackageFileNames(account: c)
        var l: [String] = []

        // Komentarze tylko w ASCII, żeby plik pozostał czystym ASCII, o ile dane na to pozwalają.
        l += [
            ";Plik profilu Outlook (PRF) - Konfigurator Poczty",
            ";Konto: \(c.trimmedEmail.singleLine)",
            ";Wygenerowano: \(timestamp(generatedAt))",
            ";Import (Outlook musi byc zamkniety): outlook.exe /importprf \"\(names.prf)\"",
            ";Haslo NIE jest zapisane w tym pliku - Outlook poprosi o nie przy pierwszym uruchomieniu.",
            ""
        ]

        // Section 1 – ustawienia profilu
        l += section("Section 1 - Profile Defaults")
        l.append("[General]")
        l.append("Custom=1")
        switch c.profileMode {
        case .addToDefault:
            // Jeśli profil domyślny istnieje – dopisz do niego konto. Jeśli nie – utwórz profil o tej nazwie.
            l.append("ProfileName=\(c.effectiveProfileName.singleLine)")
            l.append("DefaultProfile=Yes")
            l.append("OverwriteProfile=Append")
            l.append("ModifyDefaultProfileIfPresent=TRUE")
        case .newProfile:
            l.append("ProfileName=\(c.effectiveProfileName.singleLine)")
            l.append("DefaultProfile=\(c.setAsDefaultProfile ? "Yes" : "No")")
            l.append("OverwriteProfile=Yes")
            l.append("ModifyDefaultProfileIfPresent=FALSE")
        }
        l.append("")

        // Section 2 – usługi (brak dodatkowych usług MAPI; Outlook sam utworzy plik danych)
        l += section("Section 2 - Services in Profile")
        l.append("[Service List]")
        l.append(";ServiceX=Microsoft Outlook Client")
        l.append("")

        // Section 3 – lista kont internetowych
        l += section("Section 3 - List of internet accounts")
        l.append("[Internet Account List]")
        l.append("Account1=\(c.incomingProtocol == .imap ? "IMAP_I_Mail" : "I_Mail")")
        l.append("")

        // Section 5 – wartości konta
        l += section("Section 5 - Values for each internet account")
        l += accountSection(c)
        l.append("")

        // Section 6 – mapowanie właściwości profilu
        l += section("Section 6 - Mapping for profile properties")
        l += profileMapping
        l.append("")

        // Section 7 – mapowanie właściwości kont (stałe z Office Customization Tool, nie zmieniać)
        l += section("Section 7 - Mapping for internet account properties.  DO NOT MODIFY.")
        l += internetAccountMapping

        return l.joined(separator: lineBreak) + lineBreak
    }

    // MARK: - Konto

    static func accountSection(_ c: AccountConfig) -> [String] {
        var l: [String] = ["[Account1]", "UniqueService=No"]
        l.append("AccountName=\(c.effectiveAccountName.singleLine)")
        l.append("DisplayName=\(c.displayName.singleLine)")
        l.append("EmailAddress=\(c.trimmedEmail.singleLine)")

        let p = c.incomingProtocol == .imap ? "IMAP" : "POP3"
        l.append("\(p)Server=\(c.incomingServer.singleLine)")
        l.append("\(p)UserName=\(c.effectiveIncomingUsername.singleLine)")
        l.append("\(p)UseSPA=\(c.incomingUseSPA ? 1 : 0)")
        if !c.organization.trimmed.isEmpty {
            l.append("Organization=\(c.organization.singleLine)")
        }
        if !c.replyToAddress.trimmed.isEmpty {
            l.append("ReplyEmailAddress=\(c.replyToAddress.singleLine)")
        }
        l.append("\(p)Port=\(c.incomingPort)")
        l.append("\(p)UseSSL=\(c.incomingSecurity.prfValue)")

        // SMTP
        l.append("SMTPServer=\(c.smtpServer.singleLine)")
        switch c.smtpAuth {
        case .disabled:
            l.append("SMTPUseAuth=0")
        case .sameAsIncoming:
            l.append("SMTPUseAuth=1")
            l.append("SMTPAuthMethod=0")      // SMTP_AUTH_SAME_AS_POP
        case .separateCredentials:
            l.append("SMTPUseAuth=1")
            l.append("SMTPAuthMethod=1")      // SMTP_AUTH_USER_PASS
            l.append("SMTPUserName=\(c.smtpUsername.singleLine)")
        }
        l.append("SMTPUseSPA=\(c.smtpUseSPA ? 1 : 0)")
        l.append("ConnectionType=0")          // LAN
        l.append("SMTPPort=\(c.smtpPort)")
        l.append("SMTPSecureConnection=\(c.smtpSecurity.prfValue)")

        switch c.incomingProtocol {
        case .imap:
            if !c.imapRootFolder.trimmed.isEmpty {
                l.append("RootFolder=\(c.imapRootFolder.singleLine)")
            }
        case .pop3:
            l.append("LeaveOnServer=0x" + String(c.popLeaveOnServerFlags, radix: 16, uppercase: true))
        }
        return l
    }

    // MARK: - Stałe sekcje mapowań (z szablonu Office Customization Tool)

    static let profileMapping: [String] = [
        "[Microsoft Outlook Client]",
        "SectionGUID=0a0d020000000000c000000000000046",
        "FormDirectoryPage=PT_STRING8,0x0270",
        "WebServicesLocation=PT_STRING8,0x0271",
        "ComposeWithWebServices=PT_BOOLEAN,0x0272",
        "PromptWhenUsingWebServices=PT_BOOLEAN,0x0273",
        "OpenWithWebServices=PT_BOOLEAN,0x0274",
        "CachedExchangeMode=PT_LONG,0x041f",
        "CachedExchangeSlowDetect=PT_BOOLEAN,0x0420"
    ]

    static let internetAccountMapping: [String] = [
        "[I_Mail]",
        "AccountType=POP3",
        ";--- POP3 Account Settings ---",
        "AccountName=PT_UNICODE,0x0002",
        "DisplayName=PT_UNICODE,0x000B",
        "EmailAddress=PT_UNICODE,0x000C",
        ";--- POP3 Account Settings ---",
        "POP3Server=PT_UNICODE,0x0100",
        "POP3UserName=PT_UNICODE,0x0101",
        "POP3UseSPA=PT_LONG,0x0108",
        "Organization=PT_UNICODE,0x0107",
        "ReplyEmailAddress=PT_UNICODE,0x0103",
        "POP3Port=PT_LONG,0x0104",
        "POP3UseSSL=PT_LONG,0x0105",
        "; --- SMTP Account Settings ---",
        "SMTPServer=PT_UNICODE,0x0200",
        "SMTPUseAuth=PT_LONG,0x0203",
        "SMTPAuthMethod=PT_LONG,0x0208",
        "SMTPUserName=PT_UNICODE,0x0204",
        "SMTPUseSPA=PT_LONG,0x0207",
        "ConnectionType=PT_LONG,0x000F",
        "ConnectionOID=PT_UNICODE,0x0010",
        "SMTPPort=PT_LONG,0x0201",
        "SMTPSecureConnection=PT_LONG,0x020A",
        "ServerTimeOut=PT_LONG,0x0209",
        "LeaveOnServer=PT_LONG,0x1000",
        "",
        "[IMAP_I_Mail]",
        "AccountType=IMAP",
        ";--- IMAP Account Settings ---",
        "AccountName=PT_UNICODE,0x0002",
        "DisplayName=PT_UNICODE,0x000B",
        "EmailAddress=PT_UNICODE,0x000C",
        ";--- IMAP Account Settings ---",
        "IMAPServer=PT_UNICODE,0x0100",
        "IMAPUserName=PT_UNICODE,0x0101",
        "IMAPUseSPA=PT_LONG,0x0108",
        "Organization=PT_UNICODE,0x0107",
        "ReplyEmailAddress=PT_UNICODE,0x0103",
        "IMAPPort=PT_LONG,0x0104",
        "IMAPUseSSL=PT_LONG,0x0105",
        "; --- SMTP Account Settings ---",
        "SMTPServer=PT_UNICODE,0x0200",
        "SMTPUseAuth=PT_LONG,0x0203",
        "SMTPAuthMethod=PT_LONG,0x0208",
        "SMTPUserName=PT_UNICODE,0x0204",
        "SMTPUseSPA=PT_LONG,0x0207",
        "ConnectionType=PT_LONG,0x000F",
        "ConnectionOID=PT_UNICODE,0x0010",
        "SMTPPort=PT_LONG,0x0201",
        "SMTPSecureConnection=PT_LONG,0x020A",
        "ServerTimeOut=PT_LONG,0x0209",
        "CheckNewImap=PT_LONG,0x1100",
        "RootFolder=PT_UNICODE,0x1101"
    ]

    // MARK: - Kodowanie

    /// Czysty ASCII, jeśli to możliwe. W przeciwnym razie wybrane kodowanie.
    public static func encode(_ text: String, preferred: PRFTextEncoding) -> Data {
        if let ascii = text.data(using: .ascii, allowLossyConversion: false) {
            return ascii
        }
        switch preferred {
        case .utf16LE:
            var data = Data([0xFF, 0xFE])
            data.append(text.data(using: .utf16LittleEndian) ?? Data())
            return data
        case .windows1250:
            return text.data(using: .windowsCP1250, allowLossyConversion: true) ?? Data(text.utf8)
        }
    }

    // MARK: - Pomocnicze

    private static func section(_ title: String) -> [String] {
        [
            ";***************************************************************",
            "; \(title)",
            ";***************************************************************"
        ]
    }

    private static func timestamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }
}
