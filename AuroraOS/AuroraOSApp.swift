import SwiftUI
import WebKit
import StoreKit

@main
struct AuroraOSApp: App {
    var body: some Scene {
        WindowGroup {
            AuroraWebView()
                .ignoresSafeArea()
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}

struct AuroraWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        let controller = configuration.userContentController
        controller.add(context.coordinator, name: "auroraSave")
        controller.add(context.coordinator, name: "auroraOpen")
        controller.add(context.coordinator, name: "auroraExport")
        controller.add(context.coordinator, name: "auroraSearch")
        controller.add(context.coordinator, name: "auroraProduct")

        context.coordinator.installSnapshot(in: controller)

        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = context.coordinator
        context.coordinator.webView = web
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 0.04, green: 0.05, blue: 0.09, alpha: 1)
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.bounces = false
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        for name in ["auroraSave", "auroraOpen", "auroraExport", "auroraSearch", "auroraProduct"] {
            uiView.configuration.userContentController.removeScriptMessageHandler(forName: name)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler, SKStoreProductViewControllerDelegate {
        func installSnapshot(in controller: WKUserContentController) {
            // The bundled web app loads a local snapshot before its first script.
            let snapshot = UserDefaults.standard.dictionary(forKey: "aurora.local.v2") ?? [:]
            if let data = try? JSONSerialization.data(withJSONObject: snapshot),
               let json = String(data: data, encoding: .utf8) {
                controller.addUserScript(WKUserScript(
                    source: "window.auroraNativeStorage = \(json);",
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: true
                ))
            }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            // A reload must use the most recent saves, not the launch snapshot.
            let controller = webView.configuration.userContentController
            controller.removeAllUserScripts()
            installSnapshot(in: controller)
            webView.reload()
        }

        private var searchTask: URLSessionDataTask?
        private var productLoading = false
        weak var webView: WKWebView?

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, webView?.url?.isFileURL == true else { return }
            switch message.name {
            case "auroraSave":
                guard let body = message.body as? [String: String],
                      let key = body["key"], key.count <= 80,
                      let value = body["value"], value.utf8.count <= 2_000_000 else { return }
                var saved = UserDefaults.standard.dictionary(forKey: "aurora.local.v2") ?? [:]
                saved[key] = value
                UserDefaults.standard.set(saved, forKey: "aurora.local.v2")
            case "auroraOpen":
                if let raw = message.body as? String, let url = URL(string: raw), url.scheme == "https" {
                    UIApplication.shared.open(url)
                }
            case "auroraProduct":
                guard let id = message.body as? NSNumber, id.int64Value > 0 else { return }
                showProduct(id: id)
            case "auroraSearch":
                guard let body = message.body as? [String: Any],
                      let term = body["term"] as? String,
                      let country = body["country"] as? String,
                      let request = body["request"] as? NSNumber,
                      !term.isEmpty, term.count <= 120,
                      country.range(of: "^[A-Z]{2}$", options: .regularExpression) != nil else { return }
                searchApple(term: term, country: country, request: request.intValue)
            case "auroraExport":
                guard let json = message.body as? String,
                      let data = json.data(using: .utf8), data.count <= 4_000_000 else { return }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("Aurora-backup.json")
                do {
                    try data.write(to: url, options: [.atomic])
                    if let root = webView?.window?.rootViewController {
                        var presenter = root
                        while let presented = presenter.presentedViewController { presenter = presented }
                        let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                        share.popoverPresentationController?.sourceView = webView
                        presenter.present(share, animated: true)
                    }
                } catch { print("Aurora export failed: \(error.localizedDescription)") }
            default: break
            }
        }



        private func showProduct(id: NSNumber) {
            guard !productLoading, let root = webView?.window?.rootViewController else { return }
            productLoading = true
            let store = SKStoreProductViewController()
            store.delegate = self
            store.loadProduct(withParameters: [SKStoreProductParameterITunesItemIdentifier: id]) { [weak self] loaded, error in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.productLoading = false
                    if loaded {
                        var presenter = root
                        while let shown = presenter.presentedViewController { presenter = shown }
                        presenter.present(store, animated: true)
                        self.productStatus("Apple product sheet opened. Native apps install outside Aurora.")
                    } else {
                        self.productStatus(error?.localizedDescription ?? "Apple could not load this product.")
                    }
                }
            }
        }

        private func productStatus(_ message: String) {
            guard let data = try? JSONSerialization.data(withJSONObject: [message]),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("window.auroraProductStatus(\(json)[0]);")
        }

        func productViewControllerDidFinish(_ viewController: SKStoreProductViewController) {
            viewController.dismiss(animated: true)
        }

        private func searchApple(term: String, country: String, request: Int) {
            var components = URLComponents(string: "https://itunes.apple.com/search")!
            components.queryItems = [
                URLQueryItem(name: "term", value: term),
                URLQueryItem(name: "country", value: country),
                URLQueryItem(name: "entity", value: "software"),
                URLQueryItem(name: "limit", value: "100")
            ]
            guard let url = components.url else { return }
            var req = URLRequest(url: url, timeoutInterval: 15)
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            searchTask?.cancel()
            searchTask = URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
                guard error == nil,
                      let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode),
                      let data = data,
                      let object = try? JSONSerialization.jsonObject(with: data),
                      let root = object as? [String: Any],
                      let results = root["results"] as? [[String: Any]] else {
                    self?.deliverSearch(request: request, result: ["error": "Apple’s catalog could not be reached."])
                    return
                }
                let fields = ["trackId", "trackName", "artistName", "primaryGenreName",
                              "formattedPrice", "price", "averageUserRating", "trackViewUrl"]
                let filtered = results.prefix(100).map { app -> [String: Any] in
                    var out: [String: Any] = [:]
                    for key in fields {
                        if let value = app[key], !(value is NSNull) { out[key] = value }
                    }
                    return out
                }
                self?.deliverSearch(request: request, result: ["results": filtered])
            }
            searchTask?.resume()
        }

        private func deliverSearch(request: Int, result: [String: Any]) {
            guard let data = try? JSONSerialization.data(withJSONObject: result),
                  let json = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async { [weak self] in
                self?.webView?.evaluateJavaScript("window.auroraReceiveSearch(\(request), \(json));")
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            if url.isFileURL || url.scheme == "about" || url.scheme == "blob" {
                decisionHandler(.allow)
                return
            }
            if navigationAction.navigationType == .linkActivated, url.scheme == "https" {
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
        }
    }
}
