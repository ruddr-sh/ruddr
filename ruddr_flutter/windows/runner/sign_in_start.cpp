#include "sign_in_start.h"

#include <windows.h>
#include <winrt/Windows.Data.Json.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Storage.h>

#include <fstream>
#include <iterator>

namespace {

// The flag the app's entry or its package's startup task runs the app with,
// and the distro's after the entry's (sign_in_start.dart's SignInStart;
// package/AppxManifest.xml).
constexpr char kFlag[] = "--sign-in-start";
constexpr char kDistro[] = "--distro";

// How long after you sign in WSL starts, so that the machine settles first
// (run-anywhere/p1's n7).
constexpr DWORD kWaitMs = 3 * 60 * 1000;

// How long its wsl.exe may run before it's stopped, as Start the WSL's is
// (startup.dart's StartStep.wsl).
constexpr DWORD kWithinMs = 30 * 1000;

std::wstring Utf16FromUtf8(const std::string& utf8) {
  if (utf8.empty()) {
    return std::wstring();
  }
  const int length = ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  std::wstring utf16(length, L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(),
                        static_cast<int>(utf8.size()), utf16.data(), length);
  return utf16;
}

// The distro the app keeps as the one its server last named, in the file it
// keeps it in (wsl.dart's WslFile), in its package's own folder
// (windows_package.dart's WindowsPackage.keepsIn); empty while it keeps
// none, and for an app with no package, whose entry names its distro.
std::wstring KeptDistro() {
  try {
    const std::wstring folder{winrt::Windows::Storage::ApplicationData::Current()
                                  .LocalFolder()
                                  .Path()};
    std::ifstream file(folder + L"\\ruddr\\wsl.json", std::ios::binary);
    const std::string text{std::istreambuf_iterator<char>(file),
                           std::istreambuf_iterator<char>()};
    winrt::Windows::Data::Json::JsonObject kept{nullptr};
    if (!winrt::Windows::Data::Json::JsonObject::TryParse(
            winrt::to_hstring(text), kept)) {
      return std::wstring();
    }
    return std::wstring{kept.GetNamedString(L"distro", L"")};
  } catch (const winrt::hresult_error&) {
    return std::wstring();
  }
}

// Starts [distro], else WSL's default, with Start the WSL's own command
// (wsl.dart's WslExe.start): `wsl.exe [-d <distro>] --exec /bin/true`, with
// no window, found as Windows finds it for the app, and stopped once it ran
// [kWithinMs]. In a distro that runs already it starts nothing: it runs
// /bin/true there. Dart, which Start the WSL is written in, runs only in the
// engine, which the sign-in start keeps out.
void StartWsl(const std::wstring& distro) {
  SECURITY_ATTRIBUTES inherited{static_cast<DWORD>(sizeof(inherited)), nullptr,
                                TRUE};
  HANDLE nothing = ::CreateFileW(L"NUL", GENERIC_READ | GENERIC_WRITE,
                                 FILE_SHARE_READ | FILE_SHARE_WRITE,
                                 &inherited, OPEN_EXISTING, 0, nullptr);
  STARTUPINFOW startup{};
  startup.cb = sizeof(startup);
  startup.dwFlags = STARTF_USESTDHANDLES;
  startup.hStdInput = nothing;
  startup.hStdOutput = nothing;
  startup.hStdError = nothing;
  std::wstring command = L"wsl.exe " +
                         (distro.empty() ? L"" : L"-d " + distro + L" ") +
                         L"--exec /bin/true";
  PROCESS_INFORMATION process{};
  const BOOL started = ::CreateProcessW(
      nullptr, command.data(), nullptr, nullptr, TRUE, CREATE_NO_WINDOW,
      nullptr, nullptr, &startup, &process);
  if (nothing != INVALID_HANDLE_VALUE) {
    ::CloseHandle(nothing);
  }
  if (!started) {
    return;
  }
  ::CloseHandle(process.hThread);
  if (::WaitForSingleObject(process.hProcess, kWithinMs) != WAIT_OBJECT_0) {
    ::TerminateProcess(process.hProcess, 1);
  }
  ::CloseHandle(process.hProcess);
}

}  // namespace

bool RunSignInStart(const std::vector<std::string>& arguments) {
  if (arguments.empty() || arguments[0] != kFlag) {
    return false;
  }
  std::wstring distro;
  for (size_t at = 1; at + 1 < arguments.size(); ++at) {
    if (arguments[at] == kDistro) {
      distro = Utf16FromUtf8(arguments[at + 1]);
    }
  }
  ::Sleep(kWaitMs);
  StartWsl(distro.empty() ? KeptDistro() : distro);
  return true;
}
