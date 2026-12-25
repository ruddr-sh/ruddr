#ifndef RUNNER_WINDOWS_ASKS_H_
#define RUNNER_WINDOWS_ASKS_H_

#include <condition_variable>
#include <deque>
#include <functional>
#include <mutex>
#include <thread>

// What the runner asks of Windows and waits for, on a thread of its own and
// never on the window's (A549).
//
// Windows' notifications and its list of networks are COM objects of other
// programs. A call to one from the window's thread holds that thread, and
// while it waits COM reads the window's messages in the loop's place: it
// hands on that the window came to the front, and drops a command. A click on
// Ruddr in the taskbar is those two, in that order. Ruddr came to the front,
// took down the notification of the chat it showed, and the command to
// restore its window was lost in that wait: in front, and minimized still.
class WindowsAsks {
 public:
  // Gives an ask's answer to the app, on the window's thread.
  using Answer = std::function<void()>;

  // Asks Windows, on the asks' own thread, and returns what gives its answer.
  using Ask = std::function<Answer()>;

  // [within] runs the thread's work, given to it, inside what COM needs there.
  // [came] says, from that thread, that an answer waits for [GiveAnswers].
  WindowsAsks(std::function<void(const std::function<void()>& work)> within,
              std::function<void()> came);

  // Waits for what was asked before it, so that a notification taken down as
  // the window closes goes. The answers left are given to nobody.
  ~WindowsAsks();

  WindowsAsks(const WindowsAsks&) = delete;
  WindowsAsks& operator=(const WindowsAsks&) = delete;

  // Has [ask] run once those before it ended, and returns at once.
  void Run(Ask ask);

  // Gives each answer that came, in the order asked, on the calling thread.
  void GiveAnswers();

 private:
  void Work();

  const std::function<void()> came_;

  std::mutex mutex_;
  std::condition_variable asked_;
  std::deque<Ask> asks_;
  std::deque<Answer> answers_;
  bool ends_ = false;

  std::thread thread_;
};

#endif  // RUNNER_WINDOWS_ASKS_H_
