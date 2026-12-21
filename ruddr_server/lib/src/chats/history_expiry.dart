import 'dart:async';
import 'dart:io';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../serial.dart';
import '../transcripts/transcript_service.dart';

/// When each agent that deletes its transcripts starts deleting a chat's
/// history (SPEC §9.1; AgentProgram.historyRule): Claude Code deletes a
/// transcript at its first start after the file's last write plus
/// `cleanupPeriodDays`, read from `~/.claude/settings.json` under [home].
/// Each agent's settings file is read at start and whenever it changes;
/// the server only reads it.
///
/// A chat's date is the soonest over its transcripts still there, for an
/// agent that deletes them; a Codex chat has none, and neither has a chat
/// whose transcripts are all gone.
///
/// Its looks, at a settings change, at each [recheckEvery] and as a follow
/// begins, go one after another, and a look that a settings change came
/// during tells no date (S558): the change's own look, after it, reads the
/// settings and the files again. A follow hears no date of settings older
/// than the last change.
final class HistoryExpiry {
  HistoryExpiry({
    required this.transcripts,
    required this.chatOf,
    required this.home,
    this.recheckEvery = const Duration(seconds: 30),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {}) {
    for (final program in agentPrograms) {
      if (program.historyRule case final rule?) {
        _kept[program.kind] = _Kept(rule, rule.settingsIn(home));
      }
    }
  }

  final TranscriptService transcripts;

  /// This server's chat row [chatId], or null.
  final Chat? Function(int chatId) chatOf;

  /// The server's home, under which each agent's settings name its period
  /// (HistoryRule.settingsIn); null when it has none, and each period is
  /// then its agent's default.
  final String? home;

  /// How often a followed chat's transcripts are looked at again, for a
  /// write or a file its agent deleted, and the settings files, should a
  /// change to one go unseen.
  final Duration recheckEvery;

  final void Function(String message) _log;
  final _follows = <int, Set<_Follow>>{};

  /// Its looks, one after another ([_look]).
  final _looks = Serial();

  /// How many settings changes the watch has told.
  var _changes = 0;

  /// [_changes] as the look under way began.
  var _began = 0;

  /// What each agent that deletes its transcripts keeps them for now.
  final _kept = <AgentKind, _Kept>{};
  Timer? _ticker;
  var _checking = false;
  var _closed = false;

  /// How long [kind]'s agent keeps a transcript now; null for one that
  /// keeps them.
  Duration? periodOf(AgentKind kind) => _kept[kind]?.period;

  /// Reads each agent's settings and starts watching them.
  Future<void> start() => _look(() async {
    for (final kept in _kept.values) {
      await _readSettings(kept);
      _watch(kept);
    }
  });

  void _watch(_Kept kept) {
    final path = kept.path;
    if (path == null) return;
    final folder = Directory(File(path).parent.path);
    if (!folder.existsSync()) return;
    try {
      kept.watch = folder.watch().listen(
        (event) {
          if (_named(event, path)) {
            _changes++;
            unawaited(_look(() => _settingsChanged(kept)));
          }
        },
        onError: (Object error) {
          _log('stopped watching $path: $error');
        },
      );
    } on FileSystemException catch (error) {
      _log('could not watch $path, looking again every $recheckEvery: $error');
    }
  }

  /// Stops watching, and ends every follow.
  Future<void> close() async {
    _closed = true;
    for (final kept in _kept.values) {
      await kept.watch?.cancel();
    }
    _ticker?.cancel();
    for (final follow in _follows.values.expand((set) => set).toList()) {
      await follow.close();
    }
    _follows.clear();
  }

  /// When [chatId]'s agent starts deleting its history now: none for a
  /// chat of an agent that keeps its history (AgentCan.historyExpiry).
  Future<DateTime?> of(int chatId) async {
    final chat = chatOf(chatId);
    final period = chat == null ? null : periodOf(chat.agentKind);
    if (period == null) return null;
    DateTime? soonest;
    for (final transcript in await transcripts.transcriptsOf(chatId)) {
      final stat = await FileStat.stat(transcript.path);
      // Only a file is history: a folder or anything else at its path isn't.
      if (stat.type != FileSystemEntityType.file) continue;
      final at = stat.modified.toUtc().add(period);
      if (soonest == null || at.isBefore(soonest)) soonest = at;
    }
    // Milliseconds, as the wire carries it, so a date moves only when the
    // app would see it move.
    return soonest == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            soonest.millisecondsSinceEpoch,
            isUtc: true,
          );
  }

  /// Follows [chatId]'s date: [HistoryFollow.current] now, then each move,
  /// while the follow is open. Close it when done.
  Future<HistoryFollow> follow(int chatId) => _look(() async {
    await _checkSettings();
    final follow = _Follow(chatId, await of(chatId), (follow) {
      _follows[follow.chatId]?.remove(follow);
      if (_follows[follow.chatId]?.isEmpty ?? false) {
        _follows.remove(follow.chatId);
      }
      if (_follows.isEmpty) {
        _ticker?.cancel();
        _ticker = null;
      }
    });
    if (_closed) {
      await follow.close();
      return follow;
    }
    (_follows[chatId] ??= {}).add(follow);
    _ticker ??= Timer.periodic(recheckEvery, (_) => unawaited(_tick()));
    return follow;
  });

  /// A look at each [recheckEvery], unless the last one's is still to come.
  Future<void> _tick() async {
    if (_checking) return;
    _checking = true;
    try {
      await _look(() async {
        if (!await _checkSettings()) await _recheck();
      });
    } finally {
      _checking = false;
    }
  }

  /// [work], one of its looks: once every look before it ended.
  Future<T> _look<T>(Future<T> Function() work) => _looks.run(() {
    _began = _changes;
    return work();
  });

  /// Whether a settings change came during the look under way, whose own
  /// look comes after it.
  bool get _superseded => _changes != _began;

  /// A settings change's look: [kept]'s settings, then each followed
  /// chat's date, as a look before it may have told none ([_superseded]).
  Future<void> _settingsChanged(_Kept kept) async {
    await _readSettings(kept);
    await _recheck();
  }

  /// Reads each agent's settings again when the file changed since they
  /// were last read; whether a period moved, and the followed chats with
  /// it.
  Future<bool> _checkSettings() async {
    var moved = false;
    for (final kept in _kept.values) {
      final path = kept.path;
      if (path == null || await _markOf(path) == kept.mark) continue;
      final before = kept.period;
      await _readSettings(kept);
      if (kept.period != before) moved = true;
    }
    if (moved) await _recheck();
    return moved;
  }

  /// Each followed chat's date again; a follow whose date moved hears it,
  /// unless a settings change came during the look.
  Future<void> _recheck() async {
    for (final chatId in _follows.keys.toList()) {
      final DateTime? at;
      try {
        at = await of(chatId);
      } on Object catch (error) {
        _log('could not tell when chat $chatId\'s history expires: $error');
        continue;
      }
      if (_superseded) return;
      for (final follow in _follows[chatId]?.toList() ?? <_Follow>[]) {
        follow.moveTo(at);
      }
    }
  }

  /// Reads [kept]'s settings: their mark first, then the period, so a
  /// change in between reads again. One of its looks ([_looks]), so the
  /// period always goes with the mark it was read at.
  Future<void> _readSettings(_Kept kept) async {
    final path = kept.path;
    if (path == null) {
      kept.period = kept.rule.kept;
      return;
    }
    final mark = await _markOf(path);
    final period = await _periodIn(kept.rule, path);
    kept.mark = mark;
    kept.period = period;
  }

  /// The period the settings at [path] name, as [rule] reads them, or its
  /// default. Logs why it couldn't, never what the file holds.
  Future<Duration> _periodIn(HistoryRule rule, String path) async {
    final String text;
    try {
      text = await File(path).readAsString();
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode != 2) {
        _log('could not read $path: ${error.osError?.message}');
      }
      return rule.kept;
    }
    return rule.periodIn(text, path, _log);
  }

  /// What tells a change to the file at [path]: its size and modification
  /// time, or that it isn't there.
  static Future<String> _markOf(String path) async =>
      switch (await FileStat.stat(path)) {
        FileStat(type: FileSystemEntityType.notFound) => '-',
        final FileStat stat =>
          '${stat.size} ${stat.modified.microsecondsSinceEpoch}',
      };

  /// Whether [event] in the settings' folder touches the file at [path],
  /// written in place, replaced by a rename, or removed.
  static bool _named(FileSystemEvent event, String path) =>
      event.path == path ||
      (event is FileSystemMoveEvent && event.destination == path);
}

/// What an agent that deletes its transcripts keeps them for
/// (HistoryExpiry): its [rule], its settings file's [path], the [period]
/// last read and the [mark] it was read at.
final class _Kept {
  _Kept(this.rule, this.path) : period = rule.kept;

  final HistoryRule rule;
  final String? path;
  Duration period;
  String? mark;
  StreamSubscription<FileSystemEvent>? watch;
}

/// One chat's date, followed (HistoryExpiry.follow).
abstract interface class HistoryFollow {
  /// The date when the follow began.
  DateTime? get current;

  /// Each new date, as it moves.
  Stream<DateTime?> get moves;

  Future<void> close();
}

final class _Follow implements HistoryFollow {
  _Follow(this.chatId, this.current, this._onClose);

  final int chatId;
  final void Function(_Follow follow) _onClose;
  final _moves = StreamController<DateTime?>.broadcast(sync: true);

  @override
  DateTime? current;

  @override
  Stream<DateTime?> get moves => _moves.stream;

  void moveTo(DateTime? at) {
    if (at == current || _moves.isClosed) return;
    current = at;
    _moves.add(at);
  }

  @override
  Future<void> close() async {
    if (_moves.isClosed) return;
    _onClose(this);
    await _moves.close();
  }
}
