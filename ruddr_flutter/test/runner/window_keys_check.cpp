// Says who has the keys by the runner's rule (windows/runner/window_keys.h)
// for window_keys_test.dart, on a desktop of its own: Ruddr's window in front
// with the keys, over another program's. Each argument is what comes next, in
// the order Windows does it:
//
//   minimize         Ruddr is minimized, and the other program comes to front
//   desktop back     Win+D again: Windows activates Ruddr's window, minimized
//                    still, then restores it and tells it its size
//   other in front   the other program comes to the front, over Ruddr's window
//   other closes     and closes, so Windows activates Ruddr's
//   dialog           a dialog of Windows' own opens over Ruddr, for Ruddr
//   page             you click in a web page's field, in Ruddr: its window is
//                    inside Ruddr's, which stays the one in front
//   resize           Ruddr's window takes another size, wherever it stands
//
// It prints who has the keys in the end: `Ruddr`, `the page`, `the dialog`,
// `the other program`, or `nobody`.
#include <iostream>
#include <string>

#include "window_keys.h"

int main(int count, char** arguments) {
  std::string front = "Ruddr";
  std::string keys = "Ruddr";
  bool minimized = false;
  bool taken = false;
  const KeysWindow window{
      [&] { return front == "Ruddr"; },
      [&] { return minimized; },
      [&] {
        return keys == "Ruddr" || keys == "the page" || keys == "the dialog";
      },
      [&] {
        if (minimized) return;
        keys = "Ruddr";
        taken = true;
      },
  };
  // As another window comes to the front, Windows tells the one that was
  // there, then moves the keys, unless that one takes them as it's told.
  const auto leave = [&](const std::string& to) {
    front = to;
    taken = false;
    GiveKeysAfter(Told::kDeactivated, window);
    if (!taken) keys = to;
  };
  const auto activate = [&] {
    front = "Ruddr";
    keys = "nobody";
    GiveKeysAfter(Told::kActivated, window);
  };

  for (int at = 1; at < count; at++) {
    const std::string step = arguments[at];
    if (step == "minimize") {
      minimized = true;
      leave("the other program");
    } else if (step == "desktop back") {
      activate();
      minimized = false;
      GiveKeysAfter(Told::kSized, window);
    } else if (step == "other in front") {
      leave("the other program");
    } else if (step == "other closes") {
      activate();
    } else if (step == "dialog") {
      leave("the dialog");
    } else if (step == "page") {
      keys = "the page";
    } else if (step == "resize") {
      GiveKeysAfter(Told::kSized, window);
    }
  }
  std::cout << keys << "\n";
}
