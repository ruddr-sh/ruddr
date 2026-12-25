#include "windows_asks.h"

#include <utility>

WindowsAsks::WindowsAsks(
    std::function<void(const std::function<void()>& work)> within,
    std::function<void()> came)
    : came_(std::move(came)),
      thread_([this, within = std::move(within)] {
        within([this] { Work(); });
      }) {}

WindowsAsks::~WindowsAsks() {
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    ends_ = true;
  }
  asked_.notify_one();
  thread_.join();
}

void WindowsAsks::Run(Ask ask) {
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    asks_.push_back(std::move(ask));
  }
  asked_.notify_one();
}

void WindowsAsks::GiveAnswers() {
  std::deque<Answer> answers;
  {
    const std::lock_guard<std::mutex> lock(mutex_);
    answers.swap(answers_);
  }
  for (const Answer& give : answers) give();
}

void WindowsAsks::Work() {
  std::unique_lock<std::mutex> lock(mutex_);
  while (true) {
    asked_.wait(lock, [this] { return ends_ || !asks_.empty(); });
    if (asks_.empty()) return;
    Ask ask = std::move(asks_.front());
    asks_.pop_front();
    lock.unlock();
    Answer answer = ask();
    // What the ask held goes before its answer is given.
    ask = nullptr;
    lock.lock();
    answers_.push_back(std::move(answer));
    lock.unlock();
    came_();
    lock.lock();
  }
}
