import HoldEdgeCore
import Foundation

/// Carries out what a gesture asked for. `ActionRunner` does it for real; tests use a stand-in.
@MainActor
protocol ActionPerforming: AnyObject {
    func perform(_ action: PadAction)
    /// Moves a slider by whole steps and returns where it ended up, from 0 to 1. Returns nil for a
    /// slider with no level, such as skipping, and when this Mac will not let it be changed.
    func step(_ slider: SliderKind, by steps: Int) -> Double?
    /// Where a slider stands now, from 0 to 1, or nil if it has no level.
    func level(of slider: SliderKind) -> Double?
}

/// Something to show at the bottom of the screen while the control pad is in use.
enum DisplayContent: Equatable {
    /// Volume or brightness, from 0 to 1.
    case level(SliderKind, Double)
    case skip(forward: Bool)
    case buttons([PadButton], highlighted: Int?)
    /// The action a button or a shape just ran.
    case action(PadAction)
    /// The drawing so far, on a trackpad of this size.
    case drawing([PadPoint], PadSize)
    case message(String, symbol: String)
}

@MainActor
protocol PadDisplaying: AnyObject {
    /// Shows this in place of whatever was there, and hides it after `seconds`. With nil it stays
    /// until something else is shown or `hide` is called.
    func show(_ content: DisplayContent, for seconds: TimeInterval?)
    func hide()
}
