import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Every call's time (S155), the one thing Serverpod's session log can't
/// keep on SQLite: one line per call in the hour's file of [folder],
/// `2026-11-21T09.jsonl`, `{"at":…,"call":"decisions.answer","ms":412}`,
/// written a second after the first line that waits, the files older than
/// [kept] deleted as each new hour's begins. Read back by [read], for each
/// call's median, 95th percentile and slowest (`tool/call_times.dart`).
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
  void record(String call, Duration took) {
    if (_closed) return;
    final at = _now().toUtc();
    _waiting.add((
      at: at,
      line: jsonEncode({
        'at': at.toIso8601String(),
        'call': call,
        'ms': took.inMicroseconds / 1000,
      }),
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
    final directory = Directory(folder);
    if (!await directory.exists()) return times;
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
        if (json case {
          'at': final String at,
          'call': final String call,
          'ms': final num ms,
        } when !DateTime.parse(at).isBefore(since)) {
          (times[call] ??= []).add(ms.toDouble());
        }
      }
    }
    return times;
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
