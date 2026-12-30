import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../generated/protocol.dart';
import '../reads_aside.dart';
import 'adapter.dart';
import 'entry.dart';
import 'file_tail.dart';
import 'launch_reads.dart' show VersionNamed;
import 'line_machine.dart';
import 'packed_transcript.dart';
import 'thread_routing.dart';
import 'whole_at.dart';
import 'words_to_you.dart';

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

  /// All its lines as they stand, its threads' among them, as what was said
  /// is kept (S836).
  TranscriptFile get whole =>
      TranscriptFile(key: key, path: path, from: from, to: to, agent: agent);

  /// It from [start], where that's past its own, to [end], else its own.
  TranscriptFile startingAt(int start, {int? end}) => TranscriptFile(
    key: key,
    path: path,
    from: start > from ? start : from,
    to: end ?? to,
    leftOut: leftOut,
    thread: thread,
    routed: routed,
    movedPast: movedPast,
    agent: agent,
  );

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
/// before it gets that context as the pages after it read it. [start] is
/// what told where it begins, for a newest page read to a given end, which
/// goes on telling it as its transcript grows; null for any other. [words] marks
/// its words to you, those whose turn began before it once it's read on that far
/// (S941; [TranscriptPager.readOn]); null for one of a page's stretches.
typedef TranscriptPage = ({
  List<ChatItem> items,
  PagePosition? before,
  int ofFirst,
  PageStart? start,
  WordsToYouReader? words,
});

/// Where a chat's newest page begins, told here alone (S824): at the last
/// place with enough after it, a page's items or as many bytes as one
/// scans. A place is the first line at or after each
/// [TranscriptPager.window] of its newest transcript's bytes, counted from
/// the file's start, so what's in the file says it, whenever it's read. A
/// page read back from its end asks it, window by window, whether that's
/// enough ([_enough]). One kept holds it from then on, tells it how far its
/// transcript is read ([readTo]) and what comes ([added]) and goes
/// ([left]), and is built again once one read now begins elsewhere
/// ([moved]).
final class PageStart {
  PageStart._(this._pager, {required int to})
    : _reads = _pager._wholeWindows(to);

  final TranscriptPager _pager;

  /// Where the windows it read to end: the next place is the first line
  /// from there on.
  int _reads;

  /// How many bytes come after where it begins, whole windows of them.
  var _scanned = 0;

  /// The next place a page would begin at, by how many of the page's items
  /// come after it, and how many bytes; null while its record doesn't
  /// reach one.
  ({int items, int scanned})? _next;

  /// Whether [items] and [scanned] bytes are enough for a page to begin
  /// before them. A call that still runs counts once it ended, as its end
  /// can take it off the page again (a Codex call's line goes as its output
  /// comes): a page that counted it would have to begin earlier then.
  bool _enough(Iterable<ChatItem> items, int scanned) =>
      scanned >= _pager.maxScan ||
      items
              .where((item) => !RunningCalls.runs(item))
              .take(_pager.minItems)
              .length >=
          _pager.minItems;

  /// Takes a window of [bytes] more read back, [after] items after it. With
  /// none after it, the next place is past what it read, or, where its last
  /// line [spans] windows, the window that line ends in, with nothing yet.
  void _readBack({
    required int after,
    required int bytes,
    required bool spans,
  }) {
    if (_scanned > 0) {
      _next = (items: after, scanned: _scanned);
    } else if (spans) {
      _next = (items: 0, scanned: _pager.window);
    }
    _scanned += bytes;
  }

  /// Whether a page read now begins elsewhere than this one, which holds
  /// [items] and begins its chat or not, [atStart]: at a later place, with
  /// enough after it now, or earlier, with too little left here.
  bool moved(List<ChatItem> items, {required bool atStart}) {
    if (_next case (
      items: final after,
      :final scanned,
    ) when _enough(items.skip(_max(0, items.length - after)), scanned)) {
      return true;
    }
    return !atStart && !_enough(items, _scanned);
  }

  /// Takes that its transcript is read to [to] now, before the items that
  /// brings. Which of them came before a place they reached, none tells:
  /// all count as after it, so that a page is built again too soon at most,
  /// which begins where it did, and knows.
  void readTo(int to) {
    final reads = _pager._wholeWindows(to);
    if (reads <= _reads) return;
    final (:items, :scanned) = _next ?? (items: 0, scanned: 0);
    _next = (items: items, scanned: scanned + reads - _reads);
    _scanned += reads - _reads;
    _reads = reads;
  }

  /// Takes that the page holds an item more, its newest.
  void added() {
    if (_next case (:final items, :final scanned)) {
      _next = (items: items + 1, scanned: scanned);
    }
  }

  /// Takes that the item with [after] items after it left the page.
  void left({required int after}) {
    if (_next case (:final items, :final scanned) when after < items) {
      _next = (items: items - 1, scanned: scanned);
    }
  }
}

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

  /// The page ending at [before], or the newest page, its newest transcript
  /// read to [newestTo] when given, which begins where its record alone says
  /// ([PageStart]). Each transcript's record of the commands its agent left
  /// running, read to its end, marks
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
  /// chat's map says they start. With [whole], it ends there alone, or at the
  /// chat's start without one, however little or much that is: a stretch of a
  /// chat's map, read again from its top, holds what it held as it was cut
  /// (S824). Each line it draws, it tells [drawnAt]. Given [adapterOf], each transcript that names its agent is
  /// read by that agent's adapter (S648), any other by its [adapter]. Given
  /// [aside], its lines are read and parsed off the server's loop (S808), by
  /// adapters that read through it ([LinesAside.over]).
  Future<TranscriptPage> page(
    List<TranscriptFile> files, {
    PagePosition? before,
    int? newestTo,
    LedgerOf? ledgerOf,
    PagesPass? pass,
    PagePosition? until,
    bool whole = false,
    LineDrawn? drawnAt,
    AdapterOf? adapterOf,
    NoteRead? notedAt,
    LinesAside? aside,
  }) async {
    var index = before?.index ?? files.length - 1;
    var end = before == null ? newestTo : before.offset;
    final words = pass == null ? WordsToYouReader() : pass.words;
    if (pass?._leftWaiting(before) case final left?) {
      await _contextOf(files, left, adapterOf);
    }
    final chunks = <List<ChatItem>>[];
    var count = 0;
    final start = PageStart._(this, to: newestTo ?? 0);
    bool enough() =>
        !whole &&
        start._enough(chunks.expand((chunk) => chunk), start._scanned);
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
      words?.endPage(items);
      pass?._ended(
        next,
        open == null ? null : (items: items, id: open.id, left: maxScan),
      );
      return (
        items: items,
        before: next,
        ofFirst: ofFirst ?? count,
        start: before == null && newestTo != null ? start : null,
        words: words,
      );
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
      final grows = before == null && index == files.length - 1;
      final read = await _readBackwards(
        file,
        file.readBy(adapter, adapterOf),
        end: end,
        movedPast: _movedPast(files, index),
        fromPlaces: grows,
        enough: enough,
        onChunk: (items, bytes, context) {
          start._readBack(
            after: count,
            bytes: bytes,
            spans: grows && bytes > window,
          );
          final chunk = List.of(items);
          chunks.insert(0, chunk);
          count += items.length;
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
        aside: aside,
        words: words,
      );
      ofFirst ??= count;
      if (read > file.from) return done(PagePosition(index, read));
      if (stops) return done(until);
      index--;
      end = null;
      if (enough()) break;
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
  /// [adapterOf] gives it, [aside] when given, as [page]'s. A page's [words]
  /// read on with it (S941).
  Future<ReadOn> readOn(
    List<TranscriptFile> files,
    PagePosition position,
    bool Function(List<ChatItem> items) take, {
    LedgerOf? ledgerOf,
    AdapterOf? adapterOf,
    LinesAside? aside,
    WordsToYouReader? words,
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
        aside: aside,
        words: words,
      );
      if (enough) return ReadOn.enough;
      if (read > files[index].from) return ReadOn.spent;
      index--;
      end = null;
      if (index >= 0 && scanned >= maxScan) return ReadOn.spent;
    }
    return ReadOn.atStart;
  }

  /// What the end of [file] tells (S976): the context its lines leave, and, with
  /// [ending], how the turn it ends in ended, null for one still going; each
  /// null too where none is within [within] bytes of its end.
  Future<({int? tokens, TurnEnding? ending})> atEnd(
    TranscriptFile file, {
    bool ending = false,
    int within = 1024 * 1024,
  }) async {
    int? tokens;
    TurnEnding? ended;
    var seeks = ending;
    final source = transcriptAt(file.path);
    if (!await source.exists()) return (tokens: null, ending: null);
    final budget = ReadBudget(within);
    final end = await FileTail.wholeToOf(file.path, budget: budget) ?? 0;
    final raf = await source.open();
    try {
      await for (final (:offset, :text) in linesBefore(
        raf,
        end,
        maxWindow: maxWindow,
        budget: budget,
      )) {
        if (offset < file.from) break;
        if (text == null) continue;
        final entry = adapter.parse(text);
        tokens ??= _context(entry)?.tokens;
        if (seeks) {
          ended = endingOf(entry);
          // Nor past the message its turn began with.
          seeks = ended == null && turnStartOf(entry) == null;
        }
        if (tokens != null && !seeks) break;
      }
      return (tokens: tokens, ending: ended);
    } finally {
      await raf.close();
      // What it read draws nothing.
      adapter.settle(const []);
    }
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
        final source = transcriptAt(files[index].path);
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

  /// Reads [file] backwards from [end] until it's [enough] where a chunk
  /// starts, handing each chunk's items to [onChunk]. Returns the offset it
  /// stopped at: 0 when it read the file to its start. Its calls are drawn as
  /// what it read after each leaves it ([RunningCalls], S279): every line's ends count, whether or
  /// not [file] draws its line, and a file the chat [movedPast] runs none.
  /// Its [ledger], its record of the commands its agent left running
  /// (S336), marks its records and polls, and tells which of its calls
  /// stand. Its look-ahead comes from a [pass], when given, the lines it
  /// read before, and the lines it reads go into it (S475). One whose lines
  /// that pass holds from a read before it ([HeldLines]) is read from those,
  /// in the same windows, none of its file read; and so is one read
  /// [aside]. [adapter], its agent's, reads its lines. With [fromPlaces],
  /// its windows start where a page of a transcript that grows may begin
  /// ([PageStart]), and [onChunk]'s bytes are whole windows'.
  Future<int> _readBackwards(
    TranscriptFile file,
    TranscriptAdapter adapter, {
    required int? end,
    required bool movedPast,
    bool fromPlaces = false,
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
    LinesAside? aside,
    WordsToYouReader? words,
  }) async {
    final source = transcriptAt(file.path);
    final held = pass?._heldFor(file, end);
    if (held != null) {
      return _backwards(
        file,
        adapter,
        _HeldSource(held, pass!),
        stop: end ?? file.to!,
        movedPast: movedPast,
        fromPlaces: fromPlaces,
        enough: enough,
        onChunk: onChunk,
        newestAt: newestAt,
        firstWindow: firstWindow,
        ledger: ledger,
        pass: pass,
        drawnAt: drawnAt,
        notedAt: notedAt,
        words: words,
      );
    }
    if (aside != null) {
      final to = end ?? file.to ?? await FileTail.wholeToOf(file.path);
      final read = to == null
          ? null
          : await aside._linesOf(
              file,
              to: to,
              window: _min(firstWindow ?? window, window),
              pager: this,
            );
      if (read == null) return 0;
      final (:lines, :from, :stop) = read;
      return _backwards(
        file,
        adapter,
        _AsideSource(aside, file, lines, this, from, pass),
        stop: stop,
        movedPast: movedPast,
        fromPlaces: fromPlaces,
        enough: enough,
        onChunk: onChunk,
        newestAt: newestAt,
        firstWindow: firstWindow,
        ledger: ledger,
        pass: pass,
        drawnAt: drawnAt,
        notedAt: notedAt,
        words: words,
      );
    }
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
      return await _backwards(
        file,
        adapter,
        _FileSource(raf, file.path, length, pass),
        stop: stop,
        movedPast: movedPast,
        fromPlaces: fromPlaces,
        enough: enough,
        onChunk: onChunk,
        newestAt: newestAt,
        firstWindow: firstWindow,
        ledger: ledger,
        pass: pass,
        drawnAt: drawnAt,
        notedAt: notedAt,
        words: words,
      );
    } finally {
      await raf.close();
    }
  }

  /// [_readBackwards] from [stop], a line's end, its lines [source]'s.
  Future<int> _backwards(
    TranscriptFile file,
    TranscriptAdapter adapter,
    _LineSource source, {
    required int stop,
    required bool movedPast,
    required bool fromPlaces,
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
    WordsToYouReader? words,
  }) async {
    // A thread's words are its answer there, never the chat's (S941).
    if (file.thread != null) words = null;
    // What ends its calls after what the reading reaches next: in the
    // look-ahead, past a span's end too, where its turn's end can be;
    // then in each newer chunk as the reading goes back. A transcript
    // the chat moved past ran its calls to their ends.
    final calls = pass?._callsOf(file.path) ?? RunningCalls();
    if (movedPast) calls.movedPast();
    final ahead = await source.ahead(stop, lookAhead);
    final wordsGoOn = words?.goesOnFrom(file.path, stop) ?? true;
    if (ahead != null) {
      final read = [
        for (final line in ahead)
          (
            entry: inTranscript(source.read(line, adapter), file.key),
            at: line.start,
          ),
      ];
      for (final (:entry, :at) in read.reversed) {
        calls.takeNewer(entry, at: at);
        if (!wordsGoOn) words?.take(entry, drawn: file.takes(at, entry));
        pass?._tookEnds(file.key, entry, at);
      }
      // What it read there is newer than the page, and draws nothing.
      adapter.settle(const []);
    }
    words?.readsFrom(file.path, stop);
    // A window's size, from [firstWindow], each twice the last, up to
    // [window]; the window grows past it while it holds no whole line.
    var base = _min(firstWindow ?? window, window);
    var size = base;
    // Where the last window it read starts: the next is before it, from a
    // place ([fromPlaces]).
    var top = _wholeWindows(stop);
    while (stop > file.from && !enough()) {
      // As far as a line may be long, it starts where any read's does.
      final places = fromPlaces && size < maxWindow;
      var start = _max(
        file.from,
        (places ? _wholeWindows(top) : stop) - size,
      );
      var read = await source.window(start, stop);
      if (fromPlaces && (size > window || !places) && read != null) {
        // One that grew starts anywhere: it's read from the last place.
        final last = read.lines.lastOrNull?.start ?? start;
        final place = _max(file.from, last ~/ window * window);
        if (place != start) {
          start = place;
          read = await source.window(start, stop);
        }
      }
      if (read == null) {
        if (size < maxWindow) {
          size = _min(size * 2, maxWindow);
          continue;
        }
        final lineStart = await source.lineStart(start - 1);
        final stub = chatItem(
          id: '${file.key}@$lineStart',
          kind: ChatItemKind.tooLarge,
          at:
              newestAt() ??
              (await transcriptAt(file.path).lastModified()).toUtc(),
        );
        drawnAt?.call(file.key, lineStart, [stub]);
        onChunk([stub], (fromPlaces ? top : stop) - lineStart, null);
        pass?._window(stop - lineStart, null);
        source.tooLong(lineStart, stop);
        stop = top = lineStart;
        size = base;
        continue;
      }
      final (:first, :lines) = read;
      // Held before they're parsed, so each is parsed once: the pages
      // after it read them in their look-ahead.
      final taken = source.took(first, lines);
      // Each line's entry, where it starts, and whether [file] draws it.
      final entries = [
        for (final line in taken)
          if (source.read(line, adapter) case final entry)
            (
              entry: withWholeAt(
                placedAt(entry, file.key, line.start),
                file.key,
                line.start,
              ),
              at: line.start,
              drawn: file.takes(line.start, entry),
            ),
      ];
      source.parsed(first, stop, taken, lookAhead);
      // What its lines tell of the context, drawn or not, as a page's own
      // read before it would find it.
      pass?._window(
        stop - first,
        _windowContext([
          for (final (:entry, at: _, drawn: _) in entries) entry,
        ]),
      );
      // Newest first, each line's ends taken before what it draws: a
      // line that ends its turn ends the calls it draws too.
      final drawn = <List<ChatItem>>[];
      for (final (:entry, :at, drawn: draws) in entries.reversed) {
        calls.takeNewer(entry, at: at);
        words?.take(entry, drawn: draws);
        pass?._tookEnds(file.key, entry, at);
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
      onChunk(
        adapter.settle([for (final items in drawn.reversed) ...items]),
        fromPlaces ? top - start ~/ window * window : stop - first,
        _windowContext([
          for (final (:entry, at: _, :drawn) in entries)
            if (drawn) entry,
        ]),
      );
      stop = first;
      top = start;
      base = _min(base * 2, window);
      size = base;
    }
    words?.readTo(file.path, stop);
    return stop;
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

  /// [offset], or the end of the [window] it lies in, those of the file told
  /// one after another from its start.
  int _wholeWindows(int offset) => (offset + window - 1) ~/ window * window;

  /// The start of the line holding [offset]: just after the newline before
  /// it, or 0. Null when [budget] runs out first.
  static Future<int?> startOfLine(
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
///
/// Given [held], by their paths, the lines of transcripts a read before it
/// held (S803), a transcript they hold is read from them; one they don't
/// yet is read from its file, and they take what it reads.
///
/// Its pages' [words] to you whose turn your note began on a page after theirs
/// are marked as that page is read (S941). One page's stretches leave out what
/// tells them, so who reads those marks them (PiecePages).
final class PagesPass {
  PagesPass({this.held = const {}})
    : _calls = null,
      words = WordsToYouReader(collects: true);

  PagesPass.ofOnePage() : _calls = {}, held = const {}, words = null;

  /// What marks its pages' words to you; null for one page's stretches.
  final WordsToYouReader? words;

  /// The lines held of each transcript, by its path; none for most reads.
  final Map<String, HeldLines> held;

  /// The held line being read, which [_parse] gives the entry of.
  _Line? _reading;

  /// What's held of [file], when that is every line it reads from [end],
  /// its own end with none, back to where it starts; else null.
  HeldLines? _heldFor(TranscriptFile file, int? end) {
    final held = this.held[file.path];
    final stop = end ?? file.to;
    return held != null && stop != null && held._holds(file, stop)
        ? held
        : null;
  }

  /// [line], a held one, as [adapter] reads it, parsed once: by its text
  /// the first time, which it then lets go of.
  TranscriptEntry _readHeld(TranscriptAdapter adapter, _Line line) {
    _reading = line;
    try {
      return adapter.parse(line.text ?? '');
    } finally {
      _reading = null;
    }
  }

  /// What the lines read so far leave each transcript's calls, by its path;
  /// null where each page reads its own, as it would alone.
  final Map<String, RunningCalls>? _calls;

  /// The calls whose own ends its reads came by, by their ids, and where the
  /// newest turn's end among their lines starts, by its transcript's key.
  final _callsEnded = <String>{};
  final _turnsEnded = <String, int>{};

  /// Whether [call], drawn by the line at [offset] of the transcript [key], has
  /// ended by what the reads through it came by, further on than its own page
  /// looks ahead too (S945): no line still to come changes how its page draws
  /// it, which is as that page alone does (S475).
  bool hasEnded(ChatItem call, {required String key, required int offset}) =>
      _callsEnded.contains(call.toolCallId ?? call.id) ||
      (_turnsEnded[key] ?? -1) > offset;

  /// Takes what [entry], the line at [at] of the transcript [key], ends.
  void _tookEnds(String key, TranscriptEntry entry, int at) {
    _callsEnded.addAll(callEndsIn(entry));
    if (turnEndIn(entry) == null) return;
    _turnsEnded[key] = _max(_turnsEnded[key] ?? at, at);
  }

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
  final _lines = ListQueue<_Line>();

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
  Future<Iterable<_Line>?> _ahead(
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
      _took(stop, [..._linesFrom(bytes, 0, stop)]);
      _letGo(to - stop);
    }
    if (_to < to && _bare < to) {
      final bytes = await _read(raf, _to, to);
      final whole = bytes.lastIndexOf(0x0a) + 1;
      _linesFrom(Uint8List.sublistView(bytes, 0, whole), 0, _to).forEach(_hold);
      _to += whole;
      _bare = to;
    }
    if (_lines.isEmpty) return null;
    return [..._lines];
  }

  /// Takes [lines], a window's, the first starting at or after [stop],
  /// where the read stands now, and the last ending at or before where it
  /// stood, before they're parsed.
  void _took(int stop, List<_Line> lines) {
    for (final line in lines.reversed) {
      _hold(line, first: true);
    }
    _from = stop;
  }

  /// Gives the lines held of the transcript at [path] the [lines] read from
  /// its file, from [first] to [stop], each parsed.
  void _keep(String path, int first, int stop, List<_Line> lines) =>
      held[path]?._takeOlder(first, stop, [
        for (final line in lines)
          switch (_entries[line.text]?.entry) {
            final entry? => _Line.parsed(line.start, line.end, entry),
            null => line,
          },
      ]);

  /// Lets go, once a window's lines are parsed, of each line no look-ahead
  /// from where the read stands on can reach.
  void _letGo(int lookAhead) {
    _Line? gone;
    while (_lines.isNotEmpty && _lines.last.end > _from + lookAhead) {
      gone = _lines.removeLast();
      _count(gone.text!, -1);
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

  void _hold(_Line line, {bool first = false}) {
    if (first) {
      _lines.addFirst(line);
    } else {
      _lines.addLast(line);
    }
    _count(line.text!, 1);
  }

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
    if (_reading case final reading?) {
      if (reading.entry case final entry?) return entry;
      final entry = reading.entry = inner.parse(line);
      reading.text = null;
      return entry;
    }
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
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => inner.settle(items);
}

/// A whole line of a transcript as a page reads it: where it starts, where
/// it ends, just past its newline, and its text, or its [entry] once it's
/// parsed and held without its text ([HeldLines]).
final class _Line {
  _Line(this.start, this.end, String this.text);

  _Line.parsed(this.start, this.end, TranscriptEntry this.entry);

  /// One longer than a page reads ([TranscriptPager.maxWindow]).
  _Line.tooLong(this.start, this.end);

  final int start;
  final int end;
  String? text;
  TranscriptEntry? entry;
}

/// Where [TranscriptPager._backwards] reads a transcript's lines from: its
/// file, or what a read before held of them.
abstract interface class _LineSource {
  /// The whole lines from [stop], a line's end, to [lookAhead] bytes on,
  /// oldest first; null for none.
  Future<Iterable<_Line>?> ahead(int stop, int lookAhead);

  /// The whole lines of the window from [start] to [stop], a line's end,
  /// oldest first, and where the first starts, blank lines before it aside;
  /// null when it holds the end of one line alone.
  Future<({int first, Iterable<_Line> lines})?> window(int start, int stop);

  /// The start of the line that holds the byte at [offset], one longer than
  /// any window.
  Future<int> lineStart(int offset);

  /// Takes the line from [start] to [end], longer than any window, as read.
  void tooLong(int start, int end);

  /// Takes a window's [lines], from [first] on, before they're parsed, and
  /// gives them to parse.
  Iterable<_Line> took(int first, Iterable<_Line> lines);

  /// [line] as [adapter] reads it.
  TranscriptEntry read(_Line line, TranscriptAdapter adapter);

  /// Takes the [lines] it gave of the window from [first] to [stop] as
  /// parsed.
  void parsed(int first, int stop, Iterable<_Line> lines, int lookAhead);
}

/// The transcript at [path], open as [raf], [length] bytes long, its lines
/// going through [pass] when given.
final class _FileSource implements _LineSource {
  _FileSource(this.raf, this.path, this.length, this.pass);

  final RandomAccessFile raf;
  final String path;
  final int length;
  final PagesPass? pass;

  @override
  Future<Iterable<_Line>?> ahead(int stop, int lookAhead) async {
    final to = _min(length, stop + lookAhead);
    if (pass case final pass?) return pass._ahead(raf, path, stop, to);
    final bytes = await _read(raf, stop, to);
    final end = bytes.lastIndexOf(0x0a);
    return end < 0
        ? null
        : _linesFrom(Uint8List.sublistView(bytes, 0, end + 1), 0, stop);
  }

  @override
  Future<({int first, Iterable<_Line> lines})?> window(
    int start,
    int stop,
  ) async {
    // One byte before the window too: when it is a newline, the window
    // starts at a line's start, and its first line is whole.
    final from = start > 0 ? start - 1 : 0;
    final bytes = await _read(raf, from, stop);
    var first = 0;
    if (start > 0) {
      // [stop] is a line's end, so the bytes end in a newline. When that
      // is their only one, the window holds the end of one line.
      final newline = bytes.indexOf(0x0a);
      if (newline < 0 || newline == bytes.length - 1) return null;
      first = newline + 1;
    }
    return (first: from + first, lines: _linesFrom(bytes, first, from));
  }

  // Without a budget it always finds the start.
  @override
  Future<int> lineStart(int offset) async =>
      (await TranscriptPager.startOfLine(raf, offset))!;

  @override
  void tooLong(int start, int end) => pass
    // Too long for any look-ahead: none holds it.
    ?.._restart(path, start)
    ..held[path]?._takeOlder(start, end, [_Line.tooLong(start, end)]);

  @override
  Iterable<_Line> took(int first, Iterable<_Line> lines) {
    final pass = this.pass;
    if (pass == null) return lines;
    final taken = [...lines];
    pass._took(first, taken);
    return taken;
  }

  @override
  TranscriptEntry read(_Line line, TranscriptAdapter adapter) =>
      adapter.parse(line.text!);

  @override
  void parsed(int first, int stop, Iterable<_Line> lines, int lookAhead) => pass
    ?.._keep(path, first, stop, lines as List<_Line>)
    .._letGo(lookAhead);
}

/// The lines of a transcript a read before [held], read through [pass].
final class _HeldSource implements _LineSource {
  _HeldSource(this.held, this.pass);

  final HeldLines held;
  final PagesPass pass;

  @override
  Future<Iterable<_Line>?> ahead(int stop, int lookAhead) async {
    final lines = held._between(stop, _min(held._to, stop + lookAhead));
    return lines.isEmpty ? null : lines;
  }

  @override
  Future<({int first, Iterable<_Line> lines})?> window(
    int start,
    int stop,
  ) async {
    final first = start > 0 ? held._firstWholeAfter(start - 1) : 0;
    if (first >= stop) return null;
    return (first: first, lines: held._between(first, stop));
  }

  @override
  Future<int> lineStart(int offset) async => held._lineStart(offset);

  @override
  void tooLong(int start, int end) {}

  @override
  Iterable<_Line> took(int first, Iterable<_Line> lines) => lines;

  @override
  TranscriptEntry read(_Line line, TranscriptAdapter adapter) =>
      pass._readHeld(adapter, line);

  @override
  void parsed(int first, int stop, Iterable<_Line> lines, int lookAhead) {}
}

/// The transcripts' lines one ask reads, each read and parsed off the
/// server's loop ([ReadAside]; S808): what a page draws from them stays on
/// it, a line's entry come back once however many reads of the file it took.
/// The pages it gives are those the file would, as [HeldLines]' are.
///
/// It's of one ask, whose reads come one after the other, as its page's and
/// then its lead's, or the pages a chat's map is cut from; what it read goes
/// with it. A read that starts where the one before it ended goes on from what
/// that one brought, and lets go of what no look-ahead from there can reach
/// (S945): each line is read once, and never a transcript held whole.
final class LinesAside {
  LinesAside(this._read, this._adapterOf);

  final ReadAside _read;

  /// What makes the adapter the lines of a transcript of [agent]'s are parsed
  /// by there, the chat's own agent's for null: a function that holds plain
  /// values alone, as it goes there.
  final MakesAdapter Function(AgentKind? agent) _adapterOf;

  /// The stretches it was told to read before a page asks for them ([take]).
  final _taken = <({String path, HeldLines lines})>[];

  /// What the last read that [take] didn't make brought.
  ({String path, HeldLines lines})? _last;

  /// The entry of the line being read, which [over]'s adapter gives.
  TranscriptEntry? _reading;

  /// [inner], reading each line it brings as the entry it came back as.
  TranscriptAdapter over(TranscriptAdapter inner) => _AsideParsed(inner, this);

  /// Reads each of [stretches] of [files], the newest first, each from a
  /// line's start to a line's end in one of them, with the look-ahead [pager]
  /// reads after it, all in one go: the pages of them read no file. Two whose
  /// look-ahead joins them are read as one, so that no line is read twice.
  Future<void> take(
    List<TranscriptFile> files,
    List<({PagePosition from, PagePosition to})> stretches,
    TranscriptPager pager,
  ) async {
    final joined = <({int index, int from, int to})>[];
    for (final (from: older, :to) in stretches) {
      if (older.index != to.index) continue;
      final newer = joined.lastOrNull;
      if (newer != null &&
          newer.index == to.index &&
          newer.from - to.offset! <= pager.lookAhead) {
        joined.last = (index: to.index, from: older.offset!, to: newer.to);
      } else {
        joined.add((index: to.index, from: older.offset!, to: to.offset!));
      }
    }
    if (joined.isEmpty) return;
    final asked = [
      for (final (:index, :from, :to) in joined)
        _askOf(files[index], from: from, whole: true, to: to, pager: pager),
    ];
    final read = await _read(() => _readAll(asked));
    for (final (index, each) in read.indexed) {
      if (each == null) continue;
      _taken.add((path: asked[index].path, lines: each.lines));
    }
  }

  /// The lines of [file] before [to], where its read starts: those [take]
  /// read there, those the read before it left there, or as many as a page's
  /// first [window] holds, [from] there on, with the look-ahead [pager] reads
  /// after them; and where that read starts, [to], or the file's end when that
  /// comes first. Null for no file.
  Future<({HeldLines lines, int from, int stop})?> _linesOf(
    TranscriptFile file, {
    required int to,
    required int window,
    required TranscriptPager pager,
  }) async {
    for (final (:path, :lines) in _taken) {
      if (path == file.path && lines._from <= file.from && to <= lines._to) {
        return (lines: lines, from: lines._from, stop: to);
      }
    }
    if (_last case (
      :final path,
      :final lines,
    ) when path == file.path && lines._from <= to && to <= lines._to) {
      lines._letGoPast(to + pager.lookAhead);
      return (lines: lines, from: lines._from, stop: to);
    }
    final from = _max(file.from, to - _max(window, pager.lookAhead));
    final ask = _askOf(
      file,
      from: from,
      whole: from == file.from,
      to: to,
      pager: pager,
    );
    final read = (await _read(() => _readAll([ask]))).single;
    if (read == null) return null;
    _last = (path: file.path, lines: read.lines);
    return (lines: read.lines, from: from, stop: read.stop);
  }

  /// Reads [lines], those held of [file], on to [to], where its whole lines end
  /// now (S945).
  Future<void> readOn(TranscriptFile file, HeldLines lines, int to) async {
    if (to <= lines._to) return;
    final ask = (
      path: file.path,
      agent: file.agent,
      from: lines._to,
      whole: true,
      to: to,
      ahead: 0,
      maxWindow: HeldLines.longest,
      adapter: _adapterOf(file.agent),
    );
    // None once its file is gone: the read finds it so.
    final newer = (await _read(() => _readAll([ask]))).single?.lines;
    if (newer != null) lines._takeNewer(newer);
  }

  /// Reads the whole lines of [file] from [from] on to where [lines] start
  /// into them.
  Future<void> _before(
    TranscriptFile file,
    HeldLines lines, {
    required int from,
    required TranscriptPager pager,
  }) async {
    final to = lines._from;
    final ask = _askOf(
      file,
      from: from,
      whole: from == file.from,
      to: to,
      pager: pager,
      ahead: 0,
    );
    // None once its file is gone: nothing more is read of it.
    final older = (await _read(() => _readAll([ask]))).single?.lines;
    lines._takeOlder(older?._from ?? from, to, older?._lines ?? const []);
  }

  /// The lines of the transcript at [path] that end at or before [end], a
  /// line's end, newest first, as a tail reads its open turn back (S840): read
  /// and parsed in goes, the first of [_firstGo] bytes and each next one four
  /// times as long, up to [_longestGo], so a turn of any length comes in a few.
  /// None at or before [after] comes, where given, nor more than [budget] has
  /// left, whose bytes it takes as [linesBefore] does; each with its text, with
  /// [texts].
  Stream<LineBack> before(
    String path,
    int end, {
    int after = -1,
    ReadBudget? budget,
    bool texts = false,
  }) async* {
    var (to, size, over) = (end, _firstGo, false);
    while (to > 0 && !over) {
      final read = await _read(
        _linesBack(
          path,
          to,
          size,
          _adapterOf(null),
          after: after,
          left: budget?.left,
          texts: texts,
        ),
      );
      budget?.take(read.bytes);
      if (read.lines.isEmpty) return;
      yield* Stream.fromIterable(read.lines);
      (to, over) = (read.lines.last.offset, read.over);
      size = _min(4 * size, _longestGo);
    }
  }

  static const _firstGo = 256 * 1024;
  static const _longestGo = 8 * 1024 * 1024;

  /// Reads the whole lines before [end] of the transcript at [path], newest
  /// first, until they make [size] bytes; whether there's none left to read, as
  /// [before] is told, and how many bytes of [left] it took.
  static Future<({List<LineBack> lines, bool over, int bytes})> Function()
  _linesBack(
    String path,
    int end,
    int size,
    MakesAdapter makes, {
    required int after,
    required int? left,
    required bool texts,
  }) => () async {
    final lines = <LineBack>[];
    final budget = left == null ? null : ReadBudget(left);
    var over = true;
    var unread = const <UnreadName>[];
    final adapter = makes(
      unread: (reader, name) =>
          unread = [...unread, (reader: reader, name: name)],
    );
    final hints = adapter.queueHints;
    final raf = await transcriptAt(path).open();
    try {
      await for (final (:offset, :text) in linesBefore(
        raf,
        end,
        budget: budget,
      )) {
        if (offset <= after) break;
        final entry = text == null ? null : adapter.parse(text);
        lines.add((
          offset: offset,
          picked:
              text != null &&
              (hints.any(text.contains) || adapter.mayTellAnswer(text)),
          entry: entry,
          text: texts ? text : null,
          unread: unread,
        ));
        unread = const [];
        if (end - offset >= size) {
          over = false;
          break;
        }
      }
    } finally {
      await raf.close();
    }
    return (
      lines: lines,
      over: over,
      bytes: left == null ? 0 : left - budget!.left,
    );
  };

  /// [entry], one [before] brought, as [adapter], made [over] what it came by,
  /// reads its line.
  TranscriptEntry entryOf(TranscriptEntry entry, TranscriptAdapter adapter) {
    _reading = entry;
    try {
      return adapter.parse('');
    } finally {
      _reading = null;
    }
  }

  /// The start of the line of [file] that holds the byte at [offset].
  Future<int> startOf(TranscriptFile file, int offset) {
    final path = file.path;
    return _read(() => _startAt(path, offset));
  }

  static Future<int> _startAt(String path, int offset) async {
    final raf = await transcriptAt(path).open();
    try {
      // Without a budget it always finds the start.
      return (await TranscriptPager.startOfLine(raf, offset))!;
    } finally {
      await raf.close();
    }
  }

  _LinesAsk _askOf(
    TranscriptFile file, {
    required int from,
    required bool whole,
    required int to,
    required TranscriptPager pager,
    int? ahead,
  }) => (
    path: file.path,
    agent: file.agent,
    from: from,
    whole: whole,
    to: to,
    ahead: ahead ?? pager.lookAhead,
    maxWindow: pager.maxWindow,
    adapter: _adapterOf(file.agent),
  );

  static Future<List<({HeldLines lines, int stop})?>> _readAll(
    List<_LinesAsk> asked,
  ) => Future.wait([for (final ask in asked) HeldLines._parsed(ask)]);
}

/// Lines a [LinesAside] asks for: the whole ones of the transcript at [path]
/// from [from], where one starts when that's [whole], to [to], a line's end,
/// and those in the next [ahead] bytes, each parsed by what [adapter] makes.
typedef _LinesAsk = ({
  String path,
  AgentKind? agent,
  int from,
  bool whole,
  int to,
  int ahead,
  int maxWindow,
  MakesAdapter adapter,
});

/// What makes the adapter a transcript's lines are parsed by off the loop, there
/// ([LinesAside]), telling [unread] the names it doesn't know.
typedef MakesAdapter = TranscriptAdapter Function({OnUnread? unread});

/// A line [LinesAside.before] brings: where it starts, whether one of its
/// agent's cheap tests [picked] it, as its queue's hints and what may tell the
/// turn's answer, its entry, none for one too long to read, its [text] where
/// asked for, and the names it holds that its adapter doesn't know (S848).
typedef LineBack = ({
  int offset,
  bool picked,
  TranscriptEntry? entry,
  String? text,
  List<UnreadName> unread,
});

/// A name a [reader] doesn't know, as [OnUnread] hears it.
typedef UnreadName = ({UnreadIn reader, Object? name});

/// [inner], reading the lines [aside] brings as their entries
/// ([LinesAside.over]).
final class _AsideParsed implements TranscriptAdapter {
  _AsideParsed(this.inner, this.aside);

  final TranscriptAdapter inner;
  final LinesAside aside;

  @override
  TranscriptEntry parse(String line) => aside._reading ?? inner.parse(line);

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => inner.settle(items);
}

/// The [lines] of [file] that [aside] read, and those before them as a page
/// needs them: four times as many each time, so that a page that needs much
/// is read in a few goes. What a [pass] holds of the file's lines from one
/// read to the next takes each window it read (S945).
final class _AsideSource implements _LineSource {
  _AsideSource(
    this.aside,
    this.file,
    this.lines,
    this.pager,
    this._from,
    this.pass,
  );

  final LinesAside aside;
  final TranscriptFile file;
  final HeldLines lines;
  final TranscriptPager pager;
  final PagesPass? pass;

  /// Where it has read from: every whole line of the file from there on, to
  /// where [lines] end, is among them.
  int _from;

  late var _next = _min(
    4 * _max(pager.lookAhead, lines._to - _from),
    pager.maxScan,
  );

  @override
  Future<Iterable<_Line>?> ahead(int stop, int lookAhead) async {
    final ahead = lines._between(stop, _min(lines._to, stop + lookAhead));
    return ahead.isEmpty ? null : ahead;
  }

  @override
  Future<({int first, Iterable<_Line> lines})?> window(
    int start,
    int stop,
  ) async {
    if (start < _from) {
      _from = _max(file.from, _min(start, _from - _next));
      _next = _min(4 * _next, pager.maxScan);
      await aside._before(file, lines, from: _from, pager: pager);
    }
    final first = start > 0 ? lines._firstWholeAfter(start - 1) : 0;
    if (first >= stop) return null;
    return (first: first, lines: lines._between(first, stop));
  }

  @override
  Future<int> lineStart(int offset) => aside.startOf(file, offset);

  @override
  void tooLong(int start, int end) {
    final line = [_Line.tooLong(start, end)];
    lines._takeOlder(start, end, line);
    pass?.held[file.path]?._takeOlder(start, end, line);
    _from = _min(_from, start);
  }

  @override
  Iterable<_Line> took(int first, Iterable<_Line> lines) => lines;

  @override
  TranscriptEntry read(_Line line, TranscriptAdapter adapter) =>
      switch (line.entry) {
        final entry? => aside.entryOf(entry, adapter),
        null => adapter.parse(''),
      };

  @override
  void parsed(int first, int stop, Iterable<_Line> lines, int lookAhead) =>
      pass?.held[file.path]?._takeOlder(first, stop, [...lines]);
}

/// What a chat's map hasn't cut yet of one of its transcripts, as its reads
/// hold it from one to the next (S803): every line from where the map is
/// cut to where the transcript's whole lines end, each read from the file
/// once and parsed once, then held as its entry, without its text. A line
/// its agent writes costs the map's next read that line, however much it
/// holds uncut, where each read before went back to the cut.
///
/// The pages it gives are those the file would: the same windows, by where
/// its lines start and end, read by the same pager ([TranscriptPager]).
/// What tells how a line draws beside its transcript, as the chats' threads
/// and names, is asked at each read, as a page asks it: an entry holds what
/// its line says alone (TranscriptAdapter.parse).
final class HeldLines {
  HeldLines({required this.agent, required int end, required this.writing})
    : _from = end,
      _to = end;

  /// The agent that wrote it, as [TranscriptFile.agent] names it: another's
  /// adapter would read its lines otherwise.
  final AgentKind? agent;

  /// Which writing of the file its lines are of (FileTail.linesOf): one
  /// written anew holds others.
  final int writing;

  /// Where its lines start and end, each a line's end: every line of the
  /// file between them, blank ones aside, is in [_lines].
  int _from;
  int _to;

  /// Oldest first.
  var _lines = <_Line>[];

  /// The longest line it holds, as a page reads it
  /// ([TranscriptPager.maxWindow]); of one longer, where it starts and ends.
  static const longest = 32 * 1024 * 1024;

  /// How far its lines go.
  int get to => _to;

  /// Takes the lines of [newer], read on from where its own end.
  void _takeNewer(HeldLines newer) {
    _lines.addAll(newer._lines);
    _to = newer._to;
  }

  /// Whether its lines hold what [file] reads back from [stop].
  bool _holds(TranscriptFile file, int stop) =>
      file.agent == agent && _from <= file.from && stop <= _to;

  /// Whether it holds every line from [from] on, to where its last ends.
  bool reaches(int from) => _from <= from && from <= _to;

  /// Lets go of the lines before [from], where the map is cut now.
  void letGoTo(int from) {
    if (from <= _from) return;
    _lines = _lines.sublist(_at(from));
    _from = from;
  }

  /// Lets go of the lines that end past [to].
  void _letGoPast(int to) {
    var kept = _lines.length;
    while (kept > 0 && _lines[kept - 1].end > to) {
      kept--;
    }
    if (kept == _lines.length) return;
    _to = _lines[kept].start;
    _lines = _lines.sublist(0, kept);
  }

  /// The lines [ask] asks for, read from their file and parsed, and where
  /// the page's read of them starts ([LinesAside._linesOf]); null for no file.
  static Future<({HeldLines lines, int stop})?> _parsed(_LinesAsk ask) async {
    final file = transcriptAt(ask.path);
    if (!await file.exists()) return null;
    final stop = _min(ask.to, await file.length());
    final from = _min(ask.from, stop);
    // One byte before too, where no line is known to start: when it is a
    // newline, one does.
    final whole = ask.whole || from == 0;
    final held = HeldLines(
      agent: ask.agent,
      end: whole ? from : from - 1,
      writing: 0,
    );
    await held.readTo(ask.path, stop + ask.ahead, maxWindow: ask.maxWindow);
    if (!whole) held._letGoOfPart(from, stop);
    final adapter = ask.adapter();
    held._lines = [
      for (final line in held._lines)
        switch (line.text) {
          final text? => _Line.parsed(
            line.start,
            line.end,
            adapter.parse(text),
          ),
          null => line,
        },
    ];
    return (lines: held, stop: stop);
  }

  /// Lets go of the first of its lines, read from the byte before [from],
  /// where that is the end of a line that starts before; with no line's end
  /// read, it holds none before [stop].
  void _letGoOfPart(int from, int stop) {
    switch (_lines.firstOrNull) {
      case final first? when first.start < from:
        _lines.removeAt(0);
        _from = first.end;
      case null when _to < from:
        _from = _to = stop;
      case _:
        _from = from;
    }
  }

  /// Reads on the file at [path], from where its lines end to [end], where
  /// its whole lines do now; of a line longer than [maxWindow], where it
  /// starts and ends alone, as a page reads it.
  Future<void> readTo(
    String path,
    int end, {
    int maxWindow = longest,
  }) async {
    if (end <= _to) return;
    const window = 1024 * 1024;
    final raf = await transcriptAt(path).open();
    try {
      var size = window;
      while (_to < end) {
        final to = _min(end, _to + size);
        final bytes = await _read(raf, _to, to);
        final whole = bytes.lastIndexOf(0x0a) + 1;
        if (whole > 0) {
          _lines.addAll(
            _linesFrom(Uint8List.sublistView(bytes, 0, whole), 0, _to),
          );
          _to += whole;
          size = window;
        } else if (_to + bytes.length < to || to == end) {
          // Its file is shorter than it was, or written anew: the next read
          // finds it so.
          return;
        } else if (size < maxWindow) {
          size = _min(size * 2, maxWindow);
        } else {
          final past = await _endOfLine(raf, to, end);
          if (past == null) return;
          _lines.add(_Line.tooLong(_to, past));
          _to = past;
          size = window;
        }
      }
    } finally {
      await raf.close();
    }
  }

  /// Just past the first newline of [raf] from [from] on, before [end];
  /// null for none.
  static Future<int?> _endOfLine(
    RandomAccessFile raf,
    int from,
    int end,
  ) async {
    for (var at = from; at < end;) {
      final bytes = await _read(raf, at, _min(end, at + 1024 * 1024));
      if (bytes.isEmpty) return null;
      final newline = bytes.indexOf(0x0a);
      if (newline >= 0) return at + newline + 1;
      at += bytes.length;
    }
    return null;
  }

  /// Takes those of [lines], read back from the file, from [first] to
  /// [stop], that come before its own; none when some between aren't read.
  void _takeOlder(int first, int stop, List<_Line> lines) {
    if (stop < _from || first >= _from) return;
    _lines = [
      ...lines.takeWhile((line) => line.end <= _from),
      ..._lines,
    ];
    _from = first;
  }

  /// The first of [_lines] that starts at [offset] or after.
  int _at(int offset) {
    var (low, high) = (0, _lines.length);
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_lines[middle].start < offset) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// Its lines that start at [from] or after, and end at [to] or before.
  List<_Line> _between(int from, int to) {
    final first = _at(from);
    var last = first;
    while (last < _lines.length && _lines[last].end <= to) {
      last++;
    }
    return _lines.sublist(first, last);
  }

  /// Just past the first newline at [offset] or after, as a window that
  /// starts there finds it.
  int _firstWholeAfter(int offset) {
    if (offset < _from) return _from;
    final next = _at(offset + 1);
    // The line that holds the byte at [offset]; else that byte is a blank
    // line's newline.
    if (next > 0 && _lines[next - 1].end > offset) return _lines[next - 1].end;
    return offset + 1;
  }

  /// The start of the line that holds the byte at [offset].
  int _lineStart(int offset) => _lines[_at(offset + 1) - 1].start;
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
        final lineStart = await TranscriptPager.startOfLine(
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

/// Every read back through a transcript, or on, comes here for each part of
/// it, so one of gigabytes ends at its next as the server stops ([ReadsOver];
/// S983).
Future<Uint8List> _read(RandomAccessFile raf, int start, int end) async {
  if (end <= start) return Uint8List(0);
  if (ReadsOver.stands) throw ReadsOver();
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

/// The whole lines of [bytes] from [first] on, which end just past a
/// newline, the bytes read from [from] in their file.
Iterable<_Line> _linesFrom(Uint8List bytes, int first, int from) =>
    _linesAt(bytes, first, bytes.length).map(
      (line) => _Line(from + line.offset, from + line.end, line.text),
    );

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
