import Foundation
import Testing

@testable import HoldEdgeCore

private let pad = PadSize(width: 100, height: 70)

/// Edges 10 mm wide, sliders on all three, and four buttons 25 mm wide.
private let testSettings: PadSettings = {
    var settings = PadSettings.defaults
    settings.edgeWidth = 10
    settings.left = .brightness
    settings.right = .volume
    settings.bottom = .skip
    settings.buttons = (0..<4).map { _ in PadButton(action: .mute) }
    return settings
}()

private func started(_ settings: PadSettings = testSettings) -> GestureEngine {
    var engine = GestureEngine(settings: settings)
    engine.begin()
    return engine
}

private extension GestureEngine {
    /// One frame with a finger at each position, numbered from 1.
    mutating func fingers(_ positions: (Double, Double)..., at time: TimeInterval = 0) -> [PadEvent] {
        let touches = positions.enumerated().map { Touch(id: $0.offset + 1, position: PadPoint(x: $0.element.0, y: $0.element.1)) }
        return handle(TouchFrame(time: time, touches: touches, pad: pad))
    }

    mutating func lift(at time: TimeInterval = 0) -> [PadEvent] {
        handle(TouchFrame(time: time, touches: [], pad: pad))
    }
}

@Suite struct GestureEngineTests {
    @Test func doesNothingOutsideBeginAndEnd() {
        var engine = GestureEngine(settings: testSettings)
        #expect(engine.fingers((5, 30)) == [])
        engine.begin()
        _ = engine.end()
        #expect(engine.fingers((5, 30)) == [])
        #expect(!engine.claimsClick(at: 0))
    }

    @Test func whereAFingerLandsDecidesWhatItDoes() {
        let cases: [((Double, Double), PadEvent)] = [
            ((5, 30), .sliderBegan(.left, .brightness)),
            ((95, 30), .sliderBegan(.right, .volume)),
            ((50, 65), .sliderBegan(.bottom, .skip)),
            ((5, 65), .sliderBegan(.left, .brightness)),
            ((5, 5), .buttonHighlighted(index: 0)),
            ((95, 5), .buttonHighlighted(index: 3)),
        ]
        for (point, event) in cases {
            var engine = started()
            #expect(engine.fingers(point) == [event])
        }
        var engine = started()
        #expect(engine.fingers((50, 35)) == [])
    }

    @Test func edgesThatAreOffCountAsTheMiddle() {
        var settings = testSettings
        settings.left = .off
        settings.buttons = []
        var engine = started(settings)
        #expect(engine.fingers((5, 30)) == [])
        #expect(engine.fingers((5, 40)).first == .strokeChanged([PadPoint(x: 5, y: 30), PadPoint(x: 5, y: 40)]))

        engine = started(settings)
        #expect(engine.fingers((50, 5)) == [])
        engine = started(settings)
        #expect(engine.fingers((95, 5)) == [.sliderBegan(.right, .volume)])
        engine = started(settings)
        #expect(engine.fingers((5, 65)) == [.sliderBegan(.bottom, .skip)])
    }

    @Test func aSideSliderStepsUpwardsAndKeepsTheRemainder() {
        var engine = started()
        _ = engine.fingers((95, 40))
        #expect(engine.fingers((95, 39)) == [])
        #expect(engine.fingers((95, 38)) == [.sliderStepped(.right, .volume, steps: 1)])
        // 0.8 mm was left over, so 10 mm more is exactly nine steps of 1.2.
        #expect(engine.fingers((95, 28)) == [.sliderStepped(.right, .volume, steps: 9)])
        #expect(engine.fingers((95, 34)) == [.sliderStepped(.right, .volume, steps: -5)])
        #expect(engine.lift() == [.sliderEnded(.right, .volume)])
    }

    @Test func theBottomSliderStepsRightwardsAndFollowsAFingerThatWandersOut() {
        var engine = started()
        _ = engine.fingers((30, 65))
        #expect(engine.fingers((49, 20)) == [.sliderStepped(.bottom, .skip, steps: 2)])
        #expect(engine.fingers((30, 20)) == [.sliderStepped(.bottom, .skip, steps: -2)])
        #expect(engine.lift() == [.sliderEnded(.bottom, .skip)])
    }

    @Test func buttonsHighlightAsTheFingerMovesAndPressOnLift() {
        var engine = started()
        #expect(engine.fingers((10, 5)) == [.buttonHighlighted(index: 0)])
        #expect(engine.fingers((20, 5)) == [])
        #expect(engine.fingers((60, 5)) == [.buttonHighlighted(index: 2)])
        #expect(engine.fingers((60, 18)) == [])
        #expect(engine.fingers((60, 19)) == [.buttonHighlighted(index: nil)])
        #expect(engine.fingers((60, 12)) == [.buttonHighlighted(index: 2)])
        #expect(engine.lift() == [.buttonPressed(index: 2)])
    }

    @Test func liftingWellBelowTheButtonsPressesNothing() {
        var engine = started()
        _ = engine.fingers((10, 5))
        _ = engine.fingers((10, 30))
        #expect(engine.lift() == [.buttonsCancelled])
    }

    @Test func aDrawingBeginsAfterThreeMillimetresAndSkipsCrowdedPoints() {
        var engine = started()
        #expect(engine.fingers((40, 30)) == [])
        #expect(engine.fingers((42, 30)) == [])
        let three = [PadPoint(x: 40, y: 30), PadPoint(x: 42, y: 30), PadPoint(x: 43, y: 30)]
        #expect(engine.fingers((43, 30)) == [.strokeChanged(three)])
        #expect(engine.fingers((43.3, 30)) == [])
        let four = three + [PadPoint(x: 44, y: 30)]
        #expect(engine.fingers((44, 30)) == [.strokeChanged(four)])
        #expect(engine.lift() == [.strokeFinished(four)])
    }

    @Test func aStillTapInTheMiddleDoesNothingAndKeepsItsClick() {
        var engine = started()
        _ = engine.fingers((40, 30))
        #expect(!engine.claimsClick(at: 0))
        #expect(engine.lift(at: 0.1) == [])
        #expect(!engine.claimsClick(at: 0.1))
    }

    @Test func endingCancelsWithoutPressingOrFinishing() {
        var engine = started()
        _ = engine.fingers((95, 30))
        #expect(engine.end() == [.sliderEnded(.right, .volume)])
        engine.begin()
        _ = engine.fingers((10, 5))
        #expect(engine.end() == [.buttonsCancelled])
        engine.begin()
        _ = engine.fingers((40, 30))
        _ = engine.fingers((50, 30))
        #expect(engine.end() == [.strokeCancelled])
        engine.begin()
        _ = engine.fingers((40, 30))
        #expect(engine.end() == [])
    }

    @Test func aNewGestureWaitsForEveryFingerToLift() {
        var engine = started()
        _ = engine.fingers((95, 30))
        _ = engine.fingers((95, 20))
        _ = engine.fingers((95, 20), (50, 40))
        // The first finger lifts and the second stays.
        let remaining = TouchFrame(time: 0, touches: [Touch(id: 2, position: PadPoint(x: 5, y: 30))], pad: pad)
        #expect(engine.handle(remaining) == [.sliderEnded(.right, .volume)])
        #expect(engine.handle(remaining) == [])
        _ = engine.lift()
        #expect(engine.fingers((5, 30)) == [.sliderBegan(.left, .brightness)])
    }

    @Test func aSecondFingerBeforeAnythingHappensCancels() {
        var engine = started()
        _ = engine.fingers((95, 30))
        #expect(engine.fingers((95, 30), (50, 40)) == [.sliderEnded(.right, .volume)])
        #expect(!engine.claimsClick(at: 0))
        #expect(engine.fingers((95, 10)) == [])
        _ = engine.lift()

        _ = engine.fingers((10, 5), at: 1)
        #expect(engine.fingers((10, 5), (50, 40), at: 1.15) == [.buttonsCancelled])
        #expect(!engine.claimsClick(at: 1.15))
        _ = engine.lift()

        _ = engine.fingers((40, 30))
        #expect(engine.fingers((40, 30), (50, 40)) == [])
        #expect(engine.fingers((60, 30)) == [])
        #expect(engine.lift() == [])
    }

    @Test func aSecondFingerAfterSomethingHappenedIsIgnored() {
        var engine = started()
        _ = engine.fingers((95, 30))
        _ = engine.fingers((95, 20))
        #expect(engine.fingers((95, 10), (50, 40)) == [.sliderStepped(.right, .volume, steps: 8)])
        _ = engine.lift()

        _ = engine.fingers((10, 5), at: 1)
        #expect(engine.fingers((10, 5), (50, 40), at: 1.2) == [])
        #expect(engine.lift() == [.buttonPressed(index: 0)])

        _ = engine.fingers((40, 30))
        _ = engine.fingers((50, 30))
        #expect(engine.fingers((60, 30), (50, 40)).count == 1)
    }

    @Test func twoFingersLandingTogetherDoNothing() {
        var engine = started()
        #expect(engine.fingers((95, 30), (5, 30)) == [])
        #expect(engine.fingers((95, 10)) == [])
        #expect(engine.lift() == [])
        #expect(engine.fingers((95, 30)) == [.sliderBegan(.right, .volume)])
    }

    @Test func clicksAreClaimedDuringAGestureAndBrieflyAfter() {
        var engine = started()
        _ = engine.fingers((95, 30), at: 1)
        #expect(engine.claimsClick(at: 1))
        _ = engine.lift(at: 2)
        #expect(engine.claimsClick(at: 2.35))
        #expect(!engine.claimsClick(at: 2.36))

        _ = engine.fingers((40, 30), at: 3)
        _ = engine.fingers((50, 30), at: 4)
        #expect(engine.claimsClick(at: 4))
        _ = engine.end()
        engine.begin()
        #expect(engine.claimsClick(at: 4.35))
        #expect(!engine.claimsClick(at: 4.36))
    }

    @Test func settingsChangingMidGestureIsSafe() {
        var engine = started()
        _ = engine.fingers((95, 5))
        engine.settings.buttons = Array(engine.settings.buttons.prefix(1))
        #expect(engine.lift() == [.buttonsCancelled])

        _ = engine.fingers((95, 5))
        engine.settings.buttons = []
        #expect(engine.fingers((90, 5)) == [.buttonHighlighted(index: nil)])
        #expect(engine.lift() == [.buttonsCancelled])

        _ = engine.fingers((95, 30))
        engine.settings.right = .off
        #expect(engine.fingers((95, 27.6)) == [.sliderStepped(.right, .volume, steps: 2)])
    }
}
