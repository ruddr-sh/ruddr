// Runs the start at sign-in's rule (windows/runner/wsl_start.h) for
// wsl_start_test.dart, on a WSL and a clock of its own, which starts as you
// sign in. Its arguments:
//
//   <s>         how long the distro takes to reach Ruddr's server, which
//               holds it from there
//   <wsl.exe>…  how each wsl.exe goes, in turn: `stays`, for as long as it's
//               asked to; or `<s>:<why>`, which ends that late, and why. The
//               last one stands for each after it.
//
// It prints what the rule says in its file, then what became of the server:
// WSL stops a distro 15 s after its last wsl.exe ended.
#include <algorithm>
#include <iostream>
#include <string>

#include "wsl_start.h"

int main(int count, char** arguments) {
  const int reaches_server = std::stoi(arguments[1]);
  int clock = 0;
  int tried = 0;
  bool server = false;
  StartWslAndHold({
      [&](int seconds) {
        const std::string goes =
            arguments[std::min(2 + tried++, count - 1)];
        const bool stays = goes == "stays";
        const auto colon = goes.find(':');
        const int ran = stays ? seconds : std::stoi(goes.substr(0, colon));
        clock += ran;
        server = server || ran + 15 > reaches_server;
        return WslRun{stays, stays ? "" : goes.substr(colon + 1), ran};
      },
      [&](int seconds) { clock += seconds; },
      [&] { return std::to_string(clock) + " s:"; },
      [](const std::string& words) { std::cout << words; },
  });
  std::cout << (server ? "The server holds WSL."
                       : "WSL stopped before its server.")
            << "\n";
}
