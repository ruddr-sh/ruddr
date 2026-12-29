import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import '../chats/box_drafts.dart' show BoxSend;
import '../timing/call_timing.dart';

/// A thread's file: a JSON line for each of its entries, in order, as a
/// decision's and a page's `thread.jsonl` keep their notes and replies, and
/// a chat thread's its agent's messages through `ruddr thread` (S94).
///
/// One a service holds ([held]; S527) is read from its file once, and each
/// of its writes changes what's held as it writes the file.
final class ThreadFile {
  const ThreadFile(this.path, {this.held});

  final String path;

  /// The threads held of its service, which its writes change; none for
  /// one read from its file at each ask.
  final HeldThreads? held;

  /// Its entries in order; none before its first.
  Future<List<Map<String, Object?>>> read() => switch (held) {
    final held? => held._lines(path),
    null => _read(),
  };

  Future<List<Map<String, Object?>>> _read() => CallTiming.timed(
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
  ) async {
    for (final entry in entries) {
      if (entry['sendId'] case final String sendId) {
        if (BoxSend.keeping(sendId, path: path) case final marked?) {
          await marked;
        }
      }
    }
    final (:before, :stamped) = await CallTiming.timed(
      CallPart.files,
      () => _add(entries, at),
    );
    held?._added(path, before, stamped);
    return stamped;
  }

  /// Adds [entries] as [addAll] does; returns them, and the file's text
  /// before them.
  Future<({String before, List<Map<String, Object?>> stamped})> _add(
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
    return (before: before, stamped: stamped);
  }

  /// Whether [entries], a thread's, hold what the app sent as [sendId], and
  /// didn't take it back since.
  static bool keeps(List<Map<String, Object?>> entries, String sendId) {
    final gone = {
      for (final entry in entries)
        if (entry['kind'] == 'delete') entry['deletes'],
    };
    return entries.any(
      (entry) => entry['sendId'] == sendId && !gone.contains(entry['id']),
    );
  }

  /// The thread at [path], read at once, for an isolate of its own
  /// ([HeldThreads.hold]).
  static ThreadRead readAt(String path) {
    // Its length first: what's added past it makes the file the longer.
    final length = lengthAt(path);
    return (
      lines: length < 0 ? const [] : parsed(File(path).readAsStringSync()),
      length: length,
    );
  }

  /// How long the file at [path] is, below 0 for none.
  static int lengthAt(String path) => FileStat.statSync(path).size;

  /// The entries [text], a thread file's, holds, in order.
  static List<Map<String, Object?>> parsed(String text) => [
    for (final line in const LineSplitter().convert(text))
      if (line.trim().isNotEmpty) jsonDecode(line) as Map<String, Object?>,
  ];
}

/// A thread read ahead of its hold (S723): its entries, and how long its
/// file was then ([ThreadFile.lengthAt]).
typedef ThreadRead = ({List<Map<String, Object?>> lines, int length});

/// A service's threads (S527; chat-open/p2 A): each as its file was first
/// read, the server's start's read for every decision and page, and
/// changed by each write of it ([ThreadFile.addAll]), so that nothing reads
/// a thread's file again. It's the record's own thread, changed where the
/// record changes, never a copy beside a read: a file edited outside the
/// server shows from the server's next start.
final class HeldThreads {
  /// Holds threads, each read as [view] makes it of its lines, as a
  /// decision's and a page's take your edits in (S136).
  HeldThreads(this._view);

  final List<Map<String, Object?>> Function(List<Map<String, Object?>> lines)
  _view;

  /// Each thread held, by its file's path.
  final _held = <String, _HeldThread>{};

  /// The thread at [path] as [_view] makes it of its entries, which no one
  /// changes; none before its first.
  Future<List<Map<String, Object?>>> read(String path) async =>
      (await _of(path)).view;

  /// The thread at [path]'s entries as its file keeps them.
  Future<List<Map<String, Object?>>> _lines(String path) async =>
      (await _of(path)).lines;

  Future<_HeldThread> _of(String path) async {
    if (_held[path] case final held?) return held;
    final lines = await ThreadFile(path)._read();
    // One a write held meanwhile holds what it wrote too.
    return _held[path] ??= _HeldThread(lines, _view);
  }

  /// [stamped], just written at the end of the thread at [path], whose
  /// file held [before] till then, as a read of its file would give them.
  /// One held not yet is held from its file's text, as a new decision's or
  /// page's first write makes it.
  void _added(
    String path,
    String before,
    List<Map<String, Object?>> stamped,
  ) {
    _held[path] = _HeldThread([
      ...(_held[path]?.lines ?? ThreadFile.parsed(before)),
      for (final entry in stamped)
        jsonDecode(jsonEncode(entry)) as Map<String, Object?>,
    ], _view);
  }

  /// Holds the threads [read], by their files' paths, each as its file held
  /// it at that length (S723): one whose file has grown since isn't, and is
  /// read from it as it's asked, nor one held already, by a write of its
  /// own, which holds what its file does now.
  void hold(Map<String, ThreadRead> read) {
    for (final MapEntry(key: path, value: (:lines, :length)) in read.entries) {
      if (ThreadFile.lengthAt(path) != length) continue;
      _held[path] ??= _HeldThread(lines, _view);
    }
  }

  /// Whether the thread at [path] is held.
  bool holds(String path) => _held.containsKey(path);

  /// Lets go of the threads under [folder], an absolute path, as it goes.
  void forget(String folder) =>
      _held.removeWhere((path, _) => path.startsWith('$folder/'));
}

/// One thread held ([HeldThreads]): its entries as its file keeps them, and
/// as its service reads them.
final class _HeldThread {
  _HeldThread(List<Map<String, Object?>> lines, this._viewOf)
    : lines = UnmodifiableListView(lines);

  final List<Map<String, Object?>> lines;
  final List<Map<String, Object?>> Function(List<Map<String, Object?>> lines)
  _viewOf;

  /// Made once, as it's first asked.
  late final List<Map<String, Object?>> view = UnmodifiableListView(
    _viewOf(lines),
  );
}
