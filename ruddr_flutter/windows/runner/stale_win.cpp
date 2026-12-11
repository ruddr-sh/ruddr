#include "stale_win.h"

#ifdef _WIN32
#include <windows.h>
#endif

namespace {

// WM_KEYDOWN, WM_KEYUP, WM_SYSKEYDOWN and WM_SYSKEYUP, VK_LWIN and VK_RWIN,
// named here so that the rule builds without windows.h, as its unit test
// does.
constexpr unsigned int kKeyDown = 0x0100;
constexpr unsigned int kKeyUp = 0x0101;
constexpr unsigned int kSysKeyDown = 0x0104;
constexpr unsigned int kSysKeyUp = 0x0105;
constexpr int kLeftWin = 0x5B;
constexpr int kRightWin = 0x5C;

// The bit of a key's state that says it is held.
constexpr unsigned char kHeld = 0x80;

}  // namespace

void ReleaseStaleWinBefore(unsigned int message, unsigned int key,
                           const Keyboards& keyboards) {
  switch (message) {
    case kKeyDown:
    case kKeyUp:
    case kSysKeyDown:
    case kSysKeyUp:
      break;
    default:
      return;
  }
  unsigned char state[256];
  if (!keyboards.read_thread(state)) {
    return;
  }
  bool released = false;
  for (const int win : {kLeftWin, kRightWin}) {
    if (static_cast<unsigned int>(win) == key) {
      continue;
    }
    if ((state[win] & kHeld) != 0 && !keyboards.held(win)) {
      state[win] = static_cast<unsigned char>(state[win] & ~kHeld);
      released = true;
    }
  }
  if (released) {
    keyboards.write_thread(state);
  }
}

#ifdef _WIN32
Keyboards ThreadKeyboards() {
  return Keyboards{
      [](unsigned char state[256]) { return ::GetKeyboardState(state) != 0; },
      [](int key) { return (::GetAsyncKeyState(key) & 0x8000) != 0; },
      // SetKeyboardState takes the state as a pointer it doesn't write.
      [](const unsigned char state[256]) {
        ::SetKeyboardState(const_cast<unsigned char*>(state));
      },
  };
}
#endif
