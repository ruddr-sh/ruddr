#include "sign_in_start.h"

#include <windows.h>
#include <winrt/Windows.Data.Json.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Storage.h>

#include <algorithm>
#include <cstdio>
#include <fstream>
#include <iterator>

#include "wsl_start.h"

namespace {

// The flag the app's entry or its package's startup task runs the app with,
// and the distro's after the entry's (sign_in_start.dart's SignInStart;
// package/AppxManifest.xml).
constexpr char kFlag[] = "--sign-in-start";
constexpr char kDistro[] = "--distro";

// How long after you sign in WSL starts, so that the machine settles first
// (run-anywhere/p1's n7).
constexpr DWORD kWaitMs = 3 * 60 * 1000;

// The file beside the app's others that says what the last start did.
constexpr wchar_t kSaid[] = L"sign-in-start.log";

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

// The folder the app keeps its files in (windows_package.dart's
// windowsKeepsIn): its package's own, else in Windows' local app data.
std::wstring KeepsIn() {
  try {
    const std::wstring folder{winrt::Windows::Storage::ApplicationData::Current()
                                  .LocalFolder()
                                  .Path()};
    return folder + L"\\ruddr";
  } catch (const winrt::hresult_error&) {
    // It runs from no package.
  }
  wchar_t folder[MAX_PATH];
  const DWORD length = ::ExpandEnvironmentStringsW(L"%LOCALAPPDATA%\\ruddr",
                                                   folder, MAX_PATH);
  return length > 0 && length <= MAX_PATH ? folder : L"";
}

// The distro the app keeps as the one its server last named, in the file it
// keeps it in (wsl.dart's WslFile); empty while it keeps none.
std::wstring KeptDistro() {
  try {
    std::ifstream file(KeepsIn() + L"\\wsl.json", std::ios::binary);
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

// Whether the app asked for a restart, and to be opened after it: by the
// mark it leaves in its package's folder (sign_in_start.dart's OpensAgain),
// which goes as it's found, so that it opens the window once.
bool TakeOpenAgain() {
  return ::DeleteFileW((KeepsIn() + L"\\open-again").c_str()) != 0;
}

// Whether WSL is on this PC, by its own file and its service, which its
// installer puts in after it (wsl.dart's WslExe.installed): with either
// missing, any call of wsl.exe reaches Windows' small one, which opens a
// window of Windows' own, "Press any key to install...", at each try.
bool HasWsl() {
  HKEY service = nullptr;
  if (::RegOpenKeyExW(HKEY_LOCAL_MACHINE,
                      L"SYSTEM\\CurrentControlSet\\Services\\WSLService", 0,
                      KEY_QUERY_VALUE, &service) != ERROR_SUCCESS) {
    return false;
  }
  ::RegCloseKey(service);
  wchar_t path[MAX_PATH];
  const DWORD length = ::ExpandEnvironmentStringsW(
      L"%ProgramFiles%\\WSL\\wsl.exe", path, MAX_PATH);
  return length > 0 && length <= MAX_PATH &&
         ::GetFileAttributesW(path) != INVALID_FILE_ATTRIBUTES;
}

// Whether this PC's processor is ARM's, as Windows says of the PC itself, not
// of this program, which is made for Intel's and AMD's and runs there too
// (windows_processor.dart). Ruddr's server isn't made for one yet, so there's
// none to start.
bool OnArm() {
  USHORT program = 0;
  USHORT machine = 0;
  return ::IsWow64Process2(::GetCurrentProcess(), &program, &machine) &&
         machine == IMAGE_FILE_MACHINE_ARM64;
}

// The first line with words that [pipe] holds, whose writer has gone; empty
// for none.
std::string FirstLineIn(HANDLE pipe) {
  DWORD held = 0;
  if (!::PeekNamedPipe(pipe, nullptr, 0, nullptr, &held, nullptr)) {
    return std::string();
  }
  std::string text(std::min<DWORD>(held, 1024), '\0');
  DWORD read = 0;
  if (text.empty() ||
      !::ReadFile(pipe, text.data(), static_cast<DWORD>(text.size()), &read,
                  nullptr)) {
    return std::string();
  }
  text.resize(read);
  const size_t from = text.find_first_not_of(" \r\n");
  if (from == std::string::npos) {
    return std::string();
  }
  return text.substr(from, text.find_first_of("\r\n", from) - from);
}

// Starts [distro], else WSL's default, and stays there for [seconds], by
// `wsl.exe [-d <distro>] --exec /bin/sleep <seconds>`, with no window, found
// as Windows finds it for the app, and stopped as its time is up, however
// late WSL ran its command. In a distro that runs already it starts nothing,
// and holds it as well. Start the WSL does the same (wsl.dart's
// WslExe.start), but Dart runs only in the engine, which the sign-in start
// keeps out.
WslRun RunWsl(const std::wstring& distro, int seconds) {
  if (!HasWsl()) {
    return {false, "it isn't on this PC", 0};
  }
  // Its words, read once it ended: few, so they wait in the pipe's own room.
  SECURITY_ATTRIBUTES inherited{static_cast<DWORD>(sizeof(inherited)), nullptr,
                                TRUE};
  HANDLE words = nullptr;
  HANDLE writes = nullptr;
  if (::CreatePipe(&words, &writes, &inherited, 64 * 1024)) {
    ::SetHandleInformation(words, HANDLE_FLAG_INHERIT, 0);
  }
  HANDLE nothing = ::CreateFileW(L"NUL", GENERIC_READ, FILE_SHARE_READ,
                                 &inherited, OPEN_EXISTING, 0, nullptr);
  STARTUPINFOW startup{};
  startup.cb = sizeof(startup);
  startup.dwFlags = STARTF_USESTDHANDLES;
  startup.hStdInput = nothing;
  startup.hStdOutput = writes;
  startup.hStdError = writes;
  std::wstring command = L"wsl.exe " +
                         (distro.empty() ? L"" : L"-d " + distro + L" ") +
                         L"--exec /bin/sleep " + std::to_wstring(seconds);
  const ULONGLONG from = ::GetTickCount64();
  PROCESS_INFORMATION process{};
  const BOOL started = ::CreateProcessW(
      nullptr, command.data(), nullptr, nullptr, TRUE, CREATE_NO_WINDOW,
      nullptr, nullptr, &startup, &process);
  const DWORD refused = started ? 0 : ::GetLastError();
  if (nothing != INVALID_HANDLE_VALUE) {
    ::CloseHandle(nothing);
  }
  if (writes != nullptr) {
    ::CloseHandle(writes);
  }
  WslRun run{false, "wsl.exe didn't run, error " + std::to_string(refused), 0};
  if (started) {
    ::CloseHandle(process.hThread);
    if (::WaitForSingleObject(process.hProcess,
                              static_cast<DWORD>(seconds) * 1000) ==
        WAIT_OBJECT_0) {
      DWORD code = 0;
      ::GetExitCodeProcess(process.hProcess, &code);
      run.end = "wsl.exe ended with " + std::to_string(static_cast<int>(code));
      const std::string said = FirstLineIn(words);
      if (!said.empty()) {
        run.end += ", \"" + said + "\"";
      }
    } else {
      ::TerminateProcess(process.hProcess, 1);
      run.stayed = true;
    }
    ::CloseHandle(process.hProcess);
    run.seconds = static_cast<int>((::GetTickCount64() - from) / 1000);
  }
  if (words != nullptr) {
    ::CloseHandle(words);
  }
  return run;
}

// The time here, as `2026-12-24 01:50:21`.
std::string Now() {
  SYSTEMTIME now;
  ::GetLocalTime(&now);
  char text[32];
  std::snprintf(text, sizeof(text), "%04d-%02d-%02d %02d:%02d:%02d", now.wYear,
                now.wMonth, now.wDay, now.wHour, now.wMinute, now.wSecond);
  return text;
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
  if (TakeOpenAgain()) {
    return false;
  }
  if (OnArm()) {
    return true;
  }
  ::Sleep(kWaitMs);
  if (distro.empty()) {
    distro = KeptDistro();
  }
  // wsl.exe's own words in UTF-8, as the app asks for them (wsl.dart).
  ::SetEnvironmentVariableW(L"WSL_UTF8", L"1");
  const std::wstring folder = KeepsIn();
  ::CreateDirectoryW(folder.c_str(), nullptr);
  // Open for a line at a time: each wsl.exe takes along whatever file is open
  // as it starts, and holding this one for its ten minutes, it would keep the
  // folder of a Ruddr removed meanwhile (A476).
  const std::wstring said = folder + L"\\" + kSaid;
  std::ofstream(said.c_str(), std::ios::binary | std::ios::trunc);
  StartWslAndHold({
      [&distro](int seconds) { return RunWsl(distro, seconds); },
      [](int seconds) { ::Sleep(static_cast<DWORD>(seconds) * 1000); },
      Now,
      [&said](const std::string& words) {
        std::ofstream(said.c_str(), std::ios::binary | std::ios::app) << words;
      },
  });
  return true;
}
