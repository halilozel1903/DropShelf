import SwiftUI

/// How a shelf looks and behaves.
public struct ShelfOptions: Hashable, Sendable {
    /// Where on the screen the shelf opens. People can move it from there.
    public enum Position: Hashable, Sendable {
        case leading
        case trailing
        /// A flat strip along the lower edge.
        case bottom
    }

    public var title = "Shelf"
    /// What an empty shelf says.
    public var prompt = "Drop files, images, links or text"
    public var position = Position.trailing

    /// Opens the shelf next to the pointer when someone shakes the pointer while dragging, in any app.
    public var opensOnShake = true

    /// Takes things off the shelf when they were dropped somewhere else.
    public var removesAfterDrop = false

    /// Lets other apps move a file instead of copying it. Finder does that within one disk.
    public var allowsMovingFiles = false

    public init() {}

    public init(position: Position) {
        self.position = position
    }

    var isStrip: Bool { position == .bottom }

    var size: CGSize {
        isStrip ? CGSize(width: 640, height: 172) : CGSize(width: 248, height: 480)
    }
}

/// Works out where on the screen a shelf goes. The origin is at the bottom left, as everywhere in AppKit.
enum ShelfPlacement {
    static let margin: CGFloat = 16

    /// At its own edge.
    static func frame(size: CGSize, position: ShelfOptions.Position, in screen: CGRect) -> CGRect {
        let origin = switch position {
        case .leading: CGPoint(x: screen.minX + margin, y: screen.midY - size.height / 2)
        case .trailing: CGPoint(x: screen.maxX - margin - size.width, y: screen.midY - size.height / 2)
        case .bottom: CGPoint(x: screen.midX - size.width / 2, y: screen.minY + margin)
        }
        return fitted(CGRect(origin: origin, size: size), into: screen)
    }

    /// Next to the pointer, on the side with more room, so that it doesn't cover what is below the pointer.
    static func frame(size: CGSize, near point: CGPoint, in screen: CGRect) -> CGRect {
        let gap: CGFloat = 48
        let x = point.x < screen.midX ? point.x + gap : point.x - gap - size.width
        return fitted(CGRect(x: x, y: point.y - size.height / 2, width: size.width, height: size.height), into: screen)
    }

    private static func fitted(_ frame: CGRect, into screen: CGRect) -> CGRect {
        let room = screen.insetBy(dx: margin, dy: margin)
        let width = min(frame.width, room.width)
        let height = min(frame.height, room.height)
        return CGRect(
            x: min(max(frame.minX, room.minX), room.maxX - width),
            y: min(max(frame.minY, room.minY), room.maxY - height),
            width: width,
            height: height
        )
    }
}
