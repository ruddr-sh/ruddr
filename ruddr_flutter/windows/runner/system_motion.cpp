#include "system_motion.h"

#include <flutter/standard_method_codec.h>

#include <memory>

namespace {

// What Edge goes by too, so a page's own motion and the app's stop together.
// Motion stays where Windows can't say.
bool Reduced() {
  BOOL animates = TRUE;
  return ::SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &animates, 0) &&
         !animates;
}

}  // namespace

SystemMotion::SystemMotion(flutter::BinaryMessenger* messenger)
    : channel_(messenger, "ruddr/motion",
               &flutter::StandardMethodCodec::GetInstance()),
      reduced_(Reduced()) {
  channel_.SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "reduced") {
          reduced_ = Reduced();
          result->Success(flutter::EncodableValue(reduced_));
        } else {
          result->NotImplemented();
        }
      });
}

void SystemMotion::Hear(UINT message) {
  if (message != WM_SETTINGCHANGE || Reduced() == reduced_) return;
  reduced_ = !reduced_;
  channel_.InvokeMethod("reduced",
                        std::make_unique<flutter::EncodableValue>(reduced_));
}
