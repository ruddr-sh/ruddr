// Ruddr (S444): this file is windows/webview_bridge.h of
// flutter-webview-windows, by Niklas Schulze
// (github.com/jnschulze/flutter-webview-windows at 288d1dc), carried by
// 0.6.0 without its notice. Its notice:
//
// BSD 3-Clause License
//
// Copyright (c) 2021 Niklas Schulze
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice, this
//    list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice,
//    this list of conditions and the following disclaimer in the documentation
//    and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its
//    contributors may be used to endorse or promote products derived from
//    this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

#pragma once

#include <flutter/event_channel.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <flutter/texture_registrar.h>

#include <memory>

#include "../in_app_webview/in_app_webview.h"
#include "graphics_context.h"
#include "texture_bridge.h"

namespace flutter_inappwebview_plugin
{
  class CustomPlatformView {
  public:
    static inline const wchar_t* CLASS_NAME = L"CustomPlatformView";

    std::shared_ptr<flutter_inappwebview_plugin::InAppWebView> view;

    CustomPlatformView(flutter::BinaryMessenger* messenger,
      flutter::TextureRegistrar* texture_registrar,
      GraphicsContext* graphics_context,
      HWND hwnd,
      std::shared_ptr<flutter_inappwebview_plugin::InAppWebView> webView);
    ~CustomPlatformView();

    TextureBridge* texture_bridge() const { return texture_bridge_.get(); }

    int64_t texture_id() const { return texture_id_; }

    void UnregisterMethodCallHandler() const;
  private:
    HWND hwnd_;
    std::unique_ptr<flutter::TextureVariant> flutter_texture_;
    std::unique_ptr<TextureBridge> texture_bridge_;
    std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> event_sink_;
    std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>>
      event_channel_;
    std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      method_channel_;

    flutter::TextureRegistrar* texture_registrar_;
    int64_t texture_id_;

    void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
    void RegisterEventHandlers();

    template <typename T>
    void EmitEvent(const T& value)
    {
      if (event_sink_) {
        event_sink_->Success(value);
      }
    }
  };
}