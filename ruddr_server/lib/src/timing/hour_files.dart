import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../machine/disk_writes.dart';
import '../server_clock.dart';

/// Lines the server keeps for a while in the hour's file of [folder],
/// `2026-11-21T09.jsonl` (S155), each a JSON object with when it came, `at`:
/// the calls' times ([CallTimes]) and the devices' frames ([FrameTimes]).
/// They're written a second after the first line that waits, the files older
/// than [kept] deleted as each new hour's begins, and, once [start]ed, with
/// no line to begin one too. What can't be written is logged and dropped.
final class HourFiles {
  HourFiles({
    required this.folder,
    required this.kept,
    required this.what,
    this.most,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// Where the hour files are.
  final String folder;

  /// How long an hour's file is kept.
  final Duration kept;

  /// What the lines are, for the log: `the calls' times`.
  final String what;

  /// How many bytes the files hold together, at most: the oldest go for it as
  /// an hour's begins. An hour's own holds an eighth of that, and so do the
  /// lines that wait for the disk: one past either is dropped. Null for no
  /// such bound.
  final int? most;

  int? get _mostAnHour => switch (most) {
    final most? => most ~/ 8,
    null => null,
  };

  final DateTime Function() _now;
  final void Function(String message) _log;

  final _waiting = <({DateTime at, Uint8List line})>[];

  /// The bytes of the lines not written yet, those being written too.
  var _held = 0;
  Timer? _flush;
  Future<void> _writing = Future.value();
  String? _hour;
  Timer? _clears;
  var _clearing = false;
  var _closed = false;

  /// Has the files older than [kept] deleted now, and [every] so long from
  /// then on, whether a line comes or not.
  void start({Duration every = const Duration(hours: 1)}) {
    _clear();
    _clears ??= Timer.periodic(every, (_) => _clear());
  }

  void _clear() {
    if (_closed || _clearing) return;
    _clearing = true;
    _writing = _writing.then((_) async {
      try {
        if (await Directory(folder).exists()) await _dropOld();
      } on Object catch (error) {
        _log('could not delete the oldest of $what: $error');
      } finally {
        _clearing = false;
      }
    });
  }

  /// Keeps a line of [fields], come now.
  void keep(Map<String, Object?> fields) {
    if (_closed) return;
    final at = _now().toUtc();
    final line = utf8.encode(
      '${jsonEncode({'at': at.toIso8601String(), ...fields})}\n',
    );
    if (_mostAnHour case final most? when _held + line.length > most) return;
    _held += line.length;
    _waiting.add((at: at, line: line));
    _flush ??= Timer(const Duration(seconds: 1), flush);
  }

  /// Writes what waits now, each line in its hour's file.
  Future<void> flush() {
    _flush?.cancel();
    _flush = null;
    final lines = [..._waiting];
    _waiting.clear();
    if (lines.isEmpty) return _writing;
    return _writing = _writing.then((_) => _write(lines));
  }

  Future<void> _write(List<({DateTime at, Uint8List line})> lines) async {
    try {
      await Directory(folder).create(recursive: true);
      final byHour = <String, List<Uint8List>>{};
      for (final (:at, :line) in lines) {
        (byHour[hourOf(at)] ??= []).add(line);
      }
      for (final MapEntry(key: hour, value: lines) in byHour.entries) {
        if (hour != _hour) {
          _hour = hour;
          await _dropOld();
        }
        final file = File('$folder/$hour.jsonl');
        final bytes = await _fitting(file, lines);
        if (bytes.isEmpty) continue;
        await file.writeAsBytes(bytes, mode: FileMode.append);
      }
    } on Object catch (error) {
      DiskWrites.heard(error);
      _log('could not keep $what: $error');
    } finally {
      for (final (at: _, :line) in lines) {
        _held -= line.length;
      }
    }
  }

  /// [lines] together, up to the first that [file], their hour's, has no room
  /// for ([_mostAnHour]).
  Future<Uint8List> _fitting(File file, List<Uint8List> lines) async {
    final room = switch (_mostAnHour) {
      final most? => most - (await file.exists() ? await file.length() : 0),
      null => null,
    };
    final bytes = BytesBuilder(copy: false);
    for (final line in lines) {
      if (room != null && bytes.length + line.length > room) break;
      bytes.add(line);
    }
    return bytes.takeBytes();
  }

  /// Deletes the hour files older than [kept], then the oldest of the rest
  /// while they leave the hour's own no room in [most].
  Future<void> _dropOld() async {
    final oldest = hourOf(_now().toUtc().subtract(kept));
    final left = <({String hour, FileSystemEntity file})>[];
    await for (final entry in Directory(folder).list()) {
      final name = entry.uri.pathSegments.last;
      if (!name.endsWith('.jsonl')) continue;
      final hour = name.substring(0, name.length - 6);
      if (hour.compareTo(oldest) < 0) {
        await entry.delete();
      } else if (hour != _hour) {
        left.add((hour: hour, file: entry));
      }
    }
    final (most, own) = (this.most, _mostAnHour);
    if (most == null || own == null) return;
    left.sort((a, b) => b.hour.compareTo(a.hour));
    var held = 0;
    for (final (hour: _, :file) in left) {
      held += (await file.stat()).size;
      if (held > most - own) await file.delete();
    }
  }

  /// Writes what waits; nothing is kept from then on.
  Future<void> close() async {
    _closed = true;
    _clears?.cancel();
    await flush();
  }

  /// The hour [at] falls in, in UTC, as its file names it: `2026-11-21T09`.
  static String hourOf(DateTime at) =>
      at.toUtc().toIso8601String().substring(0, 13);

  /// The lines kept in [folder] since [since], each with its time, in the
  /// order they came.
  static Future<List<({DateTime at, Map<String, Object?> json})>> read(
    String folder, {
    required DateTime since,
  }) async {
    final lines = <({DateTime at, Map<String, Object?> json})>[];
    final directory = Directory(folder);
    if (!await directory.exists()) return lines;
    final files = [
      await for (final entry in directory.list())
        if (entry is File && entry.path.endsWith('.jsonl')) entry,
    ]..sort((a, b) => a.path.compareTo(b.path));
    final from = hourOf(since);
    for (final file in files) {
      final hour = file.uri.pathSegments.last.replaceAll('.jsonl', '');
      if (hour.compareTo(from) < 0) continue;
      for (final line in await file.readAsLines()) {
        if (line.trim().isEmpty) continue;
        final Object? json;
        try {
          json = jsonDecode(line);
        } on FormatException {
          continue;
        }
        if (json is! Map<String, Object?>) continue;
        final at = switch (json['at']) {
          final String at => DateTime.parse(at),
          _ => null,
        };
        if (at != null && !at.isBefore(since)) lines.add((at: at, json: json));
      }
    }
    return lines;
  }
}
