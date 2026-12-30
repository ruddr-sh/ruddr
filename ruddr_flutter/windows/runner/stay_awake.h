#ifndef RUNNER_STAY_AWAKE_H_
#define RUNNER_STAY_AWAKE_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <powrprof.h>

#include "sleep_wait.h"

// Holds the computer awake while your agents work, as the app says when
// (lib/src/shell/stays_awake.dart), by Windows' own request, which
// `powercfg /requests` lists with its reason. On `ruddr/awake`, `hold` takes it
// or lets it go, and answers whether it's held; `onBattery` answers whether the
// computer runs on its battery, and tells the app as that changes; and
// `sleeps` and `wakes` tell it that the computer goes to sleep, and is awake,
// on its battery or not.
//
// The request is for the system alone, never the screen. Windows ends it as
// the program does, however that ends; and as you put the computer to sleep
// yourself, so the app takes it anew as it wakes.
class StayAwake {
 public:
  // [window] is the app's, whose messages it hears by [Hear].
  StayAwake(flutter::BinaryMessenger* messenger, HWND window);
  ~StayAwake();

  StayAwake(const StayAwake&) = delete;
  StayAwake& operator=(const StayAwake&) = delete;

  // Hears the messages of the app's window, closed or not.
  void Hear(UINT message, WPARAM wparam);

 private:
  // Windows says, on a thread of its own, that the computer goes to sleep or
  // is awake.
  static ULONG CALLBACK Told(PVOID that, ULONG type, PVOID setting);

  void Handle(const flutter::MethodCall<flutter::EncodableValue>& call,
              flutter::MethodResult<flutter::EncodableValue>& result);

  // Takes the request, anew where it had it, or lets it go: whether it has it.
  bool Hold(bool holds);

  void TellSleeps(unsigned int sleep);

  flutter::MethodChannel<flutter::EncodableValue> channel_;
  const HWND window_;

  HANDLE request_ = INVALID_HANDLE_VALUE;

  // What the app was last told.
  bool on_battery_;

  SleepWait wait_;
  DEVICE_NOTIFY_SUBSCRIBE_PARAMETERS told_;
  HPOWERNOTIFY sleeps_ = nullptr;
};

#endif  // RUNNER_STAY_AWAKE_H_
