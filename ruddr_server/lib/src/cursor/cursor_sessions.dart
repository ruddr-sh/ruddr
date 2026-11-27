import 'dart:convert';
import 'dart:io';

import '../agents/outside_sessions.dart';

/// The file a Cursor chat's transcript is, the lines its reader follows
/// its store into (S187; `hooks/cursor/launch.sh`): `ruddr/cursor/<id>.jsonl`
/// in the state folder of [environment], its `XDG_STATE_HOME`, else
/// `~/.local/state` of its `HOME`; null with neither.
String? cursorLinesOf(String id, Map<String, String> environment) {
  final state = switch (environment['XDG_STATE_HOME']) {
    final state? when state.isNotEmpty => state,
    _ => switch (environment['HOME']) {
      final home? when home.isNotEmpty => '$home/.local/state',
      _ => null,
    },
  };
  return state == null ? null : '$state/ruddr/cursor/$id.jsonl';
}

/// Where Cursor keeps its chats (SPEC §8.5; S187), read from its home,
/// `~/.cursor`, never written: each in `chats/<its folder's hash>/<id>/`,
/// its `meta.json` naming the folder it ran in. Its transcripts are the
/// files its launch's reader writes ([cursorLinesOf]), read from the
/// server's [environment]; the chats Cursor ran outside the app, which no
/// reader followed, have none, so none of them is brought in. It keeps no
/// record of a running session.
final class CursorSessions extends SessionStore {
  CursorSessions(
    super.home,
    super.processes, {
    Map<String, String>? environment,
  }) : _environment = environment ?? Platform.environment;

  final Map<String, String> _environment;

  @override
  Future<List<StoredTranscript>> transcriptsOf(String folder) async => const [];

  @override
  Future<List<StoredTranscript>> allTranscripts() async => const [];

  @override
  Future<File?> transcriptOf(String folder, String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    final path = cursorLinesOf(session, _environment);
    if (path == null) return null;
    final file = File(path);
    return await file.exists() ? file : null;
  }

  /// The folder its `meta.json` names, its `cwd`.
  @override
  Future<String?> folderOf(String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    final chats = Directory('$home/chats');
    if (!await chats.exists()) return null;
    await for (final hashed in chats.list(followLinks: false)) {
      if (hashed is! Directory) continue;
      final meta = File('${hashed.path}/$session/meta.json');
      if (!await meta.exists()) continue;
      try {
        final json = jsonDecode(await meta.readAsString());
        if (json is Map && json['cwd'] is String) return json['cwd'] as String;
      } on Object {
        return null;
      }
    }
    return null;
  }

  /// Its lines name no folder: each is its chat's.
  @override
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  }) => (its: true, folder: null, consumed: false);

  @override
  bool get namesItsFolder => true;
}
