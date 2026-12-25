import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'file_tail.dart';
import 'launch_reads.dart' show VersionNamed;
import 'line_machine.dart';
import 'thread_routing.dart';
import 'whole_at.dart';

/// What one window of a page tells of the context (§22).
typedef _WindowContext = ({String? open, bool sets, int? last});

/// A compaction of a page read through a [PagesPass], whose context lies
/// before that page: the page's items, the compaction's id, and how many
/// bytes may still be read before it keeps none.
typedef _WaitingContext = ({List<ChatItem> items, String id, int left});

/// Gives [waiting]'s compaction the [tokens] before it, among its page's
/// items.
void _fillContext(_WaitingContext waiting, int? tokens) {
  final (:items, :id, left: _) = waiting;
  final at = items.indexWhere((item) => item.id == id);
  if (at >= 0) items[at] = items[at].copyWith(contextBefore: tokens);
}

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
    this.agent,
  });

  /// Names the transcript in cursors and in the ids of its oversized lines.
  final String key;
  final String path;

  /// The agent that wrote it (S648), whose adapter reads it where a read is
  /// given each agent's ([AdapterOf]); null, as for a file of no chat's, and
  /// its reader's own reads it.
  final AgentKind? agent;

  /// The adapter that reads it: its [agent]'s by [adapterOf], where both
  /// are given, else [own].
  TranscriptAdapter readBy(TranscriptAdapter own, AdapterOf? adapterOf) =>
      switch ((agent, adapterOf)) {
        (final agent?, final adapterOf?) => adapterOf(agent),
        _ => own,
      };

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
/// null at the chat's start; and how many of its items, the newest, the
/// transcript it starts in gave (S475), all of them for a page within it.
/// A page read through a [PagesPass] whose compaction's context lies
/// before it gets that context as the pages after it read it.
typedef TranscriptPage = ({
  List<ChatItem> items,
  PagePosition? before,
  int ofFirst,
});

/// Told, as a page reads a line of the transcript [key] that starts at
/// [offset], the items it draws there, in the order it draws them
/// (S598): where each piece the thread draws starts, as a chat's map
/// keeps it, and where a piece's lines are read again.
typedef LineDrawn = void Function(String key, int offset, List<ChatItem> items);

/// Told, as a page reads a line of a transcript that holds the server's
/// typed note, which draws nothing ([noteLinesOf]): its text as its agent
/// recorded it, and when it went in (S649: what was said, a chat's
/// watches by their lines). A line in a span its pages leave out is told
/// too.
typedef NoteRead = void Function(({String text, DateTime at}) note);

/// The record of the commands its agent left running in the transcript at
/// a path, read to its end (S336; [CommandLedger]); null for none.
typedef LedgerOf = Future<CommandLedger?> Function(String path);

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

  /// The page ending at [before], or the newest page. Each transcript's
  /// record of the commands its agent left running, read to its end, marks
  /// the page's records and polls and tells which of its calls stand
  /// (S336; [CommandLedger]): [ledgerOf] gives it by the transcript's path,
  /// asked as the read reaches that transcript, so a page waits for none
  /// it doesn't read (S347). None without it. With a [pass], the read the
  /// pages before it shared, each newer, this one starting where the last
  /// ended, as a chat's map reads them, its look-ahead is the lines they
  /// read, each read and parsed once (S475; [PagesPass]); its [adapter]
  /// then reads lines through the pass's ([PagesPass.over]). Through a
  /// pass, a compaction whose context lies before the page takes it from
  /// the pages after it, which read those lines, into this page's items:
  /// the page reads none of them itself. With [until], a line's start at
  /// or before [before], it reads no line before it, and ends there as it
  /// ends where it has enough (S598): a piece's lines, read again where a
  /// chat's map says they start. Each line it draws, it tells
  /// [drawnAt]. Given [adapterOf], each transcript that names its agent is
  /// read by that agent's adapter (S648), any other by its [adapter].
  Future<TranscriptPage> page(
    List<TranscriptFile> files, {
    PagePosition? before,
    LedgerOf? ledgerOf,
    PagesPass? pass,
    PagePosition? until,
    LineDrawn? drawnAt,
    AdapterOf? adapterOf,
    NoteRead? notedAt,
  }) async {
    var index = before?.index ?? files.length - 1;
    var end = before?.offset;
    if (pass?._leftWaiting(before) case final left?) {
      await _contextOf(files, left, adapterOf);
    }
    final chunks = <List<ChatItem>>[];
    var count = 0;
    var scanned = 0;
    // A compaction whose context before it lies in lines older than its
    // window's (§22): it takes what they leave, as the stream reads it.
    ({List<ChatItem> chunk, String id})? waiting;
    void fill(({List<ChatItem> chunk, String id}) open, int? tokens) {
      final at = open.chunk.indexWhere((item) => item.id == open.id);
      if (at < 0) return;
      open.chunk[at] = open.chunk[at].copyWith(contextBefore: tokens);
    }

    // How many of its items its first transcript gave.
    int? ofFirst;
    Future<TranscriptPage> done(PagePosition? next) async {
      final open = next == null ? null : waiting;
      if (open != null && pass == null) {
        if (await _contextBefore(files, next!, adapterOf) case (
          :final tokens,
        )) {
          fill(open, tokens);
        }
      }
      final items = [for (final chunk in chunks) ...chunk];
      pass?._ended(
        next,
        open == null ? null : (items: items, id: open.id, left: maxScan),
      );
      return (items: items, before: next, ofFirst: ofFirst ?? count);
    }

    while (index >= 0) {
      final stops = until != null && until.index == index;
      // Its end, where the next transcript begins: none of it is read.
      if (stops && until.offset == null) return done(until);
      final file = stops
          ? TranscriptFile(
              key: files[index].key,
              path: files[index].path,
              from: until.offset!,
              to: files[index].to,
              leftOut: files[index].leftOut,
              thread: files[index].thread,
              routed: files[index].routed,
              movedPast: files[index].movedPast,
              agent: files[index].agent,
            )
          : files[index];
      final ledger = await ledgerOf?.call(file.path);
      final read = await _readBackwards(
        file,
        file.readBy(adapter, adapterOf),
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
        ledger: ledger,
        pass: pass,
        drawnAt: drawnAt,
        notedAt: notedAt,
      );
      ofFirst ??= count;
      if (read > file.from) return done(PagePosition(index, read));
      if (stops) return done(until);
      index--;
      end = null;
      if (count >= minItems || scanned >= maxScan) break;
    }
    return done(index >= 0 ? PagePosition(index) : null);
  }

  /// Ends [pass], its last page of [files] read (S727): a compaction whose
  /// context lies in lines none of its pages read takes it from those
  /// lines, as a page read alone takes its own, into its page's items.
  Future<void> endPass(
    List<TranscriptFile> files,
    PagesPass pass, {
    AdapterOf? adapterOf,
  }) async {
    if (pass._leftWaiting(null) case final left?) {
      await _contextOf(files, left, adapterOf);
    }
  }

  /// Gives the compaction [left] waiting by a pass the context the lines
  /// before where that pass stopped leave ([_contextBefore]).
  Future<void> _contextOf(
    List<TranscriptFile> files,
    ({_WaitingContext open, PagePosition at}) left,
    AdapterOf? adapterOf,
  ) async {
    final context = await _contextBefore(
      files,
      left.at,
      adapterOf,
      within: left.open.left,
    );
    if (context != null) _fillContext(left.open, context.tokens);
  }

  /// Reads on before [position], where a page ends, window by window,
  /// newest first, as the pages there draw their items, handing each
  /// window's items, oldest first, to [take] until it returns true, which
  /// says it has enough, or the chat's start comes, or it stops as a page
  /// does once it has scanned [maxScan] bytes (§9.2). Its first window in
  /// each transcript is [firstWindow] bytes, each next one twice the last,
  /// up to [window]: what it needs is most often just before the page.
  /// Each transcript's record of the commands left running comes from
  /// [ledgerOf] as the read reaches it, and each is read by the adapter
  /// [adapterOf] gives it, as [page]'s.
  Future<ReadOn> readOn(
    List<TranscriptFile> files,
    PagePosition position,
    bool Function(List<ChatItem> items) take, {
    LedgerOf? ledgerOf,
    AdapterOf? adapterOf,
  }) async {
    var index = position.index;
    var end = position.offset;
    var scanned = 0;
    var enough = false;
    DateTime? oldest;
    while (index >= 0) {
      final ledger = await ledgerOf?.call(files[index].path);
      final read = await _readBackwards(
        files[index],
        files[index].readBy(adapter, adapterOf),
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
        ledger: ledger,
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
  /// reading's tokens, or what a compaction after it left, each transcript
  /// read by the adapter [adapterOf] gives it. Null when none is found
  /// [within] so many bytes, [maxScan] unless given.
  Future<({int? tokens})?> _contextBefore(
    List<TranscriptFile> files,
    PagePosition position,
    AdapterOf? adapterOf, {
    int? within,
  }) async {
    final budget = ReadBudget(within ?? maxScan);
    final read = <TranscriptAdapter>{};
    try {
      for (var index = position.index; index >= 0; index--) {
        final adapter = files[index].readBy(this.adapter, adapterOf);
        read.add(adapter);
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
      for (final adapter in read) {
        adapter.settle(const []);
      }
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
  /// Its [ledger], its record of the commands its agent left running
  /// (S336), marks its records and polls, and tells which of its calls
  /// stand. Its look-ahead comes from a [pass], when given, the lines it
  /// read before, and the lines it reads go into it (S475). [adapter], its
  /// agent's, reads its lines.
  Future<int> _readBackwards(
    TranscriptFile file,
    TranscriptAdapter adapter, {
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
    CommandLedger? ledger,
    PagesPass? pass,
    LineDrawn? drawnAt,
    NoteRead? notedAt,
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
      final calls = pass?._callsOf(file.path) ?? RunningCalls();
      if (movedPast) calls.movedPast();
      final aheadTo = _min(length, stop + lookAhead);
      final ahead = pass == null
          ? _wholeIn(await _read(raf, stop, aheadTo))
          : await pass._ahead(raf, file.path, stop, aheadTo);
      if (ahead != null) {
        final read = [
          for (final line in ahead) inTranscript(adapter.parse(line), file.key),
        ];
        for (final entry in read) {
          calls.takeNewer(entry);
        }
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
            final stub = chatItem(
              id: '${file.key}@$lineStart',
              kind: ChatItemKind.tooLarge,
              at: newestAt() ?? (await source.lastModified()).toUtc(),
            );
            drawnAt?.call(file.key, lineStart, [stub]);
            onChunk([stub], stop - lineStart, null);
            pass?._window(stop - lineStart, null);
            stop = lineStart;
            // Too long for any look-ahead: none holds it.
            pass?._restart(file.path, stop);
            size = base;
            continue;
          }
          first = newline + 1;
        }
        var lines = _linesAt(bytes, first, bytes.length);
        if (pass != null) {
          // Held before they're parsed, so each is parsed once: the pages
          // after it read them in their look-ahead.
          final held = [...lines];
          pass._took(from, from + first, held);
          lines = held;
        }
        // Each line's entry, where it starts, and whether [file] draws it.
        final read = [
          for (final (:offset, end: _, :text) in lines)
            if (adapter.parse(text) case final entry)
              (
                entry: withWholeAt(
                  placedAt(entry, file.key, from + offset),
                  file.key,
                  from + offset,
                ),
                at: from + offset,
                drawn: file.takes(from + offset, entry),
              ),
        ];
        pass?._letGo(lookAhead);
        // What its lines tell of the context, drawn or not, as a page's own
        // read before it would find it.
        pass?._window(
          bytes.length - first,
          _windowContext([for (final (:entry, at: _, drawn: _) in read) entry]),
        );
        // Newest first, each line's ends taken before what it draws: a
        // line that ends its turn ends the calls it draws too.
        final drawn = <List<ChatItem>>[];
        for (final (:entry, :at, drawn: draws) in read.reversed) {
          calls.takeNewer(entry);
          if (notedAt != null) {
            noteLinesOf(entry).forEach(notedAt);
          }
          if (draws && entry is ItemEntry) {
            final items = [
              ?_drawn(entry, calls, ledger),
              for (final item in entry.after)
                calls.of(ledger?.mark(item) ?? item),
            ];
            drawnAt?.call(file.key, at, items);
            drawn.add(items);
          }
        }
        final entries = [
          for (final (:entry, at: _, :drawn) in read)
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

  /// [entry]'s item as a page draws it, as its [ledger] marks it (S336),
  /// and as what was read after it leaves it ([RunningCalls.of]): a
  /// transient call that left its command running stands, ended, until
  /// that command's record is in the transcript, which takes its place, on
  /// this page or another, whatever the page read after the call (S321;
  /// chat.md, *One machine decides it*, 2); any other whose own end came
  /// is not drawn at all, its turn's end before it or not.
  static ChatItem? _drawn(
    ItemEntry entry,
    RunningCalls calls,
    CommandLedger? ledger,
  ) {
    final item = ledger?.mark(entry.item) ?? entry.item;
    if (entry.transient && RunningCalls.runs(item)) {
      final id = item.toolCallId ?? item.id;
      if (ledger != null && ledger.leftOne(id)) {
        return ledger.leftRunning(id) ? item.copyWith(running: false) : null;
      }
      if (calls.answered(item)) return null;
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

/// One read of a transcript that a run of pages share, each older than the
/// last and starting where it ended, as a chat's map reads its pages
/// (S475; TranscriptService.map): each line is read, decoded and parsed
/// once. A page's look-ahead, its pager's `lookAhead` bytes past where it
/// starts, is the lines the pages before it read, as it holds them, and
/// what it doesn't hold yet, read from the file; each page runs them
/// through its own adapter as ever, so it draws what it would alone. A
/// compaction whose context lies before its page (§22) takes it from the
/// pages after it, as their windows read it, within the bytes its page's
/// own read before it would look through, the pager's `maxScan`.
///
/// It holds only the lines a page's look-ahead can still need, those that
/// end within `lookAhead` bytes of where its read stands, and lets each go
/// once its read goes past it: never a transcript whole. A read that starts
/// further back in the same transcript than its last one stopped reads what
/// lies between only as far as its look-ahead goes, and holds what of its
/// lines that still reaches (S727). A read of another transcript, or one
/// that starts further on, starts it anew.
///
/// [PagesPass.ofOnePage] is the read of the stretches one page draws, the
/// lines between them left out, as a page of a chat's pieces reads them
/// (S727): each stretch's calls are drawn as every line read after them
/// leaves them, as on a page read whole, however far below an end is.
final class PagesPass {
  PagesPass() : _calls = null;

  PagesPass.ofOnePage() : _calls = {};

  /// What the lines read so far leave each transcript's calls, by its path;
  /// null where each page reads its own, as it would alone.
  final Map<String, RunningCalls>? _calls;

  /// What the calls of the transcript at [path] are drawn as, as far as the
  /// pages before read it; null where each page tells its own.
  RunningCalls? _callsOf(String path) => _calls?[path] ??= RunningCalls();

  /// The transcript it reads.
  String? _path;

  /// Where its read stands, a line's start: every line it holds starts at
  /// or after it and ends at or before [_to], and every line between them
  /// that isn't empty is held.
  var _from = 0;
  var _to = 0;

  /// How far past [_to] it has read and found no newline: what a
  /// look-ahead ending before it can't hold a line of.
  var _bare = 0;

  /// The lines it holds, oldest first, each with where it starts and where
  /// it ends, just past its newline.
  final _lines = ListQueue<({int start, int end, String text})>();

  /// Each held line's entry, parsed once, by its text, as a line always
  /// gives the same entry (TranscriptAdapter.parse), and how many of the
  /// held lines are that text.
  final _entries = <String, ({TranscriptEntry? entry, int lines})>{};

  /// Where the last page read through it ended; null at the chat's start.
  PagePosition? _end;

  /// A compaction of a page before, whose context waits for the windows
  /// after it.
  _WaitingContext? _waiting;

  /// [inner], the adapter of the agent whose transcript it reads, reading
  /// each line it holds as that line's entry, parsed by [inner] once; any
  /// other line as [inner] reads it.
  TranscriptAdapter over(TranscriptAdapter inner) => _PassParsed(inner, this);

  /// The compaction of a page before that a page ending at [before] leaves
  /// waiting for its context, and where the last page ended, as this one
  /// doesn't read on from there: it waits no more. Null for none, and for a
  /// page that does. With no [before], no page reads on.
  ({_WaitingContext open, PagePosition at})? _leftWaiting(
    PagePosition? before,
  ) {
    final last = _end;
    final open = _waiting;
    if (last == null || open == null) return null;
    if (before != null &&
        before.index == last.index &&
        before.offset == last.offset) {
      return null;
    }
    _waiting = null;
    return (open: open, at: last);
  }

  /// Takes where a page read through it ended, [at], null at the chat's
  /// start, and the compaction among its items, when one, that waits for
  /// its context: the next `left` bytes the windows after it read may tell
  /// it. One that waits from a page before goes on waiting.
  void _ended(PagePosition? at, _WaitingContext? waits) {
    _end = at;
    if (at == null) {
      _waiting = null;
    } else if (waits != null) {
      _waiting = waits;
    }
  }

  /// Takes a window's [bytes], read on before the page whose compaction
  /// waits, and what its lines tell of the [context], drawn or not: the
  /// newest context they tell is that compaction's, as its page's own read
  /// would find it.
  void _window(int bytes, _WindowContext? context) {
    final open = _waiting;
    if (open == null) return;
    if (context != null && context.sets) {
      _fillContext(open, context.last);
      _waiting = null;
      return;
    }
    final left = open.left - bytes;
    _waiting = left > 0 ? (items: open.items, id: open.id, left: left) : null;
  }

  /// The whole lines from [stop], where a page's read of [path] starts, to
  /// [to], its look-ahead's end, past [stop] at most by the pager's
  /// `lookAhead`, oldest first; null when it holds none.
  Future<Iterable<String>?> _ahead(
    RandomAccessFile raf,
    String path,
    int stop,
    int to,
  ) async {
    if (_path != path || stop > _from || to < _from) {
      _restart(path, stop);
    } else if (stop < _from) {
      // What lies between, whole lines, the read starting further back.
      final bytes = await _read(raf, stop, _from);
      _took(stop, stop, [..._linesAt(bytes, 0, bytes.length)]);
      _letGo(to - stop);
    }
    if (_to < to && _bare < to) {
      final bytes = await _read(raf, _to, to);
      final whole = bytes.lastIndexOf(0x0a) + 1;
      for (final (:offset, :end, :text) in _linesAt(bytes, 0, whole)) {
        _hold((start: _to + offset, end: _to + end, text: text));
      }
      _to += whole;
      _bare = to;
    }
    if (_lines.isEmpty) return null;
    return [for (final line in _lines) line.text];
  }

  /// Takes [lines], a window's, read from [from], the first starting at or
  /// after [stop], where the read stands now, and the last ending at or
  /// before where it stood, before they're parsed.
  void _took(
    int from,
    int stop,
    List<({int offset, int end, String text})> lines,
  ) {
    for (final (:offset, :end, :text) in lines.reversed) {
      _hold((start: from + offset, end: from + end, text: text), first: true);
    }
    _from = stop;
  }

  /// Lets go, once a window's lines are parsed, of each line no look-ahead
  /// from where the read stands on can reach.
  void _letGo(int lookAhead) {
    ({int start, int end, String text})? gone;
    while (_lines.isNotEmpty && _lines.last.end > _from + lookAhead) {
      gone = _lines.removeLast();
      _release(gone.text);
    }
    if (gone != null) {
      // The oldest it let go of: what it holds ends before it, and no
      // newline comes in it before its own.
      _to = gone.start;
      _bare = gone.end - 1;
    }
  }

  /// Starts it anew, its read of [path] standing at [stop].
  void _restart(String path, int stop) {
    _path = path;
    _from = _to = _bare = stop;
    _lines.clear();
    _entries.clear();
  }

  void _hold(({int start, int end, String text}) line, {bool first = false}) {
    if (first) {
      _lines.addFirst(line);
    } else {
      _lines.addLast(line);
    }
    _count(line.text, 1);
  }

  void _release(String text) => _count(text, -1);

  /// Counts [by] more lines of [text] held.
  void _count(String text, int by) {
    final held = _entries[text];
    final lines = (held?.lines ?? 0) + by;
    if (lines == 0) {
      _entries.remove(text);
    } else {
      _entries[text] = (entry: held?.entry, lines: lines);
    }
  }

  /// [line]'s entry by [inner], parsed once while it's held.
  TranscriptEntry _parse(TranscriptAdapter inner, String line) {
    final held = _entries[line];
    if (held == null) return inner.parse(line);
    if (held.entry case final entry?) return entry;
    final entry = inner.parse(line);
    _entries[line] = (entry: entry, lines: held.lines);
    return entry;
  }
}

/// [inner], reading the lines [pass] holds as their entries, parsed once
/// (S475; [PagesPass.over]).
final class _PassParsed implements TranscriptAdapter {
  _PassParsed(this.inner, this.pass);

  final TranscriptAdapter inner;
  final PagesPass pass;

  @override
  TranscriptEntry parse(String line) => pass._parse(inner, line);

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => inner.settle(items);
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

/// The whole lines of [bytes], read from a line's start, up to their last
/// newline; null when they hold none.
Iterable<String>? _wholeIn(Uint8List bytes) {
  final end = bytes.lastIndexOf(0x0a);
  return end < 0 ? null : linesIn(bytes, 0, end + 1);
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

/// [linesIn], each with where it starts in [bytes] and where it ends, just
/// past its newline.
Iterable<({int offset, int end, String text})> _linesAt(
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
        end: i + 1,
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
