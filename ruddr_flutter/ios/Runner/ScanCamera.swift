import AVFoundation
import Flutter

/// Tells Scan about the capture session that mobile_scanner opened.
final class ScanCamera: NSObject, FlutterStreamHandler {
  private var observers: [NSObjectProtocol] = []
  private var busy = false

  static func register(with registrar: FlutterPluginRegistrar) {
    FlutterEventChannel(name: "ruddr/scan_camera_state", binaryMessenger: registrar.messenger())
      .setStreamHandler(ScanCamera())
    FlutterMethodChannel(name: "ruddr/scan_camera", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "access" else {
          result(FlutterMethodNotImplemented)
          return
        }
        if AVCaptureDevice.default(for: .video) == nil {
          result("missing")
        } else {
          result(AVCaptureDevice.authorizationStatus(for: .video) == .authorized
            ? "allowed" : "denied")
        }
      }
  }

  func onListen(
    withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    removeObservers()
    observe(AVCaptureSession.wasInterruptedNotification) { [weak self] note in
      let reason = note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? NSNumber
      self?.busy = reason?.intValue ==
        AVCaptureSession.InterruptionReason.videoDeviceInUseByAnotherClient.rawValue
      events(self?.busy == true ? "busy" : "waiting")
    }
    observe(AVCaptureSession.interruptionEndedNotification) { [weak self] note in
      self?.busy = false
      if let session = note.object as? AVCaptureSession, session.isRunning {
        events("ready")
      } else {
        events("waiting")
      }
    }
    observe(AVCaptureSession.didStartRunningNotification) { [weak self] _ in
      if self?.busy == false { events("ready") }
    }
    observe(AVCaptureSession.didStopRunningNotification) { [weak self] _ in
      if self?.busy == false { events("waiting") }
    }
    return nil
  }

  private func observe(
    _ name: Notification.Name, receive: @escaping (Notification) -> Void
  ) {
    observers.append(NotificationCenter.default.addObserver(
      forName: name, object: nil, queue: .main
    ) { note in
      // Scan is the only in-app video capture with a video data output.
      guard let session = note.object as? AVCaptureSession,
            session.outputs.contains(where: { $0 is AVCaptureVideoDataOutput })
      else { return }
      receive(note)
    })
  }

  private func removeObservers() {
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    observers.removeAll()
    busy = false
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    removeObservers()
    return nil
  }

  deinit { removeObservers() }
}
