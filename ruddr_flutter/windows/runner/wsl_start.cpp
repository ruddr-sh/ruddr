#include "wsl_start.h"

namespace {

// How long WSL is held.
constexpr int kHeldMinutes = 10;

// A wsl.exe that ran for less didn't start WSL.
constexpr int kStartedAfter = 60;

// How long after one that didn't the next runs, and how many do at most.
constexpr int kAgainAfter = 60;
constexpr int kAgainAtMost = 10;

}  // namespace

void StartWslAndHold(const WslCalls& calls) {
  for (int again = 0;; ++again) {
    calls.say(calls.now() + " Starting WSL: ");
    const WslRun run = calls.run(kHeldMinutes * 60);
    if (run.stayed) {
      calls.say("held for " + std::to_string(kHeldMinutes) + " minutes\r\n");
      return;
    }
    calls.say(run.end +
              (run.seconds > 0
                   ? ", after " + std::to_string(run.seconds) + " s"
                   : "") +
              "\r\n");
    if (run.seconds >= kStartedAfter || again == kAgainAtMost) {
      return;
    }
    calls.wait(kAgainAfter);
  }
}
