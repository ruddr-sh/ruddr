#include "window_keys.h"

void GiveKeysAfter(Told told, const KeysWindow& window) {
  switch (told) {
    case Told::kActivated:
      window.give();
      break;
    case Told::kDeactivated:
      break;
    case Told::kSized:
      if (window.in_front() && !window.minimized() && !window.has_keys()) {
        window.give();
      }
      break;
  }
}
