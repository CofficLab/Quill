import AppKit
import EditorLanguageRuntime
import EditorTextView
import XCTest
@testable import EditorSource

@MainActor
final class LineFoldProviderCoverageTests: XCTestCase {
    // MARK: - LineFoldProviderLineInfo

    func testLineFoldProviderLineInfoAccessors() {
        let start = LineFoldProviderLineInfo.startFold(rangeStart: 4, newDepth: 2)
        XCTAssertEqual(start.depth, 2)
        XCTAssertEqual(start.rangeIndice, 4)

        let end = LineFoldProviderLineInfo.endFold(rangeEnd: 9, newDepth: 1)
        XCTAssertEqual(end.depth, 1)
        XCTAssertEqual(end.rangeIndice, 9)
    }

    // MARK: - LineIndentationFoldProvider

    func testIndentLevelAtLine() {
        let provider = LineIndentationFoldProvider()

        XCTAssertEqual(provider.indentLevelAtLine(substring: "    abc" as NSString), 4)
        XCTAssertEqual(provider.indentLevelAtLine(substring: "abc" as NSString), 0)
        XCTAssertEqual(provider.indentLevelAtLine(substring: "\t\tx" as NSString), 2)
        XCTAssertNil(provider.indentLevelAtLine(substring: "   " as NSString))
        XCTAssertNil(provider.indentLevelAtLine(substring: "" as NSString))
    }

    func testIndentationProviderEmitsStartFold() {
        let controller = EditorCoverageSupport.makeController(
            text: "func a() {\n    return 1\n}\n"
        )
        EditorCoverageSupport.layout(controller)
        let provider = LineIndentationFoldProvider()

        let infos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 11),
            previousDepth: 0,
            controller: controller
        )

        XCTAssertEqual(infos.count, 1)
        XCTAssertEqual(infos.first?.depth, 1)
        if case .startFold(let rangeStart, _) = infos.first {
            XCTAssertTrue((0...11).contains(rangeStart))
        } else {
            XCTFail("Expected a startFold indicator")
        }
    }

    func testIndentationProviderEmitsEndFold() {
        let controller = EditorCoverageSupport.makeController(
            text: "func a() {\n    return 1\n}\n"
        )
        EditorCoverageSupport.layout(controller)
        let provider = LineIndentationFoldProvider()

        let infos = provider.foldLevelAtLine(
            lineNumber: 2,
            lineRange: NSRange(location: 24, length: 2),
            previousDepth: 1,
            controller: controller
        )

        XCTAssertEqual(infos.count, 1)
        XCTAssertEqual(infos.first?.depth, 0)
        XCTAssertEqual(infos.first?.rangeIndice, 24)
    }

    func testIndentationProviderIgnoresWhitespaceOnlyLine() {
        let controller = EditorCoverageSupport.makeController(text: "a\n\nb\n")
        EditorCoverageSupport.layout(controller)
        let provider = LineIndentationFoldProvider()

        let infos = provider.foldLevelAtLine(
            lineNumber: 1,
            lineRange: NSRange(location: 2, length: 1),
            previousDepth: 0,
            controller: controller
        )

        XCTAssertTrue(infos.isEmpty)
    }

    func testIndentationProviderReturnsNothingForLastLineWithoutIndent() {
        let controller = EditorCoverageSupport.makeController(text: "a\nb")
        EditorCoverageSupport.layout(controller)
        let provider = LineIndentationFoldProvider()

        let infos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 2),
            previousDepth: 0,
            controller: controller
        )

        XCTAssertTrue(infos.isEmpty)
    }

    func testIndentationProviderRespectsTabIndentOption() {
        let controller = EditorCoverageSupport.makeController(
            text: "a {\n\tb\n}\n",
            indentOption: .tab
        )
        EditorCoverageSupport.layout(controller)
        let provider = LineIndentationFoldProvider()

        let infos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 4),
            previousDepth: 0,
            controller: controller
        )

        XCTAssertEqual(infos.count, 1)
        XCTAssertEqual(infos.first?.depth, 1)
    }

    // MARK: - RangeLineFoldProvider

    func testRangeProviderEmitsStartAndEndFolds() {
        let text = "BEGIN\n  a\n  b\nEND\n"
        let controller = EditorCoverageSupport.makeController(text: text)
        EditorCoverageSupport.layout(controller)
        let provider = RangeLineFoldProvider { _ in
            [NSRange(location: 0, length: text.utf16.count)]
        }

        let startInfos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 6),
            previousDepth: 0,
            controller: controller
        )
        XCTAssertEqual(startInfos.count, 1)
        XCTAssertEqual(startInfos.first?.depth, 1)
        XCTAssertEqual(startInfos.first?.rangeIndice, 5)

        let endInfos = provider.foldLevelAtLine(
            lineNumber: 3,
            lineRange: NSRange(location: 14, length: 4),
            previousDepth: 1,
            controller: controller
        )
        XCTAssertEqual(endInfos.count, 1)
        XCTAssertEqual(endInfos.first?.depth, 0)
        XCTAssertEqual(endInfos.first?.rangeIndice, 14)
    }

    func testRangeProviderInteriorLineHasNoIndicators() {
        let text = "BEGIN\n  a\n  b\nEND\n"
        let controller = EditorCoverageSupport.makeController(text: text)
        EditorCoverageSupport.layout(controller)
        let provider = RangeLineFoldProvider { _ in
            [NSRange(location: 0, length: text.utf16.count)]
        }

        let infos = provider.foldLevelAtLine(
            lineNumber: 1,
            lineRange: NSRange(location: 6, length: 4),
            previousDepth: 1,
            controller: controller
        )

        XCTAssertTrue(infos.isEmpty)
    }

    func testRangeProviderSkipsInvalidAndSingleLineRanges() {
        let text = "BEGIN\n  a\n  b\nEND\n"
        let controller = EditorCoverageSupport.makeController(text: text)
        EditorCoverageSupport.layout(controller)
        let provider = RangeLineFoldProvider { _ in
            [
                NSRange(location: 0, length: text.utf16.count), // valid multi-line block
                NSRange(location: 0, length: 0),                // zero length
                NSRange(location: -1, length: 5),               // negative location
                NSRange(location: 0, length: 999),              // out of bounds
                NSRange(location: 6, length: 4)                 // single line
            ]
        }

        let infos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 6),
            previousDepth: 0,
            controller: controller
        )

        XCTAssertEqual(infos.count, 1)
        XCTAssertEqual(infos.first?.depth, 1)
    }

    func testRangeProviderWithoutAnyRangesProducesNoFolds() {
        let controller = EditorCoverageSupport.makeController(text: "a\nb\nc\n")
        EditorCoverageSupport.layout(controller)
        let provider = RangeLineFoldProvider { _ in [] }

        let infos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 2),
            previousDepth: 0,
            controller: controller
        )

        XCTAssertTrue(infos.isEmpty)
    }

    func testRangeProviderRebuildsCacheWhenDocumentLengthChanges() {
        let provider = RangeLineFoldProvider { text in
            [NSRange(location: 0, length: text.utf16.count)]
        }

        let first = EditorCoverageSupport.makeController(text: "BEGIN\n  a\nEND\n")
        EditorCoverageSupport.layout(first)
        let firstInfos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 6),
            previousDepth: 0,
            controller: first
        )
        XCTAssertEqual(firstInfos.first?.depth, 1)

        // Same provider, different document length -> cache must be rebuilt.
        let second = EditorCoverageSupport.makeController(text: "BEGIN\n  a\n  b\nEND")
        EditorCoverageSupport.layout(second)
        let secondInfos = provider.foldLevelAtLine(
            lineNumber: 0,
            lineRange: NSRange(location: 0, length: 6),
            previousDepth: 0,
            controller: second
        )
        XCTAssertEqual(secondInfos.first?.depth, 1)

        let secondEnd = provider.foldLevelAtLine(
            lineNumber: 3,
            lineRange: NSRange(location: 14, length: 3),
            previousDepth: 1,
            controller: second
        )
        XCTAssertEqual(secondEnd.count, 1)
        XCTAssertEqual(secondEnd.first?.rangeIndice, 14)
    }

    func testRangeProviderOutOfBoundsLineNumberIsSafe() {
        let controller = EditorCoverageSupport.makeController(text: "a\nb\n")
        EditorCoverageSupport.layout(controller)
        let provider = RangeLineFoldProvider { _ in [] }

        let infos = provider.foldLevelAtLine(
            lineNumber: 99,
            lineRange: NSRange(location: 0, length: 0),
            previousDepth: 0,
            controller: controller
        )

        XCTAssertTrue(infos.isEmpty)
    }
}
