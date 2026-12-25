#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>

#include "one_ruddr.h"
#include "store_updates.h"
#include "win32_window.h"
#include "window_place.h"
#include "windows_asks.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

  // This window, as a start of Ruddr after this one asks it.
  AskedWindow Asked();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // What the channels below ask of Windows, off this window's thread
  // (windows_asks.h). It outlives the engine, whose calls reach it.
  std::unique_ptr<WindowsAsks> asks_;

  // Whether it's on its way to close, and whether it has shown yet.
  bool closes_ = false;
  bool shown_ = false;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // How Windows marks the networks this PC is on (network_marks.h).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      network_marks_;

  // The calls' Windows notifications (call_notifications.h).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      call_notifications_;

  // The screens and the window's place on them (window_place.h).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      window_place_;

  // The Microsoft Store, for the app's next version (store_updates.h).
  std::unique_ptr<StoreUpdates> store_updates_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
