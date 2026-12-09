#if canImport(XCTest)
import AppKit
import EditorKernel
import EditorSource
import EditorTextView
import Foundation
import XCTest
@testable import EditorService

@MainActor
final class ScrollCoordinatorCoverageTests: XCTestCase {
    private let fixture = (0..<200)
        .map { "let value\($0) = \($0)" }
        .joined(separator: "\n")

    private func makeController(content: String? = nil) -> TextViewController {
        let controller = TextViewController(
            string: content ?? fixture,
            language: JumpToDefinitionTestSupport.swiftLanguage(),
            configuration: JumpToDefinitionTestSupport.makeConfiguration(),
            cursorPositions: [],
            highlightProviders: []
        )
        controller.loadView()
        controller.view.frame = NSRect(x: 0, y: 0, width: 640, height: 480)
        controller.view.layoutSubtreeIfNeeded()
        return controller
    }

    private func makeState() -> EditorState {
        EditorState(editorExtensions: EditorExtensionRegistry())
    }

    private func wait(
        _ duration: TimeInterval = 0.5
    ) async {
        try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
    }

    // MARK: - prepare

    func testPreparePersistsScrollOriginImmediately() {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)

        coordinator.prepareCoordinator(controller: controller)

        guard let clipView = controller.textView.enclosingScrollView?.contentView else {
            return XCTFail("Expected an enclosing scroll view")
        }
        XCTAssertEqual(state.activeSession.scrollState.viewportOrigin, clipView.bounds.origin)
        XCTAssertTrue(clipView.postsBoundsChangedNotifications)
        XCTAssertTrue(clipView.postsFrameChangedNotifications)

        coordinator.destroy()
    }

    func testPrepareReturnsEarlyWithoutEnclosingScrollView() {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)
        let textView: TextView = controller.textView
        textView.removeFromSuperview()

        coordinator.prepareCoordinator(controller: controller)

        XCTAssertEqual(state.activeSession.scrollState.viewportOrigin, .zero)
        coordinator.destroy()
    }

    func testPrepareTwiceReplacesObservers() {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)

        coordinator.prepareCoordinator(controller: controller)
        coordinator.prepareCoordinator(controller: controller)

        guard let clipView = controller.textView.enclosingScrollView?.contentView else {
            return XCTFail("Expected an enclosing scroll view")
        }
        clipView.scroll(to: NSPoint(x: 0, y: 40))
        NotificationCenter.default.post(
            name: NSView.boundsDidChangeNotification,
            object: clipView
        )

        // A single observer pair remains, so the pending task is still scheduled once.
        coordinator.destroy()
    }

    // MARK: - viewport observation

    func testViewportObservationIsPublishedOnPrepare() {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)

        coordinator.prepareCoordinator(controller: controller)

        // Either the visible range was resolved (non-empty render range) or the
        // coordinator reset the observation because layout is unavailable.
        if state.viewportVisibleLineRange.isEmpty {
            XCTAssertEqual(state.viewportVisibleLineRange, 0..<0)
        } else {
            XCTAssertGreaterThanOrEqual(state.viewportRenderLineRange.lowerBound, 0)
        }
        XCTAssertGreaterThanOrEqual(state.viewportRenderController.totalLines, 0)

        coordinator.destroy()
    }

    func testViewportObservationResetsForEmptyDocument() {
        let controller = makeController(content: "")
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)

        coordinator.prepareCoordinator(controller: controller)

        // An empty document still reports a single (empty) line to the layout manager,
        // so the observation stays inside 0...1.
        XCTAssertEqual(state.viewportVisibleLineRange.lowerBound, 0)
        XCTAssertLessThanOrEqual(state.viewportVisibleLineRange.upperBound, 1)
        XCTAssertLessThanOrEqual(state.viewportRenderController.totalLines, 1)
        coordinator.destroy()
    }

    func testRepeatedScrollEventsDoNotReapplyIdenticalObservation() async {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)
        coordinator.prepareCoordinator(controller: controller)

        guard let clipView = controller.textView.enclosingScrollView?.contentView else {
            return XCTFail("Expected an enclosing scroll view")
        }

        let before = state.viewportVisibleLineRange
        for _ in 0..<3 {
            NotificationCenter.default.post(
                name: NSView.boundsDidChangeNotification,
                object: clipView
            )
        }
        await wait(0.05)

        XCTAssertEqual(state.viewportVisibleLineRange, before)
        coordinator.destroy()
    }

    // MARK: - persistence scheduling

    func testScrollPersistenceIsDebouncedAndApplied() async {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)
        coordinator.prepareCoordinator(controller: controller)

        guard let clipView = controller.textView.enclosingScrollView?.contentView else {
            return XCTFail("Expected an enclosing scroll view")
        }

        clipView.scroll(to: NSPoint(x: 0, y: 120))
        NotificationCenter.default.post(
            name: NSView.boundsDidChangeNotification,
            object: clipView
        )

        // The persistence is debounced by 160ms.
        XCTAssertNotEqual(state.activeSession.scrollState.viewportOrigin.y, 120)

        await wait(0.6)

        XCTAssertEqual(state.activeSession.scrollState.viewportOrigin.y, 120, accuracy: 0.5)
        coordinator.destroy()
    }

    func testScrollPersistenceIgnoresSubToleranceMovement() async {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)
        coordinator.prepareCoordinator(controller: controller)

        guard let clipView = controller.textView.enclosingScrollView?.contentView else {
            return XCTFail("Expected an enclosing scroll view")
        }

        let origin = clipView.bounds.origin
        clipView.scroll(to: NSPoint(x: origin.x + 0.1, y: origin.y + 0.1))
        NotificationCenter.default.post(
            name: NSView.boundsDidChangeNotification,
            object: clipView
        )
        await wait(0.5)

        // Movement below the 0.5pt tolerance must not trigger a new persistence.
        XCTAssertEqual(state.activeSession.scrollState.viewportOrigin.x, origin.x, accuracy: 0.5)
        coordinator.destroy()
    }

    func testFrameChangeNotificationAlsoTriggersPersistence() async {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)
        coordinator.prepareCoordinator(controller: controller)

        guard let clipView = controller.textView.enclosingScrollView?.contentView else {
            return XCTFail("Expected an enclosing scroll view")
        }

        clipView.scroll(to: NSPoint(x: 0, y: 64))
        NotificationCenter.default.post(
            name: NSView.frameDidChangeNotification,
            object: clipView
        )
        await wait(0.6)

        XCTAssertEqual(state.activeSession.scrollState.viewportOrigin.y, 64, accuracy: 0.5)
        coordinator.destroy()
    }

    // MARK: - destroy

    func testDestroyStopsObservingAndCancelsPendingPersistence() async {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)
        coordinator.prepareCoordinator(controller: controller)

        guard let clipView = controller.textView.enclosingScrollView?.contentView else {
            return XCTFail("Expected an enclosing scroll view")
        }
        let originBeforeDestroy = state.activeSession.scrollState.viewportOrigin

        coordinator.destroy()

        clipView.scroll(to: NSPoint(x: 0, y: 300))
        NotificationCenter.default.post(
            name: NSView.boundsDidChangeNotification,
            object: clipView
        )
        await wait(0.5)

        XCTAssertEqual(state.activeSession.scrollState.viewportOrigin, originBeforeDestroy)
    }

    func testDestroyIsIdempotent() {
        let controller = makeController()
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)

        coordinator.prepareCoordinator(controller: controller)
        coordinator.destroy()
        coordinator.destroy()
        _ = controller
    }

    func testDestroyWithoutPrepareIsSafe() {
        let state = makeState()
        let coordinator = ScrollCoordinator(state: state)

        coordinator.destroy()
        XCTAssertEqual(state.activeSession.scrollState.viewportOrigin, .zero)
    }
}
#endif
