#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <winrt/base.h>

#include <cstdlib>
#include <functional>
#include <optional>
#include <utility>
#include <variant>

#include "call_notifications.h"
#include "flutter/generated_plugin_registrant.h"
#include "network_marks.h"

namespace {

// The message that says an answer of Windows' came, a number of the system's
// that no other window's message has.
UINT AnswerMessage() {
  static const UINT message =
      ::RegisterWindowMessageW(L"Ruddr.WindowsAsks.Answer");
  return message;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  asks_ = std::make_unique<WindowsAsks>(
      [](const std::function<void()>& work) {
        winrt::init_apartment();
        work();
        winrt::uninit_apartment();
      },
      [window = GetHandle()] {
        ::PostMessageW(window, AnswerMessage(), 0, 0);
      });
  network_marks_ = NetworkMarksChannel(
      flutter_controller_->engine()->messenger(), asks_.get());
  call_notifications_ = CallNotificationsChannel(
      flutter_controller_->engine()->messenger(), asks_.get());
  window_place_ =
      WindowPlaceChannel(flutter_controller_->engine()->messenger(), this);
  closed_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "ruddr/closed",
          &flutter::StandardMethodCodec::GetInstance());
  closed_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleClosed(call, *result); });
  clock_icon_ = std::make_unique<ClockIcon>(
      flutter_controller_->engine()->messenger(), GetHandle(), asks_.get());
  system_motion_ = std::make_unique<SystemMotion>(
      flutter_controller_->engine()->messenger());
  system_hours_ = std::make_unique<SystemHours>(
      flutter_controller_->engine()->messenger());
  stay_awake_ = std::make_unique<StayAwake>(
      flutter_controller_->engine()->messenger(), GetHandle());
  copied_picture_ =
      CopiedPictureChannel(flutter_controller_->engine()->messenger());
  store_updates_ = std::make_unique<StoreUpdates>(
      flutter_controller_->engine()->messenger(), GetHandle());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // The window stays hidden until the app has put it where it opens, inside
  // its screen's work area, and shows it, maximized when it was left so, once
  // its first frame is drawn (DesktopFrame in lib/src/shell/window_frame.dart).

  return true;
}

void FlutterWindow::OnDestroy() {
  store_updates_ = nullptr;
  copied_picture_ = nullptr;
  stay_awake_ = nullptr;
  system_hours_ = nullptr;
  system_motion_ = nullptr;
  clock_icon_ = nullptr;
  closed_channel_ = nullptr;
  window_place_ = nullptr;
  call_notifications_ = nullptr;
  network_marks_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }
  asks_ = nullptr;

  Win32Window::OnDestroy();
}

AskedWindow FlutterWindow::Asked() {
  return {
      [this] { return closed_.ends(); },
      [this] { return closed_.Opens(); },
      [this] { return ::IsIconic(GetHandle()) != FALSE; },
      [this] { ::ShowWindow(GetHandle(), SW_RESTORE); },
      [this] { Unhide(); },
      // With one of Windows' own dialogs open over it, that one has the keys.
      [this] { ::SetForegroundWindow(::GetLastActivePopup(GetHandle())); },
      [this] {
        // Windows leaves the icon of a program that ends so.
        if (clock_icon_) clock_icon_->TakeAtEnd();
        ::TerminateProcess(::GetCurrentProcess(), EXIT_SUCCESS);
      },
  };
}

void FlutterWindow::Unhide() {
  ::ShowWindow(GetHandle(),
               std::exchange(opens_maximized_, false) ? SW_SHOWMAXIMIZED
                                                      : SW_SHOW);
}

void FlutterWindow::HandleClosed(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    flutter::MethodResult<flutter::EncodableValue>& result) {
  const auto* yes = std::get_if<bool>(call.arguments());
  if (call.method_name() == "goesOn") {
    closed_.GoesOn(yes != nullptr && *yes);
    result.Success();
  } else if (call.method_name() == "drawn") {
    const bool opened = closed_.Drawn();
    if (!opened) {
      opens_maximized_ = yes != nullptr && *yes;
      // As Windows says of a window it hides: Flutter draws nothing from then
      // on, where one that never showed counts as shown.
      ::SendMessageW(GetHandle(), WM_SHOWWINDOW, FALSE, 0);
    }
    result.Success(flutter::EncodableValue(opened));
  } else if (call.method_name() == "open") {
    Answers(Ask::kForward, Asked());
    result.Success();
  } else if (call.method_name() == "closed") {
    result.Success(
        flutter::EncodableValue(::IsWindowVisible(GetHandle()) == FALSE));
  } else {
    result.NotImplemented();
  }
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == AnswerMessage()) {
    if (asks_) asks_->GiveAnswers();
    return 0;
  }

  if (message == WM_CLOSE) {
    if (closed_.Hides(::IsWindowVisible(hwnd) != FALSE)) {
      ::ShowWindow(hwnd, SW_HIDE);
      return 0;
    }
    // Its icon goes by its own window, which goes before this one does: after
    // that, the taskbar may leave it there.
    if (clock_icon_) clock_icon_->TakeAtEnd();
    // Flutter takes the first for itself: the app keeps the window's place,
    // then closes it by another (DesktopFrame.didRequestAppExit).
  } else if (message == WM_QUERYENDSESSION) {
    closed_.SystemEnds(true);
  } else if (message == WM_ENDSESSION) {
    closed_.SystemEnds(wparam != FALSE);
    // Windows leaves the icon of a program it ends for an update; as you sign
    // out it goes with the taskbar, which nothing waits for here.
    if (wparam != FALSE && (lparam & ENDSESSION_CLOSEAPP) != 0 &&
        clock_icon_) {
      clock_icon_->TakeAtEnd();
    }
  } else if (message == WM_WINDOWPOSCHANGED &&
             (reinterpret_cast<const WINDOWPOS*>(lparam)->flags &
              (SWP_SHOWWINDOW | SWP_HIDEWINDOW)) != 0) {
    // Windows says so here each time. By WM_SHOWWINDOW, which window_manager
    // goes by, it doesn't for a hidden window that opens maximized, nor for
    // one that opens restored from minimized (A664).
    const bool visible = ::IsWindowVisible(hwnd) != FALSE;
    if (closed_.Tells(visible) && closed_channel_) {
      closed_channel_->InvokeMethod(
          "closed", std::make_unique<flutter::EncodableValue>(!visible));
    }
  } else if (message == ClockIcon::TaskbarStarted() && clock_icon_) {
    clock_icon_->PutBack();
  }

  if (system_motion_) system_motion_->Hear(message);
  if (system_hours_) system_hours_->Hear(message);
  if (stay_awake_) stay_awake_->Hear(message, wparam);

  if (store_updates_ && store_updates_->HandleMessage(message, wparam)) {
    return 0;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
