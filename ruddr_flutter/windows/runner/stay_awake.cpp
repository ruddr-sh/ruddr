#include "stay_awake.h"

#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>

#include <chrono>
#include <memory>
#include <variant>

namespace {

// Why, as `powercfg /requests` says it.
constexpr wchar_t kReason[] = L"Ruddr: agents at work";

// Windows gives a program about two seconds as the computer goes to sleep
// (PBT_APMSUSPEND), all of them together.
constexpr std::chrono::milliseconds kWaits{1800};

// The messages that hand the app's window what Windows said on its own thread,
// numbers of the system's that no other window's message has.
UINT SleepsMessage() {
  static const UINT message = ::RegisterWindowMessageW(L"Ruddr.Awake.Sleeps");
  return message;
}

UINT WakesMessage() {
  static const UINT message = ::RegisterWindowMessageW(L"Ruddr.Awake.Wakes");
  return message;
}

// Whether the computer runs on its battery, or on one that feeds it as the
// power is out. Not where Windows can't say.
bool OnBattery() {
  SYSTEM_POWER_STATUS status{};
  return ::GetSystemPowerStatus(&status) && status.ACLineStatus == 0;
}

}  // namespace

StayAwake::StayAwake(flutter::BinaryMessenger* messenger, HWND window)
    : channel_(messenger, "ruddr/awake",
               &flutter::StandardMethodCodec::GetInstance()),
      window_(window),
      on_battery_(OnBattery()),
      told_{&StayAwake::Told, this} {
  channel_.SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { Handle(call, *result); });
  // Told so, and not by its window's messages, a program hears of a laptop's
  // Modern Standby too, which otherwise stops it with no word.
  if (::PowerRegisterSuspendResumeNotification(
          DEVICE_NOTIFY_CALLBACK, &told_, &sleeps_) != ERROR_SUCCESS) {
    sleeps_ = nullptr;
  }
}

StayAwake::~StayAwake() {
  wait_.Ends();
  if (sleeps_ != nullptr) {
    ::PowerUnregisterSuspendResumeNotification(sleeps_);
  }
  Hold(false);
}

ULONG CALLBACK StayAwake::Told(PVOID that, ULONG type, PVOID /*setting*/) {
  auto* self = static_cast<StayAwake*>(that);
  if (type == PBT_APMSUSPEND) {
    self->wait_.Sleeps(
        [self](unsigned int sleep) {
          ::PostMessageW(self->window_, SleepsMessage(), sleep, 0);
        },
        kWaits);
  } else if ((type == PBT_APMRESUMEAUTOMATIC ||
              type == PBT_APMRESUMESUSPEND) &&
             self->wait_.Wakes()) {
    ::PostMessageW(self->window_, WakesMessage(), 0, 0);
  }
  return ERROR_SUCCESS;
}

void StayAwake::Hear(UINT message, WPARAM wparam) {
  if (message == SleepsMessage()) {
    TellSleeps(static_cast<unsigned int>(wparam));
  } else if (message == WakesMessage()) {
    // Unplugged as it slept, it may never be told of it.
    on_battery_ = OnBattery();
    channel_.InvokeMethod(
        "wakes", std::make_unique<flutter::EncodableValue>(on_battery_));
  } else if (message == WM_POWERBROADCAST &&
             wparam == PBT_APMPOWERSTATUSCHANGE) {
    if (OnBattery() == on_battery_) return;
    on_battery_ = !on_battery_;
    channel_.InvokeMethod(
        "onBattery", std::make_unique<flutter::EncodableValue>(on_battery_));
  }
}

void StayAwake::TellSleeps(unsigned int sleep) {
  const auto done = [this, sleep] { wait_.Done(sleep); };
  channel_.InvokeMethod(
      "sleeps", nullptr,
      std::make_unique<flutter::MethodResultFunctions<flutter::EncodableValue>>(
          [done](const flutter::EncodableValue*) { done(); },
          [done](const std::string&, const std::string&,
                 const flutter::EncodableValue*) { done(); },
          done));
}

void StayAwake::Handle(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    flutter::MethodResult<flutter::EncodableValue>& result) {
  if (call.method_name() == "hold") {
    const auto* holds = std::get_if<bool>(call.arguments());
    result.Success(
        flutter::EncodableValue(Hold(holds != nullptr && *holds)));
  } else if (call.method_name() == "onBattery") {
    on_battery_ = OnBattery();
    result.Success(flutter::EncodableValue(on_battery_));
  } else {
    result.NotImplemented();
  }
}

bool StayAwake::Hold(bool holds) {
  if (request_ != INVALID_HANDLE_VALUE) {
    // Closing it ends what it asked, too.
    ::PowerClearRequest(request_, PowerRequestSystemRequired);
    ::CloseHandle(request_);
    request_ = INVALID_HANDLE_VALUE;
  }
  if (!holds) return false;
  REASON_CONTEXT why{};
  why.Version = POWER_REQUEST_CONTEXT_VERSION;
  why.Flags = POWER_REQUEST_CONTEXT_SIMPLE_STRING;
  why.Reason.SimpleReasonString = const_cast<LPWSTR>(kReason);
  request_ = ::PowerCreateRequest(&why);
  if (request_ == INVALID_HANDLE_VALUE) return false;
  if (::PowerSetRequest(request_, PowerRequestSystemRequired)) return true;
  ::CloseHandle(request_);
  request_ = INVALID_HANDLE_VALUE;
  return false;
}
