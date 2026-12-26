import AppKit
import HoldEdgeCore
import Testing

@testable import HoldEdge

/// Only the pure parts: nothing here changes a level, presses a key or opens anything.
@MainActor
@Suite struct ActionTests {
    @Test func fiftyStepsCoverTheWholeRangeWithoutDrifting() {
        var level = 0.0
        for step in 1...50 {
            // Through Float and back, as the Mac keeps it.
            level = LevelSteps.level(Double(Float(level)), movedBy: 1)
            #expect(level == (Double(step) * 2).rounded() / 100)
        }
        #expect(level == 1)
        for _ in 1...50 { level = LevelSteps.level(Double(Float(level)), movedBy: -1) }
        #expect(level == 0)
    }

    @Test func stepsFromWhereTheLevelAlreadyIs() {
        #expect(LevelSteps.level(0.533, movedBy: 1) == 0.553)
        #expect(LevelSteps.level(0.533, movedBy: -2) == 0.493)
    }

    @Test func staysWithinTheRange() {
        #expect(LevelSteps.level(0.99, movedBy: 4) == 1)
        #expect(LevelSteps.level(0.01, movedBy: -4) == 0)
    }

    @Test func keepsGoingOnAnOutputThatRoundsToCoarseLevels() {
        let last = LevelSteps(asked: 0.52, reported: 0.5)
        #expect(LevelSteps.current(reported: 0.5, last: last) == 0.52)
        #expect(LevelSteps.current(reported: 0.75, last: last) == 0.75)
        #expect(LevelSteps.current(reported: 0.3, last: nil) == 0.3)
    }

    @Test func pressesAtMostFiveArrowsAtOnce() {
        #expect(ActionRunner.skipCount(2) == 2)
        #expect(ActionRunner.skipCount(-30) == 5)
        #expect(ActionRunner.skipCount(0) == 0)
    }

    @Test func givesShortcutsOnlyTheirOwnModifiers() {
        let plain = KeyPress(KeyCombo(keyCode: 40, keyName: "K"))
        #expect(plain.flags == [])
        let all = KeyPress(KeyCombo(
            keyCode: 40, keyName: "K", command: true, option: true, control: true, shift: true))
        #expect(all.flags == [.maskCommand, .maskAlternate, .maskControl, .maskShift])
    }

    @Test func marksArrowsAsRealOnesAre() {
        #expect(KeyPress(keyCode: KeyPress.leftArrow).flags == [.maskNumericPad, .maskSecondaryFn])
        let combo = KeyPress(KeyCombo(keyCode: 124, keyName: "→", control: true))
        #expect(combo.flags == [.maskControl, .maskNumericPad, .maskSecondaryFn])
    }

    @Test func readsAddressesTypedWithoutAScheme() {
        #expect(ActionRunner.url(forLink: " example.com/a ")?.absoluteString == "https://example.com/a")
        #expect(ActionRunner.url(forLink: "localhost:3000")?.absoluteString == "https://localhost:3000")
        #expect(ActionRunner.url(forLink: "example.com:8080/x")?.absoluteString == "https://example.com:8080/x")
    }

    @Test func keepsWebMailAndAppLinks() {
        for address in ["http://example.com", "https://example.com", "mailto:a@example.com", "spotify:track:1"] {
            #expect(ActionRunner.url(forLink: address)?.absoluteString == address)
        }
    }

    @Test func refusesFilesAndNonsense() {
        for address in ["", "  ", "file:///etc/hosts", "FILE:/x", "javascript:alert(1)", "data:text/html,x",
                        "two words", "nodot", "https://", "mailto:", "/usr/bin"] {
            #expect(ActionRunner.url(forLink: address) == nil, "\(address)")
        }
    }

    @Test func packsMediaKeysAsTheSystemExpects() {
        #expect(MediaKey.playPause.data1(isDown: true) == 0x10_0A00)
        #expect(MediaKey.playPause.data1(isDown: false) == 0x10_0B00)
        #expect(MediaKey.next.data1(isDown: true) == 0x11_0A00)
        #expect(MediaKey.previous.data1(isDown: false) == 0x12_0B00)
    }
}
