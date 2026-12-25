#ifndef RUNNER_WINDOW_PUT_H_
#define RUNNER_WINDOW_PUT_H_

#include <functional>
#include <optional>

// Stands the app's window where the app asks, in Windows' own pixels (A548).
//
// Windows tells a window that comes to a screen at another scale
// (WM_DPICHANGED), and suggests it as many times bigger or smaller, which is
// right for one you drag there. The place the app gives is already in the
// pixels of the screen it's on, so a window put there keeps it: made on a
// screen at 100 % and put on one at 150 %, it would else open half as big
// again as it was left.

// A window's edges, in the one count of pixels Windows has over all its
// screens, as Win32's RECT.
struct Edges {
  long left;
  long top;
  long right;
  long bottom;
};

// The window: Win32's, or a test's.
struct PutWindow {
  // Stands it at [edges], as SetWindowPos does.
  std::function<void(const Edges& edges)> stand;

  // Whether it was told the scale of the screen it stands on, as
  // WM_DPICHANGED tells it.
  std::function<bool()> told_its_scale;

  // Whether it's maximized.
  std::function<bool()> maximized;
};

class WindowPut {
 public:
  explicit WindowPut(PutWindow window);

  // Stands the window at [place], whatever the scale of the screen there.
  void Put(const Edges& place);

  // Stands the window for the new scale Windows tells it: at [suggested],
  // as Windows asks, or at the place it was just put at. Windows tells it as
  // it's put, or later, the place given until then; by which it may have been
  // maximized, and fills its screen, to restore to that place.
  void Rescaled(const Edges& suggested);

 private:
  PutWindow window_;

  // The place given, until the window was told the scale it stands at.
  std::optional<Edges> given_;
};

#endif  // RUNNER_WINDOW_PUT_H_
