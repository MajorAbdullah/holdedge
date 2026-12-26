import Foundation

/// A position on the trackpad in millimetres, measured from its top-left corner with y growing
/// towards the user. Millimetres rather than fractions, so that a circle is round and an edge is
/// as wide as a finger on every size of trackpad.
public struct PadPoint: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: PadPoint) -> Double {
        hypot(x - other.x, y - other.y)
    }
}

/// The size of the trackpad's surface in millimetres.
public struct PadSize: Codable, Hashable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    /// The trackpad of a 14-inch MacBook Pro, for previews and tests.
    public static let macBook = PadSize(width: 124.8, height: 76.8)
}

/// One finger pressing on the trackpad.
public struct Touch: Hashable, Sendable {
    /// Stays the same for as long as the finger is down.
    public var id: Int
    public var position: PadPoint

    public init(id: Int, position: PadPoint) {
        self.id = id
        self.position = position
    }
}

/// Every finger on the trackpad at one moment. A frame with no touches means all are lifted.
public struct TouchFrame: Hashable, Sendable {
    /// Seconds, on any clock that only moves forward.
    public var time: TimeInterval
    public var touches: [Touch]
    public var pad: PadSize

    public init(time: TimeInterval, touches: [Touch], pad: PadSize) {
        self.time = time
        self.touches = touches
        self.pad = pad
    }
}
