import Foundation
import MailConfigCore

enum PackageExporter {

    enum ExportError: LocalizedError {
        case zipFailed(String)

        var errorDescription: String? {
            switch self {
            case .zipFailed(let details):
                return "Nie udało się spakować plików do ZIP.\n\(details)"
            }
        }
    }

    /// Zapisuje folder z plikami .prf, .cmd i .pdf w podanym katalogu nadrzędnym. Zwraca URL folderu.
    @MainActor
    static func writePackageFolder(account: AccountConfig, admin: AdminInfo, encoding: PRFTextEncoding, in parent: URL) throws -> URL {
        let names = PackageFileNames(account: account)
        let folder = parent.appendingPathComponent(names.folder, isDirectory: true)
        let fm = FileManager.default
        if fm.fileExists(atPath: folder.path) {
            try fm.removeItem(at: folder)
        }
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        let prf = PRFGenerator.generate(account, fileNames: names)
        try PRFGenerator.encode(prf, preferred: encoding)
            .write(to: folder.appendingPathComponent(names.prf), options: .atomic)

        let cmd = CMDGenerator.generate(account, fileNames: names)
        try Data(cmd.utf8)
            .write(to: folder.appendingPathComponent(names.cmd), options: .atomic)

        let doc = InstructionBuilder.build(account: account, admin: admin, fileNames: names)
        try InstructionPDFRenderer.render(doc)
            .write(to: folder.appendingPathComponent(names.pdf), options: .atomic)

        return folder
    }

    @MainActor
    static func exportZip(account: AccountConfig, admin: AdminInfo, encoding: PRFTextEncoding, to destination: URL) throws {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("KonfiguratorPoczty-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }

        let folder = try writePackageFolder(account: account, admin: admin, encoding: encoding, in: work)
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try zip(folder: folder, to: destination)
    }

    /// Paczka do załączenia w wiadomości – zapisywana w katalogu tymczasowym aplikacji.
    @MainActor
    static func exportTemporaryZip(account: AccountConfig, admin: AdminInfo, encoding: PRFTextEncoding) throws -> URL {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("KonfiguratorPoczty-wysylka", isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(PackageFileNames(account: account).zip)
        try exportZip(account: account, admin: admin, encoding: encoding, to: url)
        return url
    }

    /// Pakuje folder za pomocą /usr/bin/ditto bez rozszerzonych atrybutów macOS
    /// (żeby w archiwum nie pojawiał się folder __MACOSX ani pliki ._*).
    private static func zip(folder: URL, to destination: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = [
            "-c", "-k",
            "--norsrc", "--noextattr", "--noqtn", "--noacl",
            "--keepParent",
            folder.path,
            destination.path
        ]
        let errorPipe = Pipe()
        process.standardError = errorPipe
        do {
            try process.run()
        } catch {
            throw ExportError.zipFailed(error.localizedDescription)
        }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8) ?? "kod \(process.terminationStatus)"
            throw ExportError.zipFailed(message)
        }
    }
}
