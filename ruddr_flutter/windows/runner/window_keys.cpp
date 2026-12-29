#include "window_keys.h"

#include <utility>

WindowKeys::WindowKeys(KeysWindow window) : window_(std::move(window)) {}

void WindowKeys::After(Told told) {
  switch (told) {
    case Told::kMinimizing:
    case Told::kDeactivated:
      // Minimized, it's told that it left with the keys taken already.
      if (void* holder = Holder()) had_ = holder;
      break;
    case Told::kActivated:
      Give();
      break;
    case Told::kSized:
      if (window_.in_front() && !window_.minimized() &&
          window_.holder() == nullptr) {
        Give();
      }
      break;
  }
}

void* WindowKeys::Holder() const {
  void* holder = window_.holder();
  return holder != nullptr && window_.inside(holder) ? holder : nullptr;
}

void WindowKeys::Give() {
  if (had_ != nullptr) {
    window_.give(had_);
    if (Holder() != nullptr) return;
  }
  window_.give(nullptr);
}
