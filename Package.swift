// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "PaperlessClient",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "Paperless",
            path: "Sources/Paperless"
        )
    ],
    swiftLanguageModes: [.v5]
)
