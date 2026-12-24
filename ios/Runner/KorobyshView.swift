import Flutter
import UIKit
import WebKit

final class KorobyshViewFactory: NSObject, FlutterPlatformViewFactory {
  static let viewType = "com.twoalogistic.user/korobysh"
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    let channel = FlutterMethodChannel(name: "\(Self.viewType)/\(viewId)", binaryMessenger: messenger)
    return KorobyshView(frame: frame, channel: channel)
  }
}

// WKUserContentController retains this handler, so it must not own the platform view.
private final class KorobyshEvents: NSObject, WKScriptMessageHandler {
  weak var channel: FlutterMethodChannel?

  func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
    guard message.frameInfo.isMainFrame, let event = message.body as? String else { return }
    switch event {
    case "stage-ready", "stage-unavailable", "close":
      break
    default:
      guard event.hasPrefix("hit:"), event.utf8.count <= 80 else { return }
      let bounds = event.dropFirst(4).split(separator: ",", omittingEmptySubsequences: false)
      guard bounds.count == 4, bounds.allSatisfy({
        guard let coordinate = Double($0) else { return false }
        return (0...1).contains(coordinate)
      }) else { return }
    }
    channel?.invokeMethod("event", arguments: event)
  }
}

private final class KorobyshView: NSObject, FlutterPlatformView, WKNavigationDelegate {
  private let webView: WKWebView
  private let channel: FlutterMethodChannel
  private static let policy = """
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; \
    script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data: blob:; base-uri 'none'; form-action 'none'">
    """

  init(frame: CGRect, channel: FlutterMethodChannel) {
    self.channel = channel
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    let events = KorobyshEvents()
    events.channel = channel
    config.userContentController.add(events, name: "Korobysh")
    config.userContentController.addUserScript(WKUserScript(
      source: "window.Korobysh = window.webkit.messageHandlers.Korobysh;",
      injectionTime: .atDocumentStart, forMainFrameOnly: true
    ))
    webView = WKWebView(frame: frame, configuration: config)
    super.init()
    webView.navigationDelegate = self
    webView.isOpaque = false
    webView.backgroundColor = .clear
    webView.underPageBackgroundColor = .clear
    webView.scrollView.backgroundColor = .clear
    webView.scrollView.contentInsetAdjustmentBehavior = .never
    webView.scrollView.isScrollEnabled = false
    webView.allowsLinkPreview = false
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.handle(call, result: result)
    }
  }

  func view() -> UIView { webView }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let value = call.arguments as? String else {
      result(FlutterError(code: "INVALID_ARGUMENT", message: nil, details: nil))
      return
    }
    switch call.method {
    case "load":
      // Both generated pages embed all scripts and model bytes in the document.
      var html = value
      guard let meta = html.range(of: "<meta", options: .caseInsensitive) else {
        unavailable()
        result(FlutterError(code: "INVALID_PAGE", message: nil, details: nil))
        return
      }
      html.insert(contentsOf: Self.policy, at: meta.lowerBound)
      webView.loadHTMLString(html, baseURL: nil)
      result(nil)
    case "state":
      webView.callAsyncJavaScript(
        "window.receiveState(JSON.parse(payload)); return true;",
        arguments: ["payload": value], in: nil, in: .page
      ) { [weak self] reply in
        switch reply {
        case .success: result(nil)
        case .failure:
          self?.unavailable()
          result(FlutterError(code: "STATE_FAILED", message: nil, details: nil))
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
               decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    let local = action.targetFrame?.isMainFrame == true && action.request.url?.absoluteString == "about:blank"
    decisionHandler(local ? .allow : .cancel)
  }

  private func unavailable() {
    channel.invokeMethod("event", arguments: "stage-unavailable")
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    unavailable()
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    unavailable()
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    unavailable()
  }

  deinit {
    channel.setMethodCallHandler(nil)
    webView.navigationDelegate = nil
    webView.configuration.userContentController.removeScriptMessageHandler(forName: "Korobysh")
    webView.stopLoading()
  }
}
