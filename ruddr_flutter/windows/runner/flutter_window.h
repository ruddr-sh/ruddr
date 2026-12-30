#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>

#include "clock_icon.h"
#include "closed_window.h"
#include "copied_picture.h"
#include "one_ruddr.h"
#include "stay_awake.h"
#include "store_updates.h"
#include "system_hours.h"
#include "system_motion.h"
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

  // The app's `ruddr/closed` (window_system.dart's ClosedWindow): `goesOn`,
  // `drawn`, `open` and `closed`, which it's told by too.
  void HandleClosed(const flutter::MethodCall<flutter::EncodableValue>& call,
                    flutter::MethodResult<flutter::EncodableValue>& result);

  // Shows it, where it was hidden.
  void Unhide();

  // What closing it does, and whether it's on its way to end.
  ClosedWindow closed_;

  // Whether it opens maximized, as one whose app started with it closed.
  bool opens_maximized_ = false;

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

  // What closing the window does, by the app.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      closed_channel_;

  // Its icon by the clock, while it's closed (clock_icon.h).
  std::unique_ptr<ClockIcon> clock_icon_;

  // Whether Windows asks for less motion (system_motion.h).
  std::unique_ptr<SystemMotion> system_motion_;

  // How Windows writes the time of day (system_hours.h).
  std::unique_ptr<SystemHours> system_hours_;

  // The computer held awake while your agents work (stay_awake.h).
  std::unique_ptr<StayAwake> stay_awake_;

  // Whether you copied a picture (copied_picture.h).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      copied_picture_;

  // The Microsoft Store, for the app's next version (store_updates.h).
  std::unique_ptr<StoreUpdates> store_updates_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
