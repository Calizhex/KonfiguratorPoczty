import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Potrzebne, gdy aplikacja jest uruchamiana jako pakiet SwiftPM (bez Info.plist).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct KonfiguratorPocztyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("Konfigurator Poczty Outlook") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1080, minHeight: 720)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Nowe konto") { model.newAccount() }
                    .keyboardShortcut("n")
            }
            CommandGroup(after: .newItem) {
                Button("Eksportuj paczkę ZIP…") { model.exportPackage() }
                    .keyboardShortcut("e")
                    .disabled(model.hasErrors)
                Button("Eksportuj tylko instrukcję PDF…") { model.exportPDFOnly() }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                    .disabled(model.hasErrors)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}
