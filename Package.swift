// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Vault",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Vault", targets: ["Vault"])
    ],
    targets: [
        .executableTarget(
            name: "Vault",
            dependencies: [],
            path: "Sources/Vault"
        )
    ]
)
