import AppKit
import SwiftUI

/// Scenes that CI captures for the README, opened with `-screenshot <scene> <file>`. When the window and the shelf are in
/// their places, the app writes the part of the screen to capture into the file. Normal launches are not affected.
enum ScreenshotScene: String {
    case shelf
    case strip

    private static let arguments = ProcessInfo.processInfo.arguments

    private static func argument(_ offset: Int) -> String? {
        guard let index = arguments.firstIndex(of: "-screenshot"), arguments.indices.contains(index + offset) else { return nil }
        return arguments[index + offset]
    }

    static var current: ScreenshotScene? {
        argument(1).flatMap(ScreenshotScene.init(rawValue:))
    }

    /// Puts the window next to the shelf, opens the shelf, and reports.
    @MainActor
    func arrange(openShelf: () -> Void) async {
        try? await Task.sleep(for: .seconds(1))
        guard let window = NSApp.windows.first(where: { !($0 is NSPanel) && $0.isVisible }), let screen = window.screen else { return }
        NSApp.appearance = NSAppearance(named: self == .strip ? .darkAqua : .aqua)
        NSApp.activate()
        let frame = screen.visibleFrame.insetBy(dx: 4, dy: 4)
        var board = frame
        if self == .strip {
            board.origin.y += 184
            board.size.height -= 184
        } else {
            board.size.width -= 262
        }
        window.setFrame(board, display: true)
        window.makeKeyAndOrderFront(nil)
        openShelf()
        // The thumbnails come from Quick Look.
        try? await Task.sleep(for: .seconds(4))

        guard let path = Self.argument(2), NSApp.windows.contains(where: { $0 is NSPanel && $0.isVisible }) else { return }
        // screencapture counts from the top of the screen, AppKit from the bottom.
        let region = [frame.minX, screen.frame.maxY - frame.maxY, frame.width, frame.height].map { String(Int($0)) }.joined(separator: ",")
        try? region.write(toFile: path, atomically: true, encoding: .utf8)
    }
}
