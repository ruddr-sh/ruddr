#ifndef RUNNER_WINDOW_PLACE_H_
#define RUNNER_WINDOW_PLACE_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

#include "win32_window.h"

// The screens and [window]'s place on them, in Windows' own pixels, one count
// over all its screens (A548; lib/src/shell/window_system.dart). On
// `ruddr/place`, `screens` answers each screen: its `id`, the same wherever it
// stands among the others, its top left, `x` and `y`, its `scale`, the `room` a
// window has on it, and whether it's the `primary`. `put` stands the window at
// the edges it's given, and `stands` answers its `place`, or the one it
// restores to while it's maximized, and the `screen` it's on. What Windows
// refuses is an error. [window] outlives the channel.
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
WindowPlaceChannel(flutter::BinaryMessenger* messenger, Win32Window* window);

#endif  // RUNNER_WINDOW_PLACE_H_
