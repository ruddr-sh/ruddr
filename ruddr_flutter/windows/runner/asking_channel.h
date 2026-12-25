#ifndef RUNNER_ASKING_CHANNEL_H_
#define RUNNER_ASKING_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <functional>
#include <memory>
#include <string>

#include "windows_asks.h"

// What the app gets back for one call.
using Reply =
    std::function<void(flutter::MethodResult<flutter::EncodableValue>&)>;

// The channel [name], whose every call asks Windows, through [asks], never on
// the window's thread: [ask] runs on the asks' own, and the reply it returns
// goes to the app. What Windows refuses there, a winrt::hresult_error, is an
// error, `windows`. [asks] outlives the channel's engine.
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> AskingChannel(
    flutter::BinaryMessenger* messenger, const std::string& name,
    WindowsAsks* asks,
    std::function<Reply(const flutter::MethodCall<flutter::EncodableValue>&)>
        ask);

#endif  // RUNNER_ASKING_CHANNEL_H_
