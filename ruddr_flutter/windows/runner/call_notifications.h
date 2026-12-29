#ifndef RUNNER_CALL_NOTIFICATIONS_H_
#define RUNNER_CALL_NOTIFICATIONS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

#include "asking_channel.h"

// The calls' Windows notifications (A42; lib/src/shell/system_notifications
// .dart): `show` with an app user model ID, its package's when it runs from
// one, a tag and a toast's XML, and `remove` with the ID and the tag. Each
// goes in one group, since an app with no package takes one down only by its
// tag and group, through its ID (docs/probes/a42-probe.txt). `notifies`, with
// the ID, answers whether Windows shows them, as its settings have it (A599).
// flutter_local_notifications registers the ID and the activator that hears
// a click. Windows is asked through [asks], in the order the app did, so one
// taken down as it's shown goes.
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
CallNotificationsChannel(flutter::BinaryMessenger* messenger,
                         WindowsAsks* asks);

#endif  // RUNNER_CALL_NOTIFICATIONS_H_
