#include "window_place.h"

#include <flutter/standard_method_codec.h>
#include <flutter_windows.h>
#include <windows.h>

#include <optional>
#include <string>

#include "utils.h"

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

EncodableValue EdgesOf(const RECT& rect) {
  return EncodableValue(EncodableList{
      EncodableValue(static_cast<int32_t>(rect.left)),
      EncodableValue(static_cast<int32_t>(rect.top)),
      EncodableValue(static_cast<int32_t>(rect.right)),
      EncodableValue(static_cast<int32_t>(rect.bottom)),
  });
}

MONITORINFOEXW InfoOf(HMONITOR monitor) {
  MONITORINFOEXW info{};
  info.cbSize = sizeof(info);
  ::GetMonitorInfoW(monitor, &info);
  return info;
}

// What Windows calls the screen itself, by its model and the port it's on,
// where `\\.\DISPLAY1` is whichever came first; empty for one it has no
// device for, as a remote session's.
std::string IdOf(const MONITORINFOEXW& info) {
  DISPLAY_DEVICEW device{};
  device.cb = sizeof(device);
  for (DWORD at = 0; ::EnumDisplayDevicesW(info.szDevice, at, &device,
                                           EDD_GET_DEVICE_INTERFACE_NAME);
       ++at) {
    if (device.StateFlags & DISPLAY_DEVICE_ACTIVE) {
      return Utf8FromUtf16(device.DeviceID);
    }
  }
  return "";
}

EncodableMap ScreenOf(HMONITOR monitor, const MONITORINFOEXW& info) {
  return EncodableMap{
      {EncodableValue("id"), EncodableValue(IdOf(info))},
      {EncodableValue("x"),
       EncodableValue(static_cast<int32_t>(info.rcMonitor.left))},
      {EncodableValue("y"),
       EncodableValue(static_cast<int32_t>(info.rcMonitor.top))},
      {EncodableValue("scale"),
       EncodableValue(FlutterDesktopGetDpiForMonitor(monitor) / 96.0)},
  };
}

// The room a window has on a screen: its work area, and past its left, its
// right and its bottom the edge every window has there that Windows draws
// nothing of, which one snapped to a side holds out of sight.
RECT RoomOf(HMONITOR monitor, const MONITORINFOEXW& info) {
  const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  const int edge = ::GetSystemMetricsForDpi(SM_CXSIZEFRAME, dpi) +
                   ::GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
  RECT room = info.rcWork;
  room.left -= edge;
  room.right += edge;
  room.bottom += edge;
  return room;
}

BOOL CALLBACK AddScreen(HMONITOR monitor, HDC, LPRECT, LPARAM screens) {
  const MONITORINFOEXW info = InfoOf(monitor);
  EncodableMap screen = ScreenOf(monitor, info);
  screen[EncodableValue("room")] = EdgesOf(RoomOf(monitor, info));
  screen[EncodableValue("primary")] =
      EncodableValue((info.dwFlags & MONITORINFOF_PRIMARY) != 0);
  reinterpret_cast<EncodableList*>(screens)->emplace_back(std::move(screen));
  return TRUE;
}

// Where [window] stands, or where it restores to while it's maximized.
std::optional<RECT> PlaceOf(HWND window) {
  WINDOWPLACEMENT placement{};
  placement.length = sizeof(placement);
  if (!::GetWindowPlacement(window, &placement)) return std::nullopt;
  if (placement.showCmd != SW_SHOWMAXIMIZED) {
    RECT place{};
    if (!::GetWindowRect(window, &place)) return std::nullopt;
    return place;
  }
  // Windows counts this one from its screen's work area, not its corner.
  RECT place = placement.rcNormalPosition;
  const MONITORINFOEXW info =
      InfoOf(::MonitorFromRect(&place, MONITOR_DEFAULTTONEAREST));
  ::OffsetRect(&place, info.rcWork.left - info.rcMonitor.left,
               info.rcWork.top - info.rcMonitor.top);
  return place;
}

// The edges in [arguments], as EdgesOf writes them.
std::optional<RECT> EdgesIn(const EncodableValue* arguments) {
  const auto* edges = std::get_if<EncodableList>(arguments);
  if (edges == nullptr || edges->size() != 4) return std::nullopt;
  return RECT{static_cast<LONG>((*edges)[0].LongValue()),
              static_cast<LONG>((*edges)[1].LongValue()),
              static_cast<LONG>((*edges)[2].LongValue()),
              static_cast<LONG>((*edges)[3].LongValue())};
}

}  // namespace

std::unique_ptr<flutter::MethodChannel<EncodableValue>> WindowPlaceChannel(
    flutter::BinaryMessenger* messenger, Win32Window* window) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "ruddr/place", &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [window](const flutter::MethodCall<EncodableValue>& call,
               std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        if (call.method_name() == "screens") {
          EncodableList screens;
          ::EnumDisplayMonitors(nullptr, nullptr, AddScreen,
                                reinterpret_cast<LPARAM>(&screens));
          result->Success(EncodableValue(std::move(screens)));
        } else if (call.method_name() == "put") {
          const auto place = EdgesIn(call.arguments());
          if (!place) {
            result->Error("place", "It takes four edges.");
            return;
          }
          window->PutAt(*place);
          result->Success();
        } else if (call.method_name() == "stands") {
          const auto place = PlaceOf(window->GetHandle());
          if (!place) {
            result->Error("windows", "Windows doesn't say where it stands.");
            return;
          }
          const HMONITOR monitor = ::MonitorFromWindow(
              window->GetHandle(), MONITOR_DEFAULTTONEAREST);
          result->Success(EncodableValue(EncodableMap{
              {EncodableValue("place"), EdgesOf(*place)},
              {EncodableValue("screen"),
               EncodableValue(ScreenOf(monitor, InfoOf(monitor)))},
          }));
        } else {
          result->NotImplemented();
        }
      });
  return channel;
}
