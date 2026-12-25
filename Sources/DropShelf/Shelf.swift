import AppKit
import Observation

/// The things on a shelf.
///
/// ```swift
/// @State private var shelf = Shelf()
///
/// ContentView()
///     .dropShelf(shelf, isPresented: $isShelfOpen)
/// ```
@MainActor
@Observable
public final class Shelf {
    /// What lies on it, the latest at the end.
    public private(set) var items: [ShelfItem]

    /// Whether something was dropped that is still being read.
    public private(set) var isLoading = false

    /// Whether something is on its way out. The shelf doesn't take its own things back then.
    var isDraggingOut = false

    public init(items: [ShelfItem] = []) {
        self.items = []
        for item in items { add(item) }
    }

    public var isEmpty: Bool { items.isEmpty }

    /// Puts something on the shelf. What is already there moves to the end and doesn't come twice.
    public func add(_ item: ShelfItem) {
        items.removeAll { $0.isSame(as: item) }
        items.append(item)
    }

    /// Puts files and folders on the shelf.
    public func add(files: [URL]) {
        for file in files { add(ShelfItem(.file(file))) }
    }

    /// Puts text on the shelf, or a link when it is nothing but an address.
    public func add(text: String) {
        add(ShelfItem(text: text))
    }

    /// Puts an image on the shelf that has no file yet.
    public func add(image: NSImage, name: String? = nil) throws {
        guard let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        add(ShelfItem(.image(try ImageFolder.save(png, name: name, type: .png))))
    }

    /// Puts on the shelf what was dropped or pasted.
    @discardableResult
    public func add(_ providers: [NSItemProvider]) -> Task<Void, Never> {
        isLoading = true
        return Task {
            for item in await ShelfItem.items(from: providers) { add(item) }
            isLoading = false
        }
    }

    public func remove(_ id: ShelfItem.ID) {
        items.removeAll { $0.id == id }
    }

    public func removeAll() {
        items.removeAll()
    }

    /// For `onMove` in a list of your own.
    public func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { items[$0] }
        let before = source.filter { $0 < destination }.count
        for index in source.sorted(by: >) { items.remove(at: index) }
        items.insert(contentsOf: moving, at: destination - before)
    }

    /// Copies all of it, for pasting into another app.
    public func copy(_ items: [ShelfItem]) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(items.map(\.pasteboardWriter))
    }

    /// Opens a file with its app and a link in the browser.
    public func open(_ item: ShelfItem) {
        switch item.content {
        case .file(let url), .image(let url), .link(let url): NSWorkspace.shared.open(url)
        case .text: copy([item])
        }
    }
}
