import XCTest
@testable import EditorSource

final class CaptureNameCoverageTests: XCTestCase {
    func testAllCasesCount() {
        XCTAssertEqual(CaptureName.allCases.count, 21)
    }

    func testStringValueForEveryCase() {
        let expected: [CaptureName: String] = [
            .include: "include",
            .constructor: "constructor",
            .keyword: "keyword",
            .boolean: "boolean",
            .repeat: "`repeat`",
            .conditional: "conditional",
            .tag: "tag",
            .comment: "comment",
            .variable: "variable",
            .property: "property",
            .function: "function",
            .method: "method",
            .number: "number",
            .float: "float",
            .string: "string",
            .type: "type",
            .parameter: "parameter",
            .typeAlternate: "typeAlternate",
            .variableBuiltin: "variableBuiltin",
            .keywordReturn: "keywordReturn",
            .keywordFunction: "keywordFunction"
        ]

        XCTAssertEqual(expected.count, CaptureName.allCases.count)
        for capture in CaptureName.allCases {
            XCTAssertEqual(capture.stringValue, expected[capture], "Mismatch for \(capture)")
        }
    }

    func testFromExactStringForEveryCase() {
        XCTAssertEqual(CaptureName.fromString("include"), .include)
        XCTAssertEqual(CaptureName.fromString("constructor"), .constructor)
        XCTAssertEqual(CaptureName.fromString("keyword"), .keyword)
        XCTAssertEqual(CaptureName.fromString("boolean"), .boolean)
        XCTAssertEqual(CaptureName.fromString("repeat"), .repeat)
        XCTAssertEqual(CaptureName.fromString("conditional"), .conditional)
        XCTAssertEqual(CaptureName.fromString("tag"), .tag)
        XCTAssertEqual(CaptureName.fromString("comment"), .comment)
        XCTAssertEqual(CaptureName.fromString("variable"), .variable)
        XCTAssertEqual(CaptureName.fromString("property"), .property)
        XCTAssertEqual(CaptureName.fromString("function"), .function)
        XCTAssertEqual(CaptureName.fromString("method"), .method)
        XCTAssertEqual(CaptureName.fromString("number"), .number)
        XCTAssertEqual(CaptureName.fromString("float"), .float)
        XCTAssertEqual(CaptureName.fromString("string"), .string)
        XCTAssertEqual(CaptureName.fromString("type"), .type)
        XCTAssertEqual(CaptureName.fromString("parameter"), .parameter)
        XCTAssertEqual(CaptureName.fromString("type_alternate"), .typeAlternate)
        XCTAssertEqual(CaptureName.fromString("variable.builtin"), .variableBuiltin)
        XCTAssertEqual(CaptureName.fromString("keyword.return"), .keywordReturn)
        XCTAssertEqual(CaptureName.fromString("keyword.function"), .keywordFunction)
    }

    func testFromStringFallsBackToPrefixBeforeFirstDot() {
        XCTAssertEqual(CaptureName.fromString("keyword.other"), .keyword)
        XCTAssertEqual(CaptureName.fromString("type.qualifier"), .type)
        XCTAssertEqual(CaptureName.fromString("variable.parameter.inner"), .variable)
    }

    func testFromStringRejectsUnknownAndNil() {
        XCTAssertNil(CaptureName.fromString(nil))
        XCTAssertNil(CaptureName.fromString("nonsense"))
        XCTAssertNil(CaptureName.fromString("nonsense.other"))
        XCTAssertNil(CaptureName.fromString(""))
    }

    func testAlternateOnlyChangesType() {
        XCTAssertEqual(CaptureName.type.alternate, .typeAlternate)
        for capture in CaptureName.allCases where capture != .type {
            XCTAssertEqual(capture.alternate, capture)
        }
    }

    func testDebugDescriptionMatchesStringValue() {
        for capture in CaptureName.allCases {
            XCTAssertEqual(capture.debugDescription, capture.stringValue)
        }
    }
}
