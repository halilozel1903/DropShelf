import AppKit
import SwiftUI

/// Lets people drag one or more items out, click them and open their menu.
///
/// SwiftUI can only drag one thing at a time and doesn't say where it went, so this is an AppKit view. It is clear and
/// lies on top of what it drags.
struct DragSource: NSViewRepresentable {
    let shelf: Shelf
    let options: ShelfOptions
    let items: [ShelfItem]
    let pictureSize: CGSize
    var onPreview: ((ShelfItem) -> Void)?

    func makeNSView(context: Context) -> DragSourceView {
        DragSourceView()
    }

    func updateNSView(_ view: DragSourceView, context: Context) {
        view.shelf = shelf
        view.options = options
        view.items = items
        view.pictureSize = pictureSize
        view.onPreview = onPreview
    }
}

final class DragSourceView: NSView, NSDraggingSource {
    var shelf: Shelf?
    var options = ShelfOptions()
    var items: [ShelfItem] = []
    var pictureSize = CGSize.zero
    var onPreview: ((ShelfItem) -> Void)?

    private var start: NSPoint?

    // Otherwise a drag would move the whole shelf.
    override var mouseDownCanMoveWindow: Bool { false }

    // The shelf floats over other apps, and the first click should already do something.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        start = event.locationInWindow
        if event.clickCount == 2, items.count == 1 { shelf?.open(items[0]) }
    }

    override func mouseUp(with event: NSEvent) {
        start = nil
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start, !items.isEmpty else { return }
        let point = event.locationInWindow
        guard hypot(point.x - start.x, point.y - start.y) > 4 else { return }
        self.start = nil
        shelf?.isDraggingOut = true
        let session = beginDraggingSession(with: draggingItems(at: convert(point, from: nil)), event: event, source: self)
        session.draggingFormation = items.count > 1 ? .stack : .none
        session.animatesToStartingPositionsOnCancelOrFail = true
    }

    private func draggingItems(at point: NSPoint) -> [NSDraggingItem] {
        items.enumerated().map { index, item in
            let dragged = NSDraggingItem(pasteboardWriter: item.pasteboardWriter)
            let picture = picture(of: item)
            let shift = CGFloat(min(index, 4)) * 5
            let origin = NSPoint(x: point.x - picture.size.width / 2 + shift, y: point.y - picture.size.height / 2 - shift)
            dragged.setDraggingFrame(NSRect(origin: origin, size: picture.size), contents: picture)
            return dragged
        }
    }

    private func picture(of item: ShelfItem) -> NSImage {
        guard let url = item.fileURL else {
            let renderer = ImageRenderer(content: ItemPicture(item: item, size: pictureSize))
            renderer.scale = window?.backingScaleFactor ?? 2
            return renderer.nsImage ?? NSImage(size: pictureSize)
        }
        let image = Thumbnails.current(for: url)
        let scale = min(pictureSize.width / max(image.size.width, 1), pictureSize.height / max(image.size.height, 1))
        return NSImage(size: NSSize(width: image.size.width * scale, height: image.size.height * scale), flipped: false) { frame in
            image.draw(in: frame)
            return true
        }
    }

    // MARK: Dragging

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        operations
    }

    /// What other apps may do with it.
    var operations: NSDragOperation {
        options.allowsMovingFiles ? [.copy, .move, .link, .generic] : [.copy, .link]
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        shelf?.isDraggingOut = false
        guard operation != [], options.removesAfterDrop else { return }
        for item in items { shelf?.remove(item.id) }
    }

    // MARK: Menu

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let shelf, let item = items.first, items.count == 1 else { return nil }
        return menu(for: item, on: shelf)
    }

    func menu(for item: ShelfItem, on shelf: Shelf) -> NSMenu {
        let menu = NSMenu()
        if case .text = item.content {} else {
            menu.addItem(ActionItem("Open") { shelf.open(item) })
        }
        if let url = item.fileURL {
            if let onPreview {
                menu.addItem(ActionItem("Quick Look") { onPreview(item) })
            }
            menu.addItem(ActionItem("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) })
        }
        menu.addItem(ActionItem("Copy") { shelf.copy([item]) })
        menu.addItem(.separator())
        menu.addItem(ActionItem("Remove from Shelf") { shelf.remove(item.id) })
        return menu
    }
}

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let perform: () -> Void

    init(_ title: String, perform: @escaping () -> Void) {
        self.perform = perform
        super.init(title: title, action: #selector(ActionItem.run), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    @objc private func run() {
        perform()
    }
}
