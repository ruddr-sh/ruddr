import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'model_build.dart';

/// Every call's time (S155), the one thing Serverpod's session log can't
/// keep on SQLite: one line per call in the hour's file of [folder],
/// `2026-11-21T09.jsonl`, `{"at":…,"call":"decisions.answer","ms":412}`,
/// written a second after the first line that waits, the files older than
/// [kept] deleted as each new hour's begins. Read back by [read], for each
/// call's median, 95th percentile and slowest (`tool/call_times.dart`).
/// Each chat's model a device's stream builds keeps its time in the same
/// files, a line of its own ([recordBuild]; S342), read back by
/// [readBuilds].
final class CallTimes {
  CallTimes({
    required this.folder,
    this.kept = const Duration(hours: 24),
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// Where the hour files are.
  final String folder;

  /// How long an hour's file is kept.
  final Duration kept;

  final DateTime Function() _now;
  final void Function(String message) _log;

  final _waiting = <({DateTime at, String line})>[];
  Timer? _flush;
  Future<void> _writing = Future.value();
  String? _hour;
  var _closed = false;

  /// Keeps that [call], as `decisions.answer`, took [took], ending now.
  void record(String call, Duration took) =>
      _keep({'call': call, 'ms': took.inMicroseconds / 1000});

  /// Keeps [build], a chat's model built for a device's stream, ending now
  /// (S342): `{"at":…,"model":26,"device":"desktop",…}`
  /// ([ModelBuild.toJson]).
  void recordBuild(ModelBuild build) => _keep(build.toJson());

  void _keep(Map<String, Object?> fields) {
    if (_closed) return;
    final at = _now().toUtc();
    _waiting.add((
      at: at,
      line: jsonEncode({'at': at.toIso8601String(), ...fields}),
    ));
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

  Future<void> _write(List<({DateTime at, String line})> lines) async {
    try {
      await Directory(folder).create(recursive: true);
      final byHour = <String, List<String>>{};
      for (final (:at, :line) in lines) {
        (byHour[hourOf(at)] ??= []).add(line);
      }
      for (final MapEntry(key: hour, value: lines) in byHour.entries) {
        if (hour != _hour) {
          _hour = hour;
          await _dropOld();
        }
        await File(
          '$folder/$hour.jsonl',
        ).writeAsString('${lines.join('\n')}\n', mode: FileMode.append);
      }
    } on Object catch (error) {
      _log('could not keep the calls\' times: $error');
    }
  }

  /// Deletes the hour files older than [kept].
  Future<void> _dropOld() async {
    final oldest = hourOf(_now().toUtc().subtract(kept));
    await for (final entry in Directory(folder).list()) {
      final name = entry.uri.pathSegments.last;
      if (!name.endsWith('.jsonl')) continue;
      if (name.substring(0, name.length - 6).compareTo(oldest) < 0) {
        await entry.delete();
      }
    }
  }

  Future<void> close() async {
    _closed = true;
    await flush();
  }

  /// The hour [at] falls in, in UTC, as its file names it: `2026-11-21T09`.
  static String hourOf(DateTime at) =>
      at.toUtc().toIso8601String().substring(0, 13);

  /// The calls kept in [folder] since [since], by call, each's times in
  /// milliseconds, in the order they came.
  static Future<Map<String, List<double>>> read(
    String folder, {
    required DateTime since,
  }) async {
    final times = <String, List<double>>{};
    for (final (at: _, :json) in await _linesOf(folder, since: since)) {
      if (json case {'call': final String call, 'ms': final num ms}) {
        (times[call] ??= []).add(ms.toDouble());
      }
    }
    return times;
  }

  /// The chats' models built kept in [folder] since [since] (S342), each
  /// with when it ended, in the order they came.
  static Future<List<({DateTime at, ModelBuild build})>> readBuilds(
    String folder, {
    required DateTime since,
  }) async => [
    for (final (:at, :json) in await _linesOf(folder, since: since))
      if (ModelBuild.fromJson(json) case final build?) (at: at, build: build),
  ];

  /// The lines kept in [folder] since [since], each with its time, in the
  /// order they came.
  static Future<List<({DateTime at, Map<String, Object?> json})>> _linesOf(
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

/// What a call's times say (S155): how many, the median, the 95th
/// percentile and the slowest, in milliseconds, nearest rank.
typedef CallSpread = ({int count, double median, double p95, double slowest});

/// [times]' spread; null for none.
CallSpread? spreadOf(List<double> times) {
  if (times.isEmpty) return null;
  final sorted = [...times]..sort();
  double rank(double share) =>
      sorted[((share * sorted.length).ceil() - 1).clamp(0, sorted.length - 1)];
  return (
    count: sorted.length,
    median: rank(0.5),
    p95: rank(0.95),
    slowest: sorted.last,
  );
}
