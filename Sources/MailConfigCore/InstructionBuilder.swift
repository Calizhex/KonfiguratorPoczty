import Foundation

/// Treść instrukcji dla użytkownika – niezależna od sposobu renderowania (PDF, podgląd, tekst).
public struct InstructionDocument: Equatable, Sendable {

    public struct KeyValue: Equatable, Sendable {
        public let key: String
        public let value: String
        public init(_ key: String, _ value: String) {
            self.key = key
            self.value = value
        }
    }

    public enum Block: Equatable, Sendable {
        case heading(String)
        case subheading(String)
        case paragraph(String)
        case steps([String])
        case keyValues([KeyValue])
        case note(String)
        case spacer
    }

    public var title: String
    public var subtitle: String
    public var blocks: [Block]
    public var footer: String

    /// Wersja tekstowa – do podglądu w aplikacji i do schowka.
    public var plainText: String {
        var out: [String] = [title, subtitle, ""]
        for block in blocks {
            switch block {
            case .heading(let s):
                out += ["", s.uppercased(), String(repeating: "=", count: min(s.count, 60))]
            case .subheading(let s):
                out += ["", s, String(repeating: "-", count: min(s.count, 60))]
            case .paragraph(let s):
                out.append(s)
            case .steps(let steps):
                for (i, step) in steps.enumerated() { out.append("\(i + 1). \(step)") }
            case .keyValues(let kvs):
                let width = min((kvs.map { $0.key.count }.max() ?? 0) + 2, 40)
                for kv in kvs {
                    let pad = String(repeating: " ", count: max(1, width - kv.key.count))
                    out.append("  \(kv.key):\(pad)\(kv.value)")
                }
            case .note(let s):
                out.append("» \(s)")
            case .spacer:
                out.append("")
            }
        }
        if !footer.isEmpty { out += ["", "—", footer] }
        return out.joined(separator: "\n")
    }
}

public enum InstructionBuilder {

    public static func build(account c: AccountConfig, admin: AdminInfo, fileNames: PackageFileNames? = nil) -> InstructionDocument {
        let names = fileNames ?? PackageFileNames(account: c)
        let proto = c.incomingProtocol.displayName
        var blocks: [InstructionDocument.Block] = []

        blocks.append(.paragraph("Ten dokument opisuje, jak uruchomić skrzynkę \(c.trimmedEmail) w programie Outlook na komputerze z systemem Windows."))
        blocks.append(.note("Hasło do skrzynki NIE jest zapisane w tej paczce. Otrzymasz je w osobnej wiadomości – wpisz je, gdy Outlook o nie poprosi."))

        // Który Outlook?
        blocks.append(.heading("Który Outlook masz?"))
        blocks.append(.paragraph("Klasyczny Outlook ma w lewym górnym rogu menu „Plik”. Wtedy skorzystaj z części A (automatycznej)."))
        blocks.append(.paragraph("Nowy Outlook nie ma menu „Plik”, a w prawym górnym rogu widać przełącznik „Nowy Outlook”. Wtedy skorzystaj z części B (ręcznej)."))

        // Część A
        blocks.append(.heading("Część A – klasyczny Outlook (automatycznie)"))
        blocks.append(.steps([
            "Zamknij program Outlook.",
            "Kliknij prawym przyciskiem myszy plik „\(names.zip)” i wybierz „Wyodrębnij wszystkie…”, a następnie „Wyodrębnij”.",
            "W wypakowanym folderze kliknij dwukrotnie plik „\(names.cmd)”.",
            "Jeśli pojawi się okno „System Windows ochronił ten komputer”, kliknij „Więcej informacji”, a potem „Uruchom mimo to”.",
            "Outlook uruchomi się i doda konto \(c.trimmedEmail). Gdy pojawi się prośba o hasło, wpisz hasło z osobnej wiadomości i zaznacz „Zapamiętaj hasło”.",
            "Wyślij wiadomość testową na swój adres, aby sprawdzić odbieranie i wysyłanie."
        ]))
        blocks.append(.note("Jeśli skrypt wyświetli komunikat, że nie znalazł klasycznego Outlooka, przejdź do części B."))

        // Część B
        blocks.append(.heading("Część B – nowy Outlook lub konfiguracja ręczna"))
        blocks.append(.steps([
            "Otwórz Outlook i przejdź do: Ustawienia (ikona koła zębatego) → Konta → Konta e-mail → Dodaj konto.",
            "Wpisz adres \(c.trimmedEmail) i kliknij „Kontynuuj”.",
            "Jeśli Outlook nie znajdzie ustawień automatycznie, wybierz typ konta \(proto) i wpisz dane z tabeli poniżej (rozwiń dodatkowe opcje, aby ustawić porty i szyfrowanie).",
            "Wpisz hasło z osobnej wiadomości i zakończ dodawanie konta. Jeśli Outlook zapyta o synchronizację konta z usługą Microsoft, potwierdź."
        ]))

        blocks.append(.subheading("Dane konta"))
        var account: [InstructionDocument.KeyValue] = [
            .init("Imię i nazwisko", c.displayName.trimmed),
            .init("Adres e-mail", c.trimmedEmail),
            .init("Typ konta", proto)
        ]
        if !c.replyToAddress.trimmed.isEmpty {
            account.append(.init("Odpowiedz do", c.replyToAddress.trimmed))
        }
        blocks.append(.keyValues(account))

        blocks.append(.subheading("Poczta przychodząca (\(proto))"))
        var incoming: [InstructionDocument.KeyValue] = [
            .init("Serwer", c.incomingServer.trimmed),
            .init("Port", "\(c.incomingPort)"),
            .init("Szyfrowanie", c.incomingSecurity.displayName),
            .init("Nazwa użytkownika", c.effectiveIncomingUsername),
            .init("Hasło", "w osobnej wiadomości")
        ]
        if c.incomingUseSPA { incoming.append(.init("Bezpieczne uwierzytelnianie (SPA)", "Tak")) }
        if c.incomingProtocol == .imap && !c.imapRootFolder.trimmed.isEmpty {
            incoming.append(.init("Ścieżka folderu głównego", c.imapRootFolder.trimmed))
        }
        if c.incomingProtocol == .pop3 {
            incoming.append(.init("Zostawiaj kopie na serwerze", c.popLeaveOnServer ? "Tak" : "Nie"))
            if c.popLeaveOnServer && c.popRemoveAfterDays > 0 {
                incoming.append(.init("Usuwaj z serwera po", "\(c.popRemoveAfterDays) dniach"))
            }
        }
        blocks.append(.keyValues(incoming))

        blocks.append(.subheading("Poczta wychodząca (SMTP)"))
        var outgoing: [InstructionDocument.KeyValue] = [
            .init("Serwer", c.smtpServer.trimmed),
            .init("Port", "\(c.smtpPort)"),
            .init("Szyfrowanie", c.smtpSecurity.displayName)
        ]
        switch c.smtpAuth {
        case .disabled:
            outgoing.append(.init("Uwierzytelnianie", "Nie wymaga"))
        case .sameAsIncoming:
            outgoing.append(.init("Uwierzytelnianie", "Wymaga – te same dane co poczta przychodząca"))
        case .separateCredentials:
            outgoing.append(.init("Uwierzytelnianie", "Wymaga"))
            outgoing.append(.init("Nazwa użytkownika", c.smtpUsername.trimmed))
            outgoing.append(.init("Hasło", "w osobnej wiadomości"))
        }
        if c.smtpUseSPA { outgoing.append(.init("Bezpieczne uwierzytelnianie (SPA)", "Tak")) }
        blocks.append(.keyValues(outgoing))

        // Pomoc
        if !admin.isEmpty {
            blocks.append(.heading("Pomoc"))
            var help: [InstructionDocument.KeyValue] = []
            if !admin.name.trimmed.isEmpty { help.append(.init("Administrator", admin.name.trimmed)) }
            if !admin.phone.trimmed.isEmpty { help.append(.init("Telefon", admin.phone.trimmed)) }
            if !admin.email.trimmed.isEmpty { help.append(.init("E-mail", admin.email.trimmed)) }
            blocks.append(.paragraph("W razie problemów skontaktuj się z administratorem poczty:"))
            blocks.append(.keyValues(help))
        }

        let date = polishDate(Date())
        var footer = "Wygenerowano \(date)"
        if !admin.company.trimmed.isEmpty { footer = "\(admin.company.trimmed) · " + footer }

        return InstructionDocument(
            title: "Konfiguracja poczty e-mail",
            subtitle: "\(c.displayName.trimmed) · \(c.trimmedEmail)",
            blocks: blocks,
            footer: footer
        )
    }

    static func polishDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pl_PL")
        f.dateFormat = "d MMMM yyyy"
        return f.string(from: date)
    }
}

/// Gotowa treść wiadomości e-mail do użytkownika (bez hasła).
public enum EmailTemplate {

    public static func subject(for c: AccountConfig) -> String {
        "Konfiguracja poczty \(c.trimmedEmail) w programie Outlook"
    }

    public static func body(for c: AccountConfig, admin: AdminInfo, fileNames: PackageFileNames? = nil) -> String {
        let names = fileNames ?? PackageFileNames(account: c)
        let greetingName = c.displayName.trimmed.split(separator: " ").first.map(String.init) ?? ""
        var lines: [String] = [
            greetingName.isEmpty ? "Dzień dobry," : "Dzień dobry \(greetingName),",
            "",
            "w załączniku przesyłam paczkę konfiguracyjną dla skrzynki \(c.trimmedEmail).",
            "",
            "Klasyczny Outlook (z menu „Plik”):",
            "1. Zamknij Outlook.",
            "2. Wypakuj załącznik \(names.zip) (prawy przycisk myszy → „Wyodrębnij wszystkie”).",
            "3. Uruchom plik \(names.cmd) z wypakowanego folderu.",
            "4. Gdy Outlook poprosi o hasło, wpisz hasło, które prześlę w osobnej wiadomości.",
            "",
            "Nowy Outlook: skonfiguruj konto ręcznie według instrukcji \(names.pdf) (część B).",
            "",
            "Hasło do skrzynki otrzymasz osobno.",
            "",
            "Pozdrawiam"
        ]
        if !admin.name.trimmed.isEmpty { lines.append(admin.name.trimmed) }
        if !admin.company.trimmed.isEmpty { lines.append(admin.company.trimmed) }
        if !admin.phone.trimmed.isEmpty { lines.append("tel. \(admin.phone.trimmed)") }
        return lines.joined(separator: "\n")
    }
}
