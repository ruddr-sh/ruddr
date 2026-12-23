#ifndef RUNNER_SIGN_IN_START_H_
#define RUNNER_SIGN_IN_START_H_

#include <string>
#include <vector>

// The run of the app's entry in Startup apps, or of its package's startup
// task (platform.md, *The app sets up its own server* and *How people get
// it*; sign_in_start.dart), when [arguments] start with its flag: it waits
// 3 minutes after you sign in, then starts WSL with the app's Start the
// WSL's own command, in the distro the entry names after `--distro`, or that
// the packaged app keeps, else WSL's default; in one that runs already, as
// after a click on Start the WSL meanwhile, that command starts nothing. It
// opens no window and starts no engine, and returns true once done; for any
// other arguments it returns false at once.
bool RunSignInStart(const std::vector<std::string>& arguments);

#endif  // RUNNER_SIGN_IN_START_H_
