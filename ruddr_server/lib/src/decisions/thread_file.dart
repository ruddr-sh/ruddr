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

  /// Its first entry, read alone, its other lines never parsed; null
  /// before its first.
  ///
  /// Throws [FormatException] for a first line that isn't an entry.
  Future<Map<String, Object?>?> first() =>
      CallTiming.timed(CallPart.files, () async {
        final file = File(path);
        if (!await file.exists()) return null;
        final lines = file
            .openRead()
            .transform(utf8.decoder)
            .transform(const LineSplitter());
        await for (final line in lines) {
          if (line.trim().isEmpty) continue;
          return jsonDecode(line) as Map<String, Object?>;
        }
        return null;
      });

  /// Deletes it with its entries; none is left to delete when it never
  /// had one.
  Future<void> delete() async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  /// Adds [entry], its kind first and stamped [at] unless it carries a time
  /// of its own, the file written whole; returns it as written.
  Future<Map<String, Object?>> add(
    Map<String, Object?> entry,
    DateTime at,
  ) async => (await addAll([entry], at)).single;

  /// Adds [entries] in order, each as [add] adds one, in one write of the
  /// file: all of them kept, or none (S304). Returns them as written.
  Future<List<Map<String, Object?>>> addAll(
    List<Map<String, Object?>> entries,
    DateTime at,
  ) => CallTiming.timed(CallPart.files, () => _add(entries, at));

  Future<List<Map<String, Object?>>> _add(
    List<Map<String, Object?>> entries,
    DateTime at,
  ) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final before = await file.exists() ? await file.readAsString() : '';
    final stamped = [
      for (final entry in entries)
        {'kind': entry['kind'], 'at': at.toUtc().toIso8601String(), ...entry},
    ];
    final part = File('$path.part');
    final lines = stamped.map((entry) => '${jsonEncode(entry)}\n').join();
    await part.writeAsString('$before$lines', flush: true);
    await part.rename(path);
    return stamped;
  }
}
