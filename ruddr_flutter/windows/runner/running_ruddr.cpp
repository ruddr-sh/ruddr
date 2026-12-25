#include "running_ruddr.h"

#include <algorithm>
#include <utility>

namespace {

// The class of the window that answers, whose title is its Ruddr's places.
// Both, the message and the door's name are the same in every build: Reopen
// starts one from another.
constexpr wchar_t kClass[] = L"Ruddr.Running";

// A start asks by this message, whose first parameter is an Ask, and which
// returns an Answer.
constexpr UINT kAsk = WM_APP + 1;

}  // namespace

RunningRuddr::RunningRuddr(const std::wstring& places) : places_(places) {
  // A name takes no backslash but its own, after the session it's of.
  std::wstring name = places;
  std::replace(name.begin(), name.end(), L'\\', L'/');
  door_ = ::CreateMutexW(nullptr, FALSE, (L"Local\\Ruddr.Start:" + name).c_str());
}

RunningRuddr::~RunningRuddr() {
  if (answers_ != nullptr) ::DestroyWindow(answers_);
  Leave();
  if (door_ != nullptr) ::CloseHandle(door_);
}

StartCalls RunningRuddr::Calls() {
  return {
      [this](int ms) {
        if (door_ == nullptr) return false;
        const DWORD came =
            ::WaitForSingleObject(door_, static_cast<DWORD>(ms));
        // One whose program ended in the door left it open.
        in_door_ = came == WAIT_OBJECT_0 || came == WAIT_ABANDONED;
        return in_door_;
      },
      [this] { Leave(); },
      [this] {
        std::vector<uintptr_t> running;
        HWND found = nullptr;
        while ((found = ::FindWindowExW(HWND_MESSAGE, found, kClass,
                                        places_.c_str())) != nullptr) {
          running.push_back(reinterpret_cast<uintptr_t>(found));
        }
        return running;
      },
      [](uintptr_t ruddr, Ask ask, int ms) {
        const HWND window = reinterpret_cast<HWND>(ruddr);
        if (ask == Ask::kForward) {
          // Windows lets only the program you started, this one, take the
          // front, or hand it on.
          DWORD process = 0;
          ::GetWindowThreadProcessId(window, &process);
          ::AllowSetForegroundWindow(process);
        }
        DWORD_PTR answer = 0;
        return ::SendMessageTimeoutW(window, kAsk, static_cast<WPARAM>(ask), 0,
                                     SMTO_ABORTIFHUNG, static_cast<UINT>(ms),
                                     &answer)
                   ? static_cast<Answer>(answer)
                   : Answer::kNone;
      },
      [](uintptr_t ruddr, Ask ask) {
        ::SendNotifyMessageW(reinterpret_cast<HWND>(ruddr), kAsk,
                             static_cast<WPARAM>(ask), 0);
      },
  };
}

void RunningRuddr::AnswerBy(AskedWindow window) {
  window_ = std::move(window);
  WNDCLASSW window_class{};
  window_class.lpfnWndProc = WndProc;
  window_class.hInstance = ::GetModuleHandleW(nullptr);
  window_class.lpszClassName = kClass;
  ::RegisterClassW(&window_class);
  answers_ = ::CreateWindowExW(0, kClass, places_.c_str(), 0, 0, 0, 0, 0,
                               HWND_MESSAGE, nullptr, window_class.hInstance,
                               nullptr);
  if (answers_ != nullptr) {
    ::SetWindowLongPtrW(answers_, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(this));
  }
  Leave();
}

void RunningRuddr::Leave() {
  if (in_door_) ::ReleaseMutex(door_);
  in_door_ = false;
}

LRESULT CALLBACK RunningRuddr::WndProc(HWND window, UINT message,
                                       WPARAM wparam, LPARAM lparam) noexcept {
  const auto* that = reinterpret_cast<const RunningRuddr*>(
      ::GetWindowLongPtrW(window, GWLP_USERDATA));
  if (message == kAsk && that != nullptr) {
    return static_cast<LRESULT>(
        Answers(static_cast<Ask>(wparam), that->window_));
  }
  return ::DefWindowProcW(window, message, wparam, lparam);
}
