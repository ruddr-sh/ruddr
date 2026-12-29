#ifndef RUNNER_WINDOW_KEYS_H_
#define RUNNER_WINDOW_KEYS_H_

#include <functional>

// Gives the keys back to what had them inside the app, whenever its window is
// the one in front (A552, A562): the app's view, or a window inside it, as a
// web page's, which takes them with a click in the page.
//
// Windows gives the keys to a window as it's activated, and the window hands
// them on. But it lets nobody take them while the window is minimized. Back
// from the desktop by Win+D, Windows activates the window first and restores
// it after, and tells it no more than its new size: in front, with what you
// type going nowhere until you clicked in it.

// What Windows tells the window.
enum class Told {
  // It's to be minimized: Windows takes the keys from it first, and tells it
  // that it left after.
  kMinimizing,

  kActivated,
  kDeactivated,

  // It has a size now, as it's restored, maximized or resized.
  kSized,
};

// The window: Win32's, or a test's. What has the keys is known by its handle.
struct KeysWindow {
  // Whether it's the window in front, of all programs'.
  std::function<bool()> in_front;

  std::function<bool()> minimized;

  // The window of the app's own with the keys: the view, one inside it, or
  // one Windows opened for it, as a dialog; null for none of them.
  std::function<void*()> holder;

  // Whether [holder] is the view or a window inside it, there still.
  std::function<bool(void* holder)> inside;

  // Gives them to a window inside it, or, for null, to the view, as SetFocus
  // does: nothing while it's minimized, nor to one that's gone or takes none,
  // as a web page's while the page sleeps out of sight.
  std::function<void(void* holder)> give;
};

class WindowKeys {
 public:
  explicit WindowKeys(KeysWindow window);

  // Keeps what has the keys as the window leaves, and gives them back to it as
  // [told] says they are the window's own again: to the view where that one is
  // gone or takes none. They're taken from no other window.
  void After(Told told);

 private:
  // The view or the window inside it with the keys; null for neither.
  void* Holder() const;

  void Give();

  KeysWindow window_;

  // What had them as the window last left; null before it first did.
  void* had_ = nullptr;
};

#endif  // RUNNER_WINDOW_KEYS_H_
