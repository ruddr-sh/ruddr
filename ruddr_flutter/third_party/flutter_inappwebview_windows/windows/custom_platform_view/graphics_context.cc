// Ruddr (S444): this file is windows/graphics_context.cc of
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

#include "graphics_context.h"

#include <d3d11_4.h>

#include "util/d3dutil.h"
#include "util/direct3d11.interop.h"

namespace flutter_inappwebview_plugin
{
  GraphicsContext::GraphicsContext(rx::RoHelper* rohelper) : rohelper_(rohelper)
  {
    device_ = CreateD3DDevice();
    if (!device_) {
      return;
    }

    device_->GetImmediateContext(device_context_.put());
    // Ruddr (A812): the platform thread reads a frame of one view while
    // Flutter's drawing thread may copy one of another's.
    if (const auto threads = device_context_.try_as<ID3D11Multithread>()) {
      threads->SetMultithreadProtected(TRUE);
    }
    if (FAILED(CreateDirect3D11DeviceFromDXGIDevice(
      device_.try_as<IDXGIDevice>().get(),
      (IInspectable**)device_winrt_.put()))) {
      return;
    }

    valid_ = true;
  }

  winrt::com_ptr<ABI::Windows::UI::Composition::ICompositor>
    GraphicsContext::CreateCompositor()
  {
    HSTRING className;
    HSTRING_HEADER classNameHeader;

    if (FAILED(rohelper_->GetStringReference(
      RuntimeClass_Windows_UI_Composition_Compositor, &className,
      &classNameHeader))) {
      return nullptr;
    }

    winrt::com_ptr<IActivationFactory> af;
    if (FAILED(rohelper_->GetActivationFactory(
      className, __uuidof(IActivationFactory), af.put_void()))) {
      return nullptr;
    }

    winrt::com_ptr<ABI::Windows::UI::Composition::ICompositor> compositor;
    if (FAILED(af->ActivateInstance(
      reinterpret_cast<IInspectable**>(compositor.put())))) {
      return nullptr;
    }

    return compositor;
  }

  winrt::com_ptr<ABI::Windows::Graphics::Capture::IGraphicsCaptureItem>
    GraphicsContext::CreateGraphicsCaptureItemFromVisual(
      ABI::Windows::UI::Composition::IVisual* visual) const
  {
    HSTRING className;
    HSTRING_HEADER classNameHeader;

    if (FAILED(rohelper_->GetStringReference(
      RuntimeClass_Windows_Graphics_Capture_GraphicsCaptureItem, &className,
      &classNameHeader))) {
      return nullptr;
    }

    ABI::Windows::Graphics::Capture::IGraphicsCaptureItemStatics*
      capture_item_statics;
    if (FAILED(rohelper_->GetActivationFactory(
      className,
      __uuidof(
        ABI::Windows::Graphics::Capture::IGraphicsCaptureItemStatics),
      (void**)&capture_item_statics))) {
      return nullptr;
    }

    winrt::com_ptr<ABI::Windows::Graphics::Capture::IGraphicsCaptureItem>
      capture_item;
    if (FAILED(
      capture_item_statics->CreateFromVisual(visual, capture_item.put()))) {
      return nullptr;
    }

    return capture_item;
  }

  winrt::com_ptr<ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePool>
    GraphicsContext::CreateCaptureFramePool(
      ABI::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice* device,
      ABI::Windows::Graphics::DirectX::DirectXPixelFormat pixelFormat,
      INT32 numberOfBuffers, ABI::Windows::Graphics::SizeInt32 size) const
  {
    HSTRING className;
    HSTRING_HEADER classNameHeader;

    if (FAILED(rohelper_->GetStringReference(
      RuntimeClass_Windows_Graphics_Capture_Direct3D11CaptureFramePool,
      &className, &classNameHeader))) {
      return nullptr;
    }

    ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePoolStatics*
      capture_frame_pool_statics;
    if (FAILED(rohelper_->GetActivationFactory(
      className,
      __uuidof(ABI::Windows::Graphics::Capture::
        IDirect3D11CaptureFramePoolStatics),
      (void**)&capture_frame_pool_statics))) {
      return nullptr;
    }

    winrt::com_ptr<ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePool>
      capture_frame_pool;

    if (FAILED(capture_frame_pool_statics->Create(device, pixelFormat,
      numberOfBuffers, size,
      capture_frame_pool.put()))) {
      return nullptr;
    }

    return capture_frame_pool;
  }

  winrt::com_ptr<ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePool>
    GraphicsContext::CreateFreeThreadedCaptureFramePool(
      ABI::Windows::Graphics::DirectX::Direct3D11::IDirect3DDevice* device,
      ABI::Windows::Graphics::DirectX::DirectXPixelFormat pixelFormat,
      INT32 numberOfBuffers, ABI::Windows::Graphics::SizeInt32 size) const
  {
    HSTRING className;
    HSTRING_HEADER classNameHeader;

    if (FAILED(rohelper_->GetStringReference(
      RuntimeClass_Windows_Graphics_Capture_Direct3D11CaptureFramePool,
      &className, &classNameHeader))) {
      return nullptr;
    }

    ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePoolStatics2*
      capture_frame_pool_statics;
    if (FAILED(rohelper_->GetActivationFactory(
      className,
      __uuidof(ABI::Windows::Graphics::Capture::
        IDirect3D11CaptureFramePoolStatics2),
      (void**)&capture_frame_pool_statics))) {
      return nullptr;
    }

    winrt::com_ptr<ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePool>
      capture_frame_pool;

    if (FAILED(capture_frame_pool_statics->CreateFreeThreaded(
      device, pixelFormat, numberOfBuffers, size,
      capture_frame_pool.put()))) {
      return nullptr;
    }

    return capture_frame_pool;
  }
}