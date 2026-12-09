// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LumiPluginMarkdownReader",
    defaultLocalization: "en",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "PluginMarkdownReader", targets: ["PluginMarkdownReader"]),
    ],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiProviders.git", from: "1.28.3"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.3"),
        .package(url: "https://github.com/lumi-softworks/LumiKitMarkdown.git", from: "1.0.1"),
        .package(url: "https://github.com/lumi-softworks/LumiUI.git", from: "1.18.1"),
        .package(url: "https://github.com/lumi-softworks/LumiLogging.git", from: "1.0.4"),
        .package(url: "https://github.com/lumi-softworks/LumiKitAgentTool.git", from: "1.0.7"),
        .package(url: "https://github.com/lumi-softworks/LumiProviderToolManager.git", from: "1.0.5"),
        .package(path: "../LumiProviderExternalFile"),
    ],
    targets: [
        .target(
            name: "PluginMarkdownReader",
            dependencies: [
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "LumiLoggingKit", package: "LumiLogging"),
                .product(name: "LumiUI", package: "LumiUI"),
                .product(name: "KitMarkdown", package: "LumiKitMarkdown"),
                .product(name: "ProviderActivityBar", package: "LumiProviders"),
                .product(name: "ProviderChatSection", package: "LumiProviders"),
                .product(name: "ProviderContentView", package: "LumiProviders"),
                .product(name: "ProviderRailView", package: "LumiProviders"),
                .product(name: "ProviderRootView", package: "LumiProviders"),
                .product(name: "ProviderStorage", package: "LumiProviders"),
                .product(name: "ProviderToolbar", package: "LumiProviders"),
                .product(name: "ProviderExternalFile", package: "LumiProviderExternalFile"),
                .product(name: "KitAgentTool", package: "LumiKitAgentTool"),
                .product(name: "ProviderToolManager", package: "LumiProviderToolManager"),
                .product(name: "ProviderAgentRules", package: "LumiProviders"),
            ]
        ),
        .testTarget(
            name: "PluginMarkdownReaderTests",
            dependencies: ["PluginMarkdownReader"],
            path: "Tests",
            exclude: ["TestPlan.md"]
        ),
    ]
)
