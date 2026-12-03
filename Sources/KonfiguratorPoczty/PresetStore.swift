import Foundation
import MailConfigCore

/// Szablony serwerów zapisywane w ~/Library/Application Support/KonfiguratorPoczty/szablony.json
struct PresetStore {

    let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        fileURL = base
            .appendingPathComponent("KonfiguratorPoczty", isDirectory: true)
            .appendingPathComponent("szablony.json")
    }

    var directoryURL: URL { fileURL.deletingLastPathComponent() }

    func load() -> [ServerPreset] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([ServerPreset].self, from: data)) ?? []
    }

    func save(_ presets: [ServerPreset]) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(presets).write(to: fileURL, options: .atomic)
    }
}
