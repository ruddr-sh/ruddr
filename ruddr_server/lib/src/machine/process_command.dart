import 'dart:io';

import 'proc_file.dart';

/// Process [pid]'s command line, as the system under [proc] tells it
/// (`<proc>/<pid>/cmdline`): its arguments in order, empty ones kept, the
/// terminator after the last left out; null when it's gone or can't be
/// read. Linux's reader of a command line (ProcReader), which the server's
/// one reader of processes gives every part (S271).
///
/// Throws [FormatException] for one that isn't UTF-8.
List<String>? commandAt(String proc, int pid) {
  try {
    final raw = procText('$proc/$pid/cmdline');
    final arguments = raw.split('\x00');
    if (arguments.isNotEmpty && arguments.last.isEmpty) {
      arguments.removeLast();
    }
    return arguments;
  } on FileSystemException {
    return null;
  }
}
