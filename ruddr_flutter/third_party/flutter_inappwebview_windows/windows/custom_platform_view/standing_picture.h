#pragma once

#include <cstddef>
#include <cstdint>
#include <functional>

namespace flutter_inappwebview_plugin
{
  // Ruddr (A812): which frames of a view its texture takes. Hidden, WebView2
  // draws nothing at all in the view's place, and that comes as a frame too, so
  // the app would draw nothing of the page as it goes, nor as it comes back,
  // until the page paints. So the texture stands with the page's last picture
  // from the moment the view is hidden until the page has painted again.
  class StandingPicture
  {
  public:
    // The view is about to be hidden, or shown again.
    void Shows(bool shown)
    {
      shown_ = shown;
      if (!shown) {
        stands_ = true;
      }
    }

    // A frame of the view came: whether the texture takes it. [painted] looks
    // whether the page drew it, only as that settles it.
    bool Takes(const std::function<bool()>& painted)
    {
      if (stands_ && shown_ && painted()) {
        stands_ = false;
      }
      return !stands_;
    }

    // Whether the texture stands with the last picture it took.
    bool stands() const { return stands_; }

    // Whether anything is painted in a frame of [width] by [height] pixels, BGRA,
    // with [stride] bytes a row. One WebView2 draws nothing in is clear all over;
    // a page that sets no ground is clear wherever it has nothing, its middle too.
    static bool IsPainted(const void* frame, size_t stride, size_t width,
      size_t height)
    {
      const auto* row = static_cast<const uint8_t*>(frame);
      for (size_t y = 0; y < height; ++y, row += stride) {
        for (size_t x = 0; x < width; ++x) {
          if (row[x * 4 + 3] != 0) {
            return true;
          }
        }
      }
      return false;
    }

  private:
    bool shown_ = true;
    bool stands_ = false;
  };
}
