import AppKit
import XCTest
@testable import EditorTextView

// MARK: - NSEvent construction

enum CoverageEventFactory {
    /// Builds a deterministic mouse `NSEvent` without needing a window or a screen.
    static func mouse(
        type: NSEvent.EventType = .leftMouseDown,
        location: NSPoint = .zero,
        modifierFlags: NSEvent.ModifierFlags = [],
        clickCount: Int = 1
    ) -> NSEvent? {
        NSEvent.mouseEvent(
            with: type,
            location: location,
            modifierFlags: modifierFlags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            clickCount: clickCount,
            pressure: 1
        )
    }

    /// Builds a deterministic keyboard `NSEvent`.
    static func key(
        type: NSEvent.EventType = .keyDown,
        keyCode: UInt16 = 0,
        modifierFlags: NSEvent.ModifierFlags = [],
        characters: String = ""
    ) -> NSEvent? {
        NSEvent.keyEvent(
            with: type,
            location: .zero,
            modifierFlags: modifierFlags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        )
    }
}

// MARK: - Bitmap drawing context

enum CoverageGraphics {
    /// Runs `body` with `NSGraphicsContext.current` pointed at an off-screen bitmap context.
    @discardableResult
    static func withContext<T>(_ body: (CGContext) -> T) -> T? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 512,
            pixelsHigh: 512,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        defer { NSGraphicsContext.restoreGraphicsState() }
        return body(context.cgContext)
    }
}

// MARK: - Doubles

final class CoverageMockAttachment: TextAttachment {
    var width: CGFloat
    var isSelected: Bool = false
    var action: TextAttachmentAction
    var drawCallCount: Int = 0

    init(width: CGFloat = 20, action: TextAttachmentAction = .discard) {
        self.width = width
        self.action = action
    }

    func draw(in context: CGContext, rect: NSRect) {
        drawCallCount += 1
    }

    func attachmentAction() -> TextAttachmentAction { action }
}

final class CoverageMockInvisibleDelegate: InvisibleCharactersDelegate {
    var triggerCharacters: Set<UInt16>
    var shouldClearCache: Bool = false
    var style: InvisibleCharacterStyle?
    var requestedCharacters: [UInt16] = []

    init(triggerCharacters: Set<UInt16> = [0x20], style: InvisibleCharacterStyle? = nil) {
        self.triggerCharacters = triggerCharacters
        self.style = style
    }

    func invisibleStyleShouldClearCache() -> Bool { shouldClearCache }

    func invisibleStyle(
        for character: UInt16,
        at range: NSRange,
        lineRange: NSRange
    ) -> InvisibleCharacterStyle? {
        requestedCharacters.append(character)
        return style
    }
}

/// Minimal `NSDraggingInfo` double. `NSDraggingSession` cannot be constructed outside AppKit,
/// so session-based callbacks are intentionally not covered.
@MainActor
final class CoverageMockDraggingInfo: NSObject, NSDraggingInfo {
    let pasteboard: NSPasteboard
    weak var source: AnyObject?
    var operation: NSDragOperation = .move
    var formation: NSDraggingFormation = .default
    var animates: Bool = false
    var validItems: Int = 1

    init(pasteboard: NSPasteboard, source: AnyObject? = nil) {
        self.pasteboard = pasteboard
        self.source = source
        super.init()
    }

    var draggingDestinationWindow: NSWindow? { nil }
    var draggingSourceOperationMask: NSDragOperation { .every }
    var draggingLocation: NSPoint { .zero }
    var draggedImageLocation: NSPoint { .zero }
    var draggedImage: NSImage? { nil }
    var draggingPasteboard: NSPasteboard { pasteboard }
    var draggingSource: Any? { source }
    var draggingSequenceNumber: Int { 0 }

    func slideDraggedImage(to screenPoint: NSPoint) {}

    func namesOfPromisedFilesDropped(at dropDestination: URL) -> [String]? { nil }

    var draggingFormation: NSDraggingFormation {
        get { formation }
        set { formation = newValue }
    }

    var animatesToDestination: Bool {
        get { animates }
        set { animates = newValue }
    }

    var numberOfValidItemsForDrop: Int {
        get { validItems }
        set { validItems = newValue }
    }

    var springLoadingHighlight: NSSpringLoadingHighlight { .none }

    func enumerateDraggingItems(
        options: NSDraggingItemEnumerationOptions = [],
        for view: NSView?,
        classes: [AnyClass],
        searchOptions: [NSPasteboard.ReadingOptionKey: Any] = [:],
        using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
    ) {}

    func resetSpringLoading() {}
}
