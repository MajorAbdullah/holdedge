import Foundation
import Testing

@testable import HoldEdgeCore

@Suite struct PadSettingsTests {
    @Test func survivesBeingSavedAndLoaded() throws {
        var settings = PadSettings.defaults
        settings.holdKey = .rightOption
        settings.buttons.append(PadButton(action: .shortcut(KeyCombo(keyCode: 40, keyName: "K", command: true))))
        settings.shapes = [TaughtShape(name: "Line", samples: [[PadPoint(x: 1, y: 2)]], action: .mute)]
        let loaded = try JSONDecoder().decode(PadSettings.self, from: JSONEncoder().encode(settings))
        #expect(loaded == settings)
    }

    @Test func keepsWhatItUnderstandsAndFillsInTheRest() throws {
        let json = #"{"holdKey": "leftControl", "left": "somethingNew", "edgeWidth": 500}"#
        let settings = try JSONDecoder().decode(PadSettings.self, from: Data(json.utf8))
        #expect(settings.holdKey == .leftControl)
        #expect(settings.left == PadSettings.defaults.left)
        #expect(settings.edgeWidth == PadSettings.edgeWidthRange.upperBound)
        #expect(settings.bottom == .skip)
    }

    @Test func writesShortcutsInTheOrderMacOSDoes() {
        let combo = KeyCombo(keyCode: 40, keyName: "K", command: true, option: true, control: true, shift: true)
        #expect(combo.label == "⌃⌥⇧⌘K")
    }
}
