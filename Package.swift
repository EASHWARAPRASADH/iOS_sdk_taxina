// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "TaxinaChatSDK",
    platforms: [
        .iOS(.v14),
        .macOS(.v11)
    ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "TaxinaChatSDK",
            targets: ["TaxinaChatSDK"]),
        .executable(
            name: "TaxinaChatDemo",
            targets: ["TaxinaChatDemo"])
    ],
    dependencies: [
        // Dependencies declare other packages that this package depends on.
        .package(url: "https://github.com/socketio/socket.io-client-swift", .upToNextMinor(from: "16.1.0"))
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "TaxinaChatSDK",
            dependencies: [
                .product(name: "SocketIO", package: "socket.io-client-swift")
            ]),
        .executableTarget(
            name: "TaxinaChatDemo",
            dependencies: ["TaxinaChatSDK"]),
    ]
)
