#ifndef RUNNER_SIGN_IN_START_H_
#define RUNNER_SIGN_IN_START_H_

#include <string>
#include <vector>

// The flag the app's entry or its package's startup task runs the app with
// (sign_in_start.dart's SignInStart; package/AppxManifest.xml).
constexpr char kSignInStart[] = "--sign-in-start";

// The run of the app's entry in Startup apps, or of its package's startup
// task (platform.md, *The app sets up its own server* and *How people get
// it*; sign_in_start.dart), when [arguments] start with its flag: it waits
// 3 minutes after you sign in, then starts WSL and holds it for 10 minutes,
// which gets a slow start to Ruddr's server (wsl_start.h), in the distro the
// entry names after `--distro`, or that the packaged app keeps, else WSL's
// default; on a PC with no WSL it runs nothing, and on one with an ARM
// processor, where no server of Ruddr's runs, it ends at once. It leaves what
// it did in `sign-in-start.log`, beside the app's other files. It opens no window and
// starts no engine, and returns true once done; for any other arguments it
// returns false at once, and so it does where the packaged app asked for a
// restart and to be opened after it, so that its window opens.
bool RunSignInStart(const std::vector<std::string>& arguments);

#endif  // RUNNER_SIGN_IN_START_H_
