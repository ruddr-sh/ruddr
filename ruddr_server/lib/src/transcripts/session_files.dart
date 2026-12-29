import '../agents/agent_programs.dart' show programOf;
import '../agents/outside_sessions.dart';
import '../generated/protocol.dart';
import 'packed_transcript.dart';

/// Which file a session's transcript is in now (S778; SPEC §9.1): the one
/// its agent named, while it's there, else the one its agent keeps that
/// session in, looked for by its id in the agent's own folders
/// ([OutsideSessions.fileOf]).
///
/// The two part where Claude keeps a session under another folder than the
/// one it runs in (2.1.358): one resumed from another folder goes on in the
/// file it had, while its SessionStart hook names one in the folder it runs
/// in, where none is; and one that enters a worktree takes its file along to
/// that folder's, with no word of it but its status line's.
///
/// One Ruddr writes itself, as Grok's (AgentProgram.mirror), is where Ruddr
/// puts it, a moment after its agent rests: none is looked for.
///
/// What it looked for, and what it found, is logged, once for each file
/// that isn't there.
final class SessionFiles {
  SessionFiles({
    required this.outside,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The agents' own folders of sessions; null for a machine with none,
  /// where nothing is found but what's there.
  final OutsideSessions? outside;
  final void Function(String message) _log;

  /// What was last said of each session: the file it was looked for at, and
  /// the one found, null for none.
  final _said = <String, (String, String?)>{};

  /// The file [kind]'s [session] is in, named at [told], packed away or not
  /// ([transcriptAt]); null while it's nowhere, as a new session's before its
  /// first message, which is no news ([awaited]). One [found] before, and
  /// there still, isn't looked for again.
  Future<String?> of(
    AgentKind kind,
    String session,
    String told, {
    String? found,
    bool awaited = false,
  }) async {
    if (programOf(kind)?.mirror != null) return told;
    if (await transcriptAt(told).exists()) {
      _said.remove(session);
      return told;
    }
    if (found != null && await transcriptAt(found).exists()) return found;
    final kept = await outside?.fileOf(kind, session, told: told);
    if (!awaited || kept != null) {
      if (_said[session] != (told, kept)) {
        _said[session] = (told, kept);
        _log(
          'session $session isn\'t at $told: '
          '${switch (kept) {
            null => 'none of ${kind.name}\'s folders holds it',
            _ => 'it\'s in $kept',
          }}',
        );
      }
    }
    return kept;
  }
}
