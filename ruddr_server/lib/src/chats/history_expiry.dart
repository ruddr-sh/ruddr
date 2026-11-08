import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../transcripts/transcript_service.dart';

/// Claude's `cleanupPeriodDays` when `~/.claude/settings.json` doesn't set
/// it, or can't be read (SPEC §9.1).
const defaultCleanupPeriod = Duration(days: 30);

/// The longest period counted, in days, about 270 years. A longer one
/// would take a date past what [DateTime] holds, and the chat's notice
/// shows only 15 days before its date (§9.1), so a longer period counts as
/// this one.
const maxCleanupDays = 100000;

/// When Claude starts deleting each chat's history (SPEC §9.1): Claude Code
/// deletes a transcript at its first start after the file's last write plus
/// `cleanupPeriodDays`, read from `~/.claude/settings.json` under [home] at
/// start and whenever the file changes. The server only reads that file.
///
/// A Claude chat's date is the soonest over its transcripts still there; a
/// Codex chat has none, and neither has a chat whose transcripts are all
/// gone.
final class HistoryExpiry {
  HistoryExpiry({
    required this.transcripts,
    required this.chatOf,
    required this.home,
    this.recheckEvery = const Duration(seconds: 30),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final TranscriptService transcripts;

  /// This server's chat row [chatId], or null.
  final Chat? Function(int chatId) chatOf;

  /// The server's home, whose `.claude/settings.json` Claude reads; null
  /// when it has none, and the period is then the default.
  final String? home;

  /// How often a followed chat's transcripts are looked at again, for a
  /// write or a file Claude deleted, and the settings file, should a change
  /// to it go unseen.
  final Duration recheckEvery;

  final void Function(String message) _log;
  final _follows = <int, Set<_Follow>>{};
  var _period = defaultCleanupPeriod;
  String? _settingsMark;

  /// Counts the settings reads begun, so a later one wins.
  var _settingsReads = 0;
  StreamSubscription<FileSystemEvent>? _settingsWatch;
  Timer? _ticker;
  var _checking = false;
  var _closed = false;

  /// The settings file this reads: `$home/.claude/settings.json`.
  String? get settingsPath => switch (home) {
    null => null,
    final home when home.endsWith('/') => '$home.claude/settings.json',
    final home => '$home/.claude/settings.json',
  };

  /// Claude's cleanup period now.
  Duration get period => _period;

  /// Reads the settings and starts watching them.
  Future<void> start() async {
    await _readSettings();
    final path = settingsPath;
    if (path == null) return;
    final folder = Directory(File(path).parent.path);
    if (!folder.existsSync()) return;
    try {
      _settingsWatch = folder.watch().listen(
        (event) {
          if (_named(event, path)) unawaited(_settingsChanged());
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
    await _settingsWatch?.cancel();
    _ticker?.cancel();
    for (final follow in _follows.values.expand((set) => set).toList()) {
      await follow.close();
    }
    _follows.clear();
  }

  /// When Claude starts deleting [chatId]'s history now.
  Future<DateTime?> of(int chatId) async {
    final chat = chatOf(chatId);
    if (chat == null || chat.agentKind != AgentKind.claude) return null;
    DateTime? soonest;
    for (final transcript in await transcripts.transcriptsOf(chatId)) {
      final stat = await FileStat.stat(transcript.path);
      // Only a file is history: a folder or anything else at its path isn't.
      if (stat.type != FileSystemEntityType.file) continue;
      final at = stat.modified.toUtc().add(_period);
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
  Future<HistoryFollow> follow(int chatId) async {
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
  }

  Future<void> _tick() async {
    if (_checking) return;
    _checking = true;
    try {
      if (!await _checkSettings()) await _recheck();
    } finally {
      _checking = false;
    }
  }

  Future<void> _settingsChanged() async {
    final before = _period;
    await _readSettings();
    if (_period != before) await _recheck();
  }

  /// Reads the settings again when the file changed since they were last
  /// read; whether the period moved, and the followed chats with it.
  Future<bool> _checkSettings() async {
    final path = settingsPath;
    if (path == null || await _markOf(path) == _settingsMark) return false;
    final before = _period;
    await _readSettings();
    if (_period == before) return false;
    await _recheck();
    return true;
  }

  /// Each followed chat's date again; a follow whose date moved hears it.
  Future<void> _recheck() async {
    for (final chatId in _follows.keys.toList()) {
      final DateTime? at;
      try {
        at = await of(chatId);
      } on Object catch (error) {
        _log('could not tell when chat $chatId\'s history expires: $error');
        continue;
      }
      for (final follow in _follows[chatId]?.toList() ?? <_Follow>[]) {
        follow.moveTo(at);
      }
    }
  }

  /// Reads the settings: their mark first, then the period, so a change
  /// in between reads again. Reads can overlap (a watch event, a tick, a
  /// follow); only the newest one begun applies, and one that lands after
  /// it is dropped, so the period always goes with the mark it was read at.
  Future<void> _readSettings() async {
    final read = ++_settingsReads;
    final path = settingsPath;
    if (path == null) {
      _period = defaultCleanupPeriod;
      return;
    }
    final mark = await _markOf(path);
    final period = await _periodIn(path);
    if (read != _settingsReads) return;
    _settingsMark = mark;
    _period = period;
  }

  /// `cleanupPeriodDays` from the settings at [path], or the default. Logs
  /// why it couldn't, never what the file holds.
  Future<Duration> _periodIn(String path) async {
    final String text;
    try {
      text = await File(path).readAsString();
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode != 2) {
        _log('could not read $path: ${error.osError?.message}');
      }
      return defaultCleanupPeriod;
    }
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      _log('$path is not JSON; Claude keeps its transcripts 30 days');
      return defaultCleanupPeriod;
    }
    if (json is! Map || !json.containsKey('cleanupPeriodDays')) {
      return defaultCleanupPeriod;
    }
    final days = json['cleanupPeriodDays'];
    if (days is! num || days < 0) {
      _log(
        'cleanupPeriodDays in $path is not a number of days; '
        'Claude keeps its transcripts 30 days',
      );
      return defaultCleanupPeriod;
    }
    // Capped at maxCleanupDays: a longer period would take the date past
    // what DateTime holds, and from that far out no notice ever shows.
    return Duration(
      milliseconds:
          (days.clamp(0, maxCleanupDays) * Duration.millisecondsPerDay).round(),
    );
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
