import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:sqlite3/sqlite3.dart' show OpenMode, sqlite3;

import '../agents/outside_sessions.dart';

/// The transcript of Antigravity's conversation [id] under its [home],
/// `~/.gemini/antigravity-cli` (S259's probe): its steps,
/// `brain/<id>/.system_generated/logs/transcript_full.jsonl`.
String antigravityTranscriptOf(String home, String id) =>
    '$home/brain/$id/.system_generated/logs/transcript_full.jsonl';

/// The summaries Antigravity keeps of its conversations under its [home]
/// (S388's probe, agy 1.5.26): `conversation_summaries.db`, one row of
/// its `conversation_summaries` for each, written as the conversation
/// runs, which names the folders it was started in, its
/// `workspace_uris`.
String antigravitySummariesOf(String home) => '$home/conversation_summaries.db';

/// Where Antigravity keeps its conversations (SPEC §8.5; S259), read from
/// its home, `~/.gemini/antigravity-cli`, never written: each one's steps
/// in its brain ([antigravityTranscriptOf]), and the folder each was
/// started in in its summaries ([antigravitySummariesOf]), the first of
/// its `workspace_uris`, the folder Bring in lists it by (S388), its
/// title its own (AntigravityTitles). Its cache of them,
/// `cache/conversation_metadata.json`, is written only at a later launch
/// of agy's, so a conversation of its last run isn't there yet (S388's
/// probe): the summaries are read instead, as any SQLite reader reads a
/// database another writes, its index beside it, `-shm`, made by SQLite
/// when it isn't there.
///
/// A conversation runs while an agy holds its presence lock,
/// `presence/<id>.lock` (S388's probe): the one that opened it, until it
/// quits, another agy opening it meanwhile warned it's "already open in
/// another CLI instance". It keeps no record of whether a conversation is
/// idle, so one that runs comes in once it's closed there, never stopped.
final class AntigravitySessions extends SessionStore {
  AntigravitySessions(super.home, super.processes);

  /// The folder of its presence locks, one for each conversation an agy
  /// has open.
  String get _presence => '$home/presence';

  /// The processes that hold conversation [id], lowest first: those with
  /// its presence lock open ([holdersByLock]).
  @override
  List<int> holders(String id) => holdersByLock(_presence, id);

  @override
  Map<String, List<int>> held() => heldByLocks(_presence);

  @override
  Future<List<StoredTranscript>> transcriptsOf(String folder) =>
      allTranscripts();

  /// Each conversation's steps in its brain.
  @override
  Future<List<StoredTranscript>> allTranscripts() async {
    final brain = Directory('$home/brain');
    if (!await brain.exists()) return const [];
    return [
      await for (final entry in brain.list(followLinks: false))
        if (entry is Directory)
          if (entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty)
              case final id when OutsideSessions.sessionIdPattern.hasMatch(id))
            if (File(antigravityTranscriptOf(home, id)) case final steps
                when await steps.exists())
              (id: id, file: steps),
    ];
  }

  @override
  Future<File?> transcriptOf(String folder, String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    final file = File(antigravityTranscriptOf(home, session));
    return await file.exists() ? file : null;
  }

  /// Its brain's, the one place it's kept.
  @override
  Future<File?> fileOf(String session, {required String told}) =>
      transcriptOf('', session);

  /// The first folder its summary names it was started in.
  @override
  Future<String?> folderOf(String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    return (await namedIn(home, only: session))[session]?.folder;
  }

  @override
  Future<Map<String, NamedSession>> named() => namedIn(home);

  /// Each conversation Antigravity's summaries under its [home] name, by
  /// its id, with the first folder its `workspace_uris` names, a `file:`
  /// one; [only] that one when given. Its title is its own file's
  /// (AntigravityTitles), so none is named here. None for summaries
  /// that aren't there or can't be read, as before agy's first run; a
  /// conversation that names no folder is left out. Read on an isolate
  /// of its own, as SQLite's calls block.
  static Future<Map<String, NamedSession>> namedIn(
    String home, {
    String? only,
  }) async {
    final path = antigravitySummariesOf(home);
    if (!await File(path).exists()) return const {};
    final rows = await Isolate.run(() => _summariesIn(path, only));
    return {
      for (final (id, uris) in rows)
        if (OutsideSessions.sessionIdPattern.hasMatch(id))
          if (_firstFolder(uris) case final folder?)
            id: (folder: folder, title: null),
    };
  }

  /// Each row of the summaries at [path], [only]'s alone when given: its
  /// conversation's id and its `workspace_uris`. None when they can't be
  /// read.
  static List<(String, String)> _summariesIn(String path, String? only) {
    try {
      final db = sqlite3.open(path, mode: OpenMode.readOnly);
      try {
        db.execute('PRAGMA busy_timeout = 1000');
        return [
          for (final row in db.select(
            'SELECT conversation_id, workspace_uris FROM '
            'conversation_summaries'
            '${only == null ? '' : ' WHERE conversation_id = ?'}',
            [?only],
          ))
            if ((row['conversation_id'], row['workspace_uris']) case (
              final String id,
              final String uris,
            ))
              (id, uris),
        ];
      } finally {
        db.close();
      }
    } on Object {
      return const [];
    }
  }

  /// The first folder [uris], a summary's `workspace_uris`, names: a JSON
  /// list of URIs, its first a `file:` one of this machine, with no host
  /// or `localhost`; null for none, as for one of another host's,
  /// `file://remotehost/work`, which names no path here.
  static String? _firstFolder(String uris) {
    final Object? json;
    try {
      json = jsonDecode(uris);
    } on FormatException {
      return null;
    }
    if (json case [final String first, ...]) {
      final folder = Uri.tryParse(first);
      if (folder != null &&
          folder.scheme == 'file' &&
          (folder.host.isEmpty || folder.host == 'localhost')) {
        final path = folder.replace(host: '').toFilePath();
        return path.isEmpty ? null : path;
      }
    }
    return null;
  }

  /// Its steps name no folder: its summary does ([named]).
  @override
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  }) => (its: true, folder: null, consumed: false);

  @override
  bool get namesItsFolder => true;
}
