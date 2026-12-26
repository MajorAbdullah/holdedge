import Foundation

/// What the user did on the control pad, as worked out by `GestureEngine`.
public enum PadEvent: Hashable, Sendable {
    case sliderBegan(Edge, SliderKind)
    /// The finger moved this many steps. Positive is up on a side edge and right on the bottom one.
    case sliderStepped(Edge, SliderKind, steps: Int)
    case sliderEnded(Edge, SliderKind)

    /// A finger is on the button row, over the button at `index`, or has slid off the row (nil).
    case buttonHighlighted(index: Int?)
    /// The finger lifted while over this button.
    case buttonPressed(index: Int)
    /// The finger left the row without pressing anything.
    case buttonsCancelled

    /// The drawing so far, sent each time it grows.
    case strokeChanged([PadPoint])
    /// The finger lifted at the end of a drawing.
    case strokeFinished([PadPoint])
    case strokeCancelled
}
