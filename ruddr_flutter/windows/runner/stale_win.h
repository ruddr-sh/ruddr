#ifndef RUNNER_STALE_WIN_H_
#define RUNNER_STALE_WIN_H_

#include <functional>

// The Windows keys as the app's thread holds them, kept true to the keyboard
// (A261).
//
// A thread's keyboard state moves only with the key messages the thread
// reads (GetKeyState), so a Win press whose release went to another window,
// as Win+V's clipboard history takes it, stays held for the app. Flutter's
// embedder reads Win back from that state at each key and keeps it held, so
// the history's Ctrl+V came as Ctrl+Win+V, which pastes nothing, and Ctrl+S
// and every other shortcut that names its modifiers did nothing until Win
// was pressed again. Escape, which names none, acted all along.
// Before a key message goes on, a Win key the thread holds that the keyboard
// doesn't is released in the thread's state, so the embedder's own sync
// releases it for Flutter before the key arrives. Only the Win keys: the
// system takes their combinations, while Shift's or Ctrl's state read off
// the keyboard could change a key typed ahead of the thread.

// The thread's keyboard state and the keyboard's own, as the runner reads
// and writes them: Win32's ([ThreadKeyboards]), or a test's.
struct Keyboards {
  // Fills [state] with the thread's keyboard state, as GetKeyboardState
  // does; false when it can't.
  std::function<bool(unsigned char state[256])> read_thread;

  // Whether the keyboard holds [virtual_key] now, as GetAsyncKeyState says.
  std::function<bool(int virtual_key)> held;

  // Sets the thread's keyboard state to [state], as SetKeyboardState does.
  std::function<void(const unsigned char state[256])> write_thread;
};

// Before the thread translates and dispatches a message, [message] of
// [key], its wParam: when it's a key's, down or up, Alt's included, it
// releases in [keyboards]' thread state each Windows key held there that
// the keyboard doesn't hold, but [key] itself, and writes the state back
// once it released one. Any other message leaves the state as it is.
void ReleaseStaleWinBefore(unsigned int message, unsigned int key,
                           const Keyboards& keyboards);

#ifdef _WIN32
// The calling thread's keyboard state and the keyboard's, as Win32 reads
// and writes them.
Keyboards ThreadKeyboards();
#endif

#endif  // RUNNER_STALE_WIN_H_
