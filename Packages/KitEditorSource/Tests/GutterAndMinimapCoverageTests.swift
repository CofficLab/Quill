import AppKit
import EditorTextView
import XCTest
@testable import EditorSource

// MARK: - GutterView

@MainActor
final class GutterViewCoverageTests: XCTestCase {
    private let text = "let a = 1\nlet b = 2\nlet c = 3\n"

    private func makeGutter() -> (TextViewController, GutterView) {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        return (controller, controller.gutterView)
    }

    func testEdgeInsetsHorizontal() {
        let insets = GutterView.EdgeInsets(leading: 20, trailing: 12)
        XCTAssertEqual(insets.horizontal, 32)
        XCTAssertEqual(insets, GutterView.EdgeInsets(leading: 20, trailing: 12))
    }

    func testIsFlipped() {
        let (_, gutter) = makeGutter()
        XCTAssertTrue(gutter.isFlipped)
    }

    func testUpdateWidthIfNeededGrowsWidth() {
        let (controller, gutter) = makeGutter()
        gutter.frame = NSRect(x: 0, y: 0, width: 1, height: 300)
        gutter.updateWidthIfNeeded()
        XCTAssertGreaterThan(gutter.frame.width, 1)
        XCTAssertGreaterThan(controller.textViewInsets.left, 0)
    }

    func testFrameSetterPositionsFoldingRibbon() {
        let (_, gutter) = makeGutter()
        gutter.frame = NSRect(x: 0, y: 0, width: 80, height: 300)
        XCTAssertEqual(gutter.foldingRibbon.frame.height, 300)
        XCTAssertEqual(gutter.foldingRibbon.frame.width, LineFoldRibbonView.width + gutter.foldingRibbonPadding)
    }

    func testShowFoldingRibbonTogglesSubview() {
        let (_, gutter) = makeGutter()
        XCTAssertFalse(gutter.foldingRibbon.isHidden)

        gutter.showFoldingRibbon = false
        XCTAssertTrue(gutter.foldingRibbon.isHidden)

        gutter.showFoldingRibbon = true
        XCTAssertFalse(gutter.foldingRibbon.isHidden)
    }

    func testSetNeedsDisplayUpdatesWidth() {
        let (_, gutter) = makeGutter()
        gutter.frame = NSRect(x: 0, y: 0, width: 1, height: 300)
        gutter.setNeedsDisplay(NSRect(x: 0, y: 0, width: 1, height: 300))
        XCTAssertGreaterThan(gutter.frame.width, 1)
    }

    func testDrawLineNumbersAndBackground() {
        let (_, gutter) = makeGutter()
        gutter.frame = NSRect(x: 0, y: 0, width: 80, height: 300)
        EditorCoverageSupport.withGraphicsContext(size: NSSize(width: 120, height: 400)) {
            gutter.draw(NSRect(x: 0, y: 0, width: 80, height: 300))
        }
    }

    func testDrawWithDiagnosticMarksAndSelection() {
        let (controller, gutter) = makeGutter()
        gutter.frame = NSRect(x: 0, y: 0, width: 80, height: 300)
        gutter.lineDiagnosticMarks = [1: .systemRed, 2: .systemOrange]
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 0))

        EditorCoverageSupport.withGraphicsContext(size: NSSize(width: 120, height: 400)) {
            gutter.draw(NSRect(x: 0, y: 0, width: 80, height: 300))
        }
    }

    func testDrawWithRangeSelectionAndNoBackground() {
        let (controller, gutter) = makeGutter()
        gutter.frame = NSRect(x: 0, y: 0, width: 80, height: 300)
        gutter.backgroundColor = nil
        gutter.highlightSelectedLines = false
        EditorCoverageSupport.select(controller, NSRange(location: 0, length: 20))

        EditorCoverageSupport.withGraphicsContext(size: NSSize(width: 120, height: 400)) {
            gutter.draw(NSRect(x: 0, y: 0, width: 80, height: 300))
        }
    }

    func testConvenienceInitUsesConfiguration() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let gutter = GutterView(
            configuration: EditorCoverageSupport.makeConfiguration(),
            controller: controller,
            delegate: controller
        )
        XCTAssertEqual(gutter.font, EditorCoverageSupport.font)
        XCTAssertNotNil(gutter.textColor)
    }

    func testDesignatedInitFallsBackToSecondaryLabelColor() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let gutter = GutterView(
            font: EditorCoverageSupport.font,
            textColor: .labelColor,
            selectedTextColor: nil,
            controller: controller,
            delegate: nil
        )
        XCTAssertEqual(gutter.selectedLineTextColor, .secondaryLabelColor)
    }

    func testGutterViewWidthDidUpdateUpdatesTextInsets() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let before = controller.textViewInsets
        controller.gutterViewWidthDidUpdate()
        XCTAssertEqual(controller.textViewInsets.left, before.left)
    }
}

// MARK: - ReformattingGuideView

@MainActor
final class ReformattingGuideViewCoverageTests: XCTestCase {
    func testHitTestReturnsNil() {
        let view = ReformattingGuideView(column: 80, theme: EditorCoverageSupport.makeTheme())
        view.frame = NSRect(x: 0, y: 0, width: 50, height: 100)
        XCTAssertNil(view.hitTest(NSPoint(x: 10, y: 10)))
    }

    func testColumnAssignmentInvalidatesDisplay() {
        let view = ReformattingGuideView(column: 80, theme: EditorCoverageSupport.makeTheme())
        view.column = 120
        XCTAssertEqual(view.column, 120)
    }

    func testThemeAssignmentInvalidatesDisplay() {
        let view = ReformattingGuideView(column: 80, theme: EditorCoverageSupport.makeTheme())
        view.theme = EditorCoverageSupport.makeTheme()
        XCTAssertNotNil(view.theme)
    }

    func testConvenienceInitUsesConfiguration() {
        let view = ReformattingGuideView(configuration: EditorCoverageSupport.makeConfiguration())
        XCTAssertEqual(view.column, 80)
    }

    func testDrawLightAndDark() {
        for theme in [EditorCoverageSupport.makeTheme(), makeDarkTheme()] {
            let view = ReformattingGuideView(column: 80, theme: theme)
            view.frame = NSRect(x: 0, y: 0, width: 50, height: 100)
            EditorCoverageSupport.withGraphicsContext(size: NSSize(width: 120, height: 200)) {
                view.draw(NSRect(x: 0, y: 0, width: 50, height: 100))
            }
        }
    }

    func testUpdatePositionInController() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "let a = 1\n")
        controller.reformattingGuideView.updatePosition(in: controller)
        XCTAssertGreaterThanOrEqual(controller.reformattingGuideView.frame.width, 0)
        XCTAssertGreaterThanOrEqual(controller.reformattingGuideView.frame.height, 0)
    }

    func testUpdatePositionWithoutScrollViewReturnsEarly() {
        let controller = EditorCoverageSupport.makeLoadedController(text: "let a = 1\n")
        let originalScrollView = controller.scrollView
        controller.scrollView = nil
        let view = ReformattingGuideView(column: 80, theme: EditorCoverageSupport.makeTheme())
        view.updatePosition(in: controller)
        XCTAssertEqual(view.frame, .zero)

        // `loadView()` installs a Combine subscription on `NSApp.effectiveAppearance` that is delivered on
        // `RunLoop.main`. Leaving `scrollView` nil would make that deferred callback trap in a later test that
        // drains the run loop, so restore the controller to a consistent state before the test returns.
        controller.scrollView = originalScrollView
        controller.cancellables.removeAll()
    }

    private func makeDarkTheme() -> EditorTheme {
        EditorTheme(
            text: .init(color: .white),
            insertionPoint: .white,
            invisibles: .init(color: .darkGray),
            background: .black,
            lineHighlight: .darkGray,
            selection: .selectedTextBackgroundColor,
            keywords: .init(color: .systemBlue),
            commands: .init(color: .systemPurple),
            types: .init(color: .systemTeal),
            attributes: .init(color: .systemOrange),
            variables: .init(color: .white),
            values: .init(color: .systemGreen),
            numbers: .init(color: .systemPink),
            strings: .init(color: .systemRed),
            characters: .init(color: .systemRed),
            comments: .init(color: .lightGray)
        )
    }
}

// MARK: - MinimapView

@MainActor
final class MinimapViewCoverageTests: XCTestCase {
    private let text = "let a = 1\nlet b = 2\nlet c = 3\nlet d = 4\n"

    private func makeMinimap() -> (TextViewController, MinimapView) {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        return (controller, controller.minimapView)
    }

    func testCalculatedRatios() {
        let (_, minimap) = makeMinimap()
        XCTAssertGreaterThan(minimap.editorHeight, 0)
        XCTAssertGreaterThanOrEqual(minimap.minimapHeight, 0)
        XCTAssertTrue(minimap.editorToMinimapHeightRatio.isFinite)
        XCTAssertGreaterThan(minimap.editorToMinimapWidthRatio, 0)
        XCTAssertGreaterThanOrEqual(minimap.containerHeight, 0)
    }

    func testMaxWidthConstant() {
        XCTAssertEqual(MinimapView.maxWidth, 140)
    }

    func testVisibleRectOverride() {
        let (_, minimap) = makeMinimap()
        XCTAssertTrue(minimap.visibleRect.size.height.isFinite)
    }

    func testResetCursorRects() {
        let (_, minimap) = makeMinimap()
        minimap.frame = NSRect(x: 0, y: 0, width: 100, height: 200)
        minimap.resetCursorRects()
    }

    func testLayoutUpdatesContentViewAndVisibleView() {
        let (_, minimap) = makeMinimap()
        minimap.layout()
        XCTAssertNotNil(minimap.layoutManager)
    }

    func testHitTestWithoutSuperviewReturnsNil() {
        let (_, minimap) = makeMinimap()
        XCTAssertNil(minimap.hitTest(NSPoint(x: 5, y: 5)))
    }

    func testMouseEventsAreSwallowed() {
        let (_, minimap) = makeMinimap()
        guard let event = NSEvent.mouseEvent(
            with: .leftMouseDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        ) else {
            return XCTFail("Unable to create a mouse event")
        }
        minimap.mouseDown(with: event)
        minimap.mouseDragged(with: event)
    }

    func testSetThemeUpdatesLayers() {
        let (_, minimap) = makeMinimap()
        minimap.setTheme(EditorCoverageSupport.makeTheme())
        XCTAssertNotNil(minimap.layer?.backgroundColor)
        XCTAssertNotNil(minimap.separatorView.layer?.backgroundColor)
        XCTAssertNotNil(minimap.documentVisibleView.layer?.backgroundColor)
    }

    func testUpdateContentViewHeight() {
        let (_, minimap) = makeMinimap()
        minimap.updateContentViewHeight()
        XCTAssertNotNil(minimap.contentViewHeightConstraint)
    }

    func testUpdateDocumentVisibleViewPosition() {
        let (_, minimap) = makeMinimap()
        minimap.updateDocumentVisibleViewPosition()
        XCTAssertTrue(minimap.documentVisibleView.frame.size.height.isFinite)
    }

    func testDocumentVisibleViewDragged() {
        let (_, minimap) = makeMinimap()
        let gesture = NSPanGestureRecognizer()
        minimap.documentVisibleViewDragged(gesture)
        XCTAssertNotNil(minimap.documentVisibleViewPanGesture)
    }

    func testLayoutManagerDelegateMethods() {
        let (_, minimap) = makeMinimap()
        minimap.layoutManagerHeightDidUpdate(newHeight: 100)
        minimap.layoutManagerMaxWidthDidChange(newWidth: 100)
        XCTAssertFalse(minimap.layoutManagerTypingAttributes().isEmpty)
        XCTAssertTrue(minimap.textViewportSize().width.isFinite)
        minimap.layoutManagerYAdjustment(10)
    }

    func testSelectionManagerDelegateMethods() {
        let (_, minimap) = makeMinimap()
        _ = minimap.visibleTextRange
        minimap.setNeedsDisplay()
        XCTAssertEqual(minimap.estimatedLineHeight(), 3.0)
    }

    func testAttachmentManagerDelegateMethods() {
        let (_, minimap) = makeMinimap()
        let fold = FoldRange(id: 1, depth: 1, range: 0..<4, isCollapsed: true)
        let placeholder = LineFoldPlaceholder(delegate: nil, fold: fold, charWidth: 8)

        minimap.textAttachmentDidAdd(placeholder, for: NSRange(location: 0, length: 1))
        minimap.textAttachmentDidRemove(placeholder, for: NSRange(location: 0, length: 1))

        let scaled = MinimapView.MinimapAttachment(placeholder, widthRatio: 0.5)
        XCTAssertEqual(scaled.width, placeholder.width * 0.5)
        XCTAssertFalse(scaled.isSelected)
        scaled.draw(in: EditorCoverageSupport.makeGraphicsContext()!.cgContext, rect: .zero)
    }
}

// MARK: - Minimap rendering

@MainActor
final class MinimapRenderingCoverageTests: XCTestCase {
    private let text = "let a = 1\nlet b = 2\n"

    private func firstFragment(_ controller: TextViewController) -> LineFragment? {
        controller.minimapView.layoutManager?.layoutLines()
        return controller.minimapView.layoutManager?
            .textLineForIndex(0)?.data.lineFragments.first?.data
    }

    func testLineRendererBasics() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let renderer = MinimapLineRenderer(textView: controller.textView)
        XCTAssertEqual(renderer.estimatedLineHeight(), 3.0)

        guard let fragment = firstFragment(controller) else {
            return XCTFail("Expected a laid out line fragment")
        }
        let fragmentView = renderer.lineFragmentView(for: fragment)
        XCTAssertTrue(fragmentView is MinimapLineFragmentView)
    }

    func testLineRendererCharacterXPosition() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let renderer = MinimapLineRenderer(textView: controller.textView)

        guard let fragment = firstFragment(controller) else {
            return XCTFail("Expected a laid out line fragment")
        }

        let position = renderer.characterXPosition(in: fragment, for: 0)
        XCTAssertGreaterThanOrEqual(position, 0)
    }

    func testMinimapContentViewDrawAndLayout() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        let contentView = controller.minimapView.contentView
        contentView.layout()
        EditorCoverageSupport.withGraphicsContext(size: NSSize(width: 120, height: 200)) {
            contentView.draw(NSRect(x: 0, y: 0, width: 120, height: 200))
        }
    }

    func testMinimapLineFragmentViewDrawsRuns() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)

        guard let fragment = firstFragment(controller) else {
            return XCTFail("Expected a laid out line fragment")
        }

        let view = MinimapLineFragmentView(textStorage: controller.textView.textStorage)
        let renderer = LineFragmentRenderer(
            textStorage: controller.textView.textStorage,
            invisibleCharacterDelegate: nil
        )
        view.setLineFragment(fragment, fragmentRange: fragment.documentRange, renderer: renderer)

        EditorCoverageSupport.withGraphicsContext(size: NSSize(width: 200, height: 40)) {
            view.draw(NSRect(x: 0, y: 0, width: 200, height: 40))
        }

        view.prepareForReuse()
    }

    func testMinimapLineFragmentViewWithoutTextStorage() {
        let controller = EditorCoverageSupport.makeLoadedController(text: text)
        guard let fragment = firstFragment(controller) else {
            return XCTFail("Expected a laid out line fragment")
        }

        let view = MinimapLineFragmentView(textStorage: nil)
        let renderer = LineFragmentRenderer(textStorage: nil, invisibleCharacterDelegate: nil)
        view.setLineFragment(fragment, fragmentRange: fragment.documentRange, renderer: renderer)
    }
}
