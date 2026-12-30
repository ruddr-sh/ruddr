cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "asking_channel.cpp"
  "call_notifications.cpp"
  "clock_icon.cpp"
  "copied_picture.cpp"
  "flutter_window.cpp"
  "keeps_in.cpp"
  "main.cpp"
  "network_marks.cpp"
  "one_ruddr.cpp"
  "running_ruddr.cpp"
  "sign_in_start.cpp"
  "stale_win.cpp"
  "stay_awake.cpp"
  "store_updates.cpp"
  "system_hours.cpp"
  "system_motion.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "window_keys.cpp"
  "window_place.cpp"
  "window_put.cpp"
  "windows_asks.cpp"
  "wsl_start.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# Add preprocessor definitions for the build version.
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

# The package of Windows' own, which windows/package.sh builds, says whose it
# is (Runner.rc).
if(DEFINED ENV{RUDDR_PACKAGE})
  target_compile_definitions(${BINARY_NAME} PRIVATE "RUDDR_PACKAGE")
endif()

# Disable Windows macros that collide with C++ standard library functions.
target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

# Add dependency libraries and include directories. Add any application-specific
# dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
# The interfaces of the networks Windows marks Private (network_marks.cpp).
target_link_libraries(${BINARY_NAME} PRIVATE "iphlpapi.lib")
# The word that the computer goes to sleep (stay_awake.cpp).
target_link_libraries(${BINARY_NAME} PRIVATE "powrprof.lib")
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib")
# The calls' Windows notifications and the Microsoft Store, through C++/WinRT
# (call_notifications.cpp, store_updates.cpp).
target_link_libraries(${BINARY_NAME} PRIVATE "runtimeobject.lib")
# C++20's coroutines in C++17. Without them C++/WinRT takes the older
# <experimental/coroutine>, which Visual Studio 2026 refuses and a later one
# removes (A448).
target_compile_options(${BINARY_NAME} PRIVATE /await:strict)
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)
