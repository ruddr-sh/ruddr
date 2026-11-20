import 'dart:io';

import 'package:ruddr_server/src/machine/this_machine.dart';

/// This machine's [tool], for a test that runs the real one, as Chromium
/// for the pages' pictures: by its variables, else on the test's PATH or in
/// the usual places, as ThisMachine searches them; null for none. The login
/// shell isn't asked: a test's PATH is the shell's it runs from.
String? toolHere(Tool tool) {
  final environment = Platform.environment;
  for (final variable in [tool.variable, ...tool.also]) {
    final named = environment[variable] ?? '';
    if (named.isNotEmpty) return named;
  }
  final home = environment['HOME'];
  final os = Platform.isMacOS ? MachineOs.macOS : MachineOs.linux;
  return ThisMachine.search(
    tool,
    [
      for (final folder in (environment['PATH'] ?? '').split(':'))
        if (folder.startsWith('/')) folder,
      ...ThisMachine.usualPlaces(os, home: home),
    ],
    apps: os == MachineOs.macOS
        ? ['/Applications', if (home != null) '$home/Applications']
        : const [],
  );
}
