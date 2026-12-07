import SwiftUI
import WebKit

/// YouTube şarkıları: gömülü oynatıcı uygulama içinde sorun çıkarabildiği için
/// şarkı tam ekran, uygulamanın içinde YouTube'un kendi sayfasıyla açılır.
struct VideoScreen: View {
    let videoID: String
    let close: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            YouTubePage(videoID: videoID)
                .ignoresSafeArea(.container, edges: .bottom)
            Button(action: close) {
                Label("Kapat", systemImage: "xmark")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(.white, in: Capsule())
                    .foregroundStyle(.black)
                    .shadow(radius: 6)
            }
            .padding(14)
        }
    }
}

struct YouTubePage: UIViewRepresentable {
    let videoID: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.backgroundColor = .black
        wv.load(URLRequest(url: URL(string: "https://m.youtube.com/watch?v=\(videoID)")!))
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        /// Yalnız YouTube ve Google giriş/çerez sayfaları; başka siteye gidilmez.
        func webView(_ wv: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            let host = action.request.url?.host ?? ""
            let ok = host.hasSuffix("youtube.com") || host.hasSuffix("google.com")
                || host.hasSuffix("googlevideo.com") || host.hasSuffix("gstatic.com")
                || host.hasSuffix("ytimg.com") || host.isEmpty
            decisionHandler(ok ? .allow : .cancel)
        }

        func webView(_ wv: WKWebView, createWebViewWith cfg: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url, (url.host ?? "").hasSuffix("youtube.com") { wv.load(URLRequest(url: url)) }
            return nil
        }
    }
}

extension URL {
    /// YouTube adresinden video kimliği: /embed/ID, /watch?v=ID, youtu.be/ID, /shorts/ID, /live/ID
    var youTubeVideoID: String? {
        guard let h = host?.lowercased() else { return nil }
        let valid: (String) -> String? = { raw in
            let id = String(raw.prefix(11))
            guard id.count == 11, id != "videoseries",
                  id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else { return nil }
            return id
        }
        if h == "youtu.be" || h.hasSuffix(".youtu.be") {
            return valid(String(path.dropFirst()))
        }
        guard h.contains("youtube") else { return nil }
        for prefix in ["/embed/", "/shorts/", "/live/", "/v/"] where path.hasPrefix(prefix) {
            return valid(String(path.dropFirst(prefix.count)))
        }
        if path == "/watch",
           let v = URLComponents(url: self, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "v" })?.value {
            return valid(v)
        }
        return nil
    }
}

/// Teşhis için: uygulamanın Documents klasörüne gezinme kaydı (son ~200 satır).
enum NavLog {
    static let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("nav.log")
    static func write(_ line: String) {
        let stamp = ISO8601DateFormatter().string(from: Date())
        var lines = ((try? String(contentsOf: url, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        lines.append("\(stamp) \(line)")
        if lines.count > 200 { lines.removeFirst(lines.count - 200) }
        try? lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }
}
