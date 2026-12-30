import 'dart:convert';

import '../agents/agent_programs.dart' show agentPrograms;
import '../agents/agent_service.dart' show WithSession;
import '../chats/beside_chats.dart';
import '../generated/protocol.dart';
import '../timing/own_writes.dart';
import '../timing/timed_database.dart' show WriterTurns;
import 'launch_reads.dart';

/// Where the transcripts' scans are kept (S354; startup.md, *It keeps each
/// transcript's scan too*): one [KeptScan] a transcript, by its path.
abstract interface class ScanKeeps {
  /// The scan kept of the transcript at [path]; null for none.
  Future<KeptScan?> load(String path);

  /// Keeps [scans], each in place of its transcript's before, all at once.
  Future<void> keep(List<KeptScan> scans);

  /// How many are kept, by what read them ([KeptScan.reading]).
  Future<Map<String, int>> counts();
}

/// The transcripts' scans in the database, in `transcript_scan`.
final class DatabaseScanKeeps implements ScanKeeps {
  DatabaseScanKeeps(this.withSession);

  final WithSession withSession;

  @override
  Future<KeptScan?> load(String path) => withSession(
    (session) =>
        KeptScan.db.findFirstRow(session, where: (t) => t.path.equals(path)),
  );

  /// In one statement, whatever their number (S811; S354's map: its commit
  /// is what a keep costs, L589), each in place of its transcript's before.
  /// None of a chat that went, deleted, its scans gone with it (S101).
  @override
  Future<void> keep(List<KeptScan> scans) => withSession(
    (session) => BesideChats.write(
      session,
      scans,
      chat: KeptScan.t.chatId,
      inPlaceOf: KeptScan.t.path,
    ),
  );

  @override
  Future<Map<String, int>> counts() => withSession(
    (session) async => {
      for (final row in await session.db.unsafeQuery(
        'SELECT "reading", COUNT(*) FROM "transcript_scan" '
        'GROUP BY "reading" ORDER BY COUNT(*) DESC, "reading"',
      ))
        row[0] as String: row[1] as int,
    },
  );
}

/// Keeps each transcript's scan as it moves (S354; startup.md, *It keeps
/// each transcript's scan too*): a reader whose scan moved is kept once
/// [keepAfter] passed since the first move not kept yet, with every other
/// that moved meanwhile, each taken in one step ([BackgroundReader.kept])
/// and written together in one write, those that changed alone, once
/// nobody waits for the database ([OwnWrites]), and [keepWithin] at the
/// latest. A stop keeps every reader's now ([keepNow]), as its tail left it
/// too.
final class KeptScans implements ScanKeeper {
  KeptScans(
    this.keeps, {
    OwnWrites? writes,
    this.keepAfter = const Duration(seconds: 2),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {}) {
    _keeping = OwnWrite(
      writes ?? OwnWrites(WriterTurns()),
      _keep,
      after: keepAfter,
      within: keepWithin,
    );
  }

  final ScanKeeps keeps;

  /// How long a move waits before it's kept, so a busy transcript's lines
  /// are kept a few at a time.
  final Duration keepAfter;

  /// How long a move waits at most, however busy the database is: the lines
  /// a start after a crash reads again.
  static const keepWithin = Duration(seconds: 10);

  final void Function(String message) _log;

  /// Says once, as the server starts, how many of the scans kept are of a reading
  /// this version takes up, by what read them, and how many of one it reads whole
  /// again (S990): a whole read of a transcript a year old takes minutes, and
  /// what asks for it waits. One whose transcript changed since is read whole
  /// too, which its own read says.
  Future<void> tellKept() async {
    final Map<String, int> counts;
    try {
      counts = await keeps.counts();
    } on Object catch (error) {
      _log('could not count the scans kept: $error');
      return;
    }
    final now = {
      for (final program in agentPrograms)
        program.backgroundReaderOf('').reading,
    };
    String told({required bool on}) => [
      for (final MapEntry(key: reading, value: count) in counts.entries)
        if (now.contains(reading) == on) '$count by $reading',
    ].join(', ');
    final (taken, whole) = (told(on: true), told(on: false));
    _log(
      'scans kept by a reading this version takes up: '
      '${taken.isEmpty ? 'none' : taken}; '
      'by one it reads whole again: ${whole.isEmpty ? 'none' : whole}',
    );
  }

  /// The readers whose scans moved since they were last kept, by path.
  final _moved = <String, BackgroundReader>{};

  /// The newest reader of each transcript, while something else holds
  /// it: what a stop keeps, and a new reader of its transcript starts from.
  final _readers = <String, WeakReference<BackgroundReader>>{};

  /// Each transcript's scan as last kept, encoded but for when, so an
  /// unchanged one isn't written again, while a reader holds it.
  final _kept = <String, String>{};
  late final OwnWrite _keeping;

  /// The scan of the transcript at [path] as its newest reader holds it
  /// now, else as kept.
  @override
  Future<KeptScan?> keptAt(String path) async {
    if (_readers[path]?.target?.kept() case final held?) return held;
    return keeps.load(path);
  }

  @override
  void moved(BackgroundReader reader) {
    _readers[reader.path] = WeakReference(reader);
    _moved[reader.path] = reader;
    _keeping.owe();
  }

  @override
  void log(String message) => _log(message);

  /// Keeps every reader's scan now, as the server stops, and returns once
  /// they're kept.
  Future<void> keepNow() {
    for (final MapEntry(key: path, value: reader) in _readers.entries) {
      if (reader.target case final reader?) _moved[path] = reader;
    }
    _keeping.owe();
    return _keeping.now();
  }

  /// Keeps the scan of each reader that moved, taken now, in one step, those
  /// that changed since last kept alone.
  Future<void> _keep() async {
    final scans = <KeptScan>[];
    for (final reader in _moved.values.toList()) {
      final scan = reader.kept();
      if (scan == null) continue;
      final encoded = jsonEncode(
        scan.copyWith(at: DateTime.utc(0)).toJson(),
      );
      if (_kept[scan.path] == encoded) continue;
      _kept[scan.path] = encoded;
      scans.add(scan);
    }
    _moved.clear();
    // A transcript no reader holds any more is let go, what was last kept
    // of it too: a new reader of it keeps its scan again, changed or not.
    _readers.removeWhere((_, reader) => reader.target == null);
    _kept.removeWhere((path, _) => !_readers.containsKey(path));
    if (scans.isEmpty) return;
    try {
      await keeps.keep(scans);
    } on Object catch (error) {
      for (final scan in scans) {
        _kept.remove(scan.path);
      }
      _log('could not keep ${scans.length} transcripts\' scans: $error');
    }
  }
}
