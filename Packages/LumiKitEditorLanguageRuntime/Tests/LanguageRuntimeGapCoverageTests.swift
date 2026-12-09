import XCTest
import Foundation
import SwiftTreeSitter
import EditorLanguageRuntime

/// 补齐 `LanguageQueryRegistry` / `LanguageRegistry` / `BundledGrammarProvider` /
/// `LanguageDetection` / `LanguageResourceLocator` 中此前完全未被触达的分支。
///
/// 说明：测试 bundle 内不含任何 tree-sitter grammar 资源，`SwiftTreeSitter.Language`
/// 又只做指针包装、不做校验，因此这里用一块「零符号、零状态」的 `TSLanguage` 桩内存
/// 来驱动 `ts_query_new` 的空查询路径（源码只含空白/注释），以便覆盖查询构建与缓存。
final class LanguageRuntimeGapCoverageTests: XCTestCase {
    override func setUp() {
        super.setUp()
        LanguageRegistry.shared.reset()
        LanguageQueryRegistry.shared.reset()
    }

    override func tearDown() {
        LanguageRegistry.shared.reset()
        LanguageQueryRegistry.shared.reset()
        super.tearDown()
    }

    // MARK: - 夹具

    /// 构造一个最小 `TSLanguage` 桩：`abi_version` 取当前 tree-sitter 语言版本，其余字段全 0。
    /// `symbol_count == token_count == state_count == 0` 时 `ts_query_new` 的空查询分析
    /// 不会解引用任何表指针，因此可以安全地构建「零模式」查询。
    private func makeStubLanguagePointer() -> OpaquePointer {
        let byteCount = 1024
        let raw = UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 16)
        raw.initializeMemory(as: UInt8.self, repeating: 0, count: byteCount)
        raw.storeBytes(of: UInt32(Language.version), toByteOffset: 0, as: UInt32.self)
        // 故意不释放：Query 缓存会长期持有该指针。
        return OpaquePointer(raw)
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("elr-gap-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @discardableResult
    private func write(_ contents: String, named name: String, in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// 只实现协议必需成员，`injectionQueryURL()` 等走协议扩展默认实现。
    private final class MinimalGrammarProvider: LanguageGrammarProviding {
        let grammarId: String
        init(grammarId: String) { self.grammarId = grammarId }
        func treeSitterLanguage() -> OpaquePointer? { nil }
        func highlightQueryURLs() -> [URL] { [] }
    }

    /// 带真实指针与查询 URL 的 provider。
    private final class StubGrammarProvider: LanguageGrammarProviding {
        let grammarId: String
        private let pointer: OpaquePointer?
        private let highlightURLs: [URL]
        private let injectionURL: URL?

        init(grammarId: String, pointer: OpaquePointer?, highlightURLs: [URL] = [], injectionURL: URL? = nil) {
            self.grammarId = grammarId
            self.pointer = pointer
            self.highlightURLs = highlightURLs
            self.injectionURL = injectionURL
        }

        func treeSitterLanguage() -> OpaquePointer? { pointer }
        func highlightQueryURLs() -> [URL] { highlightURLs }
        func injectionQueryURL() -> URL? { injectionURL }
    }

    /// `resourceURL` 为 nil 的 Bundle，用于覆盖 `LanguageResourceLocator` 的空候选分支。
    private final class NilResourceBundle: Bundle {
        override var resourceURL: URL? { nil }
    }

    // MARK: - BundledGrammarProvider

    func testProtocolDefaultInjectionQueryURL() {
        let provider = MinimalGrammarProvider(grammarId: "minimal")
        // 三个方法都落到协议扩展默认实现
        XCTAssertNil(provider.injectionQueryURL())
        XCTAssertNil(provider.localsQueryURL())
        XCTAssertNil(provider.foldsQueryURL())
    }

    func testSwiftTreeSitterLanguageWrapsNonNilPointer() {
        let pointer = makeStubLanguagePointer()
        let provider = BundledGrammarProvider(
            grammarId: "stub",
            bundle: Bundle(for: Self.self),
            languagePointer: { pointer }
        )
        XCTAssertNotNil(provider.treeSitterLanguage())
        XCTAssertNotNil(provider.swiftTreeSitterLanguage())
    }

    // MARK: - LanguageRegistry

    func testRegistryTreeSitterLanguageWrapsProviderPointer() {
        let registry = LanguageRegistry.shared
        let pointer = makeStubLanguagePointer()
        registry.register(
            EditorLanguageDescriptor(
                languageId: "stub-lang",
                displayName: "Stub",
                fileExtensions: ["stub"],
                highlightLanguageId: "stub-grammar"
            )
        )
        registry.registerGrammarProvider(StubGrammarProvider(grammarId: "stub-grammar", pointer: pointer))
        let context = try? XCTUnwrap(registry.context(for: "stub-lang"))
        XCTAssertNotNil(context)
        XCTAssertNotNil(registry.treeSitterLanguage(for: context!))
    }

    func testRegistryHighlightQueryAppendsInjectionQuerySource() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let highlights = try write("\n", named: "highlights.scm", in: directory)
        let injections = try write("\n", named: "injections.scm", in: directory)

        let registry = LanguageRegistry.shared
        let pointer = makeStubLanguagePointer()
        registry.register(
            EditorLanguageDescriptor(
                languageId: "stub-lang",
                displayName: "Stub",
                fileExtensions: ["stub"],
                highlightLanguageId: "stub-grammar"
            )
        )
        registry.registerGrammarProvider(
            StubGrammarProvider(
                grammarId: "stub-grammar",
                pointer: pointer,
                highlightURLs: [highlights],
                injectionURL: injections
            )
        )
        let context = try XCTUnwrap(registry.context(for: "stub-lang"))
        let query = registry.highlightQuery(for: context)
        XCTAssertNotNil(query)
        XCTAssertEqual(query?.patternCount, 0)
    }

    // MARK: - LanguageQueryRegistry

    func testQueryRegistryBuildsQueryAndServesItFromCache() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let highlights = try write("\n", named: "highlights.scm", in: directory)
        let parent = try write("; parent\n", named: "parent.scm", in: directory)

        let registry = LanguageQueryRegistry.shared
        let language = Language(language: makeStubLanguagePointer())
        let built = registry.query(
            for: "stub-build",
            highlightURLs: [highlights],
            parentHighlightURLs: [parent],
            language: language
        )
        let first = try XCTUnwrap(built)
        XCTAssertEqual(first.patternCount, 0)

        // 第二次调用直接命中缓存（即使 language 为 nil、URL 列表为空）
        let cached = registry.query(for: "stub-build", highlightURLs: [], language: nil)
        XCTAssertTrue(cached === first)

        // invalidate 之后缓存被清空
        registry.invalidate(grammarId: "stub-build")
        XCTAssertNil(registry.query(for: "stub-build", highlightURLs: [], language: nil))
    }

    func testQueryRegistryReturnsNilWhenNoSourceIsReadable() {
        let registry = LanguageQueryRegistry.shared
        let language = Language(language: makeStubLanguagePointer())
        let missing = URL(fileURLWithPath: "/nonexistent-elr/highlights.scm")
        XCTAssertNil(
            registry.query(
                for: "stub-empty",
                highlightURLs: [missing],
                parentHighlightURLs: [missing],
                language: language
            )
        )
    }

    func testQueryRegistryReturnsNilWhenQueryCannotCompile() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        // 桩语言没有任何符号，真实模式无法解析 -> Query 构造失败
        let highlights = try write("(identifier) @name", named: "highlights.scm", in: directory)

        let registry = LanguageQueryRegistry.shared
        let language = Language(language: makeStubLanguagePointer())
        XCTAssertNil(
            registry.query(for: "stub-broken", highlightURLs: [highlights], language: language)
        )
    }

    // MARK: - LanguageResourceLocator

    func testResourceLocatorReturnsNilWhenBundleHasNoResourceURL() {
        let bundle = NilResourceBundle()
        XCTAssertNil(bundle.resourceURL)
        XCTAssertNil(
            LanguageResourceLocator.resourceURL(
                in: bundle,
                grammarFolderName: "tree-sitter-stub",
                fileName: "highlights.scm"
            )
        )
        XCTAssertTrue(
            LanguageResourceLocator.highlightURLs(
                in: bundle,
                grammarFolderName: "tree-sitter-stub",
                additionalStems: ["highlights-extra"]
            ).isEmpty
        )
    }

    // MARK: - LanguageDetection

    func testShebangMatchesHighlightLanguageIdToken() {
        let descriptor = EditorLanguageDescriptor(
            languageId: "ruby-lang",
            displayName: "Ruby",
            fileExtensions: ["rb"],
            highlightLanguageId: "ruby"
        )
        let context = LanguageDetection.detect(
            descriptors: [descriptor],
            url: URL(fileURLWithPath: "/tmp/script.zzz"),
            prefixBuffer: "#!/usr/bin/env ruby\nputs 1\n"
        )
        XCTAssertEqual(context.languageId, "ruby-lang")
    }

    func testShebangMatchesFileExtensionToken() {
        let descriptor = EditorLanguageDescriptor(
            languageId: "ruby",
            displayName: "Ruby",
            fileExtensions: ["rb"],
            highlightLanguageId: "ruby-lang"
        )
        let context = LanguageDetection.detect(
            descriptors: [descriptor],
            url: URL(fileURLWithPath: "/tmp/script.zzz"),
            prefixBuffer: "#!/usr/bin/env rb\nputs 1\n"
        )
        XCTAssertEqual(context.languageId, "ruby")
    }

    func testModelineMatchesLanguageIdOnly() {
        let descriptor = EditorLanguageDescriptor(
            languageId: "ruby-lang",
            displayName: "Ruby",
            fileExtensions: ["rb"],
            highlightLanguageId: "ruby"
        )
        let context = LanguageDetection.detect(
            descriptors: [descriptor],
            url: URL(fileURLWithPath: "/tmp/script.zzz"),
            prefixBuffer: "// vim: ft=ruby-lang\n"
        )
        XCTAssertEqual(context.languageId, "ruby-lang")
    }

    func testModelineMatchesAdditionalModelineId() {
        let descriptor = EditorLanguageDescriptor(
            languageId: "ruby-lang",
            displayName: "Ruby",
            fileExtensions: ["rb"],
            additionalModelineIds: ["ruby-extra"],
            highlightLanguageId: "ruby"
        )
        let context = LanguageDetection.detect(
            descriptors: [descriptor],
            url: URL(fileURLWithPath: "/tmp/script.zzz"),
            prefixBuffer: "// vim: ft=ruby-extra\n"
        )
        XCTAssertEqual(context.languageId, "ruby-lang")
    }

    func testModelineMatchesFileExtension() {
        let descriptor = EditorLanguageDescriptor(
            languageId: "ruby-lang",
            displayName: "Ruby",
            fileExtensions: ["rb"],
            highlightLanguageId: "ruby"
        )
        let context = LanguageDetection.detect(
            descriptors: [descriptor],
            url: URL(fileURLWithPath: "/tmp/script.zzz"),
            prefixBuffer: "// vim: ft=rb\n"
        )
        XCTAssertEqual(context.languageId, "ruby-lang")
    }
}
