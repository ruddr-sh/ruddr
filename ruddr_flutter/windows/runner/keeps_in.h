#ifndef RUNNER_KEEPS_IN_H_
#define RUNNER_KEEPS_IN_H_

#include <string>

// The folder the app keeps its files in (windows_package.dart's
// windowsKeepsIn): its package's own, else in Windows' local app data.
std::wstring KeepsIn();

#endif  // RUNNER_KEEPS_IN_H_
