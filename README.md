<p align="center">
  <img src="docs/banner.jpg" alt="A picture on its way from a floating shelf to a window with a board of pictures" width="100%">
</p>

<p align="center">
  <a href="https://github.com/halilozel1903/DropShelf/actions/workflows/ci.yml"><img src="https://github.com/halilozel1903/DropShelf/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/platform-macOS%2014-EE8F7C" alt="macOS 14">
  <img src="https://img.shields.io/badge/SwiftPM-compatible-brightgreen" alt="SwiftPM">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License"></a>
</p>

**DropShelf** adds a floating shelf to your Mac app. People put files, images, links and text on it, go to another window, space or app, and drag them out again, one by one or all at once. Shaking the pointer during a drag opens it, no matter which app is in front.

```swift
@State private var shelf = Shelf()
@State private var isShelfOpen = false

ContentView()
    .dropShelf(shelf, isPresented: $isShelfOpen)
```

## Screenshots

CI captures these from the example app on a Mac. The trip and its files are demo content.

| On the side | Along the lower edge, in the dark theme |
| :---: | :---: |
| <img src="docs/screenshots/mac-shelf.png" alt="A trip planner with three days, and a shelf with pictures, a ticket, a note and a link next to it"> | <img src="docs/screenshots/mac-strip.png" alt="The same trip planner in the dark theme, with the shelf as a strip below it"> |

## Features

- **Takes almost anything.** Files and folders from Finder, images and links from a browser, text from an editor. The same file never lies there twice.
- **Opens with a shake.** Shake the pointer while you drag something and the shelf appears next to it. No permission is needed for that.
- **Stays out of the way.** It floats over other apps and full screen windows without taking the focus from them.
- **Looks like the Mac.** Thumbnails and previews come from Quick Look. Things on it can be opened, copied and shown in Finder.
- **Drags all at once.** The number at the top is a handle for everything on the shelf.
- **Careful with files.** The shelf only points to files. Other apps get a copy, unless you allow them to move the original.

## Installation

In Xcode, choose **File > Add Package Dependencies** and enter

```
https://github.com/halilozel1903/DropShelf
```

or add it to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/halilozel1903/DropShelf", from: "1.0.0")
]
```

## Usage

**Open it with a button**

```swift
ContentView()
    .dropShelf(shelf, isPresented: $isShelfOpen)
    .toolbar {
        Toggle("Shelf", systemImage: "tray.full", isOn: $isShelfOpen)
    }
```

**Choose how it behaves**

```swift
var options = ShelfOptions(position: .bottom)   // .leading, .trailing or .bottom
options.title = "Clippings"
options.opensOnShake = true
options.removesAfterDrop = true                 // things leave the shelf when they were dropped somewhere
options.allowsMovingFiles = false

ContentView()
    .dropShelf(shelf, isPresented: $isShelfOpen, options: options)
```

**Fill it yourself**

```swift
shelf.add(files: [reportURL])
shelf.add(text: "https://example.org")          // becomes a link
try shelf.add(image: chart, name: "Chart")
```

**Take things from it in your own views**

`ShelfItem` reads what was dropped, from the shelf or from any other app.

```swift
Board()
    .onDrop(of: ShelfItem.dropTypes, isTargeted: nil) { providers in
        Task {
            for item in await ShelfItem.items(from: providers) {
                switch item.content {
                case .file(let url), .image(let url): board.addPicture(url)
                case .link(let url): board.addLink(url)
                case .text(let text): board.addNote(text)
                }
            }
        }
        return true
    }
```

**Without a window**

An app in the menu bar can use the controller:

```swift
let controller = ShelfController(shelf: Shelf())
controller.toggle()
```

**As a part of a window**

```swift
HSplitView {
    Editor()
    ShelfView(shelf).frame(width: 240)
}
```

## Good to know

- Images without a file, for example from a website, are kept in a temporary folder. macOS empties it from time to time, so save what your app wants to keep.
- In an app with the sandbox, dropped files can be read until the app quits. To open them again after that, keep a [security-scoped bookmark](https://developer.apple.com/documentation/foundation/nsurl#Bookmarks-and-Security-Scope).
- The shelf is empty after a restart. `Shelf(items:)` puts things back that you saved.

## Example app

`Example` is **Wayfarer**, a trip planner with a column for each day. Things that don't have a day yet wait on the shelf.

```bash
brew install xcodegen
cd Example && xcodegen generate && open DropShelfDemo.xcodeproj
```

## License

MIT, see [LICENSE](LICENSE).
