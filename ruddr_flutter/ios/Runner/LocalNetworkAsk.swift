import Flutter
import Network

/// The channel through which Pair with your PC asks iOS to reach devices on
/// the Wi-Fi (A315; S548), as MainActivity's asks Android 17: `ask`, which
/// answers once you did, whether it's allowed.
///
/// iOS tells no app whether it may reach the local network, and asks you
/// only as the app first reaches it. So the ask reaches it: it advertises a
/// Bonjour service of its own (`_ruddr-ask._tcp`, which Info.plist names)
/// and looks for it. iOS asks you then, the first time; once you allow it,
/// the look finds the service, and once you refuse, iOS refuses the look
/// (`kDNSServiceErr_PolicyDenied`). Either way the ask ends there, the
/// service and the look with it. With no network to ask on, as with the
/// Wi-Fi off, it answers allowed, and the reach that follows says what it
/// finds. Asks made while one runs take its answer.
///
/// The simulator asks nothing and answers at once: iOS holds an app to the
/// local network's privacy on a device alone, and a simulator's look finds
/// what its Mac lets it, which may be nothing, so it would wait for ever.
final class LocalNetworkAsk {
  private static let channel = "ruddr/local_network"
  private static let service = "_ruddr-ask._tcp"

  /// The asks waiting on the look that runs now.
  private var waiting: [FlutterResult] = []
  private var listener: NWListener?
  private var browser: NWBrowser?
  private let queue = DispatchQueue(label: "sh.ruddr.app.local-network-ask")

  /// The channel's handler holds the one ask.
  static func register(with registrar: FlutterPluginRegistrar) {
    let ask = LocalNetworkAsk()
    FlutterMethodChannel(name: channel, binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "ask" else {
          result(FlutterMethodNotImplemented)
          return
        }
        ask.ask(result)
      }
  }

  private func ask(_ result: @escaping FlutterResult) {
    #if targetEnvironment(simulator)
      result(true)
    #else
      queue.async {
        self.waiting.append(result)
        if self.waiting.count == 1 { self.look() }
      }
    #endif
  }

  /// Advertises the service under a name of this look's own, and looks for
  /// that name.
  private func look() {
    let name = UUID().uuidString
    do {
      let listener = try NWListener(using: .tcp)
      listener.service = NWListener.Service(name: name, type: Self.service)
      listener.newConnectionHandler = { $0.cancel() }
      listener.stateUpdateHandler = { [weak self] state in self?.heard(state: state) }
      self.listener = listener
      listener.start(queue: queue)
    } catch {
      answer(false)
      return
    }
    let browser = NWBrowser(for: .bonjour(type: Self.service, domain: nil), using: .tcp)
    browser.browseResultsChangedHandler = { [weak self] results, _ in
      let found = results.contains {
        if case let .service(found, _, _, _) = $0.endpoint { return found == name }
        return false
      }
      if found { self?.answer(true) }
    }
    browser.stateUpdateHandler = { [weak self] state in self?.heard(state: state) }
    self.browser = browser
    browser.start(queue: queue)
  }

  /// Answers from the state the service is in: refused once it fails, as
  /// once iOS refuses it, and allowed while it waits for a network
  /// ([heard(waiting:)]).
  private func heard(state: NWListener.State) {
    switch state {
    case .failed: answer(false)
    case .waiting(let error): heard(waiting: error)
    default: break
    }
  }

  /// Answers from the state the look is in, as from the service's. The
  /// look answers allowed itself once it finds the service.
  private func heard(state: NWBrowser.State) {
    switch state {
    case .failed: answer(false)
    case .waiting(let error): heard(waiting: error)
    default: break
    }
  }

  /// Refused once iOS refuses the service or the look
  /// (`kDNSServiceErr_PolicyDenied`); else allowed while either waits for a
  /// network, as with no Wi-Fi, where iOS has nothing to ask on, so that
  /// the reach goes on and says what it finds rather than wait for ever.
  private func heard(waiting error: NWError) {
    if case .dns(DNSServiceErrorType(kDNSServiceErr_PolicyDenied)) = error {
      answer(false)
    } else {
      answer(true)
    }
  }

  /// Ends the look, and answers every ask that waited on it.
  private func answer(_ allowed: Bool) {
    guard !waiting.isEmpty else { return }
    listener?.cancel()
    browser?.cancel()
    listener = nil
    browser = nil
    let answered = waiting
    waiting = []
    DispatchQueue.main.async {
      for result in answered { result(allowed) }
    }
  }
}
