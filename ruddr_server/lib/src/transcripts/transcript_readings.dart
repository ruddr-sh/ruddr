import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../serial.dart';
import 'file_tail.dart';
import 'launch_reads.dart'
    show LineFinder, inlineBytes, lineIn, readApart, readLines, takeLines;
import 'packed_transcript.dart';

/// What a reading of one transcript holds (S103, S130): what its lines
/// told so far, up to [readTo], the end of the last whole line it read.
abstract interface class TranscriptReading {
  int get readTo;
  set readTo(int end);

  /// Whether it was kept under an earlier rule of its agent's (S507): it
  /// stands for its transcript only while that's gone, as Claude's expire
  /// (SPEC §9.1). Where its transcript is, it's read anew whole, from a
  /// fresh reading, as one written anew is.
  bool get outdated;

  /// What it holds, [readTo] and the rule it was read by among it, as a
  /// chat's file keeps it.
  Map<String, Object?> toJson();
}

/// What takes each line a read of a transcript reads, in order.
typedef LineTaker = void Function(String line);

/// Every chat's readings of its agent's records, of one kind: a chat's
/// links and artifacts (S103, ChatLinkReader) or its work (S130,
/// ChatWorkReader). Each transcript is read once, what was added to it
/// read on the next time, so what reads it reads only what went by since;
/// all of it again once it was written anew ([FileTail.linesOf]). What
/// each chat's transcripts told is kept in [directory], `<chat>.json`, so
/// a server started again reads on from there too: a restart is
/// everyday, and a first read of a long record reads it whole (10 s for
/// 1.4 GB), a [part] at a time (S1050). A chat's reads run one at a time, and a
/// chat forgotten ([forget]) leaves nothing kept.
final class TranscriptReadings<T extends TranscriptReading> {
  TranscriptReadings({
    required this.what,
    required this.fresh,
    required this.fromJson,
    required this.takerOf,
    this.finderOf,
    this.part = aPart,
    this.directory,
    this.keeps,
    this.keepAfter,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Whether a reading read on is kept, its file written again: each one
  /// that read a line is, unless this says it holds what its file kept,
  /// as a chat's goal that the lines read since left as it was (S531):
  /// its file's place to read on from then stands for it, as the lines
  /// after it tell nothing new.
  final bool Function(T reading)? keeps;

  /// How long what a read added waits to be kept, so that who asked never
  /// waits for the disk and a busy agent's reads are kept a few at a time
  /// (S828): what a crash loses is read again. Null keeps it before the read
  /// answers.
  final Duration? keepAfter;

  /// How long the server's own wait ([keepAfter]).
  static const keptAfter = Duration(seconds: 2);

  /// What they read, as the log names it: `links`, `work`.
  final String what;

  /// A reading of a [kind] agent's transcript not read yet.
  final T Function(AgentKind kind) fresh;

  /// A kept reading of a [kind] agent's transcript, as
  /// [TranscriptReading.toJson] wrote it; null for one it doesn't take, as
  /// one read by another rule, read anew.
  final T? Function(Object? json, AgentKind kind) fromJson;

  /// What takes the lines a read of a [kind] agent's transcript reads
  /// into its reading. A long read runs apart ([readApart]), where it goes
  /// as a copy: a static or top-level function, which holds nothing else.
  final LineTaker Function(T reading, AgentKind kind) takerOf;

  /// What finds, among the lines of a long read, those that [takerOf]'s may take
  /// anything from, by their bytes (S1050): no other is made text. Null has it
  /// given each. It goes apart too.
  final LineFinder Function(T reading, AgentKind kind)? finderOf;

  /// How much of a transcript a read apart reads before it gives its place to
  /// those that wait, what it read kept (S1050): a stop loses no more than that,
  /// and no other read waits for all of a record of gigabytes. A packed one is read
  /// whole, as each part of it would unpack those before.
  final int part;

  /// How long the server's own part is: well under a second of a read that looks at
  /// its bytes alone ([finderOf]).
  static const aPart = 256 * 1024 * 1024;

  /// Where each chat's readings are kept; none, and they're kept in memory
  /// alone.
  final String? directory;

  final void Function(String message) _log;

  /// The longest line read, as the pager's `maxWindow`: one longer is a
  /// page's `tooLarge` stub, and tells nothing here either.
  static const maxLine = 32 * 1024 * 1024;

  /// Each transcript's reading, by its path.
  final _readings = <String, T>{};

  /// What each transcript's kept reading holds as its file kept it, by its
  /// path, until a read of it names its agent (S648): its reading is then
  /// [fromJson]'s, as that agent's.
  final _kept = <String, Object?>{};

  /// In which writing of its transcript each reading read to, by the
  /// transcript's path ([FileTail.linesOf]): one read in this server's.
  final _writings = <String, int>{};

  /// Each chat's transcripts read, by its id.
  final _pathsOf = <int, Set<String>>{};

  /// The chats whose kept readings were loaded.
  final _loaded = <int>{};

  /// Each chat's work, one at a time.
  final _turns = KeyedSerial<int>('transcript readings');

  /// Each chat's file's writes and its removal, one at a time, in the order
  /// its turns gave them: the disk's time, which no read waits for.
  final _files = KeyedSerial<int>('transcript readings\' files');

  /// What [sum] makes of chat [chatId]'s readings of its transcripts at
  /// [paths], each once, in their order, once each was read on: each by the
  /// agent [agents] names for its path (S648), else by its chat's, of
  /// [kind], as a transcript from before rows named theirs. What a read
  /// added is kept.
  Future<R> read<R>(
    int chatId,
    AgentKind kind,
    List<String> paths,
    R Function(List<T> readings) sum, {
    Map<String, AgentKind> agents = const {},
  }) => _turns.run(chatId, () async {
    if (_loaded.add(chatId)) await _load(chatId);
    final each = paths.toSet();
    (_pathsOf[chatId] ??= {}).addAll(each);
    var read = false;
    for (final path in each) {
      if (await _readNew(chatId, path, agents[path] ?? kind, of: each)) {
        read = true;
      }
    }
    final keeps = this.keeps;
    // Each reading is asked, none skipped once one is kept: what it says
    // marks it kept so (S531).
    if (read &&
        (keeps == null ||
            [
              for (final path in each)
                if (_readings[path] case final reading?) keeps(reading),
            ].contains(true))) {
      if (keepAfter case final after? when directory != null && !_closed) {
        (_owed[chatId] ??= {}).addAll(each);
        _keeping ??= Timer(after, () => unawaited(_keepOwed()));
      } else {
        await _put(chatId, _textOf(each));
      }
    }
    return sum([
      for (final path in each) ?_readings[path],
    ]);
  });

  /// The chats whose readings wait to be kept ([keepAfter]), each with its
  /// transcripts' paths.
  final _owed = <int, Set<String>>{};
  Timer? _keeping;
  Future<void> _keeps = Future.value();
  var _closed = false;

  /// Keeps each chat's readings that wait, one chat after another, none of
  /// one forgotten meanwhile: what they hold is taken in its turn, between
  /// two reads, and written after it. Done once those kept before it are too.
  Future<void> _keepOwed() {
    _keeping?.cancel();
    _keeping = null;
    return _keeps = _keeps.then((_) async {
      for (final chatId in _owed.keys.toList()) {
        Future<void>? put;
        await _turns.run(chatId, () async {
          if (_owed.remove(chatId) case final paths?) {
            put = _put(chatId, _textOf(paths));
          }
        });
        await put;
      }
    });
  }

  /// Keeps what waits to be kept now: a stop's last. What's read after it is
  /// kept before its read answers.
  Future<void> close() {
    _closed = true;
    return _keepOwed();
  }

  /// Forgets chat [chatId]'s readings, its file too (S101; Delete), once
  /// its reads under way ended.
  Future<void> forget(int chatId) => _turns.run(chatId, () async {
    _loaded.remove(chatId);
    _owed.remove(chatId);
    for (final path in _pathsOf.remove(chatId) ?? const <String>{}) {
      _readings.remove(path);
      _kept.remove(path);
      _writings.remove(path);
    }
    final file = _fileOf(chatId);
    if (file == null) return;
    await _files.run(chatId, () async {
      if (await file.exists()) await file.delete();
    });
  });

  /// The file chat [chatId]'s readings are kept in, or null for none.
  File? _fileOf(int chatId) =>
      directory == null ? null : File('$directory/$chatId.json');

  /// Takes what chat [chatId]'s kept readings tell, each transcript's
  /// as it was kept, read as its agent's once a read names that agent
  /// ([_keptAs]); none from a file that can't be read, its transcripts
  /// then read anew.
  Future<void> _load(int chatId) async {
    final file = _fileOf(chatId);
    if (file == null || !await file.exists()) return;
    try {
      final kept = jsonDecode(await file.readAsString());
      if (kept case {'transcripts': final Map<String, Object?> transcripts}) {
        for (final MapEntry(key: path, :value) in transcripts.entries) {
          (_pathsOf[chatId] ??= {}).add(path);
          _kept[path] = value;
        }
      } else {
        _log('chat $chatId\'s kept $what hold no readings: reading anew');
      }
    } on Object catch (error) {
      _log('could not read chat $chatId\'s kept $what: $error');
    }
  }

  /// What the transcripts at [paths] told, as a chat's file keeps it: of one that
  /// a read under way didn't come to yet, as it was kept.
  String _textOf(Set<String> paths) => jsonEncode({
    'transcripts': {
      for (final path in paths) path: ?_readings[path]?.toJson() ?? _kept[path],
    },
  });

  /// Keeps [text], what chat [chatId]'s transcripts told ([_textOf]), written
  /// whole to its file and then put in its place, so a stop midway leaves the
  /// last whole one. One that fails is logged: memory keeps them.
  Future<void> _put(int chatId, String text) => _files.run(chatId, () async {
    final file = _fileOf(chatId);
    if (file == null) return;
    final written = File('${file.path}.new');
    try {
      await file.parent.create(recursive: true);
      await written.writeAsString(text, flush: true);
      await written.rename(file.path);
    } on Object catch (error) {
      DiskWrites.heard(error);
      _log('could not keep chat $chatId\'s $what: $error');
    }
  });

  /// Reads what was added to chat [chatId]'s transcript at [path], of a
  /// [kind] agent, since it was last read, its whole lines alone, once its
  /// reading ([FileTail.linesOf]) tells they end past it (S194): nothing
  /// while none was added. All of it again, from a fresh reading, once it
  /// was written anew, or its reading is outdated
  /// ([TranscriptReading.outdated]): the log says so, and why ([_whyAnew];
  /// L588). One that went keeps what it told, an outdated one too. A
  /// stretch longer than [inlineBytes] is read apart, as a record read back
  /// whole is (S91, S113), so the server's loop answers meanwhile, a [part] at a
  /// time: after each but the last, what the transcripts of the chat, [of], told is
  /// kept. Whether it read any line.
  Future<bool> _readNew(
    int chatId,
    String path,
    AgentKind kind, {
    required Set<String> of,
  }) async {
    _keptAs(path, kind);
    final lines = await FileTail.linesOf(path);
    if (lines == null) return false;
    var reading = _readings[path] ??= fresh(kind);
    if (_whyAnew(path, reading, lines) case final why?) {
      _log(
        'chat $chatId\'s $what: reading a transcript again from its first '
        'byte, ${lines.to} bytes: $why',
      );
      reading = _readings[path] = fresh(kind);
    }
    _writings[path] = lines.writing;
    final end = lines.to;
    final read = end > reading.readTo;
    while (reading.readTo < end) {
      final from = reading.readTo;
      reading = end - from > inlineBytes
          ? await _readApart(
              path,
              kind,
              reading,
              end,
              takerOf,
              finderOf,
              await _isPacked(path) ? null : part,
            )
          : await _readOn(path, kind, reading, end, takerOf);
      // It's shorter than it was: the next read finds it written anew.
      if (reading.readTo == from) reading.readTo = end;
      _readings[path] = reading;
      if (reading.readTo < end) await _put(chatId, _textOf(of));
    }
    return read;
  }

  static Future<bool> _isPacked(String path) async =>
      (await fileHolding(path)).path != path;

  /// Takes the kept reading of the transcript at [path], when one waits, as
  /// a [kind] agent's, unless [fromJson] doesn't take it, as one read by
  /// another rule, read anew.
  void _keptAs(String path, AgentKind kind) {
    if (!_kept.containsKey(path)) return;
    final value = _kept.remove(path);
    if (_readings.containsKey(path)) return;
    if (fromJson(value, kind) case final reading?) _readings[path] = reading;
  }

  /// Why [reading] of the transcript at [path] is read anew, the file's
  /// whole lines now as [lines] tell (S194); null when it reads on from
  /// where it read to. One outdated is read anew. Else one that read
  /// nothing yet reads on, and one past where they end is read anew. Else
  /// one read in this server reads on while the file is in the same
  /// writing, and one kept from before it started does, as before S194.
  String? _whyAnew(String path, T reading, WholeLines lines) {
    if (reading.outdated) return 'it was read by an earlier rule';
    if (reading.readTo == 0) return null;
    if (lines.to < reading.readTo) {
      return 'it is shorter than where it was read, ${reading.readTo}';
    }
    final writing = _writings[path];
    return writing == null || writing == lines.writing
        ? null
        : 'its bytes before where it was read are others';
  }

  /// [reading] once it has read on through [path] up to [end], or for a [part], in
  /// one turn apart: a copy goes there, and comes back.
  static Future<T> _readApart<T extends TranscriptReading>(
    String path,
    AgentKind kind,
    T reading,
    int end,
    LineTaker Function(T reading, AgentKind kind) takerOf,
    LineFinder Function(T reading, AgentKind kind)? finderOf,
    int? part,
  ) => readApart(() {
    final take = takerOf(reading, kind);
    final find = finderOf?.call(reading, kind) ?? (_, from, _) => from;
    return reading
      ..readTo = readLines(
        path,
        reading.readTo,
        end,
        (bytes, to) => takeLines(bytes, to, find, (start, end) {
          final line = lineIn(bytes, start, end);
          if (line.length <= maxLine) take(line);
        }),
        part: part,
      );
  }, of: path);

  /// [reading] once it has read on through [path], of a [kind] agent, from
  /// where it was up to [end], each line taken by what [takerOf] gives, on the
  /// server's loop.
  static Future<T> _readOn<T extends TranscriptReading>(
    String path,
    AgentKind kind,
    T reading,
    int end,
    LineTaker Function(T reading, AgentKind kind) takerOf,
  ) async {
    await readLinesOn(path, reading.readTo, end, takerOf(reading, kind));
    reading.readTo = end;
    return reading;
  }
}

/// Gives [take] each line of the transcript at [path] from [from] to [to], two
/// places its lines start at, in order: none longer than
/// [TranscriptReadings.maxLine].
Future<void> readLinesOn(
  String path,
  int from,
  int to,
  LineTaker take,
) async {
  final lines = transcriptAt(path)
      .openRead(from, to)
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter());
  await for (final line in lines) {
    if (line.length > TranscriptReadings.maxLine) continue;
    take(line);
  }
}
