#include "copied_picture.h"

#include <flutter/standard_method_codec.h>
#include <windows.h>

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
CopiedPictureChannel(flutter::BinaryMessenger* messenger) {
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, "ruddr/clipboard",
          &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() == "holdsPicture") {
          // The kind the paste reads, which Windows makes of any other bitmap,
          // or files copied, any of which may be a picture.
          result->Success(flutter::EncodableValue(
              ::IsClipboardFormatAvailable(CF_DIB) != FALSE ||
              ::IsClipboardFormatAvailable(CF_HDROP) != FALSE));
        } else {
          result->NotImplemented();
        }
      });
  return channel;
}
