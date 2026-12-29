#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "keeps_in.h"
#include "one_ruddr.h"
#include "running_ruddr.h"
#include "sign_in_start.h"
#include "stale_win.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  // The app's entry in Startup apps, or its package's startup task, runs it
  // with its flag, which starts WSL, holds it until Ruddr's server does, and
  // ends here, before any console, COM, engine or window is made; or goes on
  // to its window, after a restart the app asked for (sign_in_start.h).
  if (RunSignInStart(command_line_arguments)) {
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  // Where one runs with the same places, its window comes forward and this
  // start ends here, before any engine or window is made (one_ruddr.h).
  RunningRuddr ruddr(KeepsIn());
  if (!Opens(StartOf(command_line_arguments), ruddr.Calls())) {
    ::CoUninitialize();
    return EXIT_SUCCESS;
  }

  flutter::DartProject project(L"data");

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 800);
  if (!window.Create(L"Ruddr", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);
  ruddr.AnswerBy(window.Asked());

  const Keyboards keyboards = ThreadKeyboards();
  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    // A Win press whose release another window took, as Win+V's clipboard
    // history does, stays held for no key that follows (stale_win.h).
    ReleaseStaleWinBefore(msg.message, static_cast<unsigned int>(msg.wParam),
                          keyboards);
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
