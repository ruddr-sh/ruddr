#include "one_ruddr.h"

#include "sign_in_start.h"

namespace {

// What Reopen starts the installed app with, before its view (reopen.dart,
// InstalledApp.replaces).
constexpr char kReplaces[] = "--replaces-running";

}  // namespace

StartFor StartOf(std::vector<std::string>& arguments) {
  if (arguments.empty()) return StartFor::kYou;
  if (arguments[0] == kSignInStart) return StartFor::kSignIn;
  if (arguments[0] != kReplaces) return StartFor::kYou;
  arguments.erase(arguments.begin());
  return StartFor::kReopen;
}

bool Opens(StartFor start, const StartCalls& calls) {
  // A start before it that hangs keeps the door, and this one goes on
  // without it.
  calls.enter(kStartMs);
  if (start == StartFor::kReopen) return true;
  const Ask ask = start == StartFor::kSignIn ? Ask::kThere : Ask::kForward;
  for (const uintptr_t ruddr : calls.running()) {
    switch (calls.ask(ruddr, ask, kAnswerMs)) {
      case Answer::kStays:
        calls.leave();
        return false;
      case Answer::kCloses:
        break;
      case Answer::kNone:
        calls.tell(ruddr, Ask::kReplaced);
        break;
    }
  }
  return true;
}

Answer Answers(Ask ask, const AskedWindow& window) {
  if (window.closes()) return Answer::kCloses;
  if (ask == Ask::kReplaced) {
    window.end();
    return Answer::kCloses;
  }
  if (ask == Ask::kForward && window.shown()) {
    if (window.minimized()) {
      window.restore();
    } else {
      window.show();
    }
    window.front();
  }
  return Answer::kStays;
}
