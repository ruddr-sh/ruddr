#include "clock_icon.h"

#include <flutter/standard_method_codec.h>
#include <shellapi.h>
#include <windowsx.h>

#include <utility>
#include <variant>

#include "resource.h"

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

constexpr wchar_t kClass[] = L"Ruddr.ClockIcon";

// The message the taskbar tells the icon's window what you did with.
constexpr UINT kIcon = WM_APP + 1;

// The menu's rows.
constexpr UINT kOpen = 1;
constexpr UINT kPause = 2;
constexpr UINT kQuit = 3;

std::wstring RowOf(const EncodableMap& rows, const char* name) {
  const auto found = rows.find(EncodableValue(name));
  if (found == rows.end()) return L"";
  const auto* words = std::get_if<std::string>(&found->second);
  if (words == nullptr || words->empty()) return L"";
  const int size = static_cast<int>(words->size());
  std::wstring wide(::MultiByteToWideChar(CP_UTF8, 0, words->data(), size,
                                          nullptr, 0),
                    L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, words->data(), size, wide.data(),
                        static_cast<int>(wide.size()));
  return wide;
}

NOTIFYICONDATAW IconOf(HWND window) {
  NOTIFYICONDATAW icon{};
  icon.cbSize = sizeof(icon);
  icon.hWnd = window;
  icon.uID = 1;
  return icon;
}

void TakeOut(HWND window) {
  NOTIFYICONDATAW icon = IconOf(window);
  ::Shell_NotifyIconW(NIM_DELETE, &icon);
}

}  // namespace

template <typename Ask>
void ClockIcon::Later(Ask ask) {
  asks_->Run([ask = std::move(ask)]() -> WindowsAsks::Answer {
    ask();
    return [] {};
  });
}

ClockIcon::ClockIcon(flutter::BinaryMessenger* messenger, HWND window,
                     WindowsAsks* asks)
    : channel_(messenger, "ruddr/clock",
               &flutter::StandardMethodCodec::GetInstance()),
      asks_(asks) {
  const HINSTANCE instance = ::GetModuleHandleW(nullptr);
  WNDCLASSW window_class{};
  window_class.lpfnWndProc = WndProc;
  window_class.hInstance = instance;
  window_class.lpszClassName = kClass;
  ::RegisterClassW(&window_class);
  // The app's window owns it: Flutter asks the app before it ends only as the
  // last window with no owner closes.
  window_ = ::CreateWindowExW(WS_EX_TOOLWINDOW, kClass, L"", WS_POPUP, 0, 0, 0,
                              0, window, nullptr, instance, nullptr);
  if (window_ != nullptr) {
    ::SetWindowLongPtrW(window_, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(this));
  }
  const UINT dpi = ::GetDpiForSystem();
  icon_ = static_cast<HICON>(::LoadImageW(
      instance, MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON,
      ::GetSystemMetricsForDpi(SM_CXSMICON, dpi),
      ::GetSystemMetricsForDpi(SM_CYSMICON, dpi), LR_DEFAULTCOLOR));
  channel_.SetMethodCallHandler(
      [this](const flutter::MethodCall<EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        Handle(call, *result);
      });
}

ClockIcon::~ClockIcon() {
  channel_.SetMethodCallHandler(nullptr);
  Take();
  Later([icon = icon_] {
    if (icon != nullptr) ::DestroyIcon(icon);
  });
  if (window_ != nullptr) ::DestroyWindow(window_);
}

void ClockIcon::Handle(const flutter::MethodCall<EncodableValue>& call,
                       flutter::MethodResult<EncodableValue>& result) {
  if (call.method_name() == "put") {
    const auto* rows = std::get_if<EncodableMap>(call.arguments());
    if (rows == nullptr) {
      result.Error("clock", "It takes the menu's rows.");
      return;
    }
    open_ = RowOf(*rows, "open");
    pause_ = RowOf(*rows, "pause");
    quit_ = RowOf(*rows, "quit");
    if (!there_) Put();
    there_ = true;
    result.Success();
  } else if (call.method_name() == "take") {
    Take();
    result.Success();
  } else {
    result.NotImplemented();
  }
}

void ClockIcon::Put() {
  NOTIFYICONDATAW icon = IconOf(window_);
  icon.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP;
  icon.uCallbackMessage = kIcon;
  icon.hIcon = icon_;
  ::lstrcpynW(icon.szTip, L"Ruddr", ARRAYSIZE(icon.szTip));
  icon.uVersion = NOTIFYICON_VERSION_4;
  // One the taskbar can't take now, as it starts, is put back as it says it
  // has.
  Later([icon] {
    NOTIFYICONDATAW asked = icon;
    ::Shell_NotifyIconW(NIM_ADD, &asked);
    ::Shell_NotifyIconW(NIM_SETVERSION, &asked);
  });
}

void ClockIcon::Take() {
  if (!there_) return;
  there_ = false;
  Later([window = window_] { TakeOut(window); });
}

void ClockIcon::TakeAtEnd() {
  if (std::exchange(there_, false)) TakeOut(window_);
}

UINT ClockIcon::TaskbarStarted() {
  static const UINT message = ::RegisterWindowMessageW(L"TaskbarCreated");
  return message;
}

void ClockIcon::PutBack() {
  if (there_) Put();
}

void ClockIcon::OpenMenu(POINT at) {
  const HMENU menu = ::CreatePopupMenu();
  if (menu == nullptr) return;
  ::AppendMenuW(menu, MF_STRING, kOpen, open_.c_str());
  ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  ::AppendMenuW(menu, MF_STRING, kPause, pause_.c_str());
  ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  ::AppendMenuW(menu, MF_STRING, kQuit, quit_.c_str());
  // What a click on the icon does, in bold.
  ::SetMenuDefaultItem(menu, kOpen, FALSE);
  // In front, so that a click anywhere else closes the menu.
  ::SetForegroundWindow(window_);
  const UINT side = ::GetSystemMetrics(SM_MENUDROPALIGNMENT) != 0
                        ? TPM_RIGHTALIGN
                        : TPM_LEFTALIGN;
  const int picked = ::TrackPopupMenuEx(
      menu, side | TPM_BOTTOMALIGN | TPM_RIGHTBUTTON | TPM_RETURNCMD |
                TPM_NONOTIFY,
      at.x, at.y, window_, nullptr);
  ::DestroyMenu(menu);
  switch (picked) {
    case kOpen:
      return Pick("open");
    case kPause:
      return Pick("pause");
    case kQuit:
      return Pick("quit");
    default:
      // The keys go back to the taskbar, where they opened it from.
      Later([window = window_] {
        NOTIFYICONDATAW icon = IconOf(window);
        ::Shell_NotifyIconW(NIM_SETFOCUS, &icon);
      });
  }
}

void ClockIcon::Pick(const char* what) {
  channel_.InvokeMethod("picked", std::make_unique<EncodableValue>(what));
}

LRESULT CALLBACK ClockIcon::WndProc(HWND window, UINT message, WPARAM wparam,
                                    LPARAM lparam) noexcept {
  auto* that =
      reinterpret_cast<ClockIcon*>(::GetWindowLongPtrW(window, GWLP_USERDATA));
  if (message == kIcon && that != nullptr) {
    switch (LOWORD(lparam)) {
      case NIN_SELECT:
      case NIN_KEYSELECT:
        that->Pick("open");
        break;
      case WM_CONTEXTMENU:
        that->OpenMenu({GET_X_LPARAM(wparam), GET_Y_LPARAM(wparam)});
        break;
    }
    return 0;
  }
  return ::DefWindowProcW(window, message, wparam, lparam);
}
