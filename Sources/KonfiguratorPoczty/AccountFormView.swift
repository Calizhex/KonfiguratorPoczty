import SwiftUI
import MailConfigCore

struct AccountFormView: View {
    @EnvironmentObject private var model: AppModel

    private var portFormat: IntegerFormatStyle<Int> { .number.grouping(.never) }

    var body: some View {
        Form {
            if let preset = model.suggestedPreset {
                Section {
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: "lightbulb")
                            .foregroundStyle(.yellow)
                        Text("Dla domeny **\(preset.domain)** masz szablon „\(preset.name)”.")
                        Spacer()
                        Button("Zastosuj") { model.applyPreset(preset) }
                    }
                }
            }

            userSection
            incomingSection
            outgoingSection
            profileSection
            passwordSection
            issuesSection
        }
        .formStyle(.grouped)
    }

    // MARK: - Użytkownik

    private var userSection: some View {
        Section("Użytkownik") {
            TextField("Imię i nazwisko", text: $model.account.displayName, prompt: Text("Jan Kowalski"))
            TextField("Adres e-mail", text: $model.account.emailAddress, prompt: Text("jan.kowalski@firma.pl"))
            TextField("Nazwa konta w Outlooku", text: $model.account.accountName,
                      prompt: Text(model.account.trimmedEmail.isEmpty ? "jak adres e-mail" : model.account.trimmedEmail))
            TextField("Odpowiedz do", text: $model.account.replyToAddress, prompt: Text("opcjonalnie"))
            TextField("Organizacja", text: $model.account.organization, prompt: Text("opcjonalnie"))
        }
    }

    // MARK: - Poczta przychodząca

    private var incomingSection: some View {
        Section("Poczta przychodząca") {
            Picker("Typ konta", selection: Binding(
                get: { model.account.incomingProtocol },
                set: { model.setIncomingProtocol($0) }
            )) {
                ForEach(IncomingProtocol.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)

            TextField("Serwer", text: $model.account.incomingServer, prompt: Text("mail.firma.pl"))

            Picker("Szyfrowanie", selection: Binding(
                get: { model.account.incomingSecurity },
                set: { model.setIncomingSecurity($0) }
            )) {
                ForEach(ConnectionSecurity.allCases) { Text($0.displayName).tag($0) }
            }

            TextField("Port", value: $model.account.incomingPort, format: portFormat)

            TextField("Nazwa użytkownika", text: $model.account.incomingUsername,
                      prompt: Text(model.account.trimmedEmail.isEmpty ? "jak adres e-mail" : model.account.trimmedEmail))

            Toggle("Bezpieczne uwierzytelnianie hasła (SPA)", isOn: $model.account.incomingUseSPA)

            switch model.account.incomingProtocol {
            case .imap:
                TextField("Ścieżka folderu głównego", text: $model.account.imapRootFolder, prompt: Text("zwykle puste (np. INBOX)"))
            case .pop3:
                Toggle("Zostawiaj kopie wiadomości na serwerze", isOn: $model.account.popLeaveOnServer)
                if model.account.popLeaveOnServer {
                    Stepper(value: $model.account.popRemoveAfterDays, in: 0...365) {
                        Text(model.account.popRemoveAfterDays == 0
                             ? "Nie usuwaj automatycznie z serwera"
                             : "Usuń z serwera po \(model.account.popRemoveAfterDays) dniach")
                    }
                    Toggle("Usuń z serwera po usunięciu z „Elementów usuniętych”", isOn: $model.account.popRemoveWhenDeleted)
                }
            }
        }
    }

    // MARK: - Poczta wychodząca

    private var outgoingSection: some View {
        Section("Poczta wychodząca (SMTP)") {
            TextField("Serwer", text: $model.account.smtpServer, prompt: Text("mail.firma.pl"))
                .overlay(alignment: .trailing) {
                    if model.account.smtpServer.trimmed.isEmpty && !model.account.incomingServer.trimmed.isEmpty {
                        Button("Jak przychodzący") {
                            model.account.smtpServer = model.account.incomingServer.trimmed
                        }
                        .controlSize(.small)
                    }
                }

            Picker("Szyfrowanie", selection: Binding(
                get: { model.account.smtpSecurity },
                set: { model.setSMTPSecurity($0) }
            )) {
                ForEach(ConnectionSecurity.allCases) { Text($0.displayName).tag($0) }
            }

            TextField("Port", value: $model.account.smtpPort, format: portFormat)

            Picker("Uwierzytelnianie", selection: $model.account.smtpAuth) {
                ForEach(SMTPAuthMode.allCases) { Text($0.displayName).tag($0) }
            }

            if model.account.smtpAuth == .separateCredentials {
                TextField("Nazwa użytkownika SMTP", text: $model.account.smtpUsername)
            }
            if model.account.smtpAuth != .disabled {
                Toggle("Bezpieczne uwierzytelnianie hasła (SPA)", isOn: $model.account.smtpUseSPA)
            }
        }
    }

    // MARK: - Profil

    private var profileSection: some View {
        Section {
            Picker("Tryb", selection: $model.account.profileMode) {
                ForEach(ProfileMode.allCases) { Text($0.displayName).tag($0) }
            }
            switch model.account.profileMode {
            case .addToDefault:
                TextField("Nazwa profilu, jeśli go brak", text: $model.account.profileName, prompt: Text("Outlook"))
            case .newProfile:
                TextField("Nazwa profilu", text: $model.account.profileName, prompt: Text("Outlook"))
                Toggle("Ustaw jako profil domyślny", isOn: $model.account.setAsDefaultProfile)
            }
        } header: {
            Text("Profil Outlooka")
        } footer: {
            Text(model.account.profileMode == .addToDefault
                 ? "Konto zostanie dopisane do profilu, którego użytkownik już używa. Jeśli Outlook nie był jeszcze skonfigurowany, powstanie nowy profil."
                 : "Powstanie osobny profil Outlooka. Profil o tej samej nazwie zostanie zastąpiony.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Hasło

    private var passwordSection: some View {
        Section("Hasło") {
            Label {
                Text("Hasło nie jest zapisywane w paczce. Wyślij je użytkownikowi osobno (SMS, telefon). Outlook poprosi o nie przy pierwszym uruchomieniu.")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "key.fill")
                    .foregroundStyle(.orange)
            }
        }
    }

    // MARK: - Walidacja

    @ViewBuilder
    private var issuesSection: some View {
        let issues = model.issues
        Section {
            if issues.isEmpty {
                Label("Konfiguracja kompletna – możesz eksportować paczkę.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                ForEach(issues) { issue in
                    Label {
                        Text(issue.message)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: issue.severity == .error ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(issue.severity == .error ? Color.red : Color.orange)
                    }
                    .font(.callout)
                }
            }
            if let status = model.statusMessage {
                Label(status, systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Sprawdzenie")
        }
    }
}
