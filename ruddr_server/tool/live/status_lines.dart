// Claude's status line in a live run (S566). Since S268 the server labels
// a terminal with what Claude's status line shows, its model and effort
// among it (StatusLines, on `ruddr hook statusline`'s call), and the run
// gives its agent no token, so the hook sends no server anything. The run
// reads each line itself, through the server's own StatusLines, in the
// tool's process, which labels the line's terminal on the probe's core, as
// the server labels terminals on the owner's: a kit that runs on labels
// (`runsOn: labels`) sees a pick's model and effort there.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/machine/status_lines.dart';

import 'hooks.dart';

/// The lines Claude's status line kept in a folder (recordingHooks'
/// `lines`), each taken once, in the order they were drawn, by the
/// server's StatusLines, which labels their terminals through a gateway of
/// the probe's core: each while the gateway is live, so one kept while it
/// isn't waits for it, and as the hook reads its input, a byte that isn't
/// UTF-8 read as U+FFFD (`ruddr hook statusline`).
final class RunStatusLines {
  RunStatusLines._(this.folder, this._gateway, this._lines);

  /// Reads the lines kept in [folder] as they come, through [gateway], one
  /// of the probe's core. Close it before the core stops.
  static Future<RunStatusLines> start(String folder, HcGateway gateway) async {
    final directory = await Directory(folder).create(recursive: true);
    final read = RunStatusLines._(
      folder,
      gateway,
      StatusLines(
        labelsOf: (terminal) => gateway.terminals[terminal]?.labels,
        label: gateway.label,
      ),
    );
    read._watch = directory.watch().listen((_) => read._takeNew());
    read._live = gateway.connectedChanges.listen((live) {
      if (live) read._takeNew();
    });
    read._takeNew();
    return read;
  }

  /// Where the lines are kept.
  final String folder;

  final HcGateway _gateway;
  final StatusLines _lines;
  StreamSubscription<FileSystemEvent>? _watch;
  StreamSubscription<bool>? _live;
  final _taken = <String>{};
  final _taking = <Future<void>>[];

  /// Gives each line kept and not yet taken to the server's StatusLines,
  /// in the order they were drawn, its file's name is when, while the
  /// gateway is live: its terminals are hc's then.
  void _takeNew() {
    if (!_gateway.connected) return;
    final kept = [
      for (final file in Directory(folder).listSync())
        if (file is File &&
            file.path.endsWith(statusLineEnding) &&
            !_taken.contains(file.path))
          file,
    ]..sort((a, b) => _drawn(a).compareTo(_drawn(b)));
    for (final file in kept) {
      _taken.add(file.path);
      final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
      final at = text.indexOf('\n');
      // A line drawn in no terminal hc runs labels none.
      if (at <= 0) continue;
      final terminal = text.substring(0, at);
      _taking.add(
        _lines.take(
          terminal,
          text.substring(at + 1),
          started: _gateway.terminals[terminal]?.createdMs,
        ),
      );
    }
  }

  /// When the line in [file] was drawn, in nanoseconds since the epoch.
  static int _drawn(File file) {
    final name = file.uri.pathSegments.last;
    return int.tryParse(
          name.substring(0, name.length - statusLineEnding.length),
        ) ??
        0;
  }

  /// Takes what came meanwhile, while the gateway is live, stops reading,
  /// and ends once each line it took is labelled.
  Future<void> close() async {
    await _watch?.cancel();
    await _live?.cancel();
    _takeNew();
    await Future.wait(_taking);
  }
}
