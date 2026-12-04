import AppKit
import XCTest
@testable import EditorTextView

/// Deterministic pseudo-random generator so the red-black tree stress test is reproducible.
private struct CoverageLCG: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state >> 1
    }
}

/// Coverage tests for `TextLineStorage` (red-black tree), its node helpers and iterators.
final class TextLineStorageCoverageTests: XCTestCase {
    private func makeStorage(lineCount: Int = 15) -> TextLineStorage<TextLine> {
        let storage = TextLineStorage<TextLine>()
        var items: [TextLineStorage<TextLine>.BuildItem] = []
        for idx in 0..<lineCount {
            items.append(.init(data: TextLine(), length: idx + 1, height: 1.0))
        }
        storage.build(from: items, estimatedLineHeight: 1.0)
        return storage
    }

    private struct ChildData {
        let length: Int
        let count: Int
        let height: CGFloat
    }

    private func assertMetadataCorrect(
        _ storage: TextLineStorage<TextLine>,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        func checkChildren(_ node: TextLineStorage<TextLine>.Node<TextLine>?) -> ChildData {
            guard let node else { return ChildData(length: 0, count: 0, height: 0.0) }
            let left = checkChildren(node.left)
            let right = checkChildren(node.right)
            XCTAssertEqual(left.length, node.leftSubtreeOffset, file: file, line: line)
            XCTAssertEqual(left.count, node.leftSubtreeCount, file: file, line: line)
            XCTAssertEqual(left.height, node.leftSubtreeHeight, accuracy: 0.001, file: file, line: line)
            return ChildData(
                length: node.length + left.length + right.length,
                count: 1 + left.count + right.count,
                height: node.height + left.height + right.height
            )
        }

        let rootData = checkChildren(storage.root)
        XCTAssertEqual(rootData.count, storage.count, file: file, line: line)
        XCTAssertEqual(rootData.length, storage.length, file: file, line: line)
        XCTAssertEqual(rootData.height, storage.height, accuracy: 0.001, file: file, line: line)
    }

    // MARK: - Build / removeAll

    func testBuildCreatesBalancedTree() {
        let storage = makeStorage()
        XCTAssertEqual(storage.count, 15)
        XCTAssertEqual(storage.length, 120)
        XCTAssertEqual(storage.height, 15.0, accuracy: 0.001)
        assertMetadataCorrect(storage)
    }

    func testBuildWithEmptyArray() {
        let storage = TextLineStorage<TextLine>()
        storage.build(from: [], estimatedLineHeight: 1.0)
        XCTAssertEqual(storage.count, 0)
        XCTAssertNil(storage.root)
    }

    func testBuildWithSingleItem() {
        let storage = TextLineStorage<TextLine>()
        storage.build(from: [.init(data: TextLine(), length: 4, height: 2.0)], estimatedLineHeight: 1.0)
        XCTAssertEqual(storage.count, 1)
        XCTAssertEqual(storage.length, 4)
    }

    func testRemoveAll() {
        let storage = makeStorage()
        storage.removeAll()
        XCTAssertEqual(storage.count, 0)
        XCTAssertEqual(storage.length, 0)
        XCTAssertEqual(storage.height, 0)
        XCTAssertNil(storage.root)
    }

    func testDeleteLastRemainingLineRemovesAll() {
        let storage = TextLineStorage<TextLine>()
        storage.insert(line: TextLine(), atOffset: 0, length: 3, height: 1.0)
        storage.delete(lineAt: 0)
        XCTAssertEqual(storage.count, 0)
        XCTAssertNil(storage.root)
    }

    // MARK: - Insert

    func testInsertIntoEmptyStorage() {
        let storage = TextLineStorage<TextLine>()
        storage.insert(line: TextLine(), atOffset: 0, length: 5, height: 2.0)
        XCTAssertEqual(storage.count, 1)
        XCTAssertEqual(storage.length, 5)
        XCTAssertEqual(storage.height, 2.0)
        XCTAssertEqual(storage.getLine(atOffset: 0)?.range, NSRange(location: 0, length: 5))
    }

    func testInsertAtStart() {
        let storage = makeStorage(lineCount: 3)
        storage.insert(line: TextLine(), atOffset: 0, length: 2, height: 1.0)
        XCTAssertEqual(storage.count, 4)
        XCTAssertEqual(storage.getLine(atOffset: 0)?.range, NSRange(location: 0, length: 2))
        assertMetadataCorrect(storage)
    }

    func testInsertAtEnd() {
        let storage = makeStorage(lineCount: 3)
        storage.insert(line: TextLine(), atOffset: storage.length, length: 2, height: 1.0)
        XCTAssertEqual(storage.count, 4)
        assertMetadataCorrect(storage)
    }

    func testInsertInMiddle() {
        let storage = makeStorage(lineCount: 3)
        storage.insert(line: TextLine(), atOffset: 2, length: 2, height: 1.0)
        XCTAssertEqual(storage.count, 4)
        assertMetadataCorrect(storage)
    }

    func testSequentialInsertsAtEnd() {
        let storage = TextLineStorage<TextLine>()
        for idx in 0..<40 {
            storage.insert(line: TextLine(), atOffset: storage.length, length: idx + 1, height: 1.0)
        }
        XCTAssertEqual(storage.count, 40)
        assertMetadataCorrect(storage)
    }

    func testSequentialInsertsAtStart() {
        let storage = TextLineStorage<TextLine>()
        for idx in 0..<40 {
            storage.insert(line: TextLine(), atOffset: 0, length: idx + 1, height: 1.0)
        }
        XCTAssertEqual(storage.count, 40)
        assertMetadataCorrect(storage)
    }

    // MARK: - Update

    func testUpdateLineLengthAndHeight() {
        let storage = makeStorage(lineCount: 5)
        let before = storage.length
        storage.update(atOffset: 2, delta: 3, deltaHeight: 1.5)
        XCTAssertEqual(storage.length, before + 3)
        XCTAssertEqual(storage.height, 5.0 + 1.5, accuracy: 0.001)
        assertMetadataCorrect(storage)
    }

    func testUpdateAtEndOfDocument() {
        let storage = makeStorage(lineCount: 5)
        let before = storage.length
        storage.update(atOffset: storage.length, delta: -1, deltaHeight: 0.0)
        XCTAssertEqual(storage.length, before - 1)
    }

    // MARK: - Lookups

    func testGetLineAtOffsetTraversesWholeTree() {
        let storage = makeStorage(lineCount: 15)
        for offset in 0..<storage.length {
            XCTAssertNotNil(storage.getLine(atOffset: offset))
        }
        XCTAssertNil(storage.getLine(atOffset: storage.length + 1))
    }

    func testGetLineAtIndexTraversesWholeTree() {
        let storage = makeStorage(lineCount: 15)
        for index in 0..<storage.count {
            XCTAssertEqual(storage.getLine(atIndex: index)?.index, index)
        }
        XCTAssertNil(storage.getLine(atIndex: storage.count + 1))
    }

    func testGetLineAtPositionTraversesWholeTree() {
        let storage = makeStorage(lineCount: 15)
        for index in 0..<storage.count {
            XCTAssertEqual(storage.getLine(atPosition: CGFloat(index) + 0.5)?.index, index)
        }
        // Beyond the total height clamps to the last line.
        XCTAssertEqual(storage.getLine(atPosition: 10_000)?.index, storage.count - 1)
    }

    func testGetLineAtPositionOnEmptyStorage() {
        let storage = TextLineStorage<TextLine>()
        XCTAssertNil(storage.getLine(atPosition: 0))
        XCTAssertNil(storage.getLine(atOffset: 0))
        XCTAssertNil(storage.getLine(atIndex: 0))
    }

    // MARK: - Iterators

    func testSequenceIteratorVisitsEveryLine() {
        let storage = makeStorage(lineCount: 15)
        var indexes: [Int] = []
        for line in storage {
            indexes.append(line.index)
        }
        XCTAssertEqual(indexes, Array(0..<15))
    }

    func testSequenceIteratorOnEmptyStorage() {
        let storage = TextLineStorage<TextLine>()
        XCTAssertEqual(Array(storage).count, 0)
    }

    func testLinesStartingAtIterator() {
        let storage = makeStorage(lineCount: 15)
        let lines = Array(storage.linesStartingAt(2.0, until: 6.0))
        XCTAssertEqual(lines.map(\.index), [2, 3, 4, 5])
    }

    func testLinesStartingAtIteratorBeyondEnd() {
        let storage = makeStorage(lineCount: 15)
        XCTAssertEqual(Array(storage.linesStartingAt(10_000, until: 20_000)).count, 1)
    }

    func testLinesInRangeIterator() {
        let storage = makeStorage(lineCount: 15)
        let lines = Array(storage.linesInRange(NSRange(location: 0, length: 10)))
        XCTAssertFalse(lines.isEmpty)
        XCTAssertEqual(lines.first?.index, 0)
    }

    func testLinesInRangeIteratorWithNegativeOffset() {
        let storage = makeStorage(lineCount: 15)
        XCTAssertEqual(Array(storage.linesInRange(NSRange(location: -5, length: 10))).count, 0)
    }

    // MARK: - Node helpers

    func testNodeSiblingMinimumMaximumAndSuccessor() {
        let storage = makeStorage(lineCount: 15)
        let root = storage.root!

        XCTAssertNotNil(root.minimum())
        XCTAssertNotNil(root.maximum())
        XCTAssertNotNil(root.getSuccessor())
        XCTAssertNil(root.minimum().left)
        XCTAssertNil(root.maximum().right)

        // Walk every node and check its successor exists except for the maximum.
        var node: TextLineStorage<TextLine>.Node<TextLine>? = root.minimum()
        var visited = 0
        while let current = node {
            visited += 1
            node = current.getSuccessor()
        }
        XCTAssertEqual(visited, 15)
    }

    func testNodeSiblingForRootAndChildren() {
        let storage = makeStorage(lineCount: 15)
        let root = storage.root!
        XCTAssertNil(root.sibling())
        if let left = root.left {
            XCTAssertTrue(left.sibling() === root.right)
        }
        if let right = root.right {
            XCTAssertTrue(right.sibling() === root.left)
        }
    }

    func testIsLeftAndRightChild() {
        let storage = makeStorage(lineCount: 15)
        let root = storage.root!
        XCTAssertFalse(storage.isLeftChild(root))
        XCTAssertFalse(storage.isRightChild(root))

        if let left = root.left {
            XCTAssertTrue(storage.isLeftChild(left))
            XCTAssertFalse(storage.isRightChild(left))
        }
        if let right = root.right {
            XCTAssertTrue(storage.isRightChild(right))
            XCTAssertFalse(storage.isLeftChild(right))
        }
    }

    func testNodeSubtreeMetadataZeroAndAddition() {
        let zero = TextLineStorage<TextLine>.NodeSubtreeMetadata.zero
        XCTAssertEqual(zero.height, 0)
        XCTAssertEqual(zero.offset, 0)
        XCTAssertEqual(zero.count, 0)

        let sum = zero + TextLineStorage<TextLine>.NodeSubtreeMetadata(height: 1, offset: 2, count: 3)
        XCTAssertEqual(sum.height, 1)
        XCTAssertEqual(sum.offset, 2)
        XCTAssertEqual(sum.count, 3)
    }

    func testTextLinePositionFromNodePosition() {
        let storage = makeStorage(lineCount: 15)
        let position = storage.getLine(atIndex: 3)!
        XCTAssertEqual(position.index, 3)
        XCTAssertGreaterThan(position.range.length, 0)
        XCTAssertEqual(position.yPos, 3.0, accuracy: 0.001)
    }

    // MARK: - Stress

    func testRandomizedInsertAndDeleteKeepsTreeValid() {
        var rng = CoverageLCG(state: 0xC0FFEE)
        let storage = makeStorage(lineCount: 8)

        for step in 0..<400 {
            let offset = Int(rng.next() % UInt64(storage.length + 1))
            let length = Int(rng.next() % 6) + 1
            storage.insert(line: TextLine(), atOffset: offset, length: length, height: 1.0)
            if step % 25 == 0 {
                assertMetadataCorrect(storage)
            }
        }

        for step in 0..<350 {
            guard storage.count > 1, storage.length > 0 else { break }
            let index = Int(rng.next() % UInt64(storage.length))
            storage.delete(lineAt: index)
            if step % 25 == 0 {
                assertMetadataCorrect(storage)
            }
        }

        assertMetadataCorrect(storage)
        XCTAssertGreaterThan(storage.count, 0)
    }

    func testRandomizedDeleteFromBuiltTree() {
        var rng = CoverageLCG(state: 0xBEEF)
        let storage = makeStorage(lineCount: 64)

        while storage.count > 2 {
            let index = Int(rng.next() % UInt64(storage.length))
            storage.delete(lineAt: index)
        }
        assertMetadataCorrect(storage)
    }

    func testRandomizedInsertAndUpdate() {
        var rng = CoverageLCG(state: 0x1234)
        let storage = makeStorage(lineCount: 16)

        for step in 0..<200 {
            let offset = Int(rng.next() % UInt64(storage.length))
            let position = storage.getLine(atOffset: offset)!
            let delta = Int(rng.next() % 3) - 1
            guard delta != 0 else { continue }
            if delta < 0 && position.range.length <= 1 { continue }
            storage.update(atOffset: offset, delta: delta, deltaHeight: CGFloat(delta))
            if step % 25 == 0 {
                assertMetadataCorrect(storage)
            }
        }
        assertMetadataCorrect(storage)
    }

    func testRandomizedLookupsOnLargeTree() {
        var rng = CoverageLCG(state: 0xABCD)
        let storage = makeStorage(lineCount: 128)

        for _ in 0..<200 {
            let offset = Int(rng.next() % UInt64(storage.length))
            XCTAssertNotNil(storage.getLine(atOffset: offset))
            let index = Int(rng.next() % UInt64(storage.count))
            XCTAssertNotNil(storage.getLine(atIndex: index))
            let y = CGFloat(rng.next() % UInt64(storage.count))
            XCTAssertNotNil(storage.getLine(atPosition: y))
        }
    }
}
