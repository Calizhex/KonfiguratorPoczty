import SwiftUI
import MailConfigCore

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showingSavePreset = false

    var body: some View {
        HSplitView {
            AccountFormView()
                .frame(minWidth: 480, idealWidth: 540, maxWidth: 700)
            PreviewPane()
                .frame(minWidth: 480, maxWidth: .infinity)
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    model.newAccount()
                } label: {
                    Label("Nowe konto", systemImage: "person.badge.plus")
                }
                .help("Wyczyść dane użytkownika, zachowaj ustawienia serwerów")

                presetsMenu
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    model.exportPDFOnly()
                } label: {
                    Label("Instrukcja PDF", systemImage: "doc.richtext")
                }
                .help("Zapisz tylko instrukcję PDF")
                .disabled(model.hasErrors)

                Button {
                    model.composeEmail()
                } label: {
                    Label("Wyślij e-mailem", systemImage: "envelope")
                }
                .help("Utwórz wiadomość w programie Mail z paczką w załączniku")
                .disabled(model.hasErrors)

                Button {
                    model.exportPackage()
                } label: {
                    Label("Eksportuj ZIP", systemImage: "archivebox")
                }
                .help("Zapisz paczkę: plik PRF + skrypt CMD + instrukcja PDF")
                .disabled(model.hasErrors)
            }
        }
        .sheet(isPresented: $showingSavePreset) {
            SavePresetSheet()
                .environmentObject(model)
        }
        .alert(
            model.alert?.title ?? "",
            isPresented: Binding(
                get: { model.alert != nil },
                set: { if !$0 { model.alert = nil } }
            ),
            presenting: model.alert
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
    }

    private var presetsMenu: some View {
        Menu {
            if model.presets.isEmpty {
                Text("Brak zapisanych szablonów")
            } else {
                ForEach(model.presets) { preset in
                    Button(presetTitle(preset)) { model.applyPreset(preset) }
                }
            }
            Divider()
            Button("Zapisz bieżące serwery jako szablon…") { showingSavePreset = true }
            if !model.presets.isEmpty {
                Menu("Usuń szablon") {
                    ForEach(model.presets) { preset in
                        Button(preset.name, role: .destructive) { model.deletePreset(preset) }
                    }
                }
            }
        } label: {
            Label("Szablony", systemImage: "square.stack.3d.up")
        }
        .help("Zapisane ustawienia serwerów (np. dla domeny klienta)")
    }

    private func presetTitle(_ preset: ServerPreset) -> String {
        preset.domain.isEmpty ? preset.name : "\(preset.name)  (\(preset.domain))"
    }
}

// MARK: - Zapis szablonu

struct SavePresetSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var domain = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Zapisz szablon serwerów")
                .font(.headline)
            Text("Szablon zapamiętuje serwery, porty, szyfrowanie i uwierzytelnianie. Gdy wpiszesz adres w tej samej domenie, aplikacja zaproponuje jego użycie.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Form {
                TextField("Nazwa szablonu", text: $name, prompt: Text("np. Klient ABC – home.pl"))
                TextField("Domena", text: $domain, prompt: Text("np. firma.pl"))
            }
            .formStyle(.columns)
            HStack {
                Spacer()
                Button("Anuluj", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Zapisz") {
                    model.savePreset(name: name, domain: domain)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmed.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear {
            let d = model.account.emailDomain ?? ""
            domain = d
            name = d
        }
    }
}
