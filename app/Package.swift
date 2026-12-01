// swift-tools-version: 6.2
// devbox: a native Mac app in SwiftUI. bin/build assembles the .app bundle.
import PackageDescription

let package = Package(
    name: "Devbox",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Devbox", targets: ["Devbox"]),
    ],
    targets: [
        // The app: its window, status bar and dialogs, and its design
        // system (Sources/Devbox/DesignSystem). Its resources are the
        // vendored icon set (Resources/Icons: icons.json and the glyphs,
        // written by scripts/icon-sets), in the bundle Devbox_Devbox,
        // found by IconResources.
        .executableTarget(
            name: "Devbox",
            resources: [.copy("Resources/Icons")],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        // Arithmetic and data only (swift test): the contrast contract,
        // the colour arithmetic, the icon manifest, the viewer's role
        // tables, and a lint that reads the sources for raw colours and
        // sizes. Nothing here draws a view or opens a window.
        .testTarget(
            name: "DevboxTests",
            dependencies: ["Devbox"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
