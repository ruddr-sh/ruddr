import 'dart:io';

import '../agents/outside_sessions.dart';

/// The folder Grok keeps its sessions in under its [home], `~/.grok` or
/// `GROK_HOME` (S317's probe): `agent-host/sessions`.
String grokSessionsFolder(String home) => '$home/agent-host/sessions';

/// The folder Grok keeps session [id] in under its [home]
/// ([grokSessionsFolder]): its store, `session.sqlite`, its `usage.json`,
/// `meta.json` and the files it names itself by.
String grokSessionFolder(String home, String id) =>
    '${grokSessionsFolder(home)}/$id';

/// Where Grok keeps its sessions (SPEC §8.5; S317), read from its home,
/// never written. None it ran outside the app is brought in yet, and none
/// has a transcript of its own Ruddr reads (GrokMirror): the server writes
/// its chats' transcripts. It keeps no record of a running session that
/// names its process.
final class GrokSessions extends SessionStore {
  GrokSessions(super.home, super.processes);

  @override
  Future<List<StoredTranscript>> transcriptsOf(String folder) async => const [];

  @override
  Future<List<StoredTranscript>> allTranscripts() async => const [];

  @override
  Future<File?> transcriptOf(String folder, String session) async => null;

  @override
  Future<String?> folderOf(String session) async => null;

  /// Its export names no folder: each session is its own.
  @override
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  }) => (its: true, folder: null, consumed: false);

  @override
  bool get namesItsFolder => true;
}
