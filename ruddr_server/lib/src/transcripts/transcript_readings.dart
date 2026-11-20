import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import 'launch_reads.dart' show inlineBytes, readApart;
import 'pager.dart' show lastLineEnd;

/// What a reading of one transcript holds (S103, S130): what its lines
/// told so far, up to [readTo], the end of the last whole line it read.
abstract interface class TranscriptReading {
  int get readTo;
  set readTo(int end);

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
/// all of it again when it was written anew, shorter than what was read.
/// What each chat's transcripts told is kept in [directory],
/// `<chat>.json`, so a server started again reads on from there too: a
/// restart is everyday, and a first read of a long record reads it whole
/// (10 s for 1.4 GB). A chat's reads run one at a time, and a chat
/// forgotten ([forget]) leaves nothing kept.
final class TranscriptReadings<T extends TranscriptReading> {
  TranscriptReadings({
    required this.what,
    required this.fresh,
    required this.fromJson,
    required this.takerOf,
    this.directory,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// What they read, as the log names it: `links`, `work`.
  final String what;

  /// A reading of a transcript not read yet.
  final T Function() fresh;

  /// A kept reading, as [TranscriptReading.toJson] wrote it; null for one
  /// it doesn't take, as one read by another rule, read anew.
  final T? Function(Object? json) fromJson;

  /// What takes the lines a read of a [kind] agent's transcript reads
  /// into its reading. A long read runs apart ([readApart]), where it goes
  /// as a copy: a static or top-level function, which holds nothing else.
  final LineTaker Function(T reading, AgentKind kind) takerOf;

  /// Where each chat's readings are kept; none, and they're kept in memory
  /// alone.
  final String? directory;

  final void Function(String message) _log;

  /// The longest line read, as the pager's `maxWindow`: one longer is a
  /// page's `tooLarge` stub, and tells nothing here either.
  static const maxLine = 32 * 1024 * 1024;

  /// Each transcript's reading, by its path.
  final _readings = <String, T>{};

  /// Each chat's transcripts read, by its id.
  final _pathsOf = <int, Set<String>>{};

  /// The chats whose kept readings were loaded.
  final _loaded = <int>{};

  /// Each chat's work under way, one at a time.
  final _runs = <int, Future<void>>{};

  /// What [sum] makes of chat [chatId]'s readings of its transcripts at
  /// [paths], each once, in their order, once each was read on: its agent
  /// is of [kind]. What a read added is kept.
  Future<R> read<R>(
    int chatId,
    AgentKind kind,
    List<String> paths,
    R Function(List<T> readings) sum,
  ) => _inTurn(chatId, () async {
    if (_loaded.add(chatId)) await _load(chatId);
    final each = paths.toSet();
    (_pathsOf[chatId] ??= {}).addAll(each);
    var read = false;
    for (final path in each) {
      if (await _readNew(path, kind)) read = true;
    }
    if (read) await _keep(chatId, each);
    return sum([
      for (final path in each) ?_readings[path],
    ]);
  });

  /// Forgets chat [chatId]'s readings, its file too (S101; Delete), once
  /// its reads under way ended.
  Future<void> forget(int chatId) => _inTurn(chatId, () async {
    _loaded.remove(chatId);
    for (final path in _pathsOf.remove(chatId) ?? const <String>{}) {
      _readings.remove(path);
    }
    final file = _fileOf(chatId);
    if (file != null && await file.exists()) await file.delete();
  });

  /// [run], once chat [chatId]'s work before it ended.
  Future<R> _inTurn<R>(int chatId, Future<R> Function() run) {
    final before = _runs[chatId] ?? Future<void>.value();
    final running = before.then((_) => run());
    final tracked = _runs[chatId] = running.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_runs[chatId], tracked)) _runs.remove(chatId);
      }),
    );
    return running;
  }

  /// The file chat [chatId]'s readings are kept in, or null for none.
  File? _fileOf(int chatId) =>
      directory == null ? null : File('$directory/$chatId.json');

  /// Takes what chat [chatId]'s kept readings tell, each transcript's
  /// alone that [fromJson] takes; none from a file that can't be read, its
  /// transcripts then read anew.
  Future<void> _load(int chatId) async {
    final file = _fileOf(chatId);
    if (file == null || !await file.exists()) return;
    try {
      final kept = jsonDecode(await file.readAsString());
      if (kept case {'transcripts': final Map<String, Object?> transcripts}) {
        for (final MapEntry(key: path, :value) in transcripts.entries) {
          if (fromJson(value) case final reading?) _readings[path] = reading;
        }
      } else {
        _log('chat $chatId\'s kept $what hold no readings: reading anew');
      }
    } on Object catch (error) {
      _log('could not read chat $chatId\'s kept $what: $error');
    }
  }

  /// Keeps what chat [chatId]'s transcripts at [paths] told, written whole
  /// to its file and then put in its place, so a stop midway leaves the
  /// last whole one. One that fails is logged: memory keeps them.
  Future<void> _keep(int chatId, Set<String> paths) async {
    final file = _fileOf(chatId);
    if (file == null) return;
    final written = File('${file.path}.new');
    try {
      await file.parent.create(recursive: true);
      await written.writeAsString(
        jsonEncode({
          'transcripts': {
            for (final path in paths)
              if (_readings[path] case final reading?) path: reading.toJson(),
          },
        }),
        flush: true,
      );
      await written.rename(file.path);
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s $what: $error');
    }
  }

  /// Reads what was added to the transcript at [path], of a [kind] agent,
  /// since it was last read, its whole lines alone; all of it again when it
  /// was written anew, shorter than what was read. One that went keeps what
  /// it told. A stretch longer than [inlineBytes] is read apart, as a
  /// record read back whole is (S91, S113), so the server's loop answers
  /// meanwhile. Whether it read any line.
  Future<bool> _readNew(String path, AgentKind kind) async {
    final file = File(path);
    if (!await file.exists()) return false;
    final int end;
    final raf = await file.open();
    try {
      end = await lastLineEnd(raf, await raf.length());
    } finally {
      await raf.close();
    }
    var reading = _readings[path] ??= fresh();
    if (end < reading.readTo) reading = _readings[path] = fresh();
    if (end == reading.readTo) return false;
    _readings[path] = end - reading.readTo > inlineBytes
        ? await _readApart(path, kind, reading, end, takerOf)
        : await _readOn(path, kind, reading, end, takerOf);
    return true;
  }

  /// [reading] once it has read on through [path] up to [end], apart: a
  /// copy goes there, and comes back.
  static Future<T> _readApart<T extends TranscriptReading>(
    String path,
    AgentKind kind,
    T reading,
    int end,
    LineTaker Function(T reading, AgentKind kind) takerOf,
  ) => readApart(() => _readOn(path, kind, reading, end, takerOf));

  /// [reading] once it has read on through [path], of a [kind] agent, from
  /// where it was up to [end], each line taken by what [takerOf] gives.
  static Future<T> _readOn<T extends TranscriptReading>(
    String path,
    AgentKind kind,
    T reading,
    int end,
    LineTaker Function(T reading, AgentKind kind) takerOf,
  ) async {
    final take = takerOf(reading, kind);
    final lines = File(path)
        .openRead(reading.readTo, end)
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (line.length > maxLine) continue;
      take(line);
    }
    reading.readTo = end;
    return reading;
  }
}
