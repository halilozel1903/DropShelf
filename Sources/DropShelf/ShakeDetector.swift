import Foundation

/// Notices when a pointer goes back and forth quickly.
struct ShakeDetector {
    /// How far the pointer has to go before it counts as another direction, in points.
    var distance: CGFloat = 45
    /// How often it has to turn around.
    var turns = 3
    /// In which time, in seconds.
    var duration: TimeInterval = 0.7

    private var extreme: CGFloat?
    private var direction: CGFloat = 0
    private var turnTimes: [TimeInterval] = []

    init() {}

    /// Returns `true` when this point completes a shake.
    mutating func add(_ x: CGFloat, at time: TimeInterval) -> Bool {
        guard let extreme else {
            self.extreme = x
            return false
        }
        if direction == 0 {
            guard abs(x - extreme) >= distance else { return false }
            direction = x > extreme ? 1 : -1
            self.extreme = x
        } else if (x - extreme) * direction >= 0 {
            self.extreme = x
        } else if abs(x - extreme) >= distance {
            direction = -direction
            self.extreme = x
            turnTimes.append(time)
            turnTimes.removeAll { time - $0 > duration }
            if turnTimes.count >= turns {
                reset()
                return true
            }
        }
        return false
    }

    mutating func reset() {
        extreme = nil
        direction = 0
        turnTimes = []
    }
}
