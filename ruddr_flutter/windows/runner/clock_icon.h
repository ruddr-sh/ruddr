#ifndef RUNNER_CLOCK_ICON_H_
#define RUNNER_CLOCK_ICON_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <string>

#include "windows_asks.h"

// Ruddr's icon by the clock, in the corner of the taskbar, where it waits with
// its window closed (platform.md, *With its window closed*; clock_icon.dart).
// On `ruddr/clock`, `put` puts it there with its menu's rows, `open`, `pause`
// and `quit`, or changes them, and `take` takes it away; and `picked` tells
// the app the one you picked. A click on the icon, or Enter, picks `open`.
class ClockIcon {
 public:
  // [window] is the app's. The taskbar is asked by [asks], which outlives the
  // icon: a call to it waits on another program, Explorer.
  ClockIcon(flutter::BinaryMessenger* messenger, HWND window,
            WindowsAsks* asks);
  ~ClockIcon();

  ClockIcon(const ClockIcon&) = delete;
  ClockIcon& operator=(const ClockIcon&) = delete;

  // Takes the icon away at once, where it's there, as Ruddr ends with nothing
  // left to run its asks.
  void TakeAtEnd();

  // Puts it back in a taskbar that started again, which tells the app's window
  // so by this message.
  static UINT TaskbarStarted();
  void PutBack();

 private:
  static LRESULT CALLBACK WndProc(HWND window, UINT message, WPARAM wparam,
                                  LPARAM lparam) noexcept;

  void Handle(const flutter::MethodCall<flutter::EncodableValue>& call,
              flutter::MethodResult<flutter::EncodableValue>& result);
  void Put();
  void Take();

  // Has [ask] run once those before it ended.
  template <typename Ask>
  void Later(Ask ask);

  void OpenMenu(POINT at);
  void Pick(const char* what);

  flutter::MethodChannel<flutter::EncodableValue> channel_;
  WindowsAsks* const asks_;

  // A window of its own that nobody sees, which hears the icon's clicks and
  // has its menu: the app's would come to the front with that menu, and count
  // as the one you're at.
  HWND window_ = nullptr;
  HICON icon_ = nullptr;

  bool there_ = false;
  std::wstring open_, pause_, quit_;
};

#endif  // RUNNER_CLOCK_ICON_H_
