import 'dart:io';

import '../whole_file.dart';
import 'late_start.dart' show Boot, bootOf;

/// How the installed server's last run ended, where nobody asked it to (S862):
/// what its log says as it starts again, since the run that ended couldn't.
///
/// Each run notes itself in the data folder as it begins ([began]) and as it's
/// asked to stop ([asked]). How systemd saw it end is beside it, in [endName],
/// written by the service's `ExecStopPost` (install.sh): its result, and the
/// status it left with or the signal that killed it. An end that left neither,
/// as when the PC, WSL or its power went, is unknown, and said so.
final class LastRun {
  LastRun(this.folder, {this.boot = bootOf});

  /// The data folder.
  final String folder;

  /// This machine's boot.
  final Future<Boot?> Function() boot;

  /// The run under way, by the boot it runs in, and [_wasAsked] under that
  /// once it's asked to stop.
  static const runName = 'last-run';

  /// How systemd saw the last run end: `$SERVICE_RESULT $EXIT_CODE
  /// $EXIT_STATUS`, as systemd.exec has them.
  static const endName = 'last-end';

  static const _wasAsked = 'asked to stop';

  File get _run => File('$folder/$runName');
  File get _end => File('$folder/$endName');

  String? _boot;

  /// Notes that this run begins. Gives how the one before it ended, in words;
  /// null where it was asked to, or this is the first.
  Future<String?> began() async {
    _boot = (await boot())?.id;
    final before = await _linesOf(_run);
    final end = await _linesOf(_end);
    if (await _end.exists()) await _end.delete();
    await writeFileWhole(_run.path, '$_boot\n');
    if (before.isEmpty || before.contains(_wasAsked)) return null;
    final how = end.isEmpty ? null : _wordsOf(end.first);
    if (how != null) return how;
    return before.first == _boot
        ? 'unknown'
        : 'unknown, and this machine has started again since';
  }

  /// Notes that this run was asked to stop.
  Future<void> asked() => writeFileWhole(_run.path, '$_boot\n$_wasAsked\n');

  static Future<List<String>> _linesOf(File file) async =>
      await file.exists() ? await file.readAsLines() : const [];

  /// What [told] by systemd says, in words; null where it says nothing.
  static String? _wordsOf(String told) => switch (told.trim().split(' ')) {
    ['oom-kill', ...] => 'killed: the machine was out of memory',
    ['timeout', ...] => 'killed: it took too long',
    [_, 'exited', final status] => 'by itself: status $status',
    [_, 'killed' || 'dumped', final signal] => 'killed: signal $signal',
    _ => null,
  };
}
