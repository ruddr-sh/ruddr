#ifndef RUNNER_ONE_RUDDR_H_
#define RUNNER_ONE_RUDDR_H_

#include <cstdint>
#include <functional>
#include <string>
#include <vector>

// One Ruddr a person (platform.md; A535): how a start of the app goes, where
// one may run already with the same places. It ends before any engine or
// window of its own is made, once the one that runs came forward.
//
// Starts go one at a time through a door, each until its app answers, so that
// of five at once one opens, and the others find it.

// What a start is for.
enum class StartFor {
  // You, from Start, the taskbar, its file or a notification.
  kYou,
  // Your sign-in, after a restart the app asked for.
  kSignIn,
  // Reopen, whose app closes itself once this one started.
  kReopen,
};

// What a start with [arguments] is for. Reopen's flag goes from them, so that
// the app has the view alone, as Reopen handed it.
StartFor StartOf(std::vector<std::string>& arguments);

// What a start asks a Ruddr that runs.
enum class Ask : uintptr_t {
  // Whether it's there, and no more.
  kThere = 1,
  // To bring its window forward.
  kForward = 2,
  // To end at once, saving nothing: another took its place while it hung.
  kReplaced = 3,
};

// What it answers. None at all, from one that hangs, is 0.
enum class Answer : uintptr_t {
  kNone = 0,
  // It stays, and did as it was asked.
  kStays = 1,
  // It's closing.
  kCloses = 2,
};

// How long the start before this one may take until its app answers.
constexpr int kStartMs = 30 * 1000;

// How long one that runs may take to answer: what Windows itself gives a
// window before it says it isn't responding.
constexpr int kAnswerMs = 5 * 1000;

// What a start asks of Windows: Win32's (running_ruddr.cpp), or a test's.
struct StartCalls {
  // Goes through the door, once the start before it is through; false when
  // that takes more than [ms].
  std::function<bool(int ms)> enter;

  // Lets the next start through.
  std::function<void()> leave;

  // Every Ruddr that runs with this one's places, by its window's handle.
  std::function<std::vector<uintptr_t>()> running;

  // Asks one of them, and gives its answer, or none after [ms].
  std::function<Answer(uintptr_t ruddr, Ask ask, int ms)> ask;

  // Tells one of them, which hears it once it answers again.
  std::function<void(uintptr_t ruddr, Ask ask)> tell;
};

// Whether this start opens the app. It's then still in the door, which it
// leaves once its app answers. Where one runs, it doesn't, and is through.
//
// One that hangs, or a start before it that does, doesn't keep you out: this
// one opens, and the other ends by itself if it ever answers again, before
// it writes or calls anything.
bool Opens(StartFor start, const StartCalls& calls);

// The app's window, as a start asks it: Win32's, or a test's.
struct AskedWindow {
  // Whether it's on its way to close.
  std::function<bool()> closes;

  // Whether it can show now. One not drawn yet shows by itself, once it is.
  std::function<bool()> shown;

  // Whether it's minimized.
  std::function<bool()> minimized;

  // Restores it, as it was before it was minimized.
  std::function<void()> restore;

  // Shows it, where it was hidden.
  std::function<void()> show;

  // Puts it in front of the others, with the keys.
  std::function<void()> front;

  // Ends the app at once.
  std::function<void()> end;
};

// Does as a start asks, and answers it.
Answer Answers(Ask ask, const AskedWindow& window);

#endif  // RUNNER_ONE_RUDDR_H_
