import 'dart:convert';
import 'dart:io';
import '../timing/call_timing.dart';

/// A thread's file: a JSON line for each of its entries, in order, as a
/// decision's and a page's `thread.jsonl` keep their notes and replies, and
/// a chat thread's its agent's messages through `ruddr thread` (S94).
final class ThreadFile {
  const ThreadFile(this.path);

  final String path;

  /// Its entries in order; none before its first.
  Future<List<Map<String, Object?>>> read() => CallTiming.timed(
    CallPart.files,
    () async {
      final file = File(path);
      if (!await file.exists()) return [];
      return [
        for (final line in await file.readAsLines())
          if (line.trim().isNotEmpty) jsonDecode(line) as Map<String, Object?>,
      ];
    },
  );

  /// Adds [entry], its kind first and stamped [at] unless it carries a time
  /// of its own, the file written whole; returns it as written.
  Future<Map<String, Object?>> add(
    Map<String, Object?> entry,
    DateTime at,
  ) => CallTiming.timed(CallPart.files, () => _add(entry, at));

  Future<Map<String, Object?>> _add(
    Map<String, Object?> entry,
    DateTime at,
  ) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final before = await file.exists() ? await file.readAsString() : '';
    final stamped = {
      'kind': entry['kind'],
      'at': at.toUtc().toIso8601String(),
      ...entry,
    };
    final part = File('$path.part');
    await part.writeAsString('$before${jsonEncode(stamped)}\n', flush: true);
    await part.rename(path);
    return stamped;
  }
}
