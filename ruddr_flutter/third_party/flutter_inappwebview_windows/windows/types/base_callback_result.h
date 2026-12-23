#ifndef FLUTTER_INAPPWEBVIEW_PLUGIN_BASE_CALLBACK_RESULT_H_
#define FLUTTER_INAPPWEBVIEW_PLUGIN_BASE_CALLBACK_RESULT_H_

#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>
#include <optional>

namespace flutter_inappwebview_plugin
{
  template <typename T>
  class BaseCallbackResult : public flutter::MethodResultFunctions<flutter::EncodableValue>
  {
  public:
    flutter::ResultHandlerError<flutter::EncodableValue> error;
    flutter::ResultHandlerNotImplemented<flutter::EncodableValue> notImplemented;
    std::function<bool(const T result)> nonNullSuccess = [](const T result) { return true; };
    std::function<bool()> nullSuccess = []() { return true; };
    std::function<void(const std::optional<T> result)> defaultBehaviour = [](const std::optional<T> result) {};
    std::function<std::optional<T>(const flutter::EncodableValue* result)> decodeResult = [](const flutter::EncodableValue* result) { return std::nullopt; };
    // Ruddr (A422): whether what asked is gone, and with it what the
    // functions above reach into: a reply that comes then runs none of them.
    // Set as it's asked (WebViewChannelDelegate::ask).
    std::function<bool()> askerGone;

    BaseCallbackResult<T>() :
      MethodResultFunctions(
        [this](const flutter::EncodableValue* val)
        {
          if (askerGone && askerGone()) {
            return;
          }
          std::optional<T> result = decodeResult ? decodeResult(val) : std::nullopt;
          auto shouldRunDefaultBehaviour = false;
          if (result.has_value()) {
            shouldRunDefaultBehaviour = nonNullSuccess ? nonNullSuccess(result.value()) : shouldRunDefaultBehaviour;
          }
          else {
            shouldRunDefaultBehaviour = nullSuccess ? nullSuccess() : shouldRunDefaultBehaviour;
          }
          if (shouldRunDefaultBehaviour && defaultBehaviour) {
            defaultBehaviour(result);
          }
        },
        [this](const std::string& error_code, const std::string& error_message, const flutter::EncodableValue* error_details)
        {
          if (askerGone && askerGone()) {
            return;
          }
          if (error) {
            error(error_code, error_message, error_details);
          }
        },
        [this]()
        {
          if (askerGone && askerGone()) {
            return;
          }
          if (defaultBehaviour) {
            defaultBehaviour(std::nullopt);
          }
          if (notImplemented) {
            notImplemented();
          }
        })
    {};
    virtual ~BaseCallbackResult<T>() {};
  };
}

#endif //FLUTTER_INAPPWEBVIEW_PLUGIN_BASE_CALLBACK_RESULT_H_