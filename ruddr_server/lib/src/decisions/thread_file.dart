import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../chats/box_drafts.dart' show BoxSend;
import '../timing/call_timing.dart';

/// A thread's file: a JSON line for each of its entries, in order, as a
/// decision's and a page's `thread.jsonl` keep their notes and replies, and
/// a chat thread's its agent's messages through `ruddr thread` (S94), and a
/// block of a chat's state its questions and answers (S903).
///
/// One a service holds ([held]; S527) is read from its file once, and each
/// of its writes changes what's held as it writes the file.
///
/// A line that can't be read, as a disk's fault leaves one, is passed over
/// and logged ([log], or [held]'s), the others read (S903). It stays in the
/// file, byte for byte: what's added goes after it.
final class ThreadFile {
  const ThreadFile(this.path, {this.held, this.log});

  final String path;

  /// The threads held of its service, which its writes change; none for
  /// one read from its file at each ask.
  final HeldThreads<Object?>? held;

  /// Told which lines a read of one held by none passed over.
  final void Function(String message)? log;

  /// Its entries in order; none before its first.
  Future<List<Map<String, Object?>>> read() async {
    if (held case final held?) return held._lines(path);
    final text = await _read();
    if (text.lost > 0) log?.call(_lostIn(path, text.lost));
    return text.lines;
  }

  Future<ThreadText> _read() => CallTiming.timed(CallPart.files, () async {
    final file = File(path);
    if (!await file.exists()) return parsed('');
    return parsed(_textOf(await file.readAsBytes()));
  });

  /// [bytes], a thread file's, as text: what isn't UTF-8 spoils its own line
  /// alone.
  static String _textOf(List<int> bytes) =>
      utf8.decode(bytes, allowMalformed: true);

  /// What the log says of the [lost] lines of the file at [path] that a read
  /// passed over.
  static String _lostIn(String path, int lost) => lost == 1
      ? "1 line of $path can't be read: it's passed over, and stays there"
      : "$lost lines of $path can't be read: they're passed over, and stay "
            'there';

  /// Its first entry, read alone, its other lines never parsed; null
  /// before its first, and for a first line that can't be read.
  Future<Map<String, Object?>?> first() =>
      CallTiming.timed(CallPart.files, () async {
        final file = File(path);
        if (!await file.exists()) return null;
        final lines = file
            .openRead()
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter());
        await for (final line in lines) {
          if (line.trim().isEmpty) continue;
          final entry = _entryIn(line);
          if (entry == null) log?.call(_lostIn(path, 1));
          return entry;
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
  /// before them. Its bytes stay as they are, and a last line cut short
  /// before its line break gets it first, so the entry after it reads.
  Future<({String before, List<Map<String, Object?>> stamped})> _add(
    List<Map<String, Object?>> entries,
    DateTime at,
  ) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final before = await file.exists()
        ? await file.readAsBytes()
        : const <int>[];
    final stamped = [
      for (final entry in entries)
        {'kind': entry['kind'], 'at': at.toUtc().toIso8601String(), ...entry},
    ];
    final part = File('$path.part');
    final lines = stamped.map((entry) => '${jsonEncode(entry)}\n').join();
    final after = BytesBuilder(copy: false)..add(before);
    if (before.isNotEmpty && before.last != _lineBreak) {
      after.addByte(_lineBreak);
    }
    after.add(utf8.encode(lines));
    await part.writeAsBytes(after.takeBytes(), flush: true);
    await part.rename(path);
    return (before: _textOf(before), stamped: stamped);
  }

  static const _lineBreak = 0x0a;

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
      text: parsed(length < 0 ? '' : _textOf(File(path).readAsBytesSync())),
      length: length,
    );
  }

  /// How long the file at [path] is, below 0 for none.
  static int lengthAt(String path) => FileStat.statSync(path).size;

  /// What [text], a thread file's, holds.
  static ThreadText parsed(String text) {
    final lines = <Map<String, Object?>>[];
    var lost = 0;
    var lostLast = 0;
    for (final line in const LineSplitter().convert(text)) {
      if (line.trim().isEmpty) continue;
      if (_entryIn(line) case final entry?) {
        lines.add(entry);
        if (entry['id'] != null) lostLast = 0;
      } else {
        lost++;
        lostLast++;
      }
    }
    return (lines: lines, lost: lost, lostLast: lostLast);
  }

  /// The entry [line] holds; null for one that can't be read.
  static Map<String, Object?>? _entryIn(String line) {
    try {
      return switch (jsonDecode(line)) {
        final Map<String, Object?> entry => entry,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}

/// What a thread's file holds: its entries, in order, how many of its lines
/// can't be read, [lost], and how many of those come after its last entry
/// with an id, [lostLast], whose ids may be the ones after it.
typedef ThreadText = ({
  List<Map<String, Object?>> lines,
  int lost,
  int lostLast,
});

/// A thread read ahead of its hold (S723): what its file held, and how long
/// it was then ([ThreadFile.lengthAt]).
typedef ThreadRead = ({ThreadText text, int length});

/// A service's threads (S527; chat-open/p2 A): each as its file was first
/// read, the server's start's read for every decision and page, and
/// changed by each write of it ([ThreadFile.addAll]), so that nothing reads
/// a thread's file again. It's the record's own thread, changed where the
/// record changes, never a copy beside a read: a file edited outside the
/// server shows from the server's next start.
final class HeldThreads<E> {
  /// Holds threads, each read as [view] makes it of its lines, as a
  /// decision's and a page's take your edits in (S136), and a state's are
  /// its questions and answers (S903). [log] is told which lines of a file
  /// were passed over as it was first read.
  HeldThreads(this._view, {this.log});

  final List<E> Function(List<Map<String, Object?>> lines) _view;

  final void Function(String message)? log;

  /// Each thread held, by its file's path.
  final _held = <String, _HeldThread<E>>{};

  /// The thread at [path] as [_view] makes it of its entries, which no one
  /// changes; none before its first.
  Future<ThreadView<E>> read(String path) async => (await _of(path)).view;

  /// The thread at [path] as [read] gives it, for one read or written
  /// already; none for another.
  ThreadView<E> now(String path) =>
      _held[path]?.view ?? ThreadView(const [], lostLast: 0);

  /// The thread at [path]'s entries as its file keeps them.
  Future<List<Map<String, Object?>>> _lines(String path) async =>
      (await _of(path)).lines;

  Future<_HeldThread<E>> _of(String path) async {
    if (_held[path] case final held?) return held;
    final text = await ThreadFile(path)._read();
    // One a write held meanwhile holds what it wrote too.
    return _held[path] ?? _hold(path, text);
  }

  /// Holds the thread at [path] as its file's [text] has it, and logs the
  /// lines that can't be read.
  _HeldThread<E> _hold(String path, ThreadText text) {
    if (text.lost > 0) log?.call(ThreadFile._lostIn(path, text.lost));
    return _held[path] = _HeldThread(
      text.lines,
      _view,
      lostLast: text.lostLast,
    );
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
    final held = _held[path] ?? _hold(path, ThreadFile.parsed(before));
    _held[path] = _HeldThread(
      [
        ...held.lines,
        for (final entry in stamped)
          jsonDecode(jsonEncode(entry)) as Map<String, Object?>,
      ],
      _view,
      lostLast: stamped.any((entry) => entry['id'] != null) ? 0 : held.lostLast,
    );
  }

  /// Holds the threads [read], by their files' paths, each as its file held
  /// it at that length (S723): one whose file has grown since isn't, and is
  /// read from it as it's asked, nor one held already, by a write of its
  /// own, which holds what its file does now.
  void hold(Map<String, ThreadRead> read) {
    for (final MapEntry(key: path, value: (:text, :length)) in read.entries) {
      if (holds(path) || ThreadFile.lengthAt(path) != length) continue;
      _hold(path, text);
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
final class _HeldThread<E> {
  _HeldThread(
    List<Map<String, Object?>> lines,
    this._viewOf, {
    required this.lostLast,
  }) : lines = UnmodifiableListView(lines);

  final List<Map<String, Object?>> lines;
  final List<E> Function(List<Map<String, Object?>> lines) _viewOf;

  /// Its [ThreadText.lostLast].
  final int lostLast;

  /// Made once, as it's first asked.
  late final view = ThreadView<E>(_viewOf(lines), lostLast: lostLast);
}

/// A thread as its service reads it, which no one changes, with what its
/// next entry's number takes in ([ThreadText.lostLast]).
final class ThreadView<E> extends UnmodifiableListView<E> {
  ThreadView(super.source, {required this.lostLast});

  final int lostLast;

  /// How many numbers lines that can't be read may have taken after
  /// [thread]'s last (S903): its next entry takes one past them, as what its
  /// agent was given is kept by number, and one given twice would never
  /// reach it. None for a thread that isn't a view.
  static int lostAfter(List<Object?> thread) =>
      thread is ThreadView ? thread.lostLast : 0;
}
