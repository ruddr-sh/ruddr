import 'dart:io';

/// Process [pid]'s command line, as the system under [proc] tells it
/// (`<proc>/<pid>/cmdline`): its arguments in order, empty ones kept, the
/// terminator after the last left out; null when it's gone or can't be
/// read. The one reader of a command line, for the agents found outside
/// Ruddr (OutsideSessions) and Machine's processes (SystemReader).
///
/// Throws [FormatException] for one that isn't UTF-8.
List<String>? commandAt(String proc, int pid) {
  try {
    final raw = File('$proc/$pid/cmdline').readAsStringSync();
    final arguments = raw.split('\x00');
    if (arguments.isNotEmpty && arguments.last.isEmpty) {
      arguments.removeLast();
    }
    return arguments;
  } on FileSystemException {
    return null;
  }
}
