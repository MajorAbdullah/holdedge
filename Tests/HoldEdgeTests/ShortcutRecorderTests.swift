import Testing

@testable import HoldEdge

@MainActor
@Suite struct ShortcutRecorderTests {
    @Test func lettersAndDigitsAreUppercased() {
        #expect(ShortcutKeys.name(keyCode: 40, characters: "k") == "K")
        #expect(ShortcutKeys.name(keyCode: 18, characters: "1") == "1")
    }

    @Test func otherKeysHaveNamesOrSymbols() {
        let expected: [UInt16: String] = [
            36: "Return", 48: "Tab", 49: "Space", 51: "⌫", 117: "⌦", 53: "Esc",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            115: "Home", 119: "End", 116: "Page Up", 121: "Page Down", 122: "F1", 90: "F20",
        ]
        for (code, name) in expected {
            #expect(ShortcutKeys.name(keyCode: code, characters: nil) == name)
        }
    }

    @Test func keysWithNothingToShowHaveNoName() {
        #expect(ShortcutKeys.name(keyCode: 200, characters: nil) == nil)
        #expect(ShortcutKeys.name(keyCode: 200, characters: "") == nil)
        #expect(ShortcutKeys.name(keyCode: 200, characters: "\u{F746}") == nil)
    }

    @Test func needsCommandOptionOrControlUnlessAFunctionKey() {
        func accepted(_ code: UInt16, command: Bool = false, option: Bool = false, control: Bool = false) -> Bool {
            ShortcutKeys.isAccepted(keyCode: code, command: command, option: option, control: control)
        }
        #expect(!accepted(40))
        #expect(!accepted(49))
        #expect(accepted(40, command: true))
        #expect(accepted(40, option: true))
        #expect(accepted(40, control: true))
        #expect(accepted(96))
    }

    @Test func linkFieldTakesOnlyAddressesThatCanBeOpened() {
        #expect(LinkField.address(from: "  example.com ") == "example.com")
        #expect(LinkField.address(from: "https://example.com/a") == "https://example.com/a")
        #expect(LinkField.address(from: "") == nil)
        #expect(LinkField.address(from: "two words") == nil)
        #expect(LinkField.address(from: "file:///etc/hosts") == nil)
        #expect(LinkField.address(from: "javascript:alert(1)") == nil)
    }
}
