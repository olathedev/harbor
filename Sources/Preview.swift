import AppKit
import SwiftUI
import WebKit

/// Opens a server in a small in-app browser window.
final class PreviewController {
    static let shared = PreviewController()
    private var windows: [NSWindow] = []

    func show(_ l: Listener) {
        let model = WebModel(url: l.url)
        let host = NSHostingController(rootView: PreviewView(listener: l, model: model))
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .resizable, .miniaturizable]
        window.title = "\(l.displayName) — localhost:\(l.port)"
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 1100, height: 720))
        window.center()

        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { [weak self] _ in
            self?.windows.removeAll { $0 === window }
            if let token { NotificationCenter.default.removeObserver(token) }
        }

        windows.append(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

final class WebModel: NSObject, ObservableObject, WKNavigationDelegate {
    let webView = WKWebView()
    let url: URL
    @Published var isLoading = false
    @Published var failure: String?

    init(url: URL) {
        self.url = url
        super.init()
        webView.navigationDelegate = self
        webView.load(URLRequest(url: url))
    }

    func reload() {
        failure = nil
        if webView.url == nil { webView.load(URLRequest(url: url)) } else { webView.reload() }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        failure = error.localizedDescription
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
    }
}

struct WebView: NSViewRepresentable {
    let webView: WKWebView
    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

struct PreviewView: View {
    let listener: Listener
    @ObservedObject var model: WebModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(listener.tint).frame(width: 8, height: 8)
                Text(verbatim: "localhost:\(listener.port)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                Text(listener.displayName)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                if model.isLoading {
                    ProgressView().controlSize(.small).scaleEffect(0.7)
                }
                Spacer()
                IconButton(symbol: "arrow.clockwise", help: "Reload") { model.reload() }
                IconButton(symbol: "arrow.up.right.square", help: "Open in browser") {
                    NSWorkspace.shared.open(listener.url)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(.bar)
            Divider()
            ZStack {
                WebView(webView: model.webView)
                if let failure = model.failure {
                    VStack(spacing: 10) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.system(size: 32))
                            .foregroundStyle(.secondary)
                        Text(verbatim: "Couldn't load localhost:\(listener.port)")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                        Text(failure)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Try Again") { model.reload() }
                            .controlSize(.large)
                    }
                    .padding(40)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(nsColor: .windowBackgroundColor))
                }
            }
        }
        .frame(minWidth: 480, minHeight: 360)
    }
}
