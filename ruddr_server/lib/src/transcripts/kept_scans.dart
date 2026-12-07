import 'dart:async';
import 'dart:convert';

import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import 'launch_reads.dart';

/// Where the transcripts' scans are kept (S354; startup.md, *It keeps each
/// transcript's scan too*): one [KeptScan] a transcript, by its path.
abstract interface class ScanKeeps {
  /// The scan kept of the transcript at [path]; null for none.
  Future<KeptScan?> load(String path);

  /// Keeps [scans], each in place of its transcript's before, all at once.
  Future<void> keep(List<KeptScan> scans);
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

  /// In one transaction, whose commit is what a keep costs (S354's map:
  /// 10 to 22 ms whatever its size): none of a chat that went, deleted,
  /// whose row stays as its id's alone (S101), its scans gone with it.
  @override
  Future<void> keep(List<KeptScan> scans) => withSession(
    (session) => session.db.transaction((transaction) async {
      final asked = <int>{for (final scan in scans) scan.chatId};
      final chats = <int?>{
        for (final chat in await Chat.db.find(
          session,
          where: (t) => t.id.inSet(asked) & t.deletedAt.equals(null),
          transaction: transaction,
        ))
          chat.id,
      };
      for (final scan in scans) {
        if (!chats.contains(scan.chatId)) continue;
        final kept = await KeptScan.db.findFirstRow(
          session,
          where: (t) => t.path.equals(scan.path),
          transaction: transaction,
        );
        if (kept == null) {
          await KeptScan.db.insertRow(
            session,
            scan.copyWith(id: null),
            transaction: transaction,
          );
        } else {
          await KeptScan.db.updateRow(
            session,
            scan.copyWith(id: kept.id),
            transaction: transaction,
          );
        }
      }
    }),
  );
}

/// Keeps each transcript's scan as it moves (S354; startup.md, *It keeps
/// each transcript's scan too*): a reader whose scan moved is kept once
/// [keepAfter] passed since the first move not kept yet, with every other
/// that moved meanwhile, each taken in one step ([BackgroundReader.kept])
/// and written together in one transaction, those that changed alone. A
/// stop keeps every reader's now ([keepNow]), as its tail left it too.
final class KeptScans implements ScanKeeper {
  KeptScans(
    this.keeps, {
    this.keepAfter = const Duration(seconds: 2),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final ScanKeeps keeps;

  /// How long a move waits before it's kept, so a busy transcript's lines
  /// are kept a few at a time.
  final Duration keepAfter;

  final void Function(String message) _log;

  /// The readers whose scans moved since they were last kept, by path.
  final _moved = <String, BackgroundReader>{};

  /// The newest reader of each transcript, while something else holds
  /// it: what a stop keeps, and a new reader of its transcript starts from.
  final _readers = <String, WeakReference<BackgroundReader>>{};

  /// Each transcript's scan as last kept, encoded but for when, so an
  /// unchanged one isn't written again, while a reader holds it.
  final _kept = <String, String>{};
  Timer? _waiting;
  var _keeps = Future<void>.value();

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
    _waiting ??= Timer(keepAfter, () {
      _waiting = null;
      _keep(_moved.values);
    });
  }

  @override
  void log(String message) => _log(message);

  /// Keeps every reader's scan now, as the server stops, and returns once
  /// they're kept.
  Future<void> keepNow() async {
    _waiting?.cancel();
    _waiting = null;
    _keep({
      ..._moved.values,
      for (final reader in _readers.values) ?reader.target,
    });
    await _keeps;
  }

  /// Keeps [readers]' scans, each taken now, in one step, those that
  /// changed since last kept alone.
  void _keep(Iterable<BackgroundReader> readers) {
    final scans = <KeptScan>[];
    for (final reader in readers.toList()) {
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
    _keeps = _keeps.then((_) async {
      try {
        await keeps.keep(scans);
      } on Object catch (error) {
        for (final scan in scans) {
          _kept.remove(scan.path);
        }
        _log('could not keep ${scans.length} transcripts\' scans: $error');
      }
    });
  }
}
