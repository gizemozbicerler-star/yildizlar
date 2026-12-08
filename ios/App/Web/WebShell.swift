import SwiftUI
import WebKit

/// Aile uygulamasının (şifreli web sürümü) gösterildiği tam ekran web görünümü.
struct WebShell: UIViewRepresentable {
    static let home = URL(string: "https://gizemozbicerler-star.github.io/yildizlar/")!
    static let host = "gizemozbicerler-star.github.io"

    @ObservedObject var bridge: WebBridge

    func makeCoordinator() -> Coordinator { Coordinator(bridge: bridge) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()          // şifre ve yerel kayıtlar cihazda kalır
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.userContentController.add(LeakFreeHandler(bridge), name: "ry")
        // Web tarafı yerli uygulamada çalıştığını bilsin.
        cfg.applicationNameForUserAgent = "YildizlarApp/1"

        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.allowsBackForwardNavigationGestures = false
        wv.scrollView.contentInsetAdjustmentBehavior = .automatic
        wv.isOpaque = false
        wv.backgroundColor = UIColor(red: 1, green: 0.973, blue: 0.925, alpha: 1)
        if #available(iOS 16.4, *) { wv.isInspectable = true }

        let rc = UIRefreshControl()
        rc.addTarget(context.coordinator, action: #selector(Coordinator.refresh(_:)), for: .valueChanged)
        wv.scrollView.refreshControl = rc

        context.coordinator.webView = wv
        bridge.webView = wv
        wv.load(URLRequest(url: Self.home))
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        weak var webView: WKWebView?
        weak var bridge: WebBridge?

        init(bridge: WebBridge) {
            self.bridge = bridge
        }

        @objc func refresh(_ rc: UIRefreshControl) {
            webView?.load(URLRequest(url: WebShell.home))
            rc.endRefreshing()
        }

        // Kendi sitemiz dışındaki ana sayfa geçişleri Safari'de açılır.
        func webView(_ wv: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }
            let scheme = url.scheme ?? ""
            let mainFrame = action.targetFrame?.isMainFrame ?? false
            NavLog.write("nav main=\(mainFrame) \(url.absoluteString.prefix(200))")
            if ["about", "data", "blob", "javascript"].contains(scheme) { return decisionHandler(.allow) }
            // Şarkı (YouTube: gömülü, watch, youtu.be, shorts) → tam ekran uygulama içi oynatıcı.
            if let id = url.youTubeVideoID {
                bridge?.playVideo(id)
                return decisionHandler(.cancel)
            }
            if mainFrame && url.host != WebShell.host {
                UIApplication.shared.open(url)
                return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        }

        // window.open / target=_blank
        func webView(_ wv: WKWebView, createWebViewWith cfg: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url {
                NavLog.write("popup \(url.absoluteString.prefix(200))")
                if let id = url.youTubeVideoID { bridge?.playVideo(id) } else { UIApplication.shared.open(url) }
            }
            return nil
        }

        // Kamera/mikrofon (video mesajı) izni: işletim sistemi izni yeterli.
        func webView(_ wv: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                     decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(origin.host == WebShell.host ? .grant : .prompt)
        }

        func webView(_ wv: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            present(message, cancel: false) { _ in completionHandler() }
        }

        func webView(_ wv: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            present(message, cancel: true, completionHandler)
        }

        private func present(_ message: String, cancel: Bool, _ done: @escaping (Bool) -> Void) {
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            if cancel { a.addAction(UIAlertAction(title: "Vazgeç", style: .cancel) { _ in done(false) }) }
            a.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in done(true) })
            guard let root = webView?.window?.rootViewController else { return done(false) }
            var top = root
            while let p = top.presentedViewController { top = p }
            top.present(a, animated: true)
        }

        // Web içeriği çökerse yeniden yükle.
        func webViewWebContentProcessDidTerminate(_ wv: WKWebView) {
            wv.load(URLRequest(url: WebShell.home))
        }
    }
}

/// WKUserContentController işleyiciyi güçlü tuttuğu için araya zayıf bir aracı koyuyoruz.
final class LeakFreeHandler: NSObject, WKScriptMessageHandler {
    weak var target: WebBridge?
    init(_ t: WebBridge) { target = t }
    func userContentController(_ uc: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            target?.handle(message)
        }
    }
}
