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
    /// youtube(-nocookie).com/embed/ID → ID
    var youTubeEmbedID: String? {
        guard let h = host, h.contains("youtube"), path.hasPrefix("/embed/") else { return nil }
        let id = String(path.dropFirst("/embed/".count).prefix(11))
        return id.count == 11 ? id : nil
    }
}
