import SwiftUI

/// The Settings window.
struct SettingsView: View {
    enum Tab { case trackpad, shapes, general }

    let controller: PadController
    private let height: CGFloat
    @ViewState private var tab: Tab

    init(controller: PadController) {
        self.init(controller: controller, tab: .trackpad)
    }

    /// Opens on a given tab, for the pictures saved by `SettingsDump`.
    init(controller: PadController, tab: Tab, height: CGFloat = 620) {
        self.controller = controller
        self.height = height
        _tab = ViewState(initialValue: tab)
    }

    var body: some View {
        TabView(selection: $tab) {
            TrackpadTab(controller: controller)
                .tabItem { Label("Trackpad", systemImage: "rectangle.and.hand.point.up.left") }
                .tag(Tab.trackpad)
            ShapesTab(controller: controller)
                .tabItem { Label("Shapes", systemImage: "scribble") }
                .tag(Tab.shapes)
            GeneralTab(controller: controller)
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(Tab.general)
        }
        .padding(.top, 12)
        .frame(width: 560, height: height)
    }
}
