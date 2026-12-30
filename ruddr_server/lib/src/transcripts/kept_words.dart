import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

import '../agents/credential_files.dart' show onlyYours;
import '../chats/chat_images.dart' show ImageLine;
import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../reads_aside.dart';
import '../threads/thread_service.dart';
import 'adapter.dart' show AgentFolders;
import 'find_scan.dart';
import 'packed_transcript.dart';
import 'pager.dart';
import 'said_words.dart';
import 'transcript_service.dart';

/// What a chat holds of what was said: its transcripts, each to its last whole
/// line, and what only Ruddr holds.
typedef ChatHolds = ({List<TranscriptFile> files, List<ChatItem> own});

/// All of it, out of [all], a chat's transcripts and its record
/// (TranscriptService.allOf), and [threads], its agent's messages of `ruddr
/// thread`: its threads' lines are among its transcripts' own. What each says
/// is read where it's kept or looked in, off the server's loop ([saidIn]):
/// reading a long thread's Markdown held it for as long as that took (S913).
ChatHolds holdsOf(
  ({List<TranscriptFile> files, List<ChatItem> recorded}) all, {
  required List<ChatItem> threads,
}) => (
  files: [for (final file in all.files) file.whole],
  own: [
    for (final item in all.recorded.followedBy(threads))
      if (foundAs(item) != null) item,
  ],
);

/// How far a chat's kept words go in one of its transcripts: the session it's
/// of, by its [key], where it was last, and the last byte they have of it,
/// [to], with the few bytes before it, [ends], which tell the same transcript
/// from another put in its place.
typedef KeptSource = ({String key, String path, int to, String ends});

/// What a chat's kept words hold (S836), as the file beside them says: how
/// much of their file is whole, [size]; each transcript they have lines of,
/// by the number those lines name it by; and what only Ruddr holds that was
/// read for them, by its items' ids, with words or none.
final class KeptState {
  const KeptState({
    this.size = 0,
    this.sources = const [],
    this.own = const [],
  });

  final int size;
  final List<KeptSource> sources;
  final List<String> own;

  static KeptState? parse(String text) {
    try {
      if (jsonDecode(text) case {
        'v': 1,
        'size': final int size,
        'sources': final List<Object?> sources,
        'own': final List<Object?> own,
      }) {
        return KeptState(
          size: size,
          sources: [
            for (final source in sources.cast<Map<String, Object?>>())
              (
                key: source['key']! as String,
                path: source['path']! as String,
                to: source['to']! as int,
                ends: source['ends']! as String,
              ),
          ],
          own: own.cast(),
        );
      }
    } on Object {
      // One that isn't its own words any more, as after a power cut: its
      // chat's words are kept again.
    }
    return null;
  }

  @override
  String toString() => jsonEncode({
    'v': 1,
    'size': size,
    'sources': [
      for (final (:key, :path, :to, :ends) in sources)
        {'key': key, 'path': path, 'to': to, 'ends': ends},
    ],
    'own': own,
  });
}

/// What was said in each chat, kept apart as it's said, for a Find to look
/// through in every chat at once (S836; design page 133, *Find*): a file a
/// chat in [folder], in the data folder, yours alone to read, each line one
/// thing said, as [FindScan] reads it out of the chat's transcripts
/// ([KeptSaid]). A transcript is mostly what commands printed: what was said
/// is about a hundredth of it.
///
/// ```text
/// a chat's transcripts ──▶ FindScan ──▶ <chat>.words, and how far, <chat>.json
///        │ what came since                      │
///        └────────────▶ a Find ◀────────────────┘
/// ```
///
/// **A Find never waits for them,** only for how far they are, as the server
/// starts ([ready]): it reads what they don't have yet from the transcripts
/// themselves ([restOf]). So a message costs its chat nothing: its
/// words come here within [settles], many at once, in an isolate; and a disk
/// that takes no writes only leaves more to read, caught up once it does.
///
/// - **A chat's new line costs what that line's transcript gained:** one that's
///   as long as it was kept isn't opened (S1018).
/// - **At a start** each chat is brought up to now, the latest first. The
///   first of all reads every transcript once.
/// - **A long chat's come a part at a time,** resting after each as long as the
///   part took: at a start, and as a chat comes in later (S945).
/// - **The words' file only grows,** and the one beside it says how much of it
///   is whole: what a stop left past that is cut off and read again.
/// - **A transcript that's gone** keeps its words here, as its agent deletes a
///   session's after some weeks. One put in its place, or what only Ruddr held
///   and holds no more, takes its own away: the file is made again without
///   them.
/// - **They go with their chat** ([forget]). No backup has them: they're made
///   again from the transcripts.
final class KeptWords {
  KeptWords({
    required this.folder,
    required this.transcripts,
    this.threads,
    this.settles = const Duration(seconds: 10),
    this.part = 8 * 1024 * 1024,
    this.readAside,
    Future<void> Function(Duration took)? rest,
    void Function(String message)? log,
  }) : rest = rest ?? Future<void>.delayed,
       _log = log ?? ((_) {});

  final String folder;
  final TranscriptService transcripts;

  /// The chats' side threads, whose agents' messages of `ruddr thread` no
  /// transcript has.
  final ThreadService? threads;

  /// How long after a chat's first new line its words are kept.
  final Duration settles;

  /// How much of a transcript is read at once: its words are held in memory
  /// until they're written, and the more of them, the longer the collector
  /// stops the server's loop too, whose memory this isolate shares.
  final int part;

  /// What reads them, an isolate of its own unless given.
  final ReadAside? readAside;

  /// What it waits for between two parts of a chat, told how long the first
  /// took: as long again, unless given.
  final Future<void> Function(Duration took) rest;

  final void Function(String message) _log;
  late final _aside = ReadsAside(log: _log);

  final _kept = <int, KeptState>{};

  /// The chats that may have more than their words here do: those with a new
  /// line since, and those a start hasn't been to.
  final _behind = <int>{};

  /// Those a start goes to, the latest first.
  final _first = <int>[];

  /// The one being brought up to now.
  int? _now;

  /// The chats deleted while their words were being kept.
  final _forgotten = <int>{};
  final _subscriptions = <StreamSubscription<void>>[];
  Timer? _settling;
  Future<void>? _keeping;
  Future<void>? _reading;
  var _isStarted = false;
  final _closing = Completer<void>();
  final _ready = Completer<void>();

  bool get _closed => _closing.isCompleted;

  String pathOf(int chatId) => '$folder/$chatId.words';
  String _statePathOf(int chatId) => '$folder/$chatId.json';

  /// Done once how far each chat's words are kept is read ([read]), or once
  /// this closes: before it, [stateOf] knows of none.
  Future<void> get ready => _ready.future;

  /// Reads how far each of [chats] is kept, once: a Find waits for it alone.
  Future<void> read(Iterable<int> chats) => _reading ??= _read([...chats]);

  Future<void> _read(List<int> chats) async {
    for (final chatId in chats) {
      if (_closed) return;
      try {
        final file = File(_statePathOf(chatId));
        if (!await file.exists()) continue;
        final kept = KeptState.parse(await file.readAsString());
        if (kept == null) continue;
        // Words that aren't all there any more are kept again.
        final words = await File(pathOf(chatId)).stat();
        if (words.size >= kept.size) _kept[chatId] = kept;
      } on FileSystemException catch (error) {
        _log("could not read how far chat $chatId's words are kept: $error");
      }
    }
    if (!_ready.isCompleted) _ready.complete();
  }

  /// Follows [moves], each chat with something new in it, and brings each of
  /// [chats], the latest first, up to now, once how far each is kept is read.
  Future<void> start(
    Iterable<int> chats, {
    required Stream<int> moves,
  }) async {
    _subscriptions.add(moves.listen(_moved));
    _behind.addAll(chats);
    _first.addAll(chats);
    _isStarted = true;
    await read(chats);
    _keep();
  }

  /// How far chat [chatId]'s words are kept now; null for none kept.
  KeptState? stateOf(int chatId) => _kept[chatId];

  /// Whether chat [chatId] may hold more than its kept words, as any may until
  /// this has [start]ed.
  bool isBehind(int chatId) =>
      !_isStarted ||
      chatId == _now ||
      _behind.contains(chatId) ||
      !_kept.containsKey(chatId);

  /// What [all], everything a chat holds, has [past] what's kept of it: its
  /// transcripts from where those words end, and what only Ruddr holds.
  static ChatHolds restOf(ChatHolds all, {required KeptState past}) {
    final (:files, :own) = all;
    final to = {for (final source in past.sources) source.key: source.to};
    final has = {...past.own};
    return (
      files: [
        for (final file in files)
          if ((to[file.key] ?? 0) < file.to!)
            file.startingAt(to[file.key] ?? 0),
      ],
      own: [
        for (final item in own)
          if (!has.contains(item.id)) item,
      ],
    );
  }

  void _moved(int chatId) {
    if (_closed || !_behind.add(chatId)) return;
    _keepIn(settles);
  }

  void _keepIn(Duration time) => _settling ??= Timer(time, () {
    _settling = null;
    _keep();
  });

  /// How long what couldn't be kept waits, as while the disk takes no writes.
  static const _againIn = Duration(minutes: 1);

  /// Brings each chat behind up to now, one at a time: between two of a
  /// start's, those with a new line since.
  void _keep() {
    if (_closed || _keeping != null) return;
    _keeping = _keepAll().whenComplete(() {
      _keeping = null;
      if (_behind.isNotEmpty && !_closed) _keepIn(_againIn);
    });
  }

  Future<void> _keepAll() async {
    final failed = <int>{};
    Future<void> keep(int chatId) async {
      if (!await _keepOne(chatId)) failed.add(chatId);
    }

    while (!_closed && !_diskStopped) {
      for (final chatId
          in {..._behind}
            ..removeAll(_first)
            ..removeAll(failed)) {
        if (_closed || _diskStopped) return;
        await keep(chatId);
      }
      if (_first.isEmpty) return;
      await keep(_first.removeAt(0));
    }
  }

  static bool get _diskStopped => DiskWrites.here?.stop != null;

  /// Brings chat [chatId] up to now; whether it could.
  Future<bool> _keepOne(int chatId) async {
    // What comes from here on is told again.
    if (!_behind.remove(chatId)) return true;
    var kept = false;
    _now = chatId;
    try {
      await _bringUp(chatId);
      kept = true;
    } on FileSystemException catch (error) {
      DiskWrites.heard(error);
      _log("could not keep chat $chatId's words: ${error.message}");
    } on Object catch (error) {
      if (!_closed) _log("could not keep chat $chatId's words: $error");
    }
    if (!kept && !_forgotten.contains(chatId)) _behind.add(chatId);
    _now = null;
    if (_forgotten.remove(chatId)) await _drop(chatId);
    return kept;
  }

  /// Keeps what chat [chatId] holds that its words don't, [part] by part, with
  /// a [rest] between two.
  Future<void> _bringUp(int chatId) async {
    if (transcripts.chatOf(chatId) == null) return;
    final (:files, :own) = holdsOf(
      await transcripts.allOf(chatId),
      threads: await threads?.messagesOf(chatId) ?? const [],
    );
    final images = await transcripts.images?.kept(chatId) ?? const {};
    final folders = {
      for (final agent in {for (final file in files) ?file.agent})
        agent: transcripts.foldersOf(agent),
    };
    var kept = _kept[chatId] ?? const KeptState();
    if (_hasAll(kept, files, own) && _kept.containsKey(chatId)) return;
    while (!_closed && !_forgotten.contains(chatId)) {
      final took = Stopwatch()..start();
      final ask = KeepAsk(
        words: pathOf(chatId),
        state: _statePathOf(chatId),
        kept: kept,
        files: files,
        own: own,
        folders: folders,
        images: images,
        part: part,
      );
      final (kept: now, :done) = await _keepAside(readAside ?? _aside.run, ask);
      kept = now;
      if (_forgotten.contains(chatId)) return;
      _kept[chatId] = now;
      if (done) return;
      await Future.any([rest(took.elapsed), _closing.future]);
    }
  }

  /// Whether [kept] is all of [files], each to where it goes now, and [own].
  static bool _hasAll(
    KeptState kept,
    List<TranscriptFile> files,
    List<ChatItem> own,
  ) {
    final to = {for (final source in kept.sources) source.key: source.to};
    // A session's last part goes the furthest.
    final ends = {for (final file in files) file.key: file.to};
    final has = {...kept.own};
    final now = {for (final item in own) item.id};
    return ends.entries.every((end) => to[end.key] == end.value) &&
        now.length == has.length &&
        has.containsAll(now);
  }

  /// Forgets the words of [chatIds], as their chats are deleted.
  Future<void> forget(Iterable<int> chatIds) async {
    for (final chatId in chatIds) {
      _behind.remove(chatId);
      _first.remove(chatId);
      // One being kept now writes no more of it, and drops what it did.
      if (_now == chatId) _forgotten.add(chatId);
      await _drop(chatId);
    }
  }

  Future<void> _drop(int chatId) async {
    _kept.remove(chatId);
    for (final path in [pathOf(chatId), _statePathOf(chatId)]) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } on FileSystemException catch (error) {
        _log("could not forget chat $chatId's words: ${error.message}");
      }
    }
  }

  /// Done once what each chat holds now is kept, or can't be.
  Future<void> get settled async {
    await _keeping;
    if (_closed || _behind.isEmpty) return;
    _settling?.cancel();
    _settling = null;
    _keep();
    await _keeping;
  }

  /// Stops, whatever is left: the next start goes on from there. Its reads end
  /// as it's called, before its first wait.
  Future<void> close() => _closes ??= _close();
  Future<void>? _closes;

  Future<void> _close() async {
    _closing.complete();
    if (!_ready.isCompleted) _ready.complete();
    _settling?.cancel();
    final aside = _aside.close();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await aside;
    await _keeping;
  }
}

/// What [keepWords] is asked: plain data, sent to the isolate that keeps them.
final class KeepAsk {
  const KeepAsk({
    required this.words,
    required this.state,
    required this.kept,
    required this.files,
    required this.own,
    required this.folders,
    required this.images,
    required this.part,
  });

  /// The words' file, and the one that says how far they go.
  final String words;
  final String state;
  final KeptState kept;
  final List<TranscriptFile> files;
  final List<ChatItem> own;
  final Map<AgentKind, AgentFolders> folders;
  final Map<String, ImageLine> images;
  final int part;
}

/// Keeps it in [aside]: it takes [ask] there alone, nothing of the server's.
Future<({KeptState kept, bool done})> _keepAside(
  ReadAside aside,
  KeepAsk ask,
) => aside(() => keepWords(ask));

/// How many bytes before where a transcript is kept to tell it from another.
const _endsWith = 48;

/// Keeps the next part of what a chat holds that its words don't: how far they
/// go now, and whether that's all.
///
/// Throws [FileSystemException] where the disk doesn't take it: how far they
/// go stands as it did.
Future<({KeptState kept, bool done})> keepWords(KeepAsk ask) async {
  var kept = ask.kept;
  final file = File(ask.words);
  if (kept.size > 0 &&
      (!await file.exists() || await file.length() < kept.size)) {
    kept = const KeptState();
  }
  // Each session's last part, which goes the furthest.
  final last = {for (final each in ask.files) each.key: each};
  final gone = <int>{};
  for (final (number, source) in kept.sources.indexed) {
    final now = last[source.key];
    // One as long as it was kept stands, and is never opened (S1018): one its
    // agent packed away is read from its start whatever is asked of it, and a
    // long Codex chat has hundreds of them.
    if (now == null || source.to == 0 || now.to == source.to) continue;
    if (!await _isStill(now, source)) gone.add(number);
  }
  final own = {for (final item in ask.own) item.id: item};
  final ownGone = {...kept.own.where((id) => !own.containsKey(id))};
  if (gone.isNotEmpty || ownGone.isNotEmpty) {
    kept = await _without(ask, kept, sources: gone, own: ownGone);
  }

  final out = StringBuffer();
  final sources = [...kept.sources];
  final ownKept = {...kept.own};
  for (final item in ask.own) {
    if (!ownKept.add(item.id)) continue;
    if (saidIn(item) case (:final kind, :final words) when words.isNotEmpty) {
      KeptSaid(
        words: words,
        kind: kind,
        itemId: item.id,
        at: item.at,
        thread: item.threadId,
      ).writeTo(out);
    }
  }
  var left = ask.part;
  var done = true;
  for (final each in ask.files) {
    var number = sources.indexWhere((source) => source.key == each.key);
    final from = max(each.from, number < 0 ? 0 : sources[number].to);
    if (from >= each.to!) continue;
    if (left <= 0) {
      done = false;
      break;
    }
    final (:to, :ends) = await _wholeTo(each.path, from, each.to!, left);
    if (to < each.to!) done = false;
    if (number < 0) {
      number = sources.length;
      sources.add((key: each.key, path: each.path, to: 0, ends: ''));
    }
    for (final said in await FindScan.everythingIn(
      each.startingAt(from, end: to),
      folders: ask.folders,
      images: ask.images,
    )) {
      KeptSaid(
        words: said.excerpt.text,
        kind: said.kind,
        itemId: said.itemId,
        at: said.at,
        source: number,
        offset: said.place?.offset ?? from,
        mail: said.mail,
      ).writeTo(out);
    }
    sources[number] = (key: each.key, path: each.path, to: to, ends: ends);
    left -= to - from;
  }

  final bytes = utf8.encode(out.toString());
  if (bytes.isNotEmpty || !await file.exists()) {
    await _onlyYours(file);
    final raf = await file.open(mode: FileMode.append);
    try {
      // What a stop left past what's whole goes.
      await raf.truncate(kept.size);
      await raf.setPosition(kept.size);
      await raf.writeFrom(bytes);
    } finally {
      await raf.close();
    }
  }
  kept = KeptState(
    size: kept.size + bytes.length,
    sources: sources,
    own: [...ownKept],
  );
  await _write(ask.state, '$kept');
  return (kept: kept, done: done);
}

/// Whether [now], which went on since [source] was kept from it, or got
/// shorter, still is that transcript.
Future<bool> _isStill(TranscriptFile now, KeptSource source) async {
  final RandomAccessFile raf;
  try {
    raf = await transcriptAt(now.path).open();
  } on FileSystemException {
    return true;
  }
  try {
    if (await raf.length() < source.to) return false;
    return await _endsAt(raf, source.to) == source.ends;
  } finally {
    await raf.close();
  }
}

Future<String> _endsAt(RandomAccessFile raf, int to) async {
  final from = to > _endsWith ? to - _endsWith : 0;
  await raf.setPosition(from);
  return base64.encode(await raf.read(to - from));
}

/// Where the last whole line within [part] of [from] ends in the transcript
/// at [path], which goes [to] there: the end of the one line that's longer
/// than that, else.
Future<({int to, String ends})> _wholeTo(
  String path,
  int from,
  int to,
  int part,
) async {
  final RandomAccessFile raf;
  try {
    raf = await transcriptAt(path).open();
  } on FileSystemException {
    return (to: to, ends: '');
  }
  try {
    var until = to;
    for (var size = part; from + size < to; size *= 2) {
      final start = await TranscriptPager.startOfLine(raf, from + size);
      if (start != null && start > from) {
        until = start;
        break;
      }
    }
    return (to: until, ends: await _endsAt(raf, until));
  } finally {
    await raf.close();
  }
}

/// Makes the words' file again without the lines of [sources], by their
/// numbers, and of [own], by their items' ids, those kept to nowhere now.
Future<KeptState> _without(
  KeepAsk ask,
  KeptState kept, {
  required Set<int> sources,
  required Set<String> own,
}) async {
  final part = File('${ask.words}.part');
  await _onlyYours(part);
  final out = await part.open(mode: FileMode.write);
  var size = 0;
  try {
    await for (final line
        in File(ask.words)
            .openRead(0, kept.size)
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final said = KeptSaid.parse(line);
      if (said == null ||
          (said.source == null
              ? own.contains(said.itemId)
              : sources.contains(said.source))) {
        continue;
      }
      final bytes = utf8.encode('$line\n');
      await out.writeFrom(bytes);
      size += bytes.length;
    }
  } finally {
    await out.close();
  }
  final now = KeptState(
    size: size,
    sources: [
      for (final (number, source) in kept.sources.indexed)
        sources.contains(number)
            ? (key: source.key, path: source.path, to: 0, ends: '')
            : source,
    ],
    own: [
      for (final id in kept.own)
        if (!own.contains(id)) id,
    ],
  );
  // The words first: a stop between the two leaves a file shorter than it's
  // said to be, whose chat is kept again whole.
  await part.rename(ask.words);
  await _write(ask.state, '$now');
  return now;
}

/// Writes [text] to [path] through a part file, with no sync: one a power
/// cut left broken is read as none.
Future<void> _write(String path, String text) async {
  final part = File('$path.part');
  await _onlyYours(part);
  await part.writeAsString(text);
  await part.rename(path);
}

/// Makes [file], its folder first, both yours alone.
Future<void> _onlyYours(File file) async {
  if (await file.exists()) return;
  if (!await file.parent.exists()) {
    await file.parent.create(recursive: true);
    await onlyYours('700', file.parent.path);
  }
  await file.create();
  await onlyYours('600', file.path);
}
