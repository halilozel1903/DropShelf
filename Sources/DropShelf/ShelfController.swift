import AppKit
import SwiftUI

/// Shows a shelf in a panel that floats over all windows and apps.
///
/// In SwiftUI, `dropShelf(_:isPresented:options:)` is shorter. Use this one in an app without a
/// window, such as an app in the menu bar.
///
/// ```swift
/// let controller = ShelfController(shelf: Shelf())
/// controller.show()
/// ```
@MainActor
public final class ShelfController {
    public let shelf: Shelf

    public var options: ShelfOptions {
        didSet { if options != oldValue { optionsChanged(from: oldValue) } }
    }

    public private(set) var isVisible = false

    /// Called when the shelf opens or closes, also when a person does it.
    public var onVisibilityChange: ((Bool) -> Void)?

    private var panel: ShelfPanel?
    private lazy var monitor = DragMonitor { [weak self] in self?.showNearPointer() }

    public init(shelf: Shelf, options: ShelfOptions = ShelfOptions()) {
        self.shelf = shelf
        self.options = options
        if options.opensOnShake { monitor.start() }
    }

    /// Stops watching the pointer and closes the shelf. Call it when you no longer need the controller.
    public func invalidate() {
        monitor.stop()
        panel?.orderOut(nil)
        panel = nil
        isVisible = false
    }

    /// Opens the shelf at its edge of the screen.
    public func show() {
        guard let screen = NSScreen.main else { return }
        show(at: ShelfPlacement.frame(size: options.size, position: options.position, in: screen.visibleFrame))
    }

    /// Opens the shelf next to the pointer. If it is already open, it stays where it is.
    public func showNearPointer() {
        guard !isVisible else { return }
        let point = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main else { return }
        show(at: ShelfPlacement.frame(size: options.size, near: point, in: screen.visibleFrame))
    }

    public func hide() {
        guard isVisible, let panel else { return }
        isVisible = false
        onVisibilityChange?(false)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // It can be open again by now.
                if self?.isVisible == false { self?.panel?.orderOut(nil) }
            }
        }
    }

    public func toggle() {
        if isVisible { hide() } else { show() }
    }

    private func show(at frame: CGRect) {
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.setFrame(frame, display: true)
        if !isVisible {
            isVisible = true
            panel.alphaValue = 0
            onVisibilityChange?(true)
        }
        // Not makeKeyAndOrderFront: the app that is being used stays in front.
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            panel.animator().alphaValue = 1
        }
    }

    private func makePanel() -> ShelfPanel {
        ShelfPanel(content: content)
    }

    private var content: some View {
        ShelfView(shelf, options: options) { [weak self] in self?.hide() }
            .background { PanelBackground() }
    }

    private func optionsChanged(from old: ShelfOptions) {
        if options.opensOnShake { monitor.start() } else { monitor.stop() }
        guard let panel else { return }
        panel.setContent(content)
        if isVisible, options.position != old.position { show() }
    }
}

/// A window that floats over all others and doesn't take the focus away from them.
final class ShelfPanel: NSPanel {
    init(content: some View) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 248, height: 480),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        becomesKeyOnlyIfNeeded = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        minSize = NSSize(width: 200, height: 160)
        setContent(content)
    }

    func setContent(_ content: some View) {
        let view = NSHostingView(rootView: content)
        // The panel has a size of its own.
        view.sizingOptions = []
        contentView = view
    }

    // Windows without a title bar can't be used with the keyboard otherwise.
    override var canBecomeKey: Bool { true }
}

/// Blurs what is behind the panel. The materials of SwiftUI only blur what is in the same window.
private struct PanelBackground: NSViewRepresentable {
    private static let radius: CGFloat = 20

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = Self.mask
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}

    /// Round corners, made to be stretched. The shadow of the window follows them.
    private static var mask: NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { frame in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}
