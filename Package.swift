// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "KonfiguratorPoczty",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "KonfiguratorPoczty", targets: ["KonfiguratorPoczty"])
    ],
    targets: [
        // Czysta logika (tylko Foundation): model, walidacja, generatory PRF / CMD / treści instrukcji.
        .target(name: "MailConfigCore"),
        // Aplikacja SwiftUI na macOS.
        .executableTarget(
            name: "KonfiguratorPoczty",
            dependencies: ["MailConfigCore"]
        ),
        .testTarget(
            name: "MailConfigCoreTests",
            dependencies: ["MailConfigCore"]
        )
    ]
)
