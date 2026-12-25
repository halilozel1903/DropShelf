import DropShelf
import Foundation
import Observation

/// The days of the trip and what is planned for them.
@MainActor
@Observable
final class Trip {
    struct Day: Identifiable {
        let id: Int
        let name: String
        let place: String
        var items: [ShelfItem]
    }

    var days: [Day]
    let shelf: Shelf

    init() {
        let files = DemoFiles.copied()
        func file(_ name: String) -> ShelfItem { ShelfItem(.file(files.appending(path: name))) }

        days = [
            Day(id: 1, name: "Monday", place: "Harbor", items: [file("Sailing.jpg"), ShelfItem(text: "Boat leaves at 9:30, pier 4")]),
            Day(id: 2, name: "Tuesday", place: "North coast", items: [file("Lighthouse.jpg"), ShelfItem(text: "https://www.openstreetmap.org")]),
            Day(id: 3, name: "Wednesday", place: "Volcano", items: [file("Volcano.jpg")]),
        ]
        shelf = Shelf(items: [
            file("Balloons.jpg"),
            file("Ferry tickets.pdf"),
            file("Windmill.jpg"),
            ShelfItem(text: "Ask Mara about the hut behind the dunes. Does it have a kitchen?"),
            file("Aurora.jpg"),
            ShelfItem(text: "https://en.wikipedia.org/wiki/Hot_air_balloon"),
            file("Desert.jpg"),
            file("Packing list.txt"),
        ])
    }

    func add(_ items: [ShelfItem], to day: Day.ID) {
        guard let index = days.firstIndex(where: { $0.id == day }) else { return }
        days[index].items += items
    }

    func remove(_ item: ShelfItem, from day: Day.ID) {
        guard let index = days.firstIndex(where: { $0.id == day }) else { return }
        days[index].items.removeAll { $0.id == item.id }
    }

    /// Puts something back on the shelf.
    func shelve(_ item: ShelfItem, from day: Day.ID) {
        remove(item, from: day)
        shelf.add(item)
    }
}

/// The files that come with the app, copied to a folder where they can be opened and dragged to other apps.
enum DemoFiles {
    static func copied() -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Wayfarer", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let names = ["Sailing.jpg", "Lighthouse.jpg", "Volcano.jpg", "Balloons.jpg", "Windmill.jpg", "Aurora.jpg", "Desert.jpg", "Ferry tickets.pdf", "Packing list.txt"]
        for name in names {
            guard let source = Bundle.main.url(forResource: name, withExtension: nil) else { continue }
            try? FileManager.default.copyItem(at: source, to: folder.appending(path: name))
        }
        return folder
    }
}
