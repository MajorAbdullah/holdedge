import HoldEdgeCore
import SwiftUI

/// Saves a picture of every kind of content the display can show.
@MainActor
enum DisplayDump {
    static func save(dark: Bool, suffix: String, in directory: URL) async {
        for (name, content) in samples {
            // A mid-tone, to judge the panel as it looks over someone's window or wallpaper.
            let view = DisplayView(content: content).background(Color(red: 0.45, green: 0.52, blue: 0.6))
            await UIDump.save(view, as: "display-\(name)-\(suffix)", dark: dark, in: directory)
        }
    }

    private static var samples: [(String, DisplayContent)] {
        let five = PadSettings.defaults.buttons
        let eight = five + [
            PadButton(action: .missionControl),
            PadButton(action: .link("https://a-rather-long-address.example.com/page")),
            PadButton(action: .shortcut(KeyCombo(keyCode: 40, keyName: "K", command: true, shift: true))),
        ]
        let pad = PadSize.macBook
        let circle = (0...60).map { step -> PadPoint in
            let angle = Double(step) / 64 * 2 * .pi
            return PadPoint(x: pad.width / 2 + 24 * cos(angle), y: pad.height / 2 + 24 * sin(angle))
        }
        return [
            ("volume", .level(.volume, 0.62)),
            ("volume-muted", .level(.volume, 0)),
            ("volume-full", .level(.volume, 1)),
            ("brightness", .level(.brightness, 0.35)),
            ("brightness-low", .level(.brightness, 0.02)),
            ("skip-back", .skip(forward: false)),
            ("skip-forward", .skip(forward: true)),
            ("buttons", .buttons(five, highlighted: 1)),
            ("buttons-app", .buttons(five, highlighted: 0)),
            ("buttons-eight", .buttons(eight, highlighted: 6)),
            ("buttons-one", .buttons(Array(five.prefix(1)), highlighted: nil)),
            ("action", .action(.playPause)),
            ("action-app", .action(five[0].action)),
            ("drawing", .drawing(circle, pad)),
            ("message", .message("This sound output has no volume control", symbol: "speaker.wave.2.fill")),
        ]
    }
}
