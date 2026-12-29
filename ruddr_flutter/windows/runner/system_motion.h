#ifndef RUNNER_SYSTEM_MOTION_H_
#define RUNNER_SYSTEM_MOTION_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

// Whether Windows asks for less motion, its Animation effects off, which
// Flutter's engine doesn't say on Windows (lib/src/theme/reduced_motion.dart).
// On `ruddr/motion`, `reduced` answers it, and tells the app as you change it.
class SystemMotion {
 public:
  explicit SystemMotion(flutter::BinaryMessenger* messenger);

  SystemMotion(const SystemMotion&) = delete;
  SystemMotion& operator=(const SystemMotion&) = delete;

  // Hears the messages of the app's window, closed or not: Windows tells every
  // window of a setting that changed.
  void Hear(UINT message);

 private:
  flutter::MethodChannel<flutter::EncodableValue> channel_;

  // What the app was last told.
  bool reduced_;
};

#endif  // RUNNER_SYSTEM_MOTION_H_
