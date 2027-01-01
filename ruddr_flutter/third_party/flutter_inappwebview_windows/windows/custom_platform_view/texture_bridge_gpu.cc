// Ruddr (S444): this file is windows/texture_bridge_gpu.cc of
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

#include "texture_bridge_gpu.h"

#include <iostream>

#include "util/direct3d11.interop.h"

namespace flutter_inappwebview_plugin
{
  TextureBridgeGpu::TextureBridgeGpu(
    GraphicsContext* graphics_context,
    ABI::Windows::UI::Composition::IVisual* visual)
    : TextureBridge(graphics_context, visual)
  {
    surface_descriptor_.struct_size = sizeof(FlutterDesktopGpuSurfaceDescriptor);
    surface_descriptor_.format =
      kFlutterDesktopPixelFormatNone;  // no format required for DXGI surfaces
  }

  void TextureBridgeGpu::ProcessFrame(
    winrt::com_ptr<ID3D11Texture2D> src_texture)
  {
    D3D11_TEXTURE2D_DESC desc;
    src_texture->GetDesc(&desc);

    const auto width = desc.Width;
    const auto height = desc.Height;

    auto device_context = graphics_context_->d3d_device_context();

    if (canvas_size_.width == 0 || canvas_size_.height == 0) {
      EnsureSurface(width, height);
      device_context->CopyResource(surface_.get(), src_texture.get());
      device_context->Flush();
      return;
    }

    // Ruddr (L45): the frame goes 1:1 into the canvas's top left, so that
    // the view, which draws the canvas 1:1, never stretches a frame of
    // another size than its own; as the view resizes, the last frame shows
    // as it was until WebView2 draws one of the new size. Of the frame, only
    // what the page drew: a frame from before its pool took the new size
    // holds less.
    auto least = [](size_t a, size_t b) { return a < b ? a : b; };
    const size_t drawn_width = last_content_size_.width > 0
      ? least(width, last_content_size_.width) : width;
    const size_t drawn_height = last_content_size_.height > 0
      ? least(height, last_content_size_.height) : height;
    const Size copied = { least(drawn_width, canvas_size_.width),
      least(drawn_height, canvas_size_.height) };

    const bool fresh = EnsureSurface(static_cast<uint32_t>(canvas_size_.width),
      static_cast<uint32_t>(canvas_size_.height));
    if (!surface_) {
      return;
    }
    if (fresh || copied.width != copied_size_.width ||
      copied.height != copied_size_.height) {
      // What a larger frame left beyond this one goes.
      if (target_) {
        const FLOAT clear[4] = { 0, 0, 0, 0 };
        device_context->ClearRenderTargetView(target_.get(), clear);
      }
      copied_size_ = copied;
    }
    if (copied.width > 0 && copied.height > 0) {
      D3D11_BOX box = { 0, 0, 0, static_cast<UINT>(copied.width),
        static_cast<UINT>(copied.height), 1 };
      device_context->CopySubresourceRegion(surface_.get(), 0, 0, 0, 0,
        src_texture.get(), 0, &box);
    }
    device_context->Flush();
  }

  bool TextureBridgeGpu::EnsureSurface(uint32_t width, uint32_t height)
  {
    if (!surface_ || surface_size_.width != width ||
      surface_size_.height != height) {
      D3D11_TEXTURE2D_DESC dstDesc = {};
      dstDesc.ArraySize = 1;
      dstDesc.MipLevels = 1;
      dstDesc.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
      dstDesc.CPUAccessFlags = 0;
      dstDesc.Format = static_cast<DXGI_FORMAT>(kPixelFormat);
      dstDesc.Width = width;
      dstDesc.Height = height;
      dstDesc.MiscFlags = D3D11_RESOURCE_MISC_SHARED;
      dstDesc.SampleDesc.Count = 1;
      dstDesc.SampleDesc.Quality = 0;
      dstDesc.Usage = D3D11_USAGE_DEFAULT;

      surface_ = nullptr;
      target_ = nullptr;
      if (!SUCCEEDED(graphics_context_->d3d_device()->CreateTexture2D(
        &dstDesc, nullptr, surface_.put()))) {
        std::cerr << "Creating intermediate texture failed" << std::endl;
        return false;
      }
      // Ruddr (L45): a new canvas starts clear.
      if (SUCCEEDED(graphics_context_->d3d_device()->CreateRenderTargetView(
        surface_.get(), nullptr, target_.put()))) {
        const FLOAT clear[4] = { 0, 0, 0, 0 };
        graphics_context_->d3d_device_context()->ClearRenderTargetView(
          target_.get(), clear);
      }

      HANDLE shared_handle;
      surface_.try_as(dxgi_surface_);
      assert(dxgi_surface_);
      dxgi_surface_->GetSharedHandle(&shared_handle);

      surface_descriptor_.handle = shared_handle;
      surface_descriptor_.width = surface_descriptor_.visible_width = width;
      surface_descriptor_.height = surface_descriptor_.visible_height = height;
      surface_descriptor_.release_context = surface_.get();
      surface_descriptor_.release_callback = [](void* release_context)
        {
          auto texture = reinterpret_cast<ID3D11Texture2D*>(release_context);
          texture->Release();
        };

      surface_size_ = { width, height };
      return true;
    }
    return false;
  }

  const FlutterDesktopGpuSurfaceDescriptor*
    TextureBridgeGpu::GetSurfaceDescriptor(size_t width, size_t height)
  {
    const std::lock_guard<std::mutex> lock(mutex_);

    if (!is_running_) {
      return nullptr;
    }

    // Ruddr (A812): standing, it shows what it holds.
    if (last_frame_ && !standing_.stands()) {
      ProcessFrame(last_frame_);
    }

    if (surface_) {
      // Gets released in the SurfaceDescriptor's release callback.
      surface_->AddRef();
    }

    return &surface_descriptor_;
  }

  void TextureBridgeGpu::StopInternal()
  {
    TextureBridge::StopInternal();

    // For some reason, the destination surface needs to be recreated upon
    // resuming. Force |EnsureSurface| to create a new one by resetting it here.
    surface_ = nullptr;
    target_ = nullptr;
  }
}