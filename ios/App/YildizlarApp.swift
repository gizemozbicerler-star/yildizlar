import SwiftUI

@main
struct YildizlarApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Ana ekran: aile uygulamasının tamamı web görünümünde çalışır;
/// boyama ve yapboz gibi dokunmatik ağırlıklı oyunlar yerli (native) ekranlarda açılır.
struct RootView: View {
    @StateObject private var bridge = WebBridge()

    var body: some View {
        ZStack {
        WebShell(bridge: bridge)
            .ignoresSafeArea(.container, edges: .bottom)
            .background(Color(red: 1, green: 0.973, blue: 0.925))
            .fullScreenCover(item: $bridge.screen, onDismiss: bridge.screenClosed) { screen in
                switch screen.kind {
                case .paint:
                    PaintScreen(pages: screen.pages, theme: screen.theme) { bridge.finish($0) }
                case .puzzle:
                    PuzzleScreen(pages: screen.pages, theme: screen.theme) { bridge.finish($0) }
                }
            }
        }
        // Ayrı görünümde: aynı görünümde iki fullScreenCover birbirini engelleyebiliyor.
        .fullScreenCover(item: $bridge.video) { v in
            VideoScreen(videoID: v.id) { bridge.video = nil }
        }
    }
}
