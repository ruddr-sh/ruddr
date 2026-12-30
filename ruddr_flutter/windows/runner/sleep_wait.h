#ifndef RUNNER_SLEEP_WAIT_H_
#define RUNNER_SLEEP_WAIT_H_

#include <chrono>
#include <condition_variable>
#include <functional>
#include <mutex>

// The computer goes to sleep, and the app has a word to send first
// (stays_awake.dart). Windows says so on a thread of its own, which it gives
// about two seconds, and sleeps once that thread returns; the app is told on
// its window's. So the first waits for the second here, no longer than it may.
class SleepWait {
 public:
  // On Windows' thread, as the computer goes to sleep: has the app told by
  // [tells], given this sleep's number, and returns once it's done with it, or
  // after [most].
  void Sleeps(const std::function<void(unsigned int sleep)>& tells,
              std::chrono::milliseconds most) {
    std::unique_lock<std::mutex> lock(mutex_);
    if (ended_) return;
    asleep_ = true;
    const unsigned int sleep = ++sleep_;
    tells(sleep);
    changed_.wait_for(lock, most,
                      [this, sleep] { return ended_ || done_ == sleep; });
  }

  // The app is done with the sleep of this number: one from before, whose word
  // took longer than Windows waited, ends no later one's wait.
  void Done(unsigned int sleep) {
    const std::lock_guard<std::mutex> lock(mutex_);
    done_ = sleep;
    changed_.notify_all();
  }

  // The computer is awake: whether to tell the app, once for each sleep, where
  // Windows says so twice as you're there too.
  bool Wakes() {
    const std::lock_guard<std::mutex> lock(mutex_);
    const bool slept = asleep_;
    asleep_ = false;
    return slept;
  }

  // The app ends: nothing waits for it any more.
  void Ends() {
    const std::lock_guard<std::mutex> lock(mutex_);
    ended_ = true;
    changed_.notify_all();
  }

 private:
  std::mutex mutex_;
  std::condition_variable changed_;
  unsigned int sleep_ = 0;
  unsigned int done_ = 0;
  bool asleep_ = false;
  bool ended_ = false;
};

#endif  // RUNNER_SLEEP_WAIT_H_
