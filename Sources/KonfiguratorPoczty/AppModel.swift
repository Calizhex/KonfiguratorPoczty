import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MailConfigCore

struct AppAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

@MainActor
final class AppModel: ObservableObject {

    // MARK: - Stan

    @Published var account = AccountConfig()
    @Published private(set) var presets: [ServerPreset] = []
    @Published var admin: AdminInfo {
        didSet { saveSettings() }
    }
    @Published var prfEncoding: PRFTextEncoding {
        didSet { saveSettings() }
    }
    @Published var alert: AppAlert?
    @Published var statusMessage: String?

    let presetStore = PresetStore()

    private static let adminKey = "adminInfo"
    private static let encodingKey = "prfEncoding"

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.adminKey),
           let decoded = try? JSONDecoder().decode(AdminInfo.self, from: data) {
            admin = decoded
        } else {
            admin = AdminInfo()
        }
        prfEncoding = PRFTextEncoding(rawValue: defaults.string(forKey: Self.encodingKey) ?? "") ?? .utf16LE
        presets = presetStore.load()
    }

    // MARK: - Wartości pochodne

    var issues: [ValidationIssue] { AccountValidator.validate(account) }
    var hasErrors: Bool { issues.contains { $0.severity == .error } }
    var fileNames: PackageFileNames { PackageFileNames(account: account) }
    var prfText: String { PRFGenerator.generate(account, fileNames: fileNames) }
    var cmdText: String { CMDGenerator.generate(account, fileNames: fileNames) }
    var instruction: InstructionDocument { InstructionBuilder.build(account: account, admin: admin, fileNames: fileNames) }
    var emailSubject: String { EmailTemplate.subject(for: account) }
    var emailBody: String { EmailTemplate.body(for: account, admin: admin, fileNames: fileNames) }

    /// Szablon pasujący do domeny adresu e-mail, jeśli serwery jeszcze się od niego różnią.
    var suggestedPreset: ServerPreset? {
        guard let domain = account.emailDomain else { return nil }
        guard let preset = presets.first(where: { $0.domain == domain }) else { return nil }
        let alreadyApplied = preset.incomingServer == account.incomingServer.trimmed
            && preset.smtpServer == account.smtpServer.trimmed
            && preset.incomingPort == account.incomingPort
            && preset.smtpPort == account.smtpPort
        return alreadyApplied ? nil : preset
    }

    // MARK: - Zmiany z automatycznym dopasowaniem portów

    private static let standardIncomingPorts: Set<Int> = [993, 143, 995, 110]
    private static let standardSMTPPorts: Set<Int> = [465, 587, 25]

    func setIncomingProtocol(_ value: IncomingProtocol) {
        let adjust = Self.standardIncomingPorts.contains(account.incomingPort)
        account.incomingProtocol = value
        if adjust { account.incomingPort = value.defaultPort(for: account.incomingSecurity) }
    }

    func setIncomingSecurity(_ value: ConnectionSecurity) {
        let adjust = Self.standardIncomingPorts.contains(account.incomingPort)
        account.incomingSecurity = value
        if adjust { account.incomingPort = account.incomingProtocol.defaultPort(for: value) }
    }

    func setSMTPSecurity(_ value: ConnectionSecurity) {
        let adjust = Self.standardSMTPPorts.contains(account.smtpPort)
        account.smtpSecurity = value
        if adjust { account.smtpPort = ConnectionSecurity.defaultSMTPPort(for: value) }
    }

    // MARK: - Konto

    /// Czyści dane użytkownika, ale zostawia ustawienia serwerów i profilu – wygodne przy kolejnych kontach w tej samej domenie.
    func newAccount() {
        account.displayName = ""
        account.emailAddress = ""
        account.accountName = ""
        account.replyToAddress = ""
        account.incomingUsername = ""
        account.smtpUsername = ""
        statusMessage = nil
    }

    func resetAll() {
        account = AccountConfig()
        statusMessage = nil
    }

    // MARK: - Szablony

    func applyPreset(_ preset: ServerPreset) {
        preset.apply(to: &account)
        statusMessage = "Zastosowano szablon „\(preset.name)”."
    }

    func savePreset(name: String, domain: String) {
        let trimmedName = name.trimmed
        guard !trimmedName.isEmpty else { return }
        if let index = presets.firstIndex(where: { $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }) {
            presets[index] = ServerPreset(id: presets[index].id, name: trimmedName, domain: domain, from: account)
        } else {
            presets.append(ServerPreset(name: trimmedName, domain: domain, from: account))
        }
        presets.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        persistPresets()
        statusMessage = "Zapisano szablon „\(trimmedName)”."
    }

    func deletePreset(_ preset: ServerPreset) {
        presets.removeAll { $0.id == preset.id }
        persistPresets()
    }

    private func persistPresets() {
        do {
            try presetStore.save(presets)
        } catch {
            alert = AppAlert(title: "Nie udało się zapisać szablonów", message: error.localizedDescription)
        }
    }

    // MARK: - Eksport

    func exportPackage() {
        guard ensureValid() else { return }
        let panel = NSSavePanel()
        panel.title = "Zapisz paczkę konfiguracyjną"
        panel.nameFieldStringValue = fileNames.zip
        panel.allowedContentTypes = [.zip]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try PackageExporter.exportZip(account: account, admin: admin, encoding: prfEncoding, to: url)
            statusMessage = "Zapisano \(url.lastPathComponent)."
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            alert = AppAlert(title: "Nie udało się utworzyć paczki", message: error.localizedDescription)
        }
    }

    func exportPDFOnly() {
        guard ensureValid() else { return }
        let panel = NSSavePanel()
        panel.title = "Zapisz instrukcję PDF"
        panel.nameFieldStringValue = fileNames.pdf
        panel.allowedContentTypes = [.pdf]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try InstructionPDFRenderer.render(instruction).write(to: url, options: .atomic)
            statusMessage = "Zapisano \(url.lastPathComponent)."
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            alert = AppAlert(title: "Nie udało się zapisać PDF", message: error.localizedDescription)
        }
    }

    /// Tworzy paczkę w katalogu tymczasowym i otwiera nową wiadomość w Mailu z załącznikiem.
    func composeEmail() {
        guard ensureValid() else { return }
        do {
            let zipURL = try PackageExporter.exportTemporaryZip(account: account, admin: admin, encoding: prfEncoding)
            guard let service = NSSharingService(named: .composeEmail) else {
                alert = AppAlert(title: "Brak programu pocztowego", message: "Nie znaleziono domyślnego programu pocztowego. Paczka została zapisana w:\n\(zipURL.path)")
                return
            }
            let items: [Any] = [emailBody as NSString, zipURL as NSURL]
            guard service.canPerform(withItems: items) else {
                alert = AppAlert(title: "Nie można utworzyć wiadomości", message: "Domyślny program pocztowy nie obsługuje tej operacji. Paczka została zapisana w:\n\(zipURL.path)")
                return
            }
            service.recipients = [account.trimmedEmail]
            service.subject = emailSubject
            service.perform(withItems: items)
            statusMessage = "Utworzono wiadomość do \(account.trimmedEmail). Pamiętaj o wysłaniu hasła osobno."
        } catch {
            alert = AppAlert(title: "Nie udało się przygotować wiadomości", message: error.localizedDescription)
        }
    }

    func copyToPasteboard(_ text: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        statusMessage = "Skopiowano: \(label)."
    }

    private func ensureValid() -> Bool {
        let errors = issues.filter { $0.severity == .error }
        guard errors.isEmpty else {
            alert = AppAlert(
                title: "Uzupełnij konfigurację",
                message: errors.map { "• " + $0.message }.joined(separator: "\n")
            )
            return false
        }
        return true
    }

    // MARK: - Ustawienia

    private func saveSettings() {
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(admin) {
            defaults.set(data, forKey: Self.adminKey)
        }
        defaults.set(prfEncoding.rawValue, forKey: Self.encodingKey)
    }
}
