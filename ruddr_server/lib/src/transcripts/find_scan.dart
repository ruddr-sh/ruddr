import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ruddr_client/find_words.dart';

import '../agents/agent_programs.dart';
import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'launch_reads.dart' show ScanNeedles;
import 'packed_transcript.dart';
import 'pager.dart';
import 'said_words.dart' show KeptSaid, onOneLine, saidIn;

/// How a search reads and tells (S758).
final class FindPace {
  const FindPace({
    this.window = 1024 * 1024,
    this.soon = const Duration(milliseconds: 150),
    this.still = const Duration(milliseconds: 500),
  });

  /// How much of a transcript it reads at once, a longer line apart.
  final int window;

  /// How long after it last told it tells what it found since, and how long
  /// after it began it tells first.
  final Duration soon;

  /// How long after it last told it tells how far back it is, with nothing
  /// found.
  final Duration still;
}

/// What a search of a chat's transcripts looks for, and where (S758): plain
/// data, sent to the isolate that reads them.
final class FindAsk {
  const FindAsk({
    required this.words,
    required this.files,
    this.folders = const {},
    this.recorded = const [],
    required this.images,
    required this.most,
    this.pace = const FindPace(),
  });

  /// The words, as you typed them ([FindWords]).
  final String words;

  /// The chat's transcripts, each part of each, oldest first, each to where
  /// its whole lines end ([TranscriptFile.to]).
  final List<TranscriptFile> files;

  /// Where each agent that wrote one keeps what its lines leave in a file, as a
  /// long goal's words (S786; TranscriptService.foldersOf).
  final Map<AgentKind, AgentFolders> folders;

  /// What was said in the chat that no transcript of it holds, as its record
  /// has it (S805).
  final List<ChatItem> recorded;

  /// The chat's images whose own name holds the words, by their ids, each
  /// with its message's line, where it's known ([ChatImages.kept]).
  final Map<String, String?> images;

  /// How many it finds at most.
  final int most;

  final FindPace pace;
}

/// An item of a chat's that holds the words looked for, as a page has it.
final class SaidFound {
  const SaidFound({
    required this.itemId,
    required this.kind,
    required this.at,
    required this.excerpt,
    this.place,
    this.thread,
    this.mail,
  });

  final String itemId;
  final ChatFoundKind kind;
  final DateTime at;
  final Excerpt excerpt;

  /// Where its line starts, in the transcript at `path`, by which it may be a
  /// side thread's (S836); null for what only the chat's record holds.
  final ({String path, int offset})? place;

  /// The side thread it was said in, for what only Ruddr holds.
  final int? thread;

  /// A mail's line, its words left out, for the chat's own readers to name
  /// the agent it came from or went to; null for any other.
  final ItemEntry? mail;
}

/// What a search says as it reads back: what it [found] since it last did,
/// the newest first, how far back it read, and whether it's [done], [more]
/// of the chat not looked through.
final class SaidTold {
  const SaidTold({
    required this.found,
    required this.readBackTo,
    this.done = false,
    this.more = false,
  });

  final List<SaidFound> found;
  final DateTime? readBackTo;
  final bool done;
  final bool more;
}

/// The words round a text's first match, and where each match stands in
/// them.
typedef Excerpt = ({String text, List<({int start, int end})> marks});

/// The most an excerpt holds, in characters.
const excerptMost = 160;

/// How much of what comes before the first match an excerpt shows.
const _excerptBefore = 48;

final _spaces = RegExp(r'\s+');

/// The words of [text] round the first match of [words], on one line: at
/// most [excerptMost] characters, cut between two words, `…` where it's cut.
Excerpt excerptOf(String text, FindWords words) {
  final line = text.replaceAll(_spaces, ' ').trim();
  if (line.length <= excerptMost) {
    return (text: line, marks: words.marksIn(line));
  }
  final marks = words.marksIn(line);
  final first = marks.firstOrNull?.start ?? 0;
  // The word that starts at [at] or is the first after it, never past the
  // one that holds the first match.
  final own = first == 0 ? 0 : line.lastIndexOf(' ', first - 1) + 1;
  int wordFrom(int at) {
    if (at <= 0) return 0;
    if (own < at) return _whole(line, at < first ? at : first);
    final space = line.indexOf(' ', at - 1);
    return space < 0 || space >= own ? own : space + 1;
  }

  var from = wordFrom(first - _excerptBefore);
  // The words that end it show with as much before them as there's room for.
  final last = wordFrom(line.length - excerptMost + 1);
  if (last < from) from = last;
  final room = excerptMost - (from > 0 ? 1 : 0);
  var end = line.length;
  if (end - from > room) {
    final space = line.lastIndexOf(' ', from + room - 1);
    end = space > first ? space : _whole(line, from + room - 1);
  }
  // Marked where they stand in the whole text: a match the cut goes through,
  // as a long phrase in quotes, is marked as far as it shows.
  final before = from > 0 ? '…' : '';
  final moved = before.length - from;
  return (
    text:
        '$before'
        '${line.substring(from, end)}'
        '${end < line.length ? '…' : ''}',
    marks: [
      for (final mark in marks)
        if (mark.end > from && mark.start < end)
          (
            start: (mark.start < from ? from : mark.start) + moved,
            end: (mark.end > end ? end : mark.end) + moved,
          ),
    ],
  );
}

/// [at], or the character before it where it falls within one of [line]'s
/// that is two of its units.
int _whole(String line, int at) =>
    at > 0 && at < line.length && (line.codeUnitAt(at) & 0xfc00) == 0xdc00
    ? at - 1
    : at;

/// The words looked for as a transcript's bytes hold them: each run of
/// letters and digits of theirs, small or capital, with or without accents,
/// written as UTF-8 or as JSON escapes it, Markdown's signs between them or
/// not. A cheap test before a line is read: a line whose words hold them
/// always passes it.
final class WordBytes {
  WordBytes(FindWords words)
    : _runs =
          {
              for (final part in words.parts)
                for (final run in _lettersAndDigits.allMatches(part)) run[0]!,
            }.map((run) => run.codeUnits).toList()
            // The longest is the rarest, and is looked for first.
            ..sort((a, b) => b.length.compareTo(a.length)) {
    if (_runs.isEmpty) return;
    final first = _runs.first.first;
    if (first < 0x80) {
      _starts[first] = 1;
      if (first >= 0x61 && first <= 0x7a) _starts[first - 0x20] = 1;
    }
    _starts[_backslash] = 1;
    // A letter's first byte, of those written in more than one.
    _starts.fillRange(0xc2, 0xf5, 1);
    _starts[_newline] = 2;
  }

  /// Letters and digits of one unit each, as a line's bytes are read.
  static final _lettersAndDigits = RegExp(
    r'(?:(?![\u{10000}-\u{10ffff}])[\p{L}\p{N}])+',
    unicode: true,
  );

  static const _backslash = 0x5c;
  static const _newline = 0x0a;

  final List<List<int>> _runs;

  /// Whether a byte can start the first run, 1, or ends a line, 2.
  final _starts = Uint8List(256);

  /// Whether it tells lines apart at all: false for words of signs alone,
  /// which any line may hold.
  bool get tells => _runs.isNotEmpty;

  /// The lines of `bytes[from, to)`, which starts a line and ends just past
  /// one, that hold every run, in their order.
  List<({int start, int end})> linesIn(Uint8List bytes, int from, int to) {
    final lines = <({int start, int end})>[];
    final first = _runs.first;
    var start = from;
    for (var i = from; i < to; i++) {
      final byte = _starts[bytes[i]];
      if (byte == 0) continue;
      if (byte == 2) {
        start = i + 1;
        continue;
      }
      if (!_standsAt(bytes, i, to, first)) continue;
      var end = i;
      while (end < to && bytes[end] != _newline) {
        end++;
      }
      if (_runs.skip(1).every((run) => _holds(bytes, start, end, run))) {
        lines.add((start: start, end: end));
      }
      start = end + 1;
      i = end;
    }
    return lines;
  }

  static bool _holds(Uint8List bytes, int from, int to, List<int> run) {
    for (var i = from; i < to; i++) {
      if (_standsAt(bytes, i, to, run)) return true;
    }
    return false;
  }

  /// Whether [run] stands at [from] in [bytes], before [to].
  static bool _standsAt(Uint8List bytes, int from, int to, List<int> run) {
    var at = from;
    var found = 0;
    while (true) {
      if (at >= to) return false;
      final byte = bytes[at];
      final int unit;
      final int next;
      if (byte == _backslash) {
        final escaped = at + 1 < to ? bytes[at + 1] : 0;
        if (escaped == 0x75 && at + 5 < to) {
          unit = _hexAt(bytes, at + 2);
          next = at + 6;
        } else if (escaped == _backslash && found > 0) {
          // Markdown's own, before a sign it draws as it is.
          at += 2;
          continue;
        } else {
          return false;
        }
      } else if (byte < 0x80) {
        unit = byte;
        next = at + 1;
      } else if (byte < 0xe0) {
        if (at + 1 >= to) return false;
        unit = (byte & 0x1f) << 6 | bytes[at + 1] & 0x3f;
        next = at + 2;
      } else if (byte < 0xf0) {
        if (at + 2 >= to) return false;
        unit =
            (byte & 0x0f) << 12 |
            (bytes[at + 1] & 0x3f) << 6 |
            bytes[at + 2] & 0x3f;
        next = at + 3;
      } else {
        return false;
      }
      final small = foldedUnit(unit);
      if (small == run[found]) {
        if (++found == run.length) return true;
      } else if (found == 0 || (small != null && !_isSign(unit))) {
        return false;
      }
      at = next;
    }
  }

  /// Whether [unit] is one of the signs Markdown marks words with, which
  /// can stand within one.
  static bool _isSign(int unit) =>
      unit == 0x2a || unit == 0x5f || unit == 0x60 || unit == 0x7e;

  static int _hexAt(Uint8List bytes, int from) {
    var value = 0;
    for (var i = from; i < from + 4; i++) {
      final digit = switch (bytes[i]) {
        final byte when byte >= 0x30 && byte <= 0x39 => byte - 0x30,
        final byte when byte >= 0x41 && byte <= 0x46 => byte - 0x37,
        final byte when byte >= 0x61 && byte <= 0x66 => byte - 0x57,
        _ => 0,
      };
      value = value << 4 | digit;
    }
    return value;
  }
}

/// What starts a scan ([FindScan.start]).
typedef FindScanStart =
    void Function() Function(
      FindAsk ask, {
      required void Function(SaidTold told) told,
      required void Function(String error) failed,
    });

/// Reads a chat's transcripts back for the words of a [FindAsk] (S758), in
/// an isolate of its own: a window at a time, from the end of the newest,
/// never a whole file, each line's bytes looked through before any is
/// decoded, so that a chat of gigabytes stays light. It keeps nothing.
///
/// It's the one reader of what was said: a chat's kept words are what it
/// reads there ([everythingIn]; S836), and what they don't have yet it looks
/// through itself.
///
/// What was said that only the chat's record holds ([FindAsk.recorded]) is
/// found among them, each in its place by its time.
///
/// It's asked to stop between two windows, and closes its file then: an
/// isolate killed as it reads would leave it open.
final class FindScan {
  FindScan._(this._ask, this._tell, {this._everything = false})
    : _words = FindWords.of(_ask.words),
      _needles = _ask.images.isEmpty
          ? null
          : ScanNeedles([
              ..._ask.images.keys,
              ..._ask.images.values.nonNulls,
            ]);

  /// Starts one for [ask], which tells each [SaidTold] to [told] until its
  /// last, or [failed], once, when it can't go on. Returns what stops it:
  /// nothing is told after.
  static void Function() start(
    FindAsk ask, {
    required void Function(SaidTold told) told,
    required void Function(String error) failed,
  }) {
    final from = ReceivePort('find');
    SendPort? stop;
    var over = false;
    void end() {
      over = true;
      stop?.send(null);
      // Kept open until the isolate can be told, where it isn't up yet.
      if (stop != null) from.close();
    }

    void fail(String error) {
      if (!over) failed(error);
      over = true;
      from.close();
    }

    from.listen((said) {
      switch (said) {
        case final SendPort to:
          stop = to;
          if (over) end();
        case final SaidTold said when !over:
          if (said.done) {
            over = true;
            from.close();
          }
          told(said);
        // What it threw, by its kind alone: its words may be a chat's.
        case [final Object? error, _]:
          fail('$error'.split('\n').first.split(':').first);
        case null:
          fail('it stopped');
      }
    });
    unawaited(
      Isolate.spawn(
        _run,
        (ask: ask, to: from.sendPort),
        onError: from.sendPort,
        onExit: from.sendPort,
        debugName: 'find',
      ).then<void>((_) {}, onError: (Object error) => fail('$error')),
    );
    return end;
  }

  static Future<void> _run(({FindAsk ask, SendPort to}) start) async {
    final stop = ReceivePort('stop find');
    final scan = FindScan._(start.ask, start.to.send);
    stop.listen((_) => scan._stopped = true);
    start.to.send(stop.sendPort);
    try {
      await scan._read();
    } finally {
      stop.close();
    }
  }

  /// All that was said in [file], the oldest first, each with all its words,
  /// as its chat's kept words have it (S836): each agent's [folders], and the
  /// chat's [images] ([FindAsk]), read in the isolate it's called in.
  static Future<List<SaidFound>> everythingIn(
    TranscriptFile file, {
    required Map<AgentKind, AgentFolders> folders,
    required Map<String, String?> images,
  }) async {
    final newestFirst = <SaidFound>[];
    await FindScan._(
      FindAsk(
        words: '',
        files: [file],
        folders: folders,
        images: images,
        most: 1 << 53,
      ),
      (told) => newestFirst.addAll(told.found),
      everything: true,
    )._read();
    return newestFirst.reversed.toList();
  }

  final FindAsk _ask;
  final void Function(SaidTold told) _tell;

  /// Whether it takes all that was said, whatever its words ([everythingIn]).
  final bool _everything;

  /// Where the line it looks at starts; null past its transcripts.
  ({String path, int offset})? _place;
  final FindWords _words;
  late final _bytes = WordBytes(_words);

  /// What finds the images' ids, and their messages' lines; null for none.
  final ScanNeedles? _needles;

  var _stopped = false;

  /// What it found since it last told, how many in all, and which, so that
  /// one a later line tells again is found once, as it was told last.
  var _found = <SaidFound>[];
  var _count = 0;
  final _seen = <(String, ChatFoundKind)>{};

  /// Those of the record it hasn't read back past, the newest last.
  late final _recorded = [..._ask.recorded]
    ..sort((a, b) => a.at.compareTo(b.at));

  /// How far back it has read.
  DateTime? _readBackTo;

  final _since = Stopwatch()..start();
  var _told = false;

  bool get _full => _count >= _ask.most;

  /// Its window's bytes, read into again and again.
  late final _buffer = Uint8List(_ask.pace.window + 1);

  /// The first window of a transcript, which grows to the ask's.
  static const _firstWindow = 64 * 1024;

  /// A longer line draws none of its words on a page either
  /// ([TranscriptPager.maxWindow]).
  static const _longestLine = 32 * 1024 * 1024;

  Future<void> _read() async {
    final adapters = eachOnce((agent) {
      final folders = _ask.folders[agent];
      return adapterFor(agent, home: folders?.home, logins: folders?.logins);
    });
    for (final file in _ask.files.reversed) {
      if (_stopped || _full) break;
      final RandomAccessFile raf;
      try {
        raf = await transcriptAt(file.path).open();
      } on FileSystemException {
        // Gone since: it holds nothing any more.
        continue;
      }
      try {
        await _readFile(
          file,
          raf,
          adapters(file.agent ?? AgentKind.unknown),
        );
      } finally {
        await raf.close();
      }
    }
    if (_stopped) return;
    _place = null;
    _takeRecorded();
    _say(done: true, more: _full);
  }

  Future<void> _readFile(
    TranscriptFile file,
    RandomAccessFile raf,
    TranscriptAdapter adapter,
  ) async {
    var stop = file.to!;
    var size = _firstWindow < _ask.pace.window
        ? _firstWindow
        : _ask.pace.window;
    while (stop > file.from && !_stopped && !_full) {
      final start = stop - size > file.from ? stop - size : file.from;
      // One byte before the window too: when it's a newline, the window
      // starts at a line's start.
      final from = start > file.from ? start - 1 : start;
      final (:bytes, :end) = _readInto(raf, from, stop);
      if (end == 0) return;
      var first = 0;
      if (start > file.from) {
        final newline = _newlineIn(bytes, 0, end);
        if (newline >= end - 1) {
          if (size < _longestLine) {
            size = size * 2 < _longestLine ? size * 2 : _longestLine;
          } else {
            stop = (await TranscriptPager.startOfLine(raf, from))!;
          }
          continue;
        }
        first = newline + 1;
      }
      await _look(file, raf, adapter, bytes, first, end, base: from);
      stop = from + first;
      size = size * 2 < _ask.pace.window ? size * 2 : _ask.pace.window;
      if (_due) {
        _backTo(_timeIn(bytes, first, end, adapter));
        if (_readBackTo case final to?) _takeRecorded(since: to);
        _say();
      }
      // What stops it comes between two windows.
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// `[from, to)` of [raf], as the bytes up to `end` of what it's read into,
  /// short where the file is: never a view of them, which each of the bytes
  /// would be read through.
  ({Uint8List bytes, int end}) _readInto(
    RandomAccessFile raf,
    int from,
    int to,
  ) {
    final size = to - from;
    final bytes = size <= _buffer.length ? _buffer : Uint8List(size);
    raf.setPositionSync(from);
    var read = 0;
    while (read < size) {
      final more = raf.readIntoSync(bytes, read, size);
      if (more == 0) break;
      read += more;
    }
    return (bytes: bytes, end: read);
  }

  /// Where the first newline of `bytes[from, to)` stands; [to] for none.
  static int _newlineIn(Uint8List bytes, int from, int to) {
    for (var i = from; i < to; i++) {
      if (bytes[i] == 0x0a) return i;
    }
    return to;
  }

  /// Looks through the whole lines of `bytes[first, to)`, read from [base]
  /// in [file], the newest first.
  Future<void> _look(
    TranscriptFile file,
    RandomAccessFile raf,
    TranscriptAdapter adapter,
    Uint8List bytes,
    int first,
    int to, {
    required int base,
  }) async {
    final needles = _needles;
    final named = needles != null && needles.inBytes(bytes, first, to);
    // A line whose words are in a file holds none of them itself.
    final marks = _inFile(file.agent);
    final marked = marks != null && marks.inBytes(bytes, first, to);
    final lines = _bytes.tells && !named && !marked
        ? _bytes.linesIn(bytes, first, to)
        : _everyLine(bytes, first, to);
    for (final (:start, :end) in lines.reversed) {
      if (_full) return;
      final held = named && needles.inBytes(bytes, start, end);
      if ((named || marked) &&
          !held &&
          !(marked && marks.inBytes(bytes, start, end)) &&
          _bytes.tells &&
          _bytes.linesIn(bytes, start, end).isEmpty) {
        continue;
      }
      final line = utf8.decode(
        Uint8List.sublistView(bytes, start, end),
        allowMalformed: true,
      );
      if (!adapter.maySay(line)) continue;
      final offset = base + start;
      _place = (path: file.path, offset: offset);
      final entry = placedAt(adapter.parse(line), file.key, offset);
      if (held) {
        if (entry case ImageSources(:final prompt, :final paths)) {
          await _sourcesOf(file, raf, adapter, offset, prompt, paths);
          continue;
        }
      }
      if (entry is! ItemEntry || !file.takes(offset, entry)) continue;
      for (final item in [entry.item, ...entry.after].reversed) {
        if (held) _attached(item, _imagesOf(entry, item));
        await _said(
          item,
          mail: (item) => _mailOf(
            entry,
            item,
            file,
            raf,
            adapter,
            after: base + end + 1,
          ),
        );
      }
    }
  }

  /// What finds the lines of [agent]'s that leave their words in a file
  /// (AgentProgram.wordsInFileMark); null for an agent that leaves none there.
  ScanNeedles? _inFile(AgentKind? agent) => _marks.putIfAbsent(
    agent,
    () => switch (programOf(agent ?? AgentKind.unknown)?.wordsInFileMark) {
      final mark? => ScanNeedles([mark]),
      null => null,
    },
  );

  final _marks = <AgentKind?, ScanNeedles?>{};

  static List<({int start, int end})> _everyLine(
    Uint8List bytes,
    int first,
    int to,
  ) {
    final lines = <({int start, int end})>[];
    for (var start = first; start < to;) {
      final end = _newlineIn(bytes, start, to);
      if (end > start) lines.add((start: start, end: end));
      start = end + 1;
    }
    return lines;
  }

  /// Finds, of what the record alone holds, what was said at [since] or after,
  /// or all that's left without it, the newest first: as on a page, each came
  /// after a transcript's line of its own time.
  void _takeRecorded({DateTime? since}) {
    while (_recorded.isNotEmpty &&
        !_full &&
        (since == null || !_recorded.last.at.isBefore(since))) {
      final item = _recorded.removeLast();
      _attached(item, [
        for (final id in item.images ?? const <String>[])
          if (_ask.images.containsKey(id)) id,
      ]);
      if (_matchIn(item) case (:final kind, :final excerpt)?) {
        _add(
          SaidFound(
            itemId: item.id,
            kind: kind,
            at: item.at,
            excerpt: excerpt,
            thread: item.threadId,
          ),
        );
      }
    }
  }

  /// Finds [item] where its words, as they're read, hold those looked for.
  Future<void> _said(
    ChatItem item, {
    required Future<ItemEntry> Function(ChatItem item) mail,
  }) async {
    final match = _matchIn(item);
    if (match == null) return;
    final (:kind, :excerpt) = match;
    final isMail =
        kind == ChatFoundKind.mailIn || kind == ChatFoundKind.mailOut;
    _add(
      SaidFound(
        itemId: item.id,
        kind: kind,
        at: item.at,
        excerpt: excerpt,
        place: _place,
        mail: isMail ? await mail(item) : null,
      ),
    );
  }

  /// What [item] is found as, and by which of its words, where they hold
  /// those looked for; null where they don't, or it was found already.
  ({ChatFoundKind kind, Excerpt excerpt})? _matchIn(ChatItem item) {
    if (_full) return null;
    final said = saidIn(item);
    if (said == null) return null;
    final (:kind, :words) = said;
    if (_seen.contains((item.id, kind))) return null;
    if (_everything) {
      return words.isEmpty ? null : (kind: kind, excerpt: _uncut(words));
    }
    if (!_words.heldBy(words)) return null;
    return (kind: kind, excerpt: excerptOf(words, _words));
  }

  static Excerpt _uncut(String words) => (text: words, marks: const []);

  void _add(SaidFound found) {
    _takeRecorded(since: found.at);
    if (_full || !_seen.add((found.itemId, found.kind))) return;
    _found.add(found);
    _count++;
  }

  static String _nameAt(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// The images looked for that [item], of [entry]'s line, carried.
  List<String> _imagesOf(ItemEntry entry, ChatItem item) {
    if (item.kind != ChatItemKind.userText) return const [];
    final paths = [
      if (item.id == entry.item.id) ...?entry.images?.paths.nonNulls,
      ...(item.text ?? '').split('\n').map((line) => line.trim()),
    ];
    return [
      for (final MapEntry(key: id, value: line) in _ask.images.entries)
        if (line == item.id || paths.any((path) => _nameAt(path) == id)) id,
    ];
  }

  /// Finds [images], which [item] carried, by their names: each by its own
  /// alone, so what's kept of them stays apart ([KeptSaid.apart]).
  void _attached(ChatItem item, List<String> images) {
    if (images.isEmpty) return;
    final names = _everything
        ? images
              .map((id) => onOneLine(ChatImages.nameOf(id)))
              .join(KeptSaid.apart)
        : images.map(ChatImages.nameOf).join(', ');
    _add(
      SaidFound(
        itemId: item.id,
        kind: ChatFoundKind.attached,
        at: item.at,
        excerpt: _everything ? _uncut(names) : excerptOf(names, _words),
        place: _place,
        thread: _place == null ? item.threadId : null,
      ),
    );
  }

  /// How far back from the line that names a message's images Claude's own
  /// line of the message is looked for: right before it, its images' bytes
  /// in it.
  static const _sourcesWithin = 64 * 1024 * 1024;

  /// Finds the images among [paths], which the line at [offset] names, by
  /// the message of the [prompt] they came with, a line before it.
  Future<void> _sourcesOf(
    TranscriptFile file,
    RandomAccessFile raf,
    TranscriptAdapter adapter,
    int offset,
    String prompt,
    List<String> paths,
  ) async {
    final ids = {for (final path in paths) _nameAt(path)};
    final images = [
      for (final id in _ask.images.keys)
        if (ids.contains(id)) id,
    ];
    if (images.isEmpty) return;
    final lines = linesBefore(
      raf,
      offset,
      budget: ReadBudget(_sourcesWithin),
      floor: file.from,
    );
    await for (final (offset: at, :text) in lines.take(8)) {
      if (text == null) return;
      if (!text.contains(prompt)) continue;
      final entry = placedAt(adapter.parse(text), file.key, at);
      if (entry is! ItemEntry || entry.images?.prompt != prompt) continue;
      if (file.takes(at, entry)) _attached(entry.item, images);
      return;
    }
  }

  /// How far on from a call its output is looked for.
  static const _outputWithin = 256 * 1024;

  /// [item]'s line, a mail's of [entry]'s, its words left out: one it sent
  /// with what its call printed, which names the chat it went to, read from
  /// [after] on where the line doesn't hold it.
  Future<ItemEntry> _mailOf(
    ItemEntry entry,
    ChatItem item,
    TranscriptFile file,
    RandomAccessFile raf,
    TranscriptAdapter adapter, {
    required int after,
  }) async {
    final call = item.toolCallId;
    var printed = item.result;
    if (call != null && printed == null) {
      final lines = linesFrom(raf, after, budget: ReadBudget(_outputWithin));
      reading:
      await for (final (offset: _, :text) in lines) {
        if (text == null) continue;
        final read = inTranscript(adapter.parse(text), file.key);
        if (read is! ItemEntry) continue;
        for (final each in [read.item, ...read.after]) {
          if (each.kind == ChatItemKind.toolResult && each.toolCallId == call) {
            printed = each.text;
            break reading;
          }
        }
      }
    }
    return ItemEntry(
      item.copyWith(text: '', result: printed),
      peer: item.id == entry.item.id ? entry.peer : null,
    );
  }

  /// The time of the oldest line of `bytes[first, to)` that tells one, among
  /// its first few; null for none.
  static DateTime? _timeIn(
    Uint8List bytes,
    int first,
    int to,
    TranscriptAdapter adapter,
  ) {
    var start = first;
    for (var looked = 0; looked < 32 && start < to; looked++) {
      final end = _newlineIn(bytes, start, to);
      if (end > start && end - start < _outputWithin) {
        final line = utf8.decode(
          Uint8List.sublistView(bytes, start, end),
          allowMalformed: true,
        );
        final at = writtenAt(adapter.parse(line));
        if (at != null && at.millisecondsSinceEpoch > 0) return at;
      }
      start = end + 1;
    }
    return null;
  }

  /// It has read back to [at], or to the last it found.
  void _backTo(DateTime? at) {
    final to = at ?? _found.lastOrNull?.at;
    final from = _readBackTo;
    if (to != null && (from == null || to.isBefore(from))) _readBackTo = to;
  }

  /// Whether it's time it told how far it is: soon with something found,
  /// and well within the second with nothing.
  bool get _due {
    final FindPace(:soon, :still) = _ask.pace;
    return _since.elapsed >= (!_told || _found.isNotEmpty ? soon : still);
  }

  void _say({bool done = false, bool more = false}) {
    _tell(
      SaidTold(
        found: _found,
        readBackTo: _readBackTo,
        done: done,
        more: more,
      ),
    );
    _found = [];
    _told = true;
    _since.reset();
  }
}
