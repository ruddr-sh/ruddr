// Ruddr (S444): this file is windows/texture_bridge.cc of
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

#include "texture_bridge.h"

#include <d3d11_4.h>
#include <windows.foundation.h>

#include <algorithm>
#include <atomic>
#include <cassert>
#include <iostream>

#include "util/direct3d11.interop.h"

namespace flutter_inappwebview_plugin
{
  const int kNumBuffers = 1;

  TextureBridge::TextureBridge(GraphicsContext* graphics_context,
    ABI::Windows::UI::Composition::IVisual* visual)
    : graphics_context_(graphics_context)
  {
    capture_item_ =
      graphics_context_->CreateGraphicsCaptureItemFromVisual(visual);
    assert(capture_item_);

    capture_item_->add_Closed(
      Microsoft::WRL::Callback<ABI::Windows::Foundation::ITypedEventHandler<
      ABI::Windows::Graphics::Capture::GraphicsCaptureItem*,
      IInspectable*>>(
        [](ABI::Windows::Graphics::Capture::IGraphicsCaptureItem* item,
          IInspectable* args) -> HRESULT
        {
          std::cerr << "Capture item was closed." << std::endl;
          return S_OK;
        })
      .Get(),
          &on_closed_token_);
  }

  TextureBridge::~TextureBridge()
  {
    Close();
  }

  bool TextureBridge::Start()
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    if (is_running_ || !capture_item_) {
      return false;
    }

    ABI::Windows::Graphics::SizeInt32 size;
    capture_item_->get_Size(&size);

    frame_pool_ = graphics_context_->CreateCaptureFramePool(
      graphics_context_->device(),
      static_cast<ABI::Windows::Graphics::DirectX::DirectXPixelFormat>(
        kPixelFormat),
      kNumBuffers, size);
    assert(frame_pool_);

    frame_pool_->add_FrameArrived(
      Microsoft::WRL::Callback<ABI::Windows::Foundation::ITypedEventHandler<
      ABI::Windows::Graphics::Capture::Direct3D11CaptureFramePool*,
      IInspectable*>>(
        [this](ABI::Windows::Graphics::Capture::IDirect3D11CaptureFramePool*
          pool,
          IInspectable* args) -> HRESULT
        {
          OnFrameArrived();
          return S_OK;
        })
      .Get(),
          &on_frame_arrived_token_);

    if (FAILED(frame_pool_->CreateCaptureSession(capture_item_.get(),
      capture_session_.put()))) {
      std::cerr << "Creating capture session failed." << std::endl;
      return false;
    }

    if (SUCCEEDED(capture_session_->StartCapture())) {
      is_running_ = true;
      return true;
    }

    return false;
  }

  void TextureBridge::Stop()
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    StopInternal();
  }

  void TextureBridge::Close()
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    StopInternal();
    if (capture_item_) {
      capture_item_->remove_Closed(on_closed_token_);
      capture_item_ = nullptr;
    }
    capture_session_ = nullptr;
    last_frame_ = nullptr;
    // Only let go of, the pool keeps its thread and its pictures.
    if (frame_pool_) {
      auto closable =
        frame_pool_.try_as<ABI::Windows::Foundation::IClosable>();
      assert(closable);
      closable->Close();
      frame_pool_ = nullptr;
    }
  }

  void TextureBridge::StopInternal()
  {
    if (is_running_) {
      is_running_ = false;
      frame_pool_->remove_FrameArrived(on_frame_arrived_token_);
      auto closable =
        capture_session_.try_as<ABI::Windows::Foundation::IClosable>();
      assert(closable);
      closable->Close();
      capture_session_ = nullptr;
    }
  }

  void TextureBridge::OnFrameArrived()
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    if (!is_running_) {
      return;
    }

    bool has_frame = false;

    winrt::com_ptr<ABI::Windows::Graphics::Capture::IDirect3D11CaptureFrame>
      frame;
    auto hr = frame_pool_->TryGetNextFrame(frame.put());
    if (SUCCEEDED(hr) && frame) {
      winrt::com_ptr<
        ABI::Windows::Graphics::DirectX::Direct3D11::IDirect3DSurface>
        frame_surface;

      if (SUCCEEDED(frame->get_Surface(frame_surface.put()))) {
        last_frame_ =
          TryGetDXGIInterfaceFromObject<ID3D11Texture2D>(frame_surface);
        // Ruddr (L45): a frame that comes before its pool takes the page's
        // new size holds less of it, or more, than its surface.
        ABI::Windows::Graphics::SizeInt32 content{};
        if (SUCCEEDED(frame->get_ContentSize(&content))) {
          last_content_size_ = { static_cast<size_t>(content.Width),
            static_cast<size_t>(content.Height) };
        }
        // Ruddr (A812): not one of a view that's hidden, or whose page hasn't
        // painted since it was.
        has_frame =
          standing_.Takes([this]() { return Painted(); }) && !ShouldDropFrame();
      }
    }

    if (needs_update_) {
      ABI::Windows::Graphics::SizeInt32 size;
      capture_item_->get_Size(&size);
      frame_pool_->Recreate(
        graphics_context_->device(),
        static_cast<ABI::Windows::Graphics::DirectX::DirectXPixelFormat>(
          kPixelFormat),
        kNumBuffers, size);
      needs_update_ = false;
    }

    if (has_frame && frame_available_) {
      frame_available_();
    }
    // Ruddr (L177): a new frame of the page, not a canvas asked for again.
    if (has_frame && frame_shown_) {
      frame_shown_();
    }
  }

  bool TextureBridge::ShouldDropFrame()
  {
    if (!frame_duration_.has_value()) {
      return false;
    }
    auto now = std::chrono::high_resolution_clock::now();

    bool should_drop_frame = false;
    if (last_frame_timestamp_.has_value()) {
      auto diff = std::chrono::duration_cast<std::chrono::milliseconds>(
        now - last_frame_timestamp_.value());
      should_drop_frame = diff < frame_duration_.value();
    }

    if (!should_drop_frame) {
      last_frame_timestamp_ = now;
    }
    return should_drop_frame;
  }

  // Ruddr (A812).
  void TextureBridge::SetShown(bool shown)
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    standing_.Shows(shown);
  }

  // Ruddr (A812): the card averages the frame down to an eighth each way, in which
  // a single opaque pixel still tells, and that is read back whole, some 130 KB for
  // a page's: only while the texture stands, a frame or two as a page comes back.
  bool TextureBridge::Painted()
  {
    D3D11_TEXTURE2D_DESC of;
    last_frame_->GetDesc(&of);
    // What of it the page drew: the rest is an earlier frame's.
    const auto drawn = [](UINT size, size_t content) {
      return content < size ? static_cast<UINT>(content) : size;
    };
    const UINT width = drawn(of.Width, last_content_size_.width);
    const UINT height = drawn(of.Height, last_content_size_.height);
    if (width == 0 || height == 0) {
      return false;
    }

    // In whole eights, the rest clear, so that no pixel is left out.
    D3D11_TEXTURE2D_DESC desc = {};
    desc.Width = (width + 7) / 8 * 8;
    desc.Height = (height + 7) / 8 * 8;
    desc.MipLevels = 4;
    desc.ArraySize = 1;
    desc.Format = of.Format;
    desc.SampleDesc.Count = 1;
    desc.Usage = D3D11_USAGE_DEFAULT;
    desc.BindFlags = D3D11_BIND_RENDER_TARGET | D3D11_BIND_SHADER_RESOURCE;
    desc.MiscFlags = D3D11_RESOURCE_MISC_GENERATE_MIPS;
    D3D11_TEXTURE2D_DESC read = desc;
    read.Width /= 8;
    read.Height /= 8;
    read.MipLevels = 1;
    read.Usage = D3D11_USAGE_STAGING;
    read.BindFlags = 0;
    read.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
    read.MiscFlags = 0;

    auto device = graphics_context_->d3d_device();
    winrt::com_ptr<ID3D11Texture2D> frame;
    winrt::com_ptr<ID3D11RenderTargetView> whole;
    winrt::com_ptr<ID3D11ShaderResourceView> levels;
    winrt::com_ptr<ID3D11Texture2D> eighth;
    if (FAILED(device->CreateTexture2D(&desc, nullptr, frame.put())) ||
      FAILED(device->CreateRenderTargetView(frame.get(), nullptr, whole.put())) ||
      FAILED(device->CreateShaderResourceView(frame.get(), nullptr, levels.put())) ||
      FAILED(device->CreateTexture2D(&read, nullptr, eighth.put()))) {
      return true;
    }

    auto context = graphics_context_->d3d_device_context();
    const FLOAT clear[4] = {};
    context->ClearRenderTargetView(whole.get(), clear);
    const D3D11_BOX box = { 0, 0, 0, width, height, 1 };
    context->CopySubresourceRegion(frame.get(), 0, 0, 0, 0, last_frame_.get(), 0,
      &box);
    context->GenerateMips(levels.get());
    context->CopySubresourceRegion(eighth.get(), 0, 0, 0, 0, frame.get(), 3,
      nullptr);
    D3D11_MAPPED_SUBRESOURCE mapped = {};
    if (FAILED(context->Map(eighth.get(), 0, D3D11_MAP_READ, 0, &mapped))) {
      return true;
    }
    const bool painted = StandingPicture::IsPainted(mapped.pData, mapped.RowPitch,
      read.Width, read.Height);
    context->Unmap(eighth.get(), 0);
    return painted;
  }

  void TextureBridge::NotifySurfaceSizeChanged()
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    needs_update_ = true;
  }

  void TextureBridge::SetCanvasSize(size_t width, size_t height)
  {
    {
      const std::lock_guard<std::mutex> lock(mutex_);
      if (canvas_size_.width == width && canvas_size_.height == height) {
        return;
      }
      canvas_size_ = { width, height };
    }
    // Flutter asks again for the texture, now of this size.
    if (is_running_ && frame_available_) {
      frame_available_();
    }
  }

  void TextureBridge::SetFpsLimit(std::optional<int> max_fps)
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    auto value = max_fps.value_or(0);
    if (value != 0) {
      frame_duration_ = FrameDuration(1000.0 / value);
    }
    else {
      frame_duration_.reset();
      last_frame_timestamp_.reset();
    }
  }
}