import DropShelf
import SwiftUI

/// Plans a trip on a board with a column for each day. Things that don't have a day yet wait on the shelf.
@main
struct WayfarerApp: App {
    @State private var trip = Trip()

    var body: some Scene {
        Window("Island Week", id: "board") {
            RootView(scene: .current)
                .environment(trip)
                .frame(minWidth: 700, minHeight: 420)
        }
        .defaultSize(width: 980, height: 640)
    }
}

struct RootView: View {
    let scene: ScreenshotScene?
    @Environment(Trip.self) private var trip
    @State private var isShelfOpen: Bool
    @State private var position: ShelfOptions.Position

    init(scene: ScreenshotScene?) {
        self.scene = scene
        // The scenes open it after the window is in its place.
        _isShelfOpen = State(initialValue: scene == nil)
        _position = State(initialValue: scene == .strip ? .bottom : .trailing)
    }

    private var options: ShelfOptions {
        var options = ShelfOptions(position: position)
        options.title = "For the trip"
        options.removesAfterDrop = true
        return options
    }

    var body: some View {
        BoardView()
            .dropShelf(trip.shelf, isPresented: $isShelfOpen, options: options)
            .toolbar {
                Picker("Position", selection: $position) {
                    Label("Left", systemImage: "sidebar.left").tag(ShelfOptions.Position.leading)
                    Label("Bottom", systemImage: "rectangle.bottomthird.inset.filled").tag(ShelfOptions.Position.bottom)
                    Label("Right", systemImage: "sidebar.right").tag(ShelfOptions.Position.trailing)
                }
                .pickerStyle(.segmented)
                Toggle("Shelf", systemImage: "tray.full.fill", isOn: $isShelfOpen)
            }
            .task {
                guard let scene else { return }
                await scene.arrange { isShelfOpen = true }
            }
    }
}
