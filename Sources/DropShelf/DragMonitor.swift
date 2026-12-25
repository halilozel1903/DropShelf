import AppKit

/// Watches the pointer in all apps and says when it is shaken while something is dragged.
///
/// macOS lets every app watch the pointer. Only watching the keyboard needs a permission.
@MainActor
final class DragMonitor {
    private let onShake: () -> Void
    private var monitors: [Any] = []
    private var detector = ShakeDetector()
    /// Goes up when a drag begins. Moving a window or selecting text doesn't change it.
    private var changeCount = 0

    init(onShake: @escaping () -> Void) {
        self.onShake = onShake
    }

    func start() {
        guard monitors.isEmpty else { return }
        changeCount = NSPasteboard(name: .drag).changeCount
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        let everywhere = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in
            self?.handle(event.type, at: event.timestamp)
        }
        let here = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.handle(event.type, at: event.timestamp)
            return event
        }
        monitors = [everywhere, here].compactMap { $0 }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    private func handle(_ type: NSEvent.EventType, at time: TimeInterval) {
        switch type {
        case .leftMouseDragged:
            guard NSPasteboard(name: .drag).changeCount != changeCount else { return }
            if detector.add(NSEvent.mouseLocation.x, at: time) { onShake() }
        default:
            changeCount = NSPasteboard(name: .drag).changeCount
            detector.reset()
        }
    }
}
