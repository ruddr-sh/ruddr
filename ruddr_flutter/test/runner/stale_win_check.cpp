// Reads one message through the runner's rule for a stale Windows key
// (windows/runner/stale_win.h), for stale_win_test.dart, on a thread's
// keyboard state and a keyboard of its own: the message, the keys the
// thread holds, the keys the keyboard holds and the message's key are
// named in its arguments, as `KeyDown LWin,Ctrl - V`, a `-` for none. It
// prints `wrote` and the keys the state it wrote back holds, or
// `untouched` and the keys the thread still holds, as it wrote none:
// `wrote Ctrl`, or `untouched LWin`.
#include <cstdio>
#include <map>
#include <set>
#include <string>

#include "stale_win.h"

namespace {

// The messages the arguments name, by their codes.
const std::map<std::string, unsigned int> kMessages = {
    {"KeyDown", 0x0100}, {"KeyUp", 0x0101},
    {"SysKeyDown", 0x0104}, {"Char", 0x0102},
};

// The keys the arguments name, by their virtual-key codes.
const std::map<std::string, int> kKeys = {
    {"Ctrl", 0x11}, {"LCtrl", 0xA2}, {"LWin", 0x5B}, {"RWin", 0x5C},
    {"V", 0x56},
};

std::set<int> KeysOf(const std::string& list) {
  std::set<int> keys;
  if (list == "-") {
    return keys;
  }
  std::string::size_type from = 0;
  while (from <= list.size()) {
    const auto comma = list.find(',', from);
    const auto name = list.substr(
        from, comma == std::string::npos ? std::string::npos : comma - from);
    keys.insert(kKeys.at(name));
    if (comma == std::string::npos) {
      break;
    }
    from = comma + 1;
  }
  return keys;
}

// The keys [state] holds, by their names, `-` for none.
std::string HeldIn(const unsigned char state[256]) {
  std::string held;
  for (const auto& [name, key] : kKeys) {
    if ((state[key] & 0x80) != 0) {
      held += held.empty() ? name : "," + name;
    }
  }
  return held.empty() ? "-" : held;
}

}  // namespace

int main(int argc, char** argv) {
  if (argc != 5) {
    std::fprintf(
        stderr,
        "usage: stale_win_check <message> <thread> <keyboard> <key>\n");
    return 64;
  }
  unsigned char thread[256] = {};
  for (const int key : KeysOf(argv[2])) {
    thread[key] = 0x80;
  }
  const std::set<int> keyboard = KeysOf(argv[3]);
  std::string wrote;
  const Keyboards keyboards{
      [&](unsigned char state[256]) {
        for (int key = 0; key < 256; key++) {
          state[key] = thread[key];
        }
        return true;
      },
      [&](int key) { return keyboard.count(key) > 0; },
      [&](const unsigned char state[256]) { wrote = HeldIn(state); },
  };
  ReleaseStaleWinBefore(kMessages.at(argv[1]),
                        static_cast<unsigned int>(kKeys.at(argv[4])),
                        keyboards);
  if (wrote.empty()) {
    std::printf("untouched %s\n", HeldIn(thread).c_str());
  } else {
    std::printf("wrote %s\n", wrote.c_str());
  }
  return 0;
}
