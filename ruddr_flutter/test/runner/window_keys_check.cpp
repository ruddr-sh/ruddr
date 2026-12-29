// Says who has the keys by the runner's rule (windows/runner/window_keys.h)
// for window_keys_test.dart, on a desktop of its own: Ruddr's window in front,
// its view with the keys, over another program's, and a web page open in it.
// Each argument is what comes next, in the order Windows does it:
//
//   page             you click in the page's field: its window is inside
//                    Ruddr's, which stays the one in front
//   minimize         Ruddr is minimized by its button, the taskbar's or
//                    Win+Down, and the other program comes to the front
//   desktop          and by Win+D, which takes the keys only after
//   desktop back     Win+D again, or any way back from minimized: Windows
//                    activates Ruddr's window, minimized still, then restores
//                    it and tells it its size
//   other in front   the other program comes to the front, over Ruddr's window
//   back             Ruddr's window is activated, as the other program closes
//   dialog           a dialog of Windows' own opens over Ruddr, for Ruddr
//   page closes      the page's window goes
//   page sleeps      the page leaves Ruddr's screen: its window stays, and
//                    takes no keys
//   resize           Ruddr's window takes another size, wherever it stands
//
// It prints who has the keys in the end: `Ruddr`, `the page`, `the dialog`,
// `the other program`, or `nobody`.
#include <iostream>
#include <string>

#include "window_keys.h"

int main(int count, char** arguments) {
  std::string view = "Ruddr";
  std::string page = "the page";
  std::string dialog = "the dialog";
  std::string other = "the other program";

  std::string* front = &view;
  std::string* keys = &view;
  bool minimized = false;
  bool page_open = true;
  bool page_sleeps = false;
  bool taken = false;
  WindowKeys window({
      [&] { return front == &view; },
      [&] { return minimized; },
      [&]() -> void* { return keys == &other ? nullptr : keys; },
      [&](void* holder) {
        return holder == &view || (holder == &page && page_open);
      },
      [&](void* holder) {
        if (minimized) return;
        if (holder == &page && (!page_open || page_sleeps)) return;
        keys = holder == nullptr ? &view : static_cast<std::string*>(holder);
        taken = true;
      },
  });
  // As another window comes to the front, Windows tells the one that was
  // there, then moves the keys, unless that one takes them as it's told.
  const auto leave = [&](std::string* to) {
    front = to;
    taken = false;
    window.After(Told::kDeactivated);
    if (!taken) keys = to;
  };
  // Told that it's in front again, no window has them after another
  // program's; a dialog of its own may have them still.
  const auto activate = [&] {
    front = &view;
    if (keys != &dialog) keys = nullptr;
    window.After(Told::kActivated);
  };

  for (int at = 1; at < count; at++) {
    const std::string step = arguments[at];
    if (step == "page") {
      keys = &page;
    } else if (step == "minimize") {
      window.After(Told::kMinimizing);
      keys = nullptr;
      minimized = true;
      leave(&other);
    } else if (step == "desktop") {
      minimized = true;
      leave(&other);
    } else if (step == "desktop back") {
      activate();
      minimized = false;
      window.After(Told::kSized);
    } else if (step == "other in front") {
      leave(&other);
    } else if (step == "back") {
      activate();
    } else if (step == "dialog") {
      leave(&dialog);
    } else if (step == "page closes") {
      page_open = false;
    } else if (step == "page sleeps") {
      page_sleeps = true;
    } else if (step == "resize") {
      window.After(Told::kSized);
    } else {
      std::cerr << "no such step: " << step << "\n";
      return 1;
    }
  }
  std::cout << (keys == nullptr ? "nobody" : *keys) << "\n";
}
