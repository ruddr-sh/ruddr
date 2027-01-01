// Has a page's view on WebView2 hidden and shown by the plugin's rule
// (third_party/flutter_inappwebview_windows/windows/custom_platform_view/
// standing_picture.h) for standing_picture_test.dart. Its arguments are what
// happens, in turn:
//
//   hides        the view is hidden
//   shows        the view is shown again
//   paints:<p>   a frame comes with the page's picture <p>
//   lines:<p>    one comes with <p>, which is a line across its top and sets no
//                ground, clear all below
//   clears       a frame comes with nothing in it, as WebView2 draws none of
//                the page
//
// It prints what the texture shows after each.
#include <iostream>
#include <string>

#include <algorithm>
#include <cstdint>
#include <vector>

#include "standing_picture.h"

namespace {
using flutter_inappwebview_plugin::StandingPicture;

constexpr size_t kWidth = 40;
constexpr size_t kHeight = 30;
// Its rows are some bytes apart, which hold anything.
constexpr size_t kStride = kWidth * 4 + 16;

// A frame's pixels, opaque in its first [painted] rows and clear below.
std::vector<uint8_t> Frame(size_t painted) {
  std::vector<uint8_t> frame(kStride * kHeight, 0);
  for (size_t y = 0; y < kHeight; ++y) {
    const auto row = frame.begin() + y * kStride;
    if (y < painted) std::fill(row, row + kWidth * 4, uint8_t{255});
    std::fill(row + kWidth * 4, row + kStride, uint8_t{255});
  }
  return frame;
}
}  // namespace

int main(int count, char** steps) {
  StandingPicture standing;
  std::string shows = "nothing";
  std::string said;
  for (int at = 1; at < count; ++at) {
    const std::string step = steps[at];
    if (step == "hides" || step == "shows") {
      standing.Shows(step == "shows");
    } else if (step == "clears" || step.rfind("paints:", 0) == 0 ||
               step.rfind("lines:", 0) == 0) {
      const auto frame = Frame(step == "clears" ? 0
                               : step[0] == 'l' ? 1
                                                : kHeight);
      if (standing.Takes([&frame] {
            return StandingPicture::IsPainted(frame.data(), kStride, kWidth,
                                              kHeight);
          })) {
        shows = step == "clears" ? "nothing" : step.substr(step.find(':') + 1);
      }
    } else {
      std::cerr << "no step: " << step << "\n";
      return 64;
    }
    if (!said.empty()) said += ", ";
    said += shows;
  }
  std::cout << said << "\n";
  return 0;
}
