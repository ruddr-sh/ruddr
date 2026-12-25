#ifndef RUNNER_NETWORK_MARKS_H_
#define RUNNER_NETWORK_MARKS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

#include "asking_channel.h"

// How Windows marks the networks this PC is on (A444;
// lib/src/shell/network_marks.dart, which says what the app does by them).
// On `ruddr/networks`, `private` answers the interfaces, by their index,
// whose network is marked Private or is a workplace's, read as it's asked,
// through [asks]. What Windows refuses is an error.
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
NetworkMarksChannel(flutter::BinaryMessenger* messenger, WindowsAsks* asks);

#endif  // RUNNER_NETWORK_MARKS_H_
