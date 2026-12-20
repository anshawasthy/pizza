// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Pizza",
    platforms: [.macOS(.v13)],
    dependencies: [
        // the terminal emulator itself (VT100/xterm parsing + drawing); everything else is AppKit
        .package(url: "https://github.com/migueldeicaza/SwiftTerm", from: "1.2.0"),
    ],
    targets: [
        .executableTarget(name: "Pizza", dependencies: ["SwiftTerm"], path: "Sources"),
    ]
)
