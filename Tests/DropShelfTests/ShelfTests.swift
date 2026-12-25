import AppKit
import Testing
import UniformTypeIdentifiers
@testable import DropShelf

/// A folder with files for one test.
private struct TestFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "DropShelfTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func file(_ name: String, _ text: String = "Hello") throws -> URL {
        let file = url.appending(path: name)
        try Data(text.utf8).write(to: file)
        return file
    }
}

@MainActor
struct ShelfTests {
    @Test func theLatestIsAtTheEnd() {
        let shelf = Shelf()
        shelf.add(text: "One")
        shelf.add(text: "Two")
        #expect(shelf.items.map(\.title) == ["One", "Two"])
        shelf.remove(shelf.items[0].id)
        #expect(shelf.items.map(\.title) == ["Two"])
        shelf.removeAll()
        #expect(shelf.isEmpty)
    }

    @Test func theSameThingIsThereOnce() throws {
        let folder = try TestFolder()
        let file = try folder.file("Notes.txt")
        let shelf = Shelf()
        shelf.add(files: [file])
        shelf.add(text: "Hello")
        shelf.add(files: [folder.url.appending(path: "./Notes.txt")])
        #expect(shelf.items.map(\.title) == ["Hello", "Notes.txt"])
    }

    @Test func movingKeepsTheRestInOrder() {
        let shelf = Shelf(items: ["A", "B", "C", "D"].map { ShelfItem(.text($0)) })
        shelf.move(fromOffsets: [0, 2], toOffset: 4)
        #expect(shelf.items.map(\.title) == ["B", "D", "A", "C"])
        shelf.move(fromOffsets: [3], toOffset: 0)
        #expect(shelf.items.map(\.title) == ["C", "B", "D", "A"])
    }

    @Test func anImageGetsAFile() throws {
        let image = NSImage(size: NSSize(width: 4, height: 4), flipped: false) { frame in
            NSColor.red.setFill()
            frame.fill()
            return true
        }
        let shelf = Shelf()
        try shelf.add(image: image, name: "Red")
        let item = try #require(shelf.items.first)
        #expect(item.title == "Red.png")
        let url = try #require(item.fileURL)
        #expect(NSImage(contentsOf: url) != nil)
    }
}

struct ItemTests {
    @Test func files() throws {
        let folder = try TestFolder()
        let item = ShelfItem(.file(try folder.file("Notes.txt", String(repeating: "a", count: 2000))))
        #expect(item.title == "Notes.txt")
        #expect(item.detail.hasSuffix("2 kB") || item.detail.hasSuffix("2 KB"))
        #expect(item.fileURL != nil)
        #expect(!ShelfItem(.file(folder.url)).detail.contains(","))
    }

    @Test func links() {
        let item = ShelfItem(text: " https://www.example.org/maps/12?zoom=3 \n")
        #expect(item.content == .link(URL(string: "https://www.example.org/maps/12?zoom=3")!))
        #expect(item.title == "example.org/maps/12")
        #expect(item.detail == "www.example.org")
        #expect(ShelfItem(.link(URL(string: "https://example.org/")!)).title == "example.org")
    }

    @Test func text() {
        let item = ShelfItem(text: "\n  Ask about the boat\nat nine")
        #expect(item.title == "Ask about the boat")
        #expect(item.detail == "6 words")
        #expect(ShelfItem(text: "See https://example.org").fileURL == nil)
        #expect(ShelfItem(text: "See https://example.org").content == .text("See https://example.org"))
        #expect(ShelfItem(text: "Boat").detail == "1 word")
    }

    @Test(arguments: [
        ("Sunset", "Sunset.png"),
        ("Sunset.jpg", "Sunset.jpg"),
        ("v1.2", "v1.2.png"),
        ("../../etc/passwd", "-..-etc-passwd.png"),
        ("", "Image.png"),
        (nil, "Image.png"),
    ] as [(String?, String)])
    func namesOfImages(name: String?, expected: String) {
        #expect(ImageFolder.fileName(for: name, type: .png) == expected)
    }
}

/// What other apps put on the pasteboard, without the other apps.
@MainActor
struct DropTests {
    @Test func aFile() async throws {
        let folder = try TestFolder()
        let file = try folder.file("Notes.txt")
        let items = await ShelfItem.items(from: [NSItemProvider(object: file as NSURL)])
        #expect(items.first?.fileURL?.lastPathComponent == "Notes.txt")
        #expect(items.count == 1)
    }

    @Test func textAndLinks() async {
        let shelf = Shelf()
        let task = shelf.add([NSItemProvider(object: "A note" as NSString), NSItemProvider(object: URL(string: "https://example.org/a")! as NSURL)])
        #expect(shelf.isLoading)
        await task.value
        #expect(!shelf.isLoading)
        #expect(shelf.items.map(\.content) == [.text("A note"), .link(URL(string: "https://example.org/a")!)])
    }

    @Test func anImageWinsOverItsAddress() async throws {
        let provider = NSItemProvider(object: URL(string: "https://example.org/cat")! as NSURL)
        provider.suggestedName = "Cat"
        provider.registerDataRepresentation(forTypeIdentifier: UTType.png.identifier, visibility: .all) { completion in
            completion(Data([1, 2, 3]), nil)
            return nil
        }
        let item = try #require(await ShelfItem.items(from: [provider]).first)
        #expect(item.title == "Cat.png")
        #expect(try Data(contentsOf: #require(item.fileURL)) == Data([1, 2, 3]))
    }

    @Test func nothingUseful() async {
        #expect(await ShelfItem.items(from: [NSItemProvider(), NSItemProvider(object: "  \n" as NSString)]).isEmpty)
    }
}
