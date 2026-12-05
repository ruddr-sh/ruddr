import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'file_tail.dart';
import 'thread_routing.dart';
import 'whole_at.dart';

/// What one window of a page tells of the context (§22).
typedef _WindowContext = ({String? open, bool sets, int? last});

/// One of a chat's transcripts, oldest first in a chat's list.
final class TranscriptFile {
  const TranscriptFile({
    required this.key,
    required this.path,
    this.from = 0,
    this.to,
    this.leftOut = const [],
    this.thread,
    this.routed = false,
    this.movedPast = false,
  });

  /// Names the transcript in cursors and in the ids of its oversized lines.
  final String key;
  final String path;

  /// Where the lines a page reads of it start (S94): a thread's span's
  /// start, a line's; 0 for the whole file.
  final int from;

  /// Where they end, just past a line's newline: a thread's span's end;
  /// null for the file's last whole line.
  final int? to;

  /// The spans whose lines its pages leave out, each from its start to its
  /// end, null for on to the file's end, and the thread whose run it is,
  /// null for a message's (S94: a chat's pages leave out its threads'
  /// messages and turns).
  final List<({int start, int? end, int? run})> leftOut;

  /// The thread whose page reads it, a span of its (S94); null for its
  /// chat's pages.
  final int? thread;

  /// Whether its lines are [thread]'s run, each its thread's or not as the
  /// run routes it ([inRunOf]); a message's span, or the message a thread
  /// started from, is its thread's whole.
  final bool routed;

  /// Whether its chat moved past it to a newer transcript (S279), which a
  /// page can't tell from the files after it: a cursor past the newer ones
  /// reads it alone, and a thread's spans may all lie in it. Its calls ran
  /// to their ends.
  final bool movedPast;

  /// Whether a page takes the line at [offset], [entry]: one in a span left
  /// out only when the run that span is leaves it to this page, as another
  /// agent's message in a thread's turn stays its chat's; one of a run's
  /// own only when the run keeps it.
  bool takes(int offset, TranscriptEntry entry) {
    final first = entry is ItemEntry ? entry.item : null;
    for (final span in leftOut) {
      if (offset >= span.start && (span.end == null || offset < span.end!)) {
        return span.run != null &&
            first != null &&
            inRunOf(first, span.run!) == thread;
      }
    }
    if (!routed || first == null) return true;
    return inRunOf(first, thread!) == thread;
  }
}

/// Where the next older page ends: in the chat's transcript [index], at
/// [offset], or at its last whole line when [offset] is null.
final class PagePosition {
  const PagePosition(this.index, [this.offset]);

  final int index;
  final int? offset;
}

/// A page's items, oldest to newest, and where the next older page ends;
/// null at the chat's start.
typedef TranscriptPage = ({List<ChatItem> items, PagePosition? before});

/// How a read on before a page ended ([TranscriptPager.readOn]).
enum ReadOn {
  /// What it read was enough.
  enough,

  /// It reached the chat's start.
  atStart,

  /// It stopped first as a page does once it has scanned
  /// [TranscriptPager.maxScan] bytes (§9.2): a threshold, which the last
  /// window it read can pass.
  spent,
}

/// Newest-first pages over a chat's transcripts (SPEC §9.2).
///
/// Reads windows backwards from the position, dropping each window's first
/// partial line, which the next window reads whole. Only whole lines count:
/// a line still being written waits for the live tail.
final class TranscriptPager {
  const TranscriptPager({
    required this.adapter,
    this.window = 1024 * 1024,
    this.maxWindow = 32 * 1024 * 1024,
    this.minItems = 50,
    this.maxScan = 8 * 1024 * 1024,
    this.lookAhead = 256 * 1024,
    this.firstWindow = 64 * 1024,
  });

  final TranscriptAdapter adapter;

  /// The first window's size; it doubles while it holds no newline.
  final int window;

  /// The first window's size when it reads on before a page ([readOn]),
  /// in each transcript.
  final int firstWindow;

  /// A line longer than this is a `tooLarge` stub.
  final int maxWindow;

  /// A page stops once it has this many items...
  final int minItems;

  /// ...or once it has scanned this many bytes.
  final int maxScan;

  /// How far past the page's end it reads for the results of its calls, so
  /// a call whose result is just newer than the page is not drawn running.
  final int lookAhead;

  /// The page ending at [before], or the newest page.
  Future<TranscriptPage> page(
    List<TranscriptFile> files, {
    PagePosition? before,
  }) async {
    var index = before?.index ?? files.length - 1;
    var end = before?.offset;
    final chunks = <List<ChatItem>>[];
    var count = 0;
    var scanned = 0;
    // The records that landed late, after their call's output and a step
    // of their agent's since, as a command left running ends, read in any
    // of its windows: no step (S321). And what each file's reading read of
    // the commands left running, whose polls name them.
    final late = <String>{};
    final runningOn = <_RunningOn>[];
    // A compaction whose context before it lies in lines older than its
    // window's (§22): it takes what they leave, as the stream reads it.
    ({List<ChatItem> chunk, String id})? waiting;
    void fill(({List<ChatItem> chunk, String id}) open, int? tokens) {
      final at = open.chunk.indexWhere((item) => item.id == open.id);
      if (at < 0) return;
      open.chunk[at] = open.chunk[at].copyWith(contextBefore: tokens);
    }

    Future<TranscriptPage> done(PagePosition? next) async {
      if (waiting case final open? when next != null) {
        if (await _contextBefore(files, next) case (:final tokens)) {
          fill(open, tokens);
        }
      }
      var items = [
        for (final chunk in chunks)
          for (final item in chunk)
            late.contains(item.id) ? item.copyWith(noStep: true) : item,
      ];
      for (final read in runningOn) {
        items = read.waitingOn(items);
      }
      return (items: items, before: next);
    }

    while (index >= 0) {
      final file = files[index];
      final reading = _RunningOn(late);
      runningOn.add(reading);
      final read = await _readBackwards(
        file,
        end: end,
        movedPast: _movedPast(files, index),
        enough: () => count >= minItems || scanned >= maxScan,
        onChunk: (items, bytes, context) {
          final chunk = List.of(items);
          chunks.insert(0, chunk);
          count += items.length;
          scanned += bytes;
          if (context == null) return;
          if (waiting case final open? when context.sets) {
            fill(open, context.last);
            waiting = null;
          }
          if (context.open case final id?) waiting = (chunk: chunk, id: id);
        },
        newestAt: () => chunks.expand((c) => c).firstOrNull?.at,
        runningOn: reading,
      );
      if (read > file.from) return done(PagePosition(index, read));
      index--;
      end = null;
      if (count >= minItems || scanned >= maxScan) break;
    }
    return done(index >= 0 ? PagePosition(index) : null);
  }

  /// Reads on before [position], where a page ends, window by window,
  /// newest first, as the pages there draw their items, handing each
  /// window's items, oldest first, to [take] until it returns true, which
  /// says it has enough, or the chat's start comes, or it stops as a page
  /// does once it has scanned [maxScan] bytes (§9.2). Its first window in
  /// each transcript is [firstWindow] bytes, each next one twice the last,
  /// up to [window]: what it needs is most often just before the page.
  Future<ReadOn> readOn(
    List<TranscriptFile> files,
    PagePosition position,
    bool Function(List<ChatItem> items) take,
  ) async {
    var index = position.index;
    var end = position.offset;
    var scanned = 0;
    var enough = false;
    DateTime? oldest;
    while (index >= 0) {
      final read = await _readBackwards(
        files[index],
        end: end,
        movedPast: _movedPast(files, index),
        enough: () => enough || scanned >= maxScan,
        onChunk: (items, bytes, _) {
          scanned += bytes;
          oldest = items.firstOrNull?.at ?? oldest;
          enough = take(items);
        },
        newestAt: () => oldest,
        firstWindow: firstWindow,
      );
      if (enough) return ReadOn.enough;
      if (read > files[index].from) return ReadOn.spent;
      index--;
      end = null;
      if (index >= 0 && scanned >= maxScan) return ReadOn.spent;
    }
    return ReadOn.atStart;
  }

  /// The context the lines before [position] leave (§22): the newest
  /// reading's tokens, or what a compaction after it left. Null when none
  /// is found within [maxScan] bytes.
  Future<({int? tokens})?> _contextBefore(
    List<TranscriptFile> files,
    PagePosition position,
  ) async {
    final budget = ReadBudget(maxScan);
    try {
      for (var index = position.index; index >= 0; index--) {
        final source = File(files[index].path);
        if (!await source.exists()) continue;
        final raf = await source.open();
        try {
          final end =
              (index == position.index ? position.offset : null) ??
              await FileTail.wholeToOf(files[index].path, budget: budget) ??
              0;
          await for (final (offset: _, :text) in linesBefore(
            raf,
            end,
            maxWindow: maxWindow,
            budget: budget,
          )) {
            if (text == null) continue;
            if (_context(adapter.parse(text)) case final context?) {
              return context;
            }
          }
        } finally {
          await raf.close();
        }
        if (budget.spent) return null;
      }
      return null;
    } finally {
      // What it read there is older than the page, and draws nothing.
      adapter.settle(const []);
    }
  }

  /// The context [entry] tells (§22): a reading's tokens, or what its
  /// compaction left; null when it tells none.
  static ({int? tokens})? _context(TranscriptEntry entry) => switch (entry) {
    ContextEntry(:final reading) => (tokens: reading.tokens),
    ItemEntry(:final item) when item.kind == ChatItemKind.compaction => (
      tokens: item.contextAfter,
    ),
    ItemEntry(context: final reading?) => (tokens: reading.tokens),
    _ => null,
  };

  /// What a window's [entries] tell of the context (§22): its compaction
  /// that reads its before from older lines, the first, told before any
  /// other context, and with none of its own; whether they tell any; and
  /// what the last leaves.
  static _WindowContext _windowContext(List<TranscriptEntry> entries) {
    String? open;
    var sets = false;
    int? last;
    for (final entry in entries) {
      final context = _context(entry);
      if (context == null) continue;
      if (!sets &&
          entry is ItemEntry &&
          entry.item.kind == ChatItemKind.compaction &&
          entry.item.contextBefore == null) {
        open = entry.item.id;
      }
      sets = true;
      last = context.tokens;
    }
    return (open: open, sets: sets, last: last);
  }

  /// Whether its chat moved past [files]' file at [index] (S279): it says
  /// so ([TranscriptFile.movedPast]), or another transcript follows it
  /// among them, as its chat's newer one. A thread's span after it in the
  /// same transcript is no move: its calls may still run.
  static bool _movedPast(List<TranscriptFile> files, int index) =>
      files[index].movedPast ||
      files.skip(index + 1).any((later) => later.path != files[index].path);

  /// Reads [file] backwards from [end] until [enough], handing each chunk's
  /// items to [onChunk]. Returns the offset it stopped at: 0 when it read the
  /// file to its start. Its calls are drawn as what it read after each
  /// leaves it ([RunningCalls], S279): every line's ends count, whether or
  /// not [file] draws its line, and a file the chat [movedPast] runs none.
  /// What it reads of the commands left running goes in [runningOn]
  /// (S321): each record that landed late among its late ones, once its
  /// call's output and the call are read too.
  Future<int> _readBackwards(
    TranscriptFile file, {
    required int? end,
    required bool movedPast,
    required bool Function() enough,
    required void Function(
      List<ChatItem> items,
      int bytes,
      _WindowContext? context,
    )
    onChunk,
    required DateTime? Function() newestAt,
    int? firstWindow,
    _RunningOn? runningOn,
  }) async {
    final source = File(file.path);
    if (!await source.exists()) return 0;
    // Where its whole lines end, asked before its length is read, which is
    // then at least that long (S194).
    final wholeTo = end == null && file.to == null
        ? await FileTail.wholeToOf(file.path) ?? 0
        : null;
    final raf = await source.open();
    try {
      final length = await raf.length();
      // A span's lines alone, when the file is one (S94).
      final last = _min(file.to ?? length, length);
      var stop = end ?? wholeTo ?? last;
      if (stop > last) stop = last;
      // What ends its calls after what the reading reaches next: in the
      // look-ahead, past a span's end too, where its turn's end can be;
      // then in each newer chunk as the reading goes back. A transcript
      // the chat moved past ran its calls to their ends.
      final calls = RunningCalls();
      if (movedPast) calls.movedPast();
      // Calls that left their command running, read newest first (S321).
      runningOn ??= _RunningOn(<String>{});
      final ahead = await _read(raf, stop, _min(length, stop + lookAhead));
      final aheadEnd = ahead.lastIndexOf(0x0a);
      if (aheadEnd >= 0) {
        final read = [
          for (final line in linesIn(ahead, 0, aheadEnd + 1))
            inTranscript(adapter.parse(line), file.key),
        ];
        for (final entry in read) {
          calls.takeNewer(entry);
        }
        read.reversed.forEach(runningOn.take);
        // What it read there is newer than the page, and draws nothing.
        adapter.settle(const []);
      }
      // A window's size, from [firstWindow], each twice the last, up to
      // [window]; the window grows past it while it holds no whole line.
      var base = _min(firstWindow ?? window, window);
      var size = base;
      while (stop > file.from && !enough()) {
        final start = _max(file.from, stop - size);
        // One byte before the window too: when it is a newline, the window
        // starts at a line's start, and its first line is whole.
        final from = start > 0 ? start - 1 : 0;
        final bytes = await _read(raf, from, stop);
        var first = 0;
        if (start > 0) {
          // [stop] is a line's end, so the bytes end in a newline. When that
          // is their only one, the window holds the end of one line.
          final newline = bytes.indexOf(0x0a);
          if (newline < 0 || newline == bytes.length - 1) {
            if (size < maxWindow) {
              size = _min(size * 2, maxWindow);
              continue;
            }
            // Without a budget it always finds the start.
            final lineStart = (await _lineStart(raf, from))!;
            onChunk(
              [
                chatItem(
                  id: '${file.key}@$lineStart',
                  kind: ChatItemKind.tooLarge,
                  at: newestAt() ?? (await source.lastModified()).toUtc(),
                ),
              ],
              stop - lineStart,
              null,
            );
            stop = lineStart;
            size = base;
            continue;
          }
          first = newline + 1;
        }
        // Each line's entry, and whether [file] draws it.
        final read = [
          for (final (:offset, :text) in _linesAt(bytes, first, bytes.length))
            if (adapter.parse(text) case final entry)
              (
                entry: withWholeAt(
                  placedAt(entry, file.key, from + offset),
                  file.key,
                  from + offset,
                ),
                drawn: file.takes(from + offset, entry),
              ),
        ];
        // Newest first, each line's ends taken before what it draws: a
        // line that ends its turn ends the calls it draws too.
        final drawn = <List<ChatItem>>[];
        for (final (:entry, drawn: draws) in read.reversed) {
          calls.takeNewer(entry);
          // Its records and its calls' outputs, newer than what it draws
          // (S321).
          if (draws) runningOn.take(entry);
          if (draws && entry is ItemEntry) {
            drawn.add([
              ?_drawn(entry, calls, runningOn),
              for (final item in entry.after) calls.of(item),
            ]);
          }
        }
        final entries = [
          for (final (:entry, :drawn) in read)
            if (drawn) entry,
        ];
        onChunk(
          adapter.settle([for (final items in drawn.reversed) ...items]),
          bytes.length - first,
          _windowContext(entries),
        );
        stop = from + first;
        base = _min(base * 2, window);
        size = base;
      }
      return stop;
    } finally {
      await raf.close();
    }
  }

  /// [entry]'s item as a page draws it, as what was read after it leaves
  /// it ([RunningCalls.of]): a transient call whose own end came is not
  /// drawn at all, its turn's end before it or not, unless it left its
  /// command running and that command's record isn't read, which takes its
  /// place ([_RunningOn.stands]; S321).
  static ChatItem? _drawn(
    ItemEntry entry,
    RunningCalls calls,
    _RunningOn runningOn,
  ) {
    final item = entry.item;
    if (entry.transient && RunningCalls.runs(item) && calls.answered(item)) {
      return runningOn.stands(item) ? calls.of(item) : null;
    }
    return calls.of(item);
  }

  /// The start of the line holding [offset]: just after the newline before
  /// it, or 0. Null when [budget] runs out first.
  static Future<int?> _lineStart(
    RandomAccessFile raf,
    int offset, {
    ReadBudget? budget,
  }) async {
    var stop = offset;
    while (stop > 0) {
      var start = _max(0, stop - 1024 * 1024);
      if (budget != null) {
        if (budget.spent) return null;
        start = _max(start, stop - budget.left);
      }
      final bytes = await _read(raf, start, stop);
      budget?.take(bytes.length);
      final newline = bytes.lastIndexOf(0x0a);
      if (newline >= 0) return start + newline + 1;
      stop = start;
    }
    return 0;
  }
}

/// The bytes a reader may still read, shared by the reads it bounds,
/// growing windows included.
final class ReadBudget {
  ReadBudget(this.left);

  /// The bytes left to read.
  int left;

  bool get spent => left <= 0;

  void take(int bytes) => left -= bytes;
}

/// The whole lines of [raf] that end at or before [end], which is a line's
/// end, newest first, with the offsets they start at. A line longer than
/// [maxWindow] comes without its text.
///
/// With a [budget], every byte read counts against it, the growing windows
/// included: a line that doesn't fit in what's left comes without its text,
/// at the first offset read, and is the last.
///
/// With a [floor], a line's start, it reads nothing before it, as the
/// file's start: its lines end there (S301).
Stream<({int offset, String? text})> linesBefore(
  RandomAccessFile raf,
  int end, {
  int window = 256 * 1024,
  int maxWindow = 32 * 1024 * 1024,
  ReadBudget? budget,
  int floor = 0,
}) async* {
  var stop = end;
  var size = window;
  while (stop > floor) {
    var start = _max(floor, stop - size);
    var cut = false;
    if (budget != null) {
      // A window short of the floor also reads the byte before it.
      final room = budget.left;
      if (stop - start + (start > floor ? 1 : 0) > room) {
        if (room < 2) return;
        start = stop - (room - 1);
        cut = true;
      }
    }
    final from = start > floor ? start - 1 : start;
    final bytes = await _read(raf, from, stop);
    budget?.take(bytes.length);
    var first = 0;
    if (start > floor) {
      final newline = bytes.indexOf(0x0a);
      if (newline < 0 || newline == bytes.length - 1) {
        if (cut) {
          yield (offset: from, text: null);
          return;
        }
        if (size < maxWindow) {
          size = _min(size * 2, maxWindow);
          continue;
        }
        final lineStart = await TranscriptPager._lineStart(
          raf,
          from,
          budget: budget,
        );
        yield (offset: lineStart ?? 0, text: null);
        if (lineStart == null) return;
        stop = lineStart;
        size = window;
        continue;
      }
      first = newline + 1;
    }
    // The bytes end in a newline; walk back from it, line by line.
    var lineEnd = bytes.length - 1;
    for (var i = lineEnd - 1; i >= first - 1; i--) {
      if (i >= first && bytes[i] != 0x0a) continue;
      if (lineEnd > i + 1) {
        yield (
          offset: from + i + 1,
          text: utf8.decode(
            Uint8List.sublistView(bytes, i + 1, lineEnd),
            allowMalformed: true,
          ),
        );
      }
      lineEnd = i;
    }
    stop = from + first;
    size = window;
  }
}

/// The whole lines of [raf] from [start], a line's start, oldest first,
/// with the offsets they start at, as [linesBefore] reads them the other
/// way (S94): a line longer than [maxWindow] comes without its text, and a
/// line still being written not at all. With a [budget], it stops once
/// every byte it allows is read.
Stream<({int offset, String? text})> linesFrom(
  RandomAccessFile raf,
  int start, {
  int window = 256 * 1024,
  int maxWindow = 32 * 1024 * 1024,
  ReadBudget? budget,
}) async* {
  final length = await raf.length();
  var at = start;
  var size = window;
  // Where a line too long to keep starts, until its end is read.
  int? tooLong;
  while (at < length && !(budget?.spent ?? false)) {
    var end = _min(length, at + size);
    if (budget != null) end = _min(end, at + budget.left);
    final bytes = await _read(raf, at, end);
    budget?.take(bytes.length);
    var first = 0;
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != 0x0a) continue;
      if (tooLong != null) {
        yield (offset: tooLong, text: null);
        tooLong = null;
      } else if (i > first) {
        yield (
          offset: at + first,
          text: utf8.decode(
            Uint8List.sublistView(bytes, first, i),
            allowMalformed: true,
          ),
        );
      }
      first = i + 1;
    }
    if (first > 0) {
      at += first;
      size = window;
      continue;
    }
    // No newline in the window: its line goes on past it, or is still
    // being written.
    if (end == length) return;
    if (tooLong == null && size < maxWindow) {
      size = _min(size * 2, maxWindow);
      continue;
    }
    tooLong ??= at;
    at = end;
  }
}

Future<Uint8List> _read(RandomAccessFile raf, int start, int end) async {
  if (end <= start) return Uint8List(0);
  await raf.setPosition(start);
  return raf.read(end - start);
}

/// The whole lines in `bytes[from, to)`, which ends just past a newline.
Iterable<String> linesIn(Uint8List bytes, int from, int to) sync* {
  var start = from;
  for (var i = from; i < to; i++) {
    if (bytes[i] != 0x0a) continue;
    if (i > start) {
      yield utf8.decode(
        Uint8List.sublistView(bytes, start, i),
        allowMalformed: true,
      );
    }
    start = i + 1;
  }
}

/// [linesIn], each with where it starts in [bytes].
Iterable<({int offset, String text})> _linesAt(
  Uint8List bytes,
  int from,
  int to,
) sync* {
  var start = from;
  for (var i = from; i < to; i++) {
    if (bytes[i] != 0x0a) continue;
    if (i > start) {
      yield (
        offset: start,
        text: utf8.decode(
          Uint8List.sublistView(bytes, start, i),
          allowMalformed: true,
        ),
      );
    }
    start = i + 1;
  }
}

int _min(int a, int b) => a < b ? a : b;
int _max(int a, int b) => a > b ? a : b;

/// What a reading backwards, newest first, has read of the calls whose
/// commands may run on past them (S58, S321), as Codex's `exec` leaves a
/// command given a short yield running: its output names the command's
/// session ([CallEnded.session]), a poll names it as the session it writes
/// to ([ItemEntry.pollsSession]), and the command's record, written once it
/// ends, names it too ([ItemEntry.endsSession]). Entries go in newest first.
final class _RunningOn {
  _RunningOn(this.late);

  /// The records that landed late, by id: after their call's output, or
  /// their latest poll, and a step of their agent's since, no step
  /// ([ChatItem.noStep]).
  final Set<String> late;

  /// The records read, by the session they end: their ids.
  final _records = <String, String>{};

  /// The sessions whose record is read and neither the output naming them
  /// nor a poll of them is yet, and of those, the ones a step of their
  /// agent's came between.
  final _open = <String>{};
  final _passed = <String>{};

  /// The session each call's output named, by the call's id.
  final _named = <String, String>{};

  /// The record of the session each call's output named, read before that
  /// output with a step of its agent's between them, by the call's id.
  final _after = <String, String>{};

  /// The session each poll writes to, by the poll's id.
  final _polls = <String, String>{};

  /// Takes [entry], older than those it took.
  void take(TranscriptEntry entry) {
    switch (entry) {
      case ItemEntry(:final item, endsSession: final session?):
        _records[session] = item.id;
        _open.add(session);
        return;
      case CallEnded(:final callId, session: final session?):
        _named[callId] = session;
        if (_records[session] case final record?) {
          _open.remove(session);
          if (_passed.remove(session)) _after[callId] = record;
        }
        return;
      // A poll is a step of its agent's, naming the command it waits on
      // (chat.md, *Its next step*, 3): between every other record read and
      // its call's output, and its own command's record, newer, stands for
      // it, as no older step passes it.
      case ItemEntry(:final item, :final pollsSession?):
        _polls[item.id] = pollsSession;
        _open.remove(pollsSession);
        _passed.addAll(_open);
        return;
      // The call that left the command running, no poll of it: its
      // record, newer than its output, landed late.
      case ItemEntry(:final item, transient: true) when item.noStep != true:
        if (_after.remove(item.toolCallId) case final record?) {
          late.add(record);
        }
      default:
    }
    // A step of its agent's, between the records read and the outputs
    // that named their sessions, as an item it draws that is no poll, or
    // its turn's start or end.
    final steps = switch (entry) {
      ItemEntry(:final item) => item.noStep != true,
      _ => turnStartOf(entry) != null || turnEndIn(entry) != null,
    };
    if (steps) _passed.addAll(_open);
  }

  /// Whether [call], ended, stands ended: it left its command running,
  /// no poll of it, and that command's record isn't read.
  bool stands(ChatItem call) =>
      call.noStep != true &&
      switch (_named[call.toolCallId]) {
        final session? => !_records.containsKey(session),
        null => false,
      };

  /// [items], the page's, each poll of a command left running naming it
  /// ([ChatItem.waitsOn]) as the call that left it running does, when the
  /// page holds that call.
  List<ChatItem> waitingOn(List<ChatItem> items) {
    if (_polls.isEmpty) return items;
    final commands = <String, String>{
      for (final item in items)
        if (item.noStep != true)
          if ((_named[item.toolCallId], item.toolSummary) case (
            final session?,
            final command?,
          ))
            session: command,
    };
    return [
      for (final item in items)
        switch ((_polls[item.id], item.running)) {
          (final session?, true) when commands[session] != null =>
            item.copyWith(waitsOn: commands[session]),
          _ => item,
        },
    ];
  }
}
