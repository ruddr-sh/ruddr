// Ruddr (S444): this file is windows/graphics_context.h of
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

#include <D3d11.h>
#include <windows.graphics.capture.h>
#include <windows.ui.composition.h>
#include <winrt/Windows.Foundation.h>

#include "util/rohelper.h"

namespace flutter_inappwebview_plugin
{
  class GraphicsContext {
  public:
    GraphicsContext(rx::RoHelper* rohelper);

    inline bool IsValid() const { return valid_; }

    ABI::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice* device() const
    {
      return device_winrt_.get();
    }
    ID3D11Device* d3d_device() const { return device_.get(); }
    ID3D11DeviceContext* d3d_device_context() const
    {
      return device_context_.get();
    }

    winrt::com_ptr<ABI::Windows::UI::Composition::ICompositor> CreateCompositor();

    winrt::com_ptr<ABI::Windows::Graphics::Capture::IGraphicsCaptureItem>
      CreateGraphicsCaptureItemFromVisual(
        ABI::Windows::UI::Composition::IVisual* visual) const;

    winrt::com_ptr<ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePool>
      CreateCaptureFramePool(
        ABI::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice* device,
        ABI::Windows::Graphics::DirectX::DirectXPixelFormat pixelFormat,
        INT32 numberOfBuffers, ABI::Windows::Graphics::SizeInt32 size) const;

    winrt::com_ptr<ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePool>
      CreateFreeThreadedCaptureFramePool(
        ABI::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice* device,
        ABI::Windows::Graphics::DirectX::DirectXPixelFormat pixelFormat,
        INT32 numberOfBuffers, ABI::Windows::Graphics::SizeInt32 size) const;

  private:
    bool valid_ = false;
    rx::RoHelper* rohelper_;
    winrt::com_ptr<ABI::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice>
      device_winrt_;
    winrt::com_ptr<ID3D11Device> device_{ nullptr };
    winrt::com_ptr<ID3D11DeviceContext> device_context_{ nullptr };
  };
}