import 'dart:convert';
import 'dart:io';

import '../agents/outside_sessions.dart';

/// The transcript of Antigravity's conversation [id] under its [home],
/// `~/.gemini/antigravity-cli` (S259's probe): its steps,
/// `brain/<id>/.system_generated/logs/transcript_full.jsonl`.
String antigravityTranscriptOf(String home, String id) =>
    '$home/brain/$id/.system_generated/logs/transcript_full.jsonl';

/// Where Antigravity keeps its conversations (SPEC §8.5; S259), read from
/// its home, `~/.gemini/antigravity-cli`, never written: each one's steps
/// in its brain ([antigravityTranscriptOf]), and the folder each ran in in
/// its conversations' cache, `cache/conversation_metadata.json`. None it
/// ran outside the app is brought in yet. It keeps no record of a running
/// conversation.
final class AntigravitySessions extends SessionStore {
  AntigravitySessions(super.home, super.processes);

  @override
  Future<List<StoredTranscript>> transcriptsOf(String folder) async => const [];

  @override
  Future<List<StoredTranscript>> allTranscripts() async => const [];

  @override
  Future<File?> transcriptOf(String folder, String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    final file = File(antigravityTranscriptOf(home, session));
    return await file.exists() ? file : null;
  }

  /// The first folder its cache names it ran in, its `WorkspaceURIs`.
  @override
  Future<String?> folderOf(String session) async {
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) return null;
    final cache = File('$home/cache/conversation_metadata.json');
    try {
      final conversations = switch (jsonDecode(await cache.readAsString())) {
        {'conversations': final Map<String, Object?> conversations} =>
          conversations,
        _ => const <String, Object?>{},
      };
      if (conversations[session] case {
        'summary': {'WorkspaceURIs': [final String uri, ...]},
      }) {
        final folder = Uri.tryParse(uri);
        return folder != null && folder.scheme == 'file'
            ? folder.toFilePath()
            : null;
      }
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
    return null;
  }

  /// Its steps name no folder: each is its conversation's.
  @override
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  }) => (its: true, folder: null, consumed: false);

  @override
  bool get namesItsFolder => true;
}
