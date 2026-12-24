#ifndef RUNNER_WSL_START_H_
#define RUNNER_WSL_START_H_

#include <functional>
#include <string>

// How the start at sign-in brings WSL up, and keeps it up until Ruddr's
// server does (A481).
//
// WSL stops a distro 15 s after the last wsl.exe on Windows that runs
// something in it ended, whatever still starts inside. The server holds it
// from there with a wsl.exe of its own (ruddr_server's wsl_hold.dart), but a
// PC just turned on can take longer than that to reach the server: its
// systemd has days of temporary files to clear first. So the wsl.exe that
// starts WSL stays for 10 minutes, whatever WSL does meanwhile.

// How one wsl.exe went: it stayed for all its time, or it ended before.
struct WslRun {
  // Whether it stayed for as long as it was asked to.
  bool stayed;

  // How it ended, in words, where it didn't stay.
  std::string end;

  // How long it ran.
  int seconds;
};

// What the start asks of Windows: Win32's (sign_in_start.cpp), or a test's.
struct WslCalls {
  // Runs a wsl.exe that starts WSL and stays there for [seconds], and
  // returns once it ended, or was stopped as its time was up.
  std::function<WslRun(int seconds)> run;

  // Waits for [seconds].
  std::function<void(int seconds)> wait;

  // The time, as the file says it.
  std::function<std::string()> now;

  // Adds [words] to the end of the file that says what the last start did.
  std::function<void(const std::string& words)> say;
};

// Starts WSL and holds it for 10 minutes. A wsl.exe that ends within its
// first minute didn't start it, as while WSL updates itself: another runs a
// minute later, 10 times at most. One that ends after that was ended by
// someone, as `wsl --shutdown` does, and none follows it. Each says a line:
// when it ran, as it starts, and how it went, once it's over.
void StartWslAndHold(const WslCalls& calls);

#endif  // RUNNER_WSL_START_H_
