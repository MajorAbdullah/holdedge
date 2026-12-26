import Foundation

/// Collects the drawings that teach one shape.
public struct Teaching: Equatable, Sendable {
    public enum Problem: Equatable, Sendable {
        /// Too short to tell apart from a tap or a slip.
        case tooSmall
        /// Not like the drawings already collected.
        case tooDifferent
        /// Close enough to a shape that already exists that the two would be mixed up.
        case alreadyTaught(name: String)
    }

    public private(set) var samples: [[PadPoint]] = []
    /// What was wrong with the latest drawing, or nil if it was kept.
    public private(set) var problem: Problem?

    public init() {}

    public var isComplete: Bool { samples.count >= TaughtShape.samplesNeeded }

    /// Keeps the drawing if it can be used, and otherwise says why not.
    public mutating func add(_ stroke: [PadPoint], existing: [TaughtShape]) {
        guard !isComplete else { return }
        problem = nil
        if !ShapeRecognizer.isUsable(stroke) {
            problem = .tooSmall
        } else if let known = ShapeRecognizer.match(stroke, in: existing) {
            problem = .alreadyTaught(name: known.name)
        } else if !ShapeRecognizer.samplesAgree(samples + [stroke]) {
            problem = .tooDifferent
        } else {
            samples.append(stroke)
        }
    }

    public mutating func startOver() {
        samples = []
        problem = nil
    }
}
