// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HandoutBar",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "HandoutBarCore"),
        .executableTarget(name: "HandoutBar", dependencies: ["HandoutBarCore"]),
        .testTarget(
            name: "HandoutBarCoreTests",
            dependencies: ["HandoutBarCore"],
            resources: [
                .copy("Fixtures/state.json"),
                .copy("Fixtures/profiles.json"),
                .copy("Fixtures/profiles-tenant.json"),
                .copy("Fixtures/state-full.json"),
                .copy("Fixtures/member-ls.json"),
            ]
        ),
    ]
)
