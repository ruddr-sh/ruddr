#ifndef RUNNER_SYSTEM_HOURS_H_
#define RUNNER_SYSTEM_HOURS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

// Whether Windows writes the time of day as 14:31, or 2:31 PM, as the clock by
// its taskbar shows it: its short time, where Flutter's engine reads the long
// one, and tells no change of it (lib/src/shell/system_hours.dart). On
// `ruddr/hours`, `twentyFour` answers it, and tells the app as you change it.
class SystemHours {
 public:
  explicit SystemHours(flutter::BinaryMessenger* messenger);

  SystemHours(const SystemHours&) = delete;
  SystemHours& operator=(const SystemHours&) = delete;

  // Hears the messages of the app's window, closed or not: Windows tells every
  // window of a setting that changed.
  void Hear(UINT message);

 private:
  flutter::MethodChannel<flutter::EncodableValue> channel_;

  // What the app was last told.
  bool twenty_four_;
};

#endif  // RUNNER_SYSTEM_HOURS_H_
