import SwiftUI
import WebKit

/// Web uygulaması ile yerli ekranlar arasındaki köprü.
/// Web: window.webkit.messageHandlers.ry.postMessage({type:'paint'|'puzzle', kid, items:[{n, img}]})
/// Yerli: bitince window.__nativeDone('paint'|'puzzle') çağrılır (yıldızı web verir ve eşitler).
@MainActor
final class WebBridge: NSObject, ObservableObject {
    struct VideoItem: Identifiable {
        let id: String
    }

    struct Screen: Identifiable {
        enum Kind: String { case paint, puzzle }
        let id = UUID()
        let kind: Kind
        let pages: [Page]
        let theme: KidTheme
    }

    @Published var screen: Screen?
    @Published var video: VideoItem?
    weak var webView: WKWebView?
    private var pendingDone: String?

    func handle(_ message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String,
              let kind = Screen.Kind(rawValue: type) else { return }
        let kid = body["kid"] as? String
        let items = body["items"] as? [[String: Any]] ?? []
        let pages: [Page] = items.compactMap { it in
            guard let s = it["img"] as? String, let img = UIImage.fromDataURL(s) else { return nil }
            return Page(name: it["n"] as? String ?? "", image: img)
        }
        guard !pages.isEmpty else { return }
        screen = Screen(kind: kind, pages: pages, theme: .forKid(kid))
    }

    /// Yerli oyun bitti (yıldız hak edildi). Ekran kapanınca web'e bildirilir.
    func finish(_ done: Bool) {
        if done, let s = screen { pendingDone = s.kind.rawValue }
        screen = nil
    }

    func playVideo(_ id: String) {
        NavLog.write("playVideo \(id) screen=\(screen != nil) video=\(video != nil)")
        guard screen == nil, video == nil else { return }
        video = VideoItem(id: id)
    }

    func screenClosed() {
        guard let k = pendingDone else { return }
        pendingDone = nil
        webView?.evaluateJavaScript("window.__nativeDone&&window.__nativeDone('\(k)')")
    }
}
