import SwiftUI
import AppKit
import MailConfigCore

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                TextField("Imię i nazwisko", text: $model.admin.name)
                TextField("Firma", text: $model.admin.company)
                TextField("Telefon", text: $model.admin.phone)
                TextField("E-mail", text: $model.admin.email)
            } header: {
                Text("Administrator poczty")
            } footer: {
                Text("Te dane pojawią się w instrukcji PDF (sekcja „Pomoc”) i w podpisie wiadomości e-mail.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Picker("Kodowanie", selection: $model.prfEncoding) {
                    ForEach(PRFTextEncoding.allCases) { Text($0.displayName).tag($0) }
                }
            } header: {
                Text("Plik PRF")
            } footer: {
                Text("Używane tylko wtedy, gdy dane zawierają polskie znaki (np. „Paweł Żak”). W przeciwnym razie plik jest zapisywany jako czysty ASCII. Jeśli w Outlooku polskie litery w nazwie wyświetlanej są przekłamane, przełącz na ANSI (Windows-1250).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Szablony serwerów") {
                LabeledContent("Plik") {
                    Text(model.presetStore.fileURL.path)
                        .font(.caption)
                        .textSelection(.enabled)
                        .lineLimit(2)
                        .truncationMode(.middle)
                }
                Button("Pokaż w Finderze") {
                    let url = model.presetStore.fileURL
                    if FileManager.default.fileExists(atPath: url.path) {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    } else {
                        try? FileManager.default.createDirectory(at: model.presetStore.directoryURL, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(model.presetStore.directoryURL)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .padding(.vertical, 8)
    }
}
