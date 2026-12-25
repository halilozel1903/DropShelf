import AppKit
import Testing
@testable import DropShelf

struct ShakeTests {
    /// Moves through the points, 0.1 seconds each, and says at which one it's a shake.
    private func shake(_ points: [CGFloat], step: TimeInterval = 0.1) -> Int? {
        var detector = ShakeDetector()
        for (index, x) in points.enumerated() where detector.add(x, at: Double(index) * step) { return index }
        return nil
    }

    @Test func backAndForthIsAShake() {
        #expect(shake([100, 200, 110, 210, 100]) == 4)
    }

    @Test func aStraightLineIsNot() {
        #expect(shake((0..<40).map { CGFloat($0) * 30 }) == nil)
    }

    @Test func neitherIsATremble() {
        #expect(shake((0..<40).map { $0.isMultiple(of: 2) ? 100 : 120 }) == nil)
    }

    @Test func slowlyIsNotEnough() {
        #expect(shake([100, 200, 110, 210, 100, 200, 100], step: 0.5) == nil)
    }

    @Test func smallStepsCountToo() {
        // The pointer reports every few points, not only where it turns around.
        let there = stride(from: CGFloat(100), to: 200, by: 10)
        let back = stride(from: CGFloat(200), to: 100, by: -10)
        let points = Array(there) + Array(back) + Array(there) + Array(back)
        #expect(shake(points, step: 0.01) != nil)
    }

    @Test func afterAShakeItStartsAgain() {
        var detector = ShakeDetector()
        let points: [CGFloat] = [100, 200, 110, 210, 100, 200]
        var results: [Bool] = []
        for (index, x) in points.enumerated() { results.append(detector.add(x, at: Double(index) * 0.1)) }
        #expect(results == [false, false, false, false, true, false])
    }
}

struct PlacementTests {
    private let screen = CGRect(x: 0, y: 40, width: 1440, height: 800)
    private let size = CGSize(width: 240, height: 480)

    @Test func edges() {
        #expect(ShelfPlacement.frame(size: size, position: .trailing, in: screen) == CGRect(x: 1184, y: 200, width: 240, height: 480))
        #expect(ShelfPlacement.frame(size: size, position: .leading, in: screen).minX == 16)
        let strip = ShelfPlacement.frame(size: CGSize(width: 640, height: 172), position: .bottom, in: screen)
        #expect(strip == CGRect(x: 400, y: 56, width: 640, height: 172))
    }

    @Test func nextToThePointer() {
        // To the right on the left half, and to the left on the right half.
        #expect(ShelfPlacement.frame(size: size, near: CGPoint(x: 300, y: 400), in: screen).minX == 348)
        #expect(ShelfPlacement.frame(size: size, near: CGPoint(x: 1000, y: 400), in: screen).maxX == 952)
    }

    @Test func itStaysOnTheScreen() {
        let corner = ShelfPlacement.frame(size: size, near: CGPoint(x: 5, y: 45), in: screen)
        #expect(screen.contains(corner))
        let small = CGRect(x: 0, y: 0, width: 200, height: 300)
        #expect(small.contains(ShelfPlacement.frame(size: size, position: .trailing, in: small)))
    }
}

@MainActor
struct ControllerTests {
    private func controller(_ options: ShelfOptions = ShelfOptions()) -> ShelfController {
        var options = options
        options.opensOnShake = false
        return ShelfController(shelf: Shelf(), options: options)
    }

    @Test(.enabled(if: NSScreen.main != nil)) func itSaysWhenItOpensAndCloses() {
        let controller = controller()
        var changes: [Bool] = []
        controller.onVisibilityChange = { changes.append($0) }
        controller.toggle()
        #expect(controller.isVisible)
        controller.show()
        controller.toggle()
        #expect(!controller.isVisible)
        #expect(changes == [true, false])
        controller.invalidate()
    }

    @Test func thePanelStaysOutOfTheWay() {
        let panel = ShelfPanel(content: ShelfView(Shelf()))
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.level == .floating)
        #expect(!panel.hidesOnDeactivate)
        #expect(panel.collectionBehavior.contains(.canJoinAllSpaces))
    }

    @Test func theMenuFitsTheItem() {
        let shelf = Shelf(items: [ShelfItem(.text("Note")), ShelfItem(.file(URL(filePath: "/tmp")))])
        let view = DragSourceView()
        view.onPreview = { _ in }
        #expect(view.menu(for: shelf.items[0], on: shelf).items.map(\.title).filter { !$0.isEmpty } == ["Copy", "Remove from Shelf"])
        let menu = view.menu(for: shelf.items[1], on: shelf)
        #expect(menu.items.map(\.title).filter { !$0.isEmpty } == ["Open", "Quick Look", "Show in Finder", "Copy", "Remove from Shelf"])
        menu.performActionForItem(at: menu.items.count - 1)
        #expect(shelf.items.map(\.title) == ["Note"])
    }

    @Test func filesAreOnlyCopiedUnlessYouSaySo() {
        let view = DragSourceView()
        #expect(!view.operations.contains(.move))
        view.options.allowsMovingFiles = true
        #expect(view.operations.contains(.move))
    }
}
