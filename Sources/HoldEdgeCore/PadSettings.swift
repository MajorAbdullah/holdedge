import Foundation

/// The key that turns the trackpad into a control pad while it is held.
public enum HoldKey: String, Codable, CaseIterable, Sendable {
    case rightCommand, rightOption, rightShift, leftControl
}

/// What sliding along an edge changes.
public enum SliderKind: String, Codable, CaseIterable, Sendable {
    case off, volume, brightness, skip

    /// How far the finger moves for one step, in millimetres. Volume and brightness have fifty
    /// steps, so 60 mm covers their whole range. Skipping sends an arrow key per step, and each
    /// one moves a video by several seconds, so its steps are much further apart.
    public var stepLength: Double {
        switch self {
        case .off: .infinity
        case .volume, .brightness: 1.2
        case .skip: 9
        }
    }
}

/// The edges that act as sliders. The top edge holds the buttons instead.
public enum Edge: String, Codable, CaseIterable, Sendable {
    case left, right, bottom
}

/// A keyboard shortcut to press on the user's behalf.
public struct KeyCombo: Codable, Hashable, Sendable {
    /// The hardware key code, as in `CGKeyCode`.
    public var keyCode: UInt16
    /// The key as shown to the user, such as "K" or "F5".
    public var keyName: String
    public var command: Bool
    public var option: Bool
    public var control: Bool
    public var shift: Bool

    public init(
        keyCode: UInt16, keyName: String,
        command: Bool = false, option: Bool = false, control: Bool = false, shift: Bool = false
    ) {
        self.keyCode = keyCode
        self.keyName = keyName
        self.command = command
        self.option = option
        self.control = control
        self.shift = shift
    }

    /// The shortcut in the order macOS writes it, such as "⌃⌥⇧⌘K".
    public var label: String {
        (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "") + keyName
    }
}

/// Something a button or a shape can do.
public enum PadAction: Codable, Hashable, Sendable {
    case none
    case playPause, nextTrack, previousTrack, mute
    case screenshotArea, screenshotScreen
    case showDesktop, missionControl, appWindows
    /// Opens the app, file or folder at this path.
    case open(path: String)
    /// Opens a web address, or any other link macOS knows how to open.
    case link(String)
    case shortcut(KeyCombo)
}

/// One button in the row along the top edge.
public struct PadButton: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var action: PadAction

    public init(id: UUID = UUID(), action: PadAction) {
        self.id = id
        self.action = action
    }
}

/// A shape the user has taught by drawing it a few times.
public struct TaughtShape: Codable, Hashable, Identifiable, Sendable {
    /// How many times a shape is drawn to teach it.
    public static let samplesNeeded = 3

    public var id: UUID
    public var name: String
    /// Each drawing, in millimetres, as it was drawn.
    public var samples: [[PadPoint]]
    public var action: PadAction
    public var isEnabled: Bool

    public init(
        id: UUID = UUID(), name: String, samples: [[PadPoint]], action: PadAction, isEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.samples = samples
        self.action = action
        self.isEnabled = isEnabled
    }
}

/// Everything the user can change, saved as one JSON value.
public struct PadSettings: Codable, Equatable, Sendable {
    public static let edgeWidthRange: ClosedRange<Double> = 8...20
    public static let buttonLimit = 8

    /// Off means the hold key does nothing at all.
    public var isEnabled: Bool
    public var holdKey: HoldKey
    /// How far in from each side an edge reaches, in millimetres.
    public var edgeWidth: Double
    public var left: SliderKind
    public var right: SliderKind
    public var bottom: SliderKind
    /// From left to right. Empty turns the top edge off.
    public var buttons: [PadButton]
    public var shapes: [TaughtShape]
    /// Shows levels, buttons and drawings on screen while they are used.
    public var showsDisplay: Bool

    public static let defaults = PadSettings(
        isEnabled: true,
        holdKey: .rightCommand,
        edgeWidth: 13,
        left: .brightness,
        right: .volume,
        bottom: .skip,
        buttons: [
            PadButton(action: .open(path: "/System/Applications/Notes.app")),
            PadButton(action: .screenshotArea),
            PadButton(action: .showDesktop),
            PadButton(action: .playPause),
            PadButton(action: .mute),
        ],
        shapes: [],
        showsDisplay: true)

    public init(
        isEnabled: Bool, holdKey: HoldKey, edgeWidth: Double,
        left: SliderKind, right: SliderKind, bottom: SliderKind,
        buttons: [PadButton], shapes: [TaughtShape], showsDisplay: Bool
    ) {
        self.isEnabled = isEnabled
        self.holdKey = holdKey
        self.edgeWidth = edgeWidth
        self.left = left
        self.right = right
        self.bottom = bottom
        self.buttons = buttons
        self.shapes = shapes
        self.showsDisplay = showsDisplay
    }

    /// Reads each value on its own, so that settings saved by an older version, or with one value
    /// this version does not understand, keep everything else.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func read<Value: Decodable>(_ key: CodingKeys, _ fallback: Value) -> Value {
            (try? container.decodeIfPresent(Value.self, forKey: key)) ?? fallback
        }
        let defaults = Self.defaults
        isEnabled = read(.isEnabled, defaults.isEnabled)
        holdKey = read(.holdKey, defaults.holdKey)
        let width = read(.edgeWidth, defaults.edgeWidth)
        edgeWidth = min(max(width, Self.edgeWidthRange.lowerBound), Self.edgeWidthRange.upperBound)
        left = read(.left, defaults.left)
        right = read(.right, defaults.right)
        bottom = read(.bottom, defaults.bottom)
        buttons = Array(read(.buttons, defaults.buttons).prefix(Self.buttonLimit))
        shapes = read(.shapes, defaults.shapes)
        showsDisplay = read(.showsDisplay, defaults.showsDisplay)
    }

    public func slider(on edge: Edge) -> SliderKind {
        switch edge {
        case .left: left
        case .right: right
        case .bottom: bottom
        }
    }
}
