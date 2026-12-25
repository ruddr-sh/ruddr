// Puts a window by the runner's rule (windows/runner/window_put.h) for
// window_put_test.dart, on two screens of its own: one from 0 to 1920 across,
// 1080 tall, and one from there to 5760, 2160 tall. Its arguments:
//
//   <scale> <scale>  each screen's, in percent; the window is made on the
//                    first, 1280 by 800
//   at-once|shown    when Windows tells the window the scale of the screen
//                    it came to: as it comes, or once it's shown
//   <step>…          `put:<left>,<top>,<right>,<bottom>`, as the app asks;
//                    `show`; `maximize`, which shows it too; or
//                    `drag:<left>`, as you drag it
//
// It prints the window's edges in the end, as `put` names them.
#include <cstdio>
#include <iostream>
#include <string>

#include "window_put.h"

int main(int count, char** arguments) {
  const int scales[] = {std::stoi(arguments[1]), std::stoi(arguments[2])};
  const bool at_once = std::string(arguments[3]) == "at-once";
  Edges stands{10, 10, 1290, 810};
  int told = scales[0];
  bool shown = false;
  bool maximized = false;
  WindowPut* put = nullptr;

  const auto scale = [&] {
    return scales[(stands.left + stands.right) / 2 < 1920 ? 0 : 1];
  };
  // Windows' own WM_DPICHANGED: the window as many times bigger or smaller,
  // or, maximized, as big as its screen.
  const auto tell = [&] {
    if (told == scale() || !(at_once || shown)) return;
    if (maximized) {
      told = scale();
      put->Rescaled(stands);
      return;
    }
    const long width = (stands.right - stands.left) * scale() / told;
    const long height = (stands.bottom - stands.top) * scale() / told;
    told = scale();
    put->Rescaled({stands.left, stands.top, stands.left + width,
                   stands.top + height});
  };
  WindowPut rule({
      [&](const Edges& edges) {
        stands = edges;
        tell();
      },
      [&] { return told == scale(); },
      [&] { return maximized; },
  });
  put = &rule;

  for (int at = 4; at < count; ++at) {
    const std::string step = arguments[at];
    Edges edges{};
    if (std::sscanf(step.c_str(), "put:%ld,%ld,%ld,%ld", &edges.left,
                    &edges.top, &edges.right, &edges.bottom) == 4) {
      rule.Put(edges);
    } else if (std::sscanf(step.c_str(), "drag:%ld", &edges.left) == 1) {
      stands.right += edges.left - stands.left;
      stands.left = edges.left;
      tell();
    } else if (step == "maximize") {
      stands = (stands.left + stands.right) / 2 < 1920
                   ? Edges{0, 0, 1920, 1080}
                   : Edges{1920, 0, 5760, 2160};
      maximized = shown = true;
      tell();
    } else if (step == "show") {
      shown = true;
      tell();
    } else {
      std::cerr << "no step: " << step << "\n";
      return 64;
    }
  }
  std::cout << stands.left << "," << stands.top << "," << stands.right << ","
            << stands.bottom << "\n";
}
