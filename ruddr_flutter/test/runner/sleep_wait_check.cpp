// Has the computer go to sleep by the runner's rule (windows/runner/
// sleep_wait.h) for sleep_wait_test.dart. Its arguments are what happens, in
// turn:
//
//   sleep:answered   it goes to sleep, and the app is done with it at once
//   sleep:silent     it goes to sleep, and the app is never done with it
//   sleep:late       it goes to sleep, and the app is done with the sleep
//                    before this one, and never with this one
//   sleep:ends       it goes to sleep, and the app ends meanwhile
//   wake             Windows says that it's awake
//
// It prints what each came to: for a sleep, whether the computer went on as
// the app was done with it, or as Windows waited no longer; and for a wake,
// whether the app was told.
#include <chrono>
#include <cstdlib>
#include <iostream>
#include <string>
#include <thread>

#include "sleep_wait.h"

int main(int count, char** steps) {
  using Clock = std::chrono::steady_clock;
  // How long Windows waits here: long, where the app is done with it.
  constexpr std::chrono::milliseconds kLong{20000};
  constexpr std::chrono::milliseconds kShort{300};
  SleepWait wait;
  std::string said;
  for (int at = 1; at < count; ++at) {
    const std::string step = steps[at];
    if (!said.empty()) said += "; ";
    if (step == "wake") {
      said += wait.Wakes() ? "told awake" : "not told";
      continue;
    }
    const std::string how = step.substr(step.find(':') + 1);
    const bool goes_on = how == "answered" || how == "ends";
    if (!goes_on && how != "silent" && how != "late") {
      std::cerr << "no step: " << step << "\n";
      return 64;
    }
    const auto most = goes_on ? kLong : kShort;
    const auto from = Clock::now();
    std::thread app;
    wait.Sleeps(
        [&](unsigned int sleep) {
          // The app is told on another thread, as its window's is.
          app = std::thread([&wait, how, sleep] {
            if (how == "answered") wait.Done(sleep);
            if (how == "late") wait.Done(sleep - 1);
            if (how == "ends") wait.Ends();
          });
        },
        most);
    const bool waited = Clock::now() - from >= most;
    if (app.joinable()) app.join();
    said += waited ? "slept, waiting no longer" : "slept as the app let it";
  }
  std::cout << said << "\n";
}
