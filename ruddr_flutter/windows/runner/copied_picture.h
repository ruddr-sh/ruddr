#ifndef RUNNER_COPIED_PICTURE_H_
#define RUNNER_COPIED_PICTURE_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

// Whether what you copied is a picture, for a box's menu to offer Paste
// (lib/src/shell/composer_images.dart): on `ruddr/clipboard`, `holdsPicture`
// answers it by the kinds what's there comes in, reading none of it.
std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
CopiedPictureChannel(flutter::BinaryMessenger* messenger);

#endif  // RUNNER_COPIED_PICTURE_H_
