#include "asking_channel.h"

#include <flutter/standard_method_codec.h>
#include <winrt/base.h>

#include <utility>

namespace {

using Call = flutter::MethodCall<flutter::EncodableValue>;
using Result = flutter::MethodResult<flutter::EncodableValue>;

}  // namespace

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> AskingChannel(
    flutter::BinaryMessenger* messenger, const std::string& name,
    WindowsAsks* asks, std::function<Reply(const Call&)> ask) {
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, name, &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler([asks, ask = std::move(ask)](
                                    const Call& call,
                                    std::unique_ptr<Result> result) {
    // The call is the engine's until this returns, so the ask takes its own.
    const auto kept = std::make_shared<Call>(
        call.method_name(),
        call.arguments()
            ? std::make_unique<flutter::EncodableValue>(*call.arguments())
            : nullptr);
    const std::shared_ptr<Result> waits = std::move(result);
    asks->Run([ask, kept, waits]() -> WindowsAsks::Answer {
      try {
        return [waits, reply = ask(*kept)] { reply(*waits); };
      } catch (const winrt::hresult_error& error) {
        return [waits, why = winrt::to_string(error.message())] {
          waits->Error("windows", why);
        };
      }
    });
  });
  return channel;
}
