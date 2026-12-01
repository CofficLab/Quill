// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PluginDocxEditor",
    defaultLocalization: "en",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "PluginDocxEditor", targets: ["PluginDocxEditor"]),
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiProviders.git", from: "1.28.3"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.3"),
        .package(url: "https://github.com/lumi-softworks/LumiLogging.git", from: "1.0.4"),
        .package(url: "https://github.com/lumi-softworks/LumiKitAgentTool.git", from: "1.0.7"),
        .package(url: "https://github.com/lumi-softworks/LumiProviderToolManager.git", from: "1.0.5"),
        .package(path: "../ProviderExternalFile"),
        .package(path: "../DocxKit"),
    ],
    targets: [
        .target(
            name: "PluginDocxEditor",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "LumiLoggingKit", package: "LumiLogging"),
                .product(name: "DocxKit", package: "DocxKit"),
                .product(name: "ProviderActivityBar", package: "LumiProviders"),
                .product(name: "ProviderChatSection", package: "LumiProviders"),
                .product(name: "ProviderContentView", package: "LumiProviders"),
                .product(name: "ProviderRailView", package: "LumiProviders"),
                .product(name: "ProviderRootView", package: "LumiProviders"),
                .product(name: "ProviderStorage", package: "LumiProviders"),
                .product(name: "ProviderExternalFile", package: "ProviderExternalFile"),
                .product(name: "KitAgentTool", package: "LumiKitAgentTool"),
                .product(name: "ProviderToolManager", package: "LumiProviderToolManager"),
                .product(name: "ProviderAgentRules", package: "LumiProviders"),
            ]
        ),
        .testTarget(
            name: "PluginDocxEditorTests",
            dependencies: [
                "PluginDocxEditor",
                .product(name: "DocxKit", package: "DocxKit"),
                .product(name: "KitAgentTool", package: "LumiKitAgentTool"),
            ]
        ),
    ]
)
