// Ruddr (S444): this file is windows/texture_bridge_fallback.h of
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

#include <flutter/texture_registrar.h>

#include <mutex>

#include "texture_bridge.h"

namespace flutter_inappwebview_plugin
{
  class TextureBridgeFallback : public TextureBridge {
  public:
    TextureBridgeFallback(GraphicsContext* graphics_context,
      ABI::Windows::UI::Composition::IVisual* visual);
    ~TextureBridgeFallback() override;

    const FlutterDesktopPixelBuffer* CopyPixelBuffer(size_t width, size_t height);

  private:
    Size staging_texture_size_ = { 0, 0 };
    winrt::com_ptr<ID3D11Texture2D> staging_texture_{ nullptr };
    std::mutex buffer_mutex_;
    std::unique_ptr<uint8_t> backing_pixel_buffer_;
    std::unique_ptr<FlutterDesktopPixelBuffer> pixel_buffer_;

    void ProcessFrame(winrt::com_ptr<ID3D11Texture2D> src_texture);
    void EnsureStagingTexture(uint32_t width, uint32_t height,
      bool& is_exact_size);
  };
}