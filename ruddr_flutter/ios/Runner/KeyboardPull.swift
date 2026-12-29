import Flutter
import UIKit

/// Lets UIKit move the real keyboard as a thread is pulled into it. The
/// Flutter view keeps the touches for scrolling, selection and controls.
final class KeyboardPull: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private weak var registrar: FlutterPluginRegistrar?
  private var scroll: KeyboardScroll?
  private var frames: CADisplayLink?
  private var firstHeight: CGFloat = 0
  private var lastHeight: CGFloat = 0
  private var finishing = false

  init(channel: FlutterMethodChannel, registrar: FlutterPluginRegistrar) {
    self.channel = channel
    self.registrar = registrar
    super.init()
    NotificationCenter.default.addObserver(
      self, selector: #selector(keyboardSettled(_:)),
      name: UIResponder.keyboardDidChangeFrameNotification, object: nil)
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "ruddr/keyboard_pull", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(KeyboardPull(channel: channel, registrar: registrar), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "prepare":
      prepare()
    case "arm":
      prepare()
      if let limit = call.arguments as? Double {
        scroll?.resetOffset()
        scroll?.armedUntil = CACurrentMediaTime() + limit
      }
    case "disarm":
      scroll?.armedUntil = nil
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(nil)
  }

  private func prepare() {
    guard scroll == nil, let view = flutterView else { return }
    let scroll = KeyboardScroll(frame: view.bounds)
    scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    scroll.keyboardDismissMode = .interactive
    scroll.alwaysBounceVertical = true
    scroll.scrollsToTop = false
    scroll.contentInsetAdjustmentBehavior = .never
    scroll.isUserInteractionEnabled = false
    view.insertSubview(scroll, at: 0)
    let pan = scroll.panGestureRecognizer
    pan.maximumNumberOfTouches = 1
    pan.delaysTouchesBegan = false
    pan.delaysTouchesEnded = false
    pan.cancelsTouchesInView = false
    pan.addTarget(self, action: #selector(pulled(_:)))
    view.addGestureRecognizer(pan)
    _ = view.keyboardLayoutGuide
    view.layoutIfNeeded()
    self.scroll = scroll
  }

  private var flutterView: UIView? {
    if let view = registrar?.viewController?.viewIfLoaded { return view }
    return UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .compactMap { $0.keyWindow?.rootViewController as? FlutterViewController }
      .first?.viewIfLoaded
  }

  private var height: CGFloat {
    guard let view = scroll?.superview else { return 0 }
    let frame = view.keyboardLayoutGuide.layoutFrame
    let inset = view.bounds.maxY - frame.minY
    return inset <= view.safeAreaInsets.bottom ? 0 : inset
  }

  @objc private func pulled(_ pan: UIPanGestureRecognizer) {
    switch pan.state {
    case .began:
      frames?.invalidate()
      firstHeight = height
      lastHeight = firstHeight
      finishing = false
      let frames = CADisplayLink(target: self, selector: #selector(drawFrame))
      frames.add(to: .main, forMode: .common)
      self.frames = frames
    case .ended, .cancelled, .failed:
      finishing = true
      if lastHeight == firstHeight { stop() }
    default:
      break
    }
  }

  @objc private func drawFrame() {
    let now = height
    if now != lastHeight {
      lastHeight = now
      channel.invokeMethod("height", arguments: Double(now))
    }
    if finishing && (now == firstHeight || now == 0) { stop() }
  }

  @objc private func keyboardSettled(_ notification: Notification) {
    if finishing { stop() }
  }

  private func stop() {
    frames?.invalidate()
    frames = nil
    finishing = false
    channel.invokeMethod("settled", arguments: height == 0)
  }

  func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    frames?.invalidate()
    if let scroll {
      scroll.superview?.removeGestureRecognizer(scroll.panGestureRecognizer)
      scroll.removeFromSuperview()
    }
    NotificationCenter.default.removeObserver(self)
  }
}

private final class KeyboardScroll: UIScrollView {
  /// The touch that went down in a Flutter thread above a raised keyboard.
  var armedUntil: CFTimeInterval?

  override func layoutSubviews() {
    super.layoutSubviews()
    let needed = bounds.height * 3
    if contentSize.height != needed {
      contentSize.height = needed
      resetOffset()
    }
  }

  func resetOffset() {
    contentOffset = CGPoint(x: 0, y: bounds.height)
  }

  override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
    guard recognizer === panGestureRecognizer, let host = recognizer.view else {
      return super.gestureRecognizerShouldBegin(recognizer)
    }
    guard let armedUntil, CACurrentMediaTime() < armedUntil else { return false }
    let velocity = panGestureRecognizer.velocity(in: host)
    return velocity.y > abs(velocity.x)
  }
}
