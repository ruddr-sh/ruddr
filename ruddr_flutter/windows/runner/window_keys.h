#ifndef RUNNER_WINDOW_KEYS_H_
#define RUNNER_WINDOW_KEYS_H_

#include <functional>

// Gives the app's view the keys whenever its window is the one in front
// (A552).
//
// Windows gives the keys to a window as it's activated, and the window hands
// them on to the view inside it. But it lets nobody take them while the window
// is minimized. Back from the desktop by Win+D, Windows activates the window
// first and restores it after, and tells it no more than its new size: in
// front, with what you type going nowhere until you clicked in it.

// What Windows tells the window.
enum class Told {
  kActivated,
  kDeactivated,

  // It has a size now, as it's restored, maximized or resized.
  kSized,
};

// The window: Win32's, or a test's.
struct KeysWindow {
  // Whether it's the window in front, of all programs'.
  std::function<bool()> in_front;

  std::function<bool()> minimized;

  // Whether a window of the app's own has the keys: the view, or one Windows
  // opened for it.
  std::function<bool()> has_keys;

  // Gives them to the view, as SetFocus does: nothing while it's minimized.
  std::function<void()> give;
};

// Gives the view the keys as [told] says they are its own, and takes them
// from no other window.
void GiveKeysAfter(Told told, const KeysWindow& window);

#endif  // RUNNER_WINDOW_KEYS_H_
