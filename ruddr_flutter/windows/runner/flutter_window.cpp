#include "flutter_window.h"

#include <winrt/base.h>

#include <cstdlib>
#include <functional>
#include <optional>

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
      [this] { return closes_; },
      [this] { return shown_; },
      [this] { return ::IsIconic(GetHandle()) != FALSE; },
      [this] { ::ShowWindow(GetHandle(), SW_RESTORE); },
      [this] { ::ShowWindow(GetHandle(), SW_SHOW); },
      // With one of Windows' own dialogs open over it, that one has the keys.
      [this] { ::SetForegroundWindow(::GetLastActivePopup(GetHandle())); },
      [] { ::TerminateProcess(::GetCurrentProcess(), EXIT_SUCCESS); },
  };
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
    // Flutter takes the first for itself: the app keeps the window's place,
    // then closes it by another (DesktopFrame.didRequestAppExit).
    closes_ = true;
  } else if (message == WM_WINDOWPOSCHANGED &&
             (reinterpret_cast<const WINDOWPOS*>(lparam)->flags &
              SWP_SHOWWINDOW) != 0) {
    shown_ = true;
  }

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
