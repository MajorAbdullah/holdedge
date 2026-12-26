import HoldEdgeCore
import SwiftUI

/// Pictures of every state of the Settings window.
@MainActor
enum SettingsDump {
    static func save(dark: Bool, suffix: String, in directory: URL) async {
        let controller = PadController(
            store: SettingsStore(defaults: nil), actions: ActionRunner(), display: DisplayController())

        func picture(_ view: some View, _ name: String) async {
            await UIDump.save(view, as: "settings-\(name)-\(suffix)", dark: dark, in: directory)
        }

        await picture(SettingsView(controller: controller, tab: .trackpad), "trackpad")
        await picture(SettingsView(controller: controller, tab: .trackpad, height: 940), "trackpad-full")
        await picture(SettingsView(controller: controller, tab: .general), "general")
        await picture(SettingsView(controller: controller, tab: .shapes), "shapes-empty")

        controller.settings.shapes = [
            TaughtShape(name: "Circle", samples: [circle], action: .playPause),
            TaughtShape(name: "Zigzag", samples: [zigzag], action: .open(path: "/System/Applications/Notes.app")),
            TaughtShape(name: "Corner", samples: [corner], action: .link("https://example.com"), isEnabled: false),
        ]
        await picture(SettingsView(controller: controller, tab: .shapes), "shapes-filled")

        controller.settings.buttons = []
        controller.settings.left = .off
        controller.settings.edgeWidth = 20
        await picture(SettingsView(controller: controller, tab: .trackpad), "trackpad-off")

        func sheet(
            samples: [[PadPoint]], live: [PadPoint] = [], problem: Teaching.Problem? = nil,
            action: PadAction = .none, blocker: String? = nil
        ) -> TeachingContent {
            TeachingContent(
                holdKey: controller.settings.holdKey.shortTitle, blocker: blocker, pad: .macBook,
                liveStroke: live, samples: samples, problem: problem,
                name: .constant("Shape 4"), action: .constant(action),
                save: {}, drawAgain: {}, cancel: {})
        }
        await picture(sheet(samples: []), "teach-none")
        await picture(sheet(samples: [circle, circle], live: circle), "teach-two")
        await picture(sheet(samples: [circle, circle, circle], action: .missionControl), "teach-three")
        await picture(sheet(samples: [circle], problem: .alreadyTaught(name: "Zigzag")), "teach-problem")
        await picture(
            sheet(samples: [], blocker: "HoldEdge is off. Turn it on in the General tab to teach a shape."),
            "teach-blocked")
    }

    private static let circle: [PadPoint] = (0...40).map {
        let angle = Double($0) / 40 * 2 * .pi
        return PadPoint(x: 62 + 20 * cos(angle), y: 38 + 20 * sin(angle))
    }

    private static let zigzag = [(30.0, 50.0), (45, 25), (60, 50), (75, 25), (90, 50)].map {
        PadPoint(x: $0.0, y: $0.1)
    }

    private static let corner = [(40.0, 20.0), (40, 55), (85, 55)].map { PadPoint(x: $0.0, y: $0.1) }
}
