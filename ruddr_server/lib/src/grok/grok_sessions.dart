import 'dart:convert';
import 'dart:io';

import '../agents/outside_sessions.dart';
import 'grok_reader.dart';

/// The folder Grok keeps its sessions in under its [home], `~/.grok` or
/// `GROK_HOME` (S317's probe): `agent-host/sessions`.
String grokSessionsFolder(String home) => '$home/agent-host/sessions';

/// The folder Grok keeps session [id] in under its [home]
/// ([grokSessionsFolder]): its store, `session.sqlite`, its `usage.json`,
/// `meta.json` and the files it names itself by.
String grokSessionFolder(String home, String id) =>
    '${grokSessionsFolder(home)}/$id';

/// The record Grok keeps of session [id] under its [home]
/// ([grokSessionFolder]), its `meta.json`: its id, its title, its folders
/// and when it was last written, which Grok writes again at each turn
/// (S388's probe, grok 2.0.9).
String grokMetaOf(String home, String id) =>
    '${grokSessionFolder(home, id)}/meta.json';

/// Where Grok keeps its sessions (SPEC §8.5; S317), read from its home,
/// never written. Each session's record, its `meta.json`, names the
/// folders it was started in, its `workspacePaths`, the first its own,
/// and its title, Grok's: the folder and the title Bring in lists it by
/// (S388). Its store is Cursor's blob store, which the server reads
/// through Grok's own Node only (GrokMirror), and writes its chats'
/// transcripts itself, so a session's transcript, by which it's found and
/// dated, is its record, which names no message: its first message is
/// read from its store through the same reader ([linesOf]), when its
/// record names no title. A session Grok archived is left out, as Codex's
/// archived ones are.
///
/// A session runs while a Grok holds its lease open,
/// `agent-host/session-leases/<id>.lock` (S388's probe): the terminal
/// that opened it, until it quits, its own daemon refusing the session to
/// a second Grok meanwhile ("another Grok has it open"). It keeps no
/// record of whether a session is idle, so one that runs comes in once
/// it's closed there, never stopped.
final class GrokSessions extends SessionStore {
  GrokSessions(super.home, super.processes);

  /// The folder of Grok's session leases, one for each session a Grok has
  /// open.
  String get _leases => '$home/agent-host/session-leases';

  /// The processes that hold session [id], lowest first: those with its
  /// lease open ([holdersByLock]).
  @override
  List<int> holders(String id) => holdersByLock(_leases, id);

  @override
  Map<String, List<int>> held() => heldByLocks(_leases);

  @override
  Future<List<StoredTranscript>> transcriptsOf(String folder) =>
      allTranscripts();

  /// Each session's record, `meta.json`.
  @override
  Future<List<StoredTranscript>> allTranscripts() async {
    final sessions = Directory(grokSessionsFolder(home));
    if (!await sessions.exists()) return const [];
    return [
      await for (final entry in sessions.list(followLinks: false))
        if (entry is Directory)
          if (entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty)
              case final id when OutsideSessions.sessionIdPattern.hasMatch(id))
            if (File(grokMetaOf(home, id)) case final meta
                when await meta.exists())
              (id: id, file: meta),
    ];
  }

  @override
  Future<File?> transcriptOf(String folder, String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    final meta = File(grokMetaOf(home, session));
    return await meta.exists() ? meta : null;
  }

  /// The first folder its record names.
  @override
  Future<String?> folderOf(String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    return (await recordOf(File(grokMetaOf(home, session)), session))?.folder;
  }

  @override
  Future<Map<String, NamedSession>> named() => namedIn(home);

  /// Each session Grok keeps under its [home], by its id, as its record
  /// names it ([recordOf]): one with no record left out, and an archived
  /// one unless [archived], as the disk's walk counts its folder.
  static Future<Map<String, NamedSession>> namedIn(
    String home, {
    bool archived = false,
  }) async {
    final named = <String, NamedSession>{};
    final sessions = Directory(grokSessionsFolder(home));
    if (!await sessions.exists()) return named;
    await for (final entry in sessions.list(followLinks: false)) {
      if (entry is! Directory) continue;
      final id = entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty);
      if (!OutsideSessions.sessionIdPattern.hasMatch(id)) continue;
      if (await recordOf(File(grokMetaOf(home, id)), id, archived: archived)
          case final record?) {
        named[id] = record;
      }
    }
    return named;
  }

  /// Session [id]'s folder and title as its record, [meta], names them:
  /// the first of its `workspacePaths`, and its `title`, none before Grok
  /// titled it. Null for a record that isn't [id]'s, names no folder, is
  /// archived, unless [archived], or can't be read.
  static Future<NamedSession?> recordOf(
    File meta,
    String id, {
    bool archived = false,
  }) async {
    final Object? json;
    try {
      json = jsonDecode(await meta.readAsString());
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
    return switch (json) {
      {
        'sessionId': final String named,
        'workspacePaths': [final String folder, ...],
      }
          when named == id &&
              (archived || json['isArchived'] != true) &&
              folder.isNotEmpty =>
        (
          folder: folder,
          title: switch (json['title']) {
            final String title when title.trim().isNotEmpty => title.trim(),
            _ => null,
          },
        ),
      _ => null,
    };
  }

  /// Its store's lines, as the reader that follows Grok's chats gives
  /// them (GrokReader, on Grok's own Node; GrokMirror.readOnce): its
  /// record, [transcript], names no message (S388). None before its first
  /// turn, which makes its store, nor where Grok's Node or the reader's SDK
  /// isn't there, which this has fetched (GrokSdk), nor for a store the
  /// reader can't read.
  @override
  Stream<String> linesOf(String id, File transcript) async* {
    if (!File('${grokSessionFolder(home, id)}/session.sqlite').existsSync()) {
      return;
    }
    final node = GrokReader.nodeOf(home);
    if (node == null) return;
    final List<Map<String, Object?>> lines;
    try {
      lines = await GrokReader(
        node: node,
        sessions: grokSessionsFolder(home),
      ).read(id);
    } on GrokReaderException {
      return;
    } on ProcessException {
      return;
    }
    for (final line in lines) {
      yield jsonEncode(line);
    }
  }

  /// Its record names no folder in its lines: [named] does.
  @override
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  }) => (its: true, folder: null, consumed: false);

  @override
  bool get namesItsFolder => true;
}
