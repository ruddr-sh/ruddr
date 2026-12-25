// Runs the runner's asks of Windows (windows/runner/windows_asks.h) for
// windows_asks_test.dart, on a Windows of its own. Each argument is what comes
// next on the window's thread:
//
//   ask <what>       the app has Windows asked for <what>, which it does at
//                    once
//   ask slow <what>  the same, where Windows holds it until `Windows goes on`,
//                    or for 5 s at most, and then says it was held
//   Windows goes on  Windows does what it held
//   read <what>      the window reads <what>, a message of its own
//   hear             the window waits for the next answer, and gives it
//   close            the window closes, as Windows goes on with what it held
//
// It prints what happened, in its order, and `off the window's thread` or `on
// it` where the thread tells.
#include <chrono>
#include <condition_variable>
#include <iostream>
#include <memory>
#include <mutex>
#include <string>
#include <thread>

#include "windows_asks.h"

int main(int count, char** arguments) {
  const auto window = std::this_thread::get_id();
  std::mutex mutex;
  std::condition_variable changed;
  bool goes_on = false;
  int came = 0;

  const auto say = [&](const std::string& words) {
    const std::lock_guard<std::mutex> lock(mutex);
    std::cout << words << "\n";
  };
  const auto thread = [&] {
    return std::this_thread::get_id() == window ? ", on it"
                                                : ", off the window's thread";
  };

  auto asks = std::make_unique<WindowsAsks>(
      [](const std::function<void()>& work) { work(); },
      [&] {
        const std::lock_guard<std::mutex> lock(mutex);
        came++;
        changed.notify_all();
      });
  const auto go_on = [&] {
    const std::lock_guard<std::mutex> lock(mutex);
    goes_on = true;
    changed.notify_all();
  };

  for (int at = 1; at < count; at++) {
    const std::string step = arguments[at];
    if (step.rfind("ask ", 0) == 0) {
      const bool slow = step.rfind("ask slow ", 0) == 0;
      const std::string what = step.substr(slow ? 9 : 4);
      asks->Run([&, slow, what]() -> WindowsAsks::Answer {
        bool held = false;
        if (slow) {
          std::unique_lock<std::mutex> lock(mutex);
          held = !changed.wait_for(lock, std::chrono::seconds(5),
                                   [&] { return goes_on; });
        }
        say("Windows: " + what + thread() + (held ? ", held" : ""));
        return [&, what] { say("the app hears: " + what + thread()); };
      });
    } else if (step == "Windows goes on") {
      go_on();
    } else if (step.rfind("read ", 0) == 0) {
      say("the window reads: " + step.substr(5));
    } else if (step == "hear") {
      {
        std::unique_lock<std::mutex> lock(mutex);
        changed.wait(lock, [&] { return came > 0; });
        came--;
      }
      asks->GiveAnswers();
    } else if (step == "close") {
      go_on();
      asks = nullptr;
      say("the window has closed");
    }
  }
}
