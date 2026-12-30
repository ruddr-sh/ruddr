#include "system_hours.h"

#include <flutter/standard_method_codec.h>

#include <cwchar>
#include <memory>

namespace {

// The hour is `H` or `HH` in a format of 24 hours, and `h` or `hh` in one of
// 12, whatever its language. 24 hours stay where Windows can't say.
bool TwentyFour() {
  wchar_t format[80];
  return ::GetLocaleInfoEx(LOCALE_NAME_USER_DEFAULT, LOCALE_SSHORTTIME, format,
                           ARRAYSIZE(format)) == 0 ||
         std::wcschr(format, L'H') != nullptr;
}

}  // namespace

SystemHours::SystemHours(flutter::BinaryMessenger* messenger)
    : channel_(messenger, "ruddr/hours",
               &flutter::StandardMethodCodec::GetInstance()),
      twenty_four_(TwentyFour()) {
  channel_.SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "twentyFour") {
          twenty_four_ = TwentyFour();
          result->Success(flutter::EncodableValue(twenty_four_));
        } else {
          result->NotImplemented();
        }
      });
}

void SystemHours::Hear(UINT message) {
  if (message != WM_SETTINGCHANGE || TwentyFour() == twenty_four_) return;
  twenty_four_ = !twenty_four_;
  channel_.InvokeMethod(
      "twentyFour", std::make_unique<flutter::EncodableValue>(twenty_four_));
}
