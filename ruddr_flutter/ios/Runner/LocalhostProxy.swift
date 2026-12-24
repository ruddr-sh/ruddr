import Flutter
import Network
import WebKit

/// The channel through which every web view of the app reaches the PC's
/// localhost through the server's proxy (S552; SPEC §14), as Android's go
/// through the plugin's proxy override (S375): `set`, with the proxy's
/// `host` and `port` and the paired `token` its ask for a key takes, and
/// `clear`, which has them reach the phone's own localhost again. Each
/// answers whether iOS took it: from iOS 17 on, which takes a proxy for a
/// web view's data store, and never before.
///
/// The plugin's views all keep their data in the default store, which
/// takes it here: an HTTP CONNECT proxy for `localhost` and the names
/// under it, which iOS matches by name, answering its ask for a key with
/// the token as Basic's password, as Android's views answer it. iOS sends
/// no address through a proxy, `127.0.0.1` and `[::1]` included, so the
/// app's own pages, on the phone's 127.0.0.1, stay the phone's, and the
/// app sends a site's load of one to `localhost` instead (page_web.dart).
enum LocalhostProxy {
  private static let channel = "ruddr/localhost_proxy"

  static func register(with registrar: FlutterPluginRegistrar) {
    FlutterMethodChannel(name: channel, binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        switch call.method {
        case "set":
          guard let arguments = call.arguments as? [String: Any],
            let host = arguments["host"] as? String,
            let number = arguments["port"] as? Int,
            let port = NWEndpoint.Port(rawValue: UInt16(clamping: number))
          else {
            result(FlutterError(code: "arguments", message: "a host and a port", details: nil))
            return
          }
          result(set(host: host, port: port, token: arguments["token"] as? String))
        case "clear":
          result(clear())
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  private static func set(host: String, port: NWEndpoint.Port, token: String?) -> Bool {
    guard #available(iOS 17.0, *) else { return false }
    var proxy = ProxyConfiguration(
      httpCONNECTProxy: .hostPort(host: NWEndpoint.Host(host), port: port), tlsOptions: nil)
    proxy.matchDomains = ["localhost"]
    if let token { proxy.applyCredential(username: "ruddr", password: token) }
    WKWebsiteDataStore.default().proxyConfigurations = [proxy]
    return true
  }

  private static func clear() -> Bool {
    guard #available(iOS 17.0, *) else { return false }
    WKWebsiteDataStore.default().proxyConfigurations = []
    return true
  }
}
