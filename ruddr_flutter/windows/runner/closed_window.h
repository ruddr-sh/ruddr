#ifndef RUNNER_CLOSED_WINDOW_H_
#define RUNNER_CLOSED_WINDOW_H_

#include <utility>

// What closing the app's window does, on Windows and on Linux, whose runner
// takes this file too (platform.md, *With its window closed*; A546): it's
// hidden and Ruddr goes on without it, where the app said so
// (goes_on_closed.dart), or Ruddr ends.
//
// It's settled here at the moment the system asks, so that a start of Ruddr
// that comes just then finds the window closed, and opens it, or on its way to
// end, and opens a new one; never between the two.
class ClosedWindow {
 public:
  // Whether Ruddr goes on once the window is closed, from now on. Until the
  // app says so, it doesn't.
  void GoesOn(bool goes_on) { goes_on_ = goes_on; }

  // Whether the system ends the app now, for an update, or as you sign out or
  // shut down.
  void SystemEnds(bool ends) { system_ends_ = ends; }

  // The system asks to close it, [visible] or closed already: whether to hide
  // it. Otherwise it's on its way to end. You ask that of a window you see, so
  // one that's closed is asked by another program, or by the app's own Quit.
  bool Hides(bool visible) {
    if (goes_on_ && visible && !system_ends_) return true;
    ends_ = true;
    return false;
  }

  // Whether it's on its way to end.
  bool ends() const { return ends_ || system_ends_; }

  // The system has shown it or hidden it, whoever asked, and it's [visible]
  // now: whether to tell the app, which goes by this alone. Not as Ruddr ends,
  // whose window the system hides as it takes it away.
  bool Tells(bool visible) {
    if (visible) drawn_ = true;
    return !ends();
  }

  // The app, started with its window closed, has drawn its first frame:
  // whether you opened it meanwhile, so that it shows now.
  bool Drawn() {
    drawn_ = true;
    return std::exchange(opened_, false);
  }

  // You open it: whether it can show now. One that isn't drawn yet shows by
  // itself once it is.
  bool Opens() {
    if (!drawn_) opened_ = true;
    return drawn_;
  }

 private:
  bool goes_on_ = false;
  bool system_ends_ = false;
  bool ends_ = false;
  bool drawn_ = false;
  bool opened_ = false;
};

#endif  // RUNNER_CLOSED_WINDOW_H_
