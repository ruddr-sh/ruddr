// Starts Ruddr by the runner's rule (windows/runner/one_ruddr.h) for
// one_ruddr_test.dart, on a Windows of its own, which has a door, a clock and
// the Ruddrs that run. Its arguments are what happens, in turn:
//
//   open[:<argument>,…]    you open Ruddr, or something does with these
//                          arguments
//   at-once:<count>        that many starts at once, the first of which has
//                          its engine starting until the others wait for it
//   reopen[:<argument>,…]  the one that runs starts the installed app to take
//                          its place, then closes
//   minimize | hide | behind | undrawn
//                          how the window of the one opened last stands
//   hang | wake            it answers nobody, then does again
//   goes-on                its app says it goes on once its window is closed
//   close | closed         its window is asked to close, then has closed where
//                          that ends it
//   goes                   the window of one that ends goes: Windows hides it
//                          first
//   windows-ends           Windows ends it, for an update
//   drawn                  one started closed, by --closed, has its first
//                          frame drawn
//   stuck                  a start before it hangs in the door
//
// It prints each Ruddr that runs, by its number as they opened, how its window
// stands, the arguments its app was given, whether its app has its window for
// closed or for open where it isn't, or was told of it as it ended, and how
// long the last start took, in seconds, when it took any.
#include <algorithm>
#include <chrono>
#include <condition_variable>
#include <deque>
#include <iostream>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

#include "closed_window.h"
#include "one_ruddr.h"

struct Ruddr {
  int number;
  std::string given;
  ClosedWindow window;
  bool drawn = true;
  // Shown by another before its app drew it.
  bool blank = false;
  bool hidden = false;
  bool minimized = false;
  bool hangs = false;
  bool ended = false;
  std::vector<Ask> told;
  // Whether its app has its window for closed, as it was told, and whether it
  // was told anything as it ended.
  bool app_closed = false;
  bool told_ending = false;

  // Windows shows its window, or hides it, and tells it so.
  void Turn(bool hides) {
    if (hides == hidden) return;
    hidden = hides;
    if (!window.Tells(!hidden)) return;
    app_closed = hidden;
    told_ending = window.ends();
  }
};

class Desk {
 public:
  void Do(const std::string& step) {
    const auto colon = step.find(':');
    const std::string what = step.substr(0, colon);
    const std::string with =
        colon == std::string::npos ? "" : step.substr(colon + 1);
    if (what == "open") {
      Start(ListOf(with));
    } else if (what == "at-once") {
      at_once_ = std::stoi(with);
      std::vector<std::thread> starts;
      for (int each = 0; each < at_once_; ++each) {
        starts.emplace_back([this] { Start({}); });
      }
      for (auto& start : starts) start.join();
      at_once_ = 1;
    } else if (what == "reopen") {
      Ruddr& old = ruddrs_.back();
      Start(ListOf("--replaces-running" + (with.empty() ? "" : "," + with)));
      old.ended = true;
    } else if (what == "stuck") {
      in_door_ = true;
    } else if (what == "minimize") {
      ruddrs_.back().minimized = true;
      front_ = 0;
    } else if (what == "hide") {
      ruddrs_.back().Turn(true);
      front_ = 0;
    } else if (what == "undrawn") {
      ruddrs_.back().window = ClosedWindow();
      ruddrs_.back().drawn = false;
      front_ = 0;
    } else if (what == "behind") {
      front_ = 0;
    } else if (what == "hang") {
      ruddrs_.back().hangs = true;
    } else if (what == "wake") {
      for (Ruddr& ruddr : ruddrs_) {
        if (!ruddr.hangs) continue;
        ruddr.hangs = false;
        for (const Ask ask : ruddr.told) Answers(ask, WindowOf(ruddr));
      }
    } else if (what == "goes-on") {
      ruddrs_.back().window.GoesOn(true);
    } else if (what == "close") {
      Ruddr& ruddr = ruddrs_.back();
      if (ruddr.window.Hides(!ruddr.hidden)) {
        ruddr.Turn(true);
        front_ = 0;
      }
    } else if (what == "goes") {
      ruddrs_.back().Turn(true);
    } else if (what == "closed") {
      for (Ruddr& ruddr : ruddrs_) ruddr.ended |= ruddr.window.ends();
    } else if (what == "windows-ends") {
      ruddrs_.back().window.SystemEnds(true);
    } else if (what == "drawn") {
      Ruddr& ruddr = ruddrs_.back();
      ruddr.drawn = true;
      // Its app shows the window that you opened meanwhile, or has it for
      // closed.
      if (ruddr.window.Drawn()) {
        ruddr.Turn(false);
        front_ = ruddr.number;
      } else {
        ruddr.app_closed = true;
      }
    } else {
      std::cerr << "no step: " << step << "\n";
      std::exit(64);
    }
  }

  std::string Says() const {
    std::ostringstream says;
    for (const Ruddr& ruddr : ruddrs_) {
      if (ruddr.ended) continue;
      if (says.tellp() > 0) says << "; ";
      says << ruddr.number << " "
           << (ruddr.hangs                    ? "hangs"
               : ruddr.window.ends()          ? "closes"
               : ruddr.blank                  ? "blank"
               : !ruddr.drawn                 ? "not drawn yet"
               : ruddr.hidden                 ? "hidden"
               : ruddr.minimized              ? "minimized"
               : ruddr.number == front_       ? "in front"
                                              : "behind");
      if (!ruddr.given.empty()) says << ", given " << ruddr.given;
      if (ruddr.told_ending) {
        says << ", its app told of it";
      } else if (ruddr.drawn && !ruddr.window.ends() &&
                 ruddr.app_closed != ruddr.hidden) {
        says << ", its app has it " << (ruddr.app_closed ? "closed" : "open");
      }
    }
    if (took_ > 0) says << "; after " << took_ / 1000 << " s";
    return says.str();
  }

 private:
  static std::vector<std::string> ListOf(const std::string& commas) {
    std::vector<std::string> list;
    std::istringstream from(commas);
    for (std::string each; std::getline(from, each, ',');) {
      list.push_back(each);
    }
    return list;
  }

  // Windows, as one start asks it.
  StartCalls Calls() {
    return {
        [this](int ms) {
          std::unique_lock<std::mutex> lock(desk_);
          ++waiting_;
          changed_.notify_all();
          const bool came = at_once_ > 1
                                ? (changed_.wait(lock, [this] {
                                     return !in_door_;
                                   }),
                                   true)
                                : !in_door_;
          --waiting_;
          if (came) {
            in_door_ = true;
          } else {
            took_ += ms;
          }
          return came;
        },
        [this] { Leave(); },
        [this] {
          std::unique_lock<std::mutex> lock(desk_);
          std::vector<uintptr_t> running;
          for (const Ruddr& ruddr : ruddrs_) {
            if (!ruddr.ended) running.push_back(ruddr.number);
          }
          return running;
        },
        [this](uintptr_t number, Ask ask, int ms) {
          std::unique_lock<std::mutex> lock(desk_);
          Ruddr& ruddr = ruddrs_[number - 1];
          if (ruddr.hangs) {
            took_ += ms;
            return Answer::kNone;
          }
          return Answers(ask, WindowOf(ruddr));
        },
        [this](uintptr_t number, Ask ask) {
          std::unique_lock<std::mutex> lock(desk_);
          ruddrs_[number - 1].told.push_back(ask);
        },
    };
  }

  void Start(std::vector<std::string> arguments) {
    took_ = 0;
    const StartFor start = StartOf(arguments);
    if (!Opens(start, Calls())) return;
    std::unique_lock<std::mutex> lock(desk_);
    // Its engine starts, and the others at once with it come to the door
    // meanwhile. A rule with no door never has them there.
    changed_.wait_for(lock, std::chrono::seconds(2), [this] {
      return waiting_ == at_once_ - 1;
    });
    std::string given;
    for (const std::string& argument : arguments) {
      given += (given.empty() ? "" : " ") + argument;
    }
    ruddrs_.push_back({static_cast<int>(ruddrs_.size()) + 1, given});
    Ruddr& ruddr = ruddrs_.back();
    if (std::find(arguments.begin(), arguments.end(), "--closed") !=
        arguments.end()) {
      ruddr.drawn = false;
      ruddr.hidden = true;
    } else {
      ruddr.window.Tells(true);
      front_ = ruddr.number;
    }
    lock.unlock();
    Leave();
  }

  void Leave() {
    std::unique_lock<std::mutex> lock(desk_);
    in_door_ = false;
    changed_.notify_all();
  }

  // The window of [ruddr], as Windows does what it's asked.
  AskedWindow WindowOf(Ruddr& ruddr) {
    return {
        [&ruddr] { return ruddr.window.ends(); },
        [&ruddr] { return ruddr.window.Opens(); },
        [&ruddr] { return ruddr.minimized; },
        // Restored, a hidden one shows too.
        [&ruddr] {
          ruddr.minimized = false;
          ruddr.Turn(false);
        },
        [&ruddr] {
          ruddr.Turn(false);
          ruddr.blank = !ruddr.drawn;
        },
        [this, &ruddr] { front_ = ruddr.number; },
        [&ruddr] { ruddr.ended = true; },
    };
  }

  std::mutex desk_;
  std::condition_variable changed_;
  bool in_door_ = false;
  int waiting_ = 0;
  int at_once_ = 1;
  int took_ = 0;

  // A deque's stay where they are as others open.
  std::deque<Ruddr> ruddrs_;
  int front_ = 0;
};

int main(int count, char** arguments) {
  Desk desk;
  for (int at = 1; at < count; ++at) desk.Do(arguments[at]);
  std::cout << desk.Says() << "\n";
}
