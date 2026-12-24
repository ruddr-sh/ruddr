import 'dart:io';

import 'programs.dart';

// The Linux app's build as it carries its server (S282): its CMakeLists'
// install step, tool/carry_server.cmake, run by CMake as a Flutter build's
// install runs it.

/// Installs the Linux app built as [config], `Release`, `Profile` or
/// `Debug`, into [bundle], as its CMakeLists does: this package's own
/// tool/carry_server.cmake, copied into [app]'s tool/, beside the server
/// staged in [app]'s server/, included last by a runner's CMakeLists in
/// [app]'s linux/, and installed by CMake. Throws [StateError] in CMake's
/// words when it fails.
Future<void> installBuild({
  required String app,
  required String bundle,
  required String config,
}) async {
  await Directory('$app/tool').create(recursive: true);
  await File('tool/carry_server.cmake').copy('$app/tool/carry_server.cmake');
  await Directory('$app/linux').create(recursive: true);
  await File('$app/linux/CMakeLists.txt').writeAsString('''
cmake_minimum_required(VERSION 3.13)
project(runner NONE)
set(CMAKE_INSTALL_PREFIX "$bundle" CACHE PATH "" FORCE)
include("\${CMAKE_CURRENT_SOURCE_DIR}/../tool/carry_server.cmake")
''');
  final build = '$app/build/$config';
  for (final arguments in [
    ['-S', '$app/linux', '-B', build, '-DCMAKE_BUILD_TYPE=$config'],
    ['--install', build],
  ]) {
    final ran = await runProgram('cmake', arguments);
    if (ran.exitCode != 0) {
      throw StateError(
        'cmake ${arguments.join(' ')}: ${ran.stdout}${ran.stderr}',
      );
    }
  }
}
