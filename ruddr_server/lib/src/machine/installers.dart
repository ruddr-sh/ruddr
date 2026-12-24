import 'dart:io';

import 'this_machine.dart' show MachineOs;

/// The makers' own installers Ruddr runs (S580; startup.md, The first
/// minutes): `config/installers` beside the server, the one list that
/// install.sh offers from too. Each of its lines names a tool as the
/// machine finds it, the systems its maker's script installs it on,
/// `linux` and `macos`, and that script's command, split by tabs; a line
/// that starts with `#`, and an empty one, say nothing. A tool with no
/// line for a system has no installer there.
final class Installers {
  const Installers(this.path);

  /// The list's file, read each time it's asked: none there lists none.
  final String path;

  /// The command that installs [what], hc or an agent's own program, on
  /// [os], as its line gives it; null where none does, as for a list
  /// that's missing or can't be read.
  String? of(String what, MachineOs os) {
    final String text;
    try {
      text = File(path).readAsStringSync();
    } on FileSystemException {
      return null;
    }
    final system = switch (os) {
      MachineOs.linux => 'linux',
      MachineOs.macOS => 'macos',
    };
    for (final line in text.split('\n')) {
      if (line.startsWith('#')) continue;
      if (line.split('\t') case [
        final tool,
        final systems,
        final command,
      ] when tool == what && systems.split(' ').contains(system)) {
        return command.trim().isEmpty ? null : command.trim();
      }
    }
    return null;
  }
}
