#ifndef RUNNER_RUNNING_RUDDR_H_
#define RUNNER_RUNNING_RUDDR_H_

#include <windows.h>

#include <string>

#include "one_ruddr.h"

// One Ruddr a person, as Windows holds it (one_ruddr.h has the rule): a mutex
// is the door each start goes through, and each Ruddr that runs has a window
// of no size, that nobody sees, which answers the starts after it. Windows
// takes both away with the program, however it ends.
class RunningRuddr {
 public:
  // [places] is the folder it keeps its files in (keeps_in.h): yours, the same
  // for each build, or one of its own, whose Ruddr runs beside yours.
  explicit RunningRuddr(const std::wstring& places);
  ~RunningRuddr();

  RunningRuddr(const RunningRuddr&) = delete;
  RunningRuddr& operator=(const RunningRuddr&) = delete;

  // What this start asks of Windows.
  StartCalls Calls();

  // Answers the starts after this one by [window] from now on, and lets the
  // next through the door.
  void AnswerBy(AskedWindow window);

 private:
  static LRESULT CALLBACK WndProc(HWND window, UINT message, WPARAM wparam,
                                  LPARAM lparam) noexcept;

  void Leave();

  const std::wstring places_;
  HANDLE door_ = nullptr;
  bool in_door_ = false;

  // The window that answers, and the app's, by which it does.
  HWND answers_ = nullptr;
  AskedWindow window_;
};

#endif  // RUNNER_RUNNING_RUDDR_H_
