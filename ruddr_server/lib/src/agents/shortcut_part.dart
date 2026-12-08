import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import 'left_out.dart';

/// An agent's skills and commands, as it answers when asked (S230;
/// shortcuts.md, Each agent lists its own): each once, by name, in the
/// order it gives them, the commands its terminal keeps still among them.
typedef AgentLists = ({
  List<AgentShortcut> skills,
  List<AgentShortcut> commands,
});

/// How an agent is asked for its skills and commands (S230; other-agents.md,
/// The contract, part 12; AgentProgram.shortcuts): headless, in the folder
/// they're for, with its chat's own launch flags, so what its role leaves
/// out stays out, never with Ruddr's own skills, and never sending a
/// message. Claude's is ClaudeShortcuts, Codex's CodexShortcuts,
/// Antigravity's AntigravityShortcuts.
abstract base class ShortcutPart {
  const ShortcutPart();

  /// The flags after its program for a list's talk, for a chat whose role
  /// leaves out [leftOut]: no hook of yours or of Ruddr's runs for it
  /// (shortcuts/p1, the coordinator's ruling).
  List<String> flagsFor(LeftOut leftOut);

  /// What its talk's environment adds to the server's, for [leftOut].
  Map<String, String> environmentFor(LeftOut leftOut) => const {};

  /// Its lists, as it answers [talk], its program run in the folder they're
  /// for; the built-in commands its program doesn't list taken from
  /// [version], its CLI's, where its piece names them, as Codex's. A part
  /// whose lists take more than one of its program's answers runs it
  /// [again], as Antigravity's (S389).
  ///
  /// Throws [AccountException] when a call fails.
  Future<AgentLists> read(
    AccountTalk talk, {
    String? version,
    required TalkAgain again,
  });
}

/// Runs a part's program once more for its lists (S389;
/// [ShortcutPart.read]): with [flags] after it, in the folder they're for,
/// with the talk's own environment and time to answer, for [body]
/// ([talkWith]); its program has ended once this returns.
///
/// Throws [AccountException] when it doesn't start, and as [body] throws
/// it.
typedef TalkAgain =
    Future<T> Function<T>(
      List<String> flags,
      Future<T> Function(AccountTalk talk) body,
    );

/// Each of [shortcuts] once, by name, the first kept.
List<AgentShortcut> eachOnce(Iterable<AgentShortcut> shortcuts) {
  final seen = <String>{};
  return [
    for (final shortcut in shortcuts)
      if (seen.add(shortcut.name)) shortcut,
  ];
}

/// [value] as a list of JSON objects: those of a list, any other left out.
List<Map<String, Object?>> objectsIn(Object? value) => [
  if (value is List)
    for (final each in value)
      if (each is Map<String, Object?>) each,
];

/// [value] as text when it is some; null otherwise.
String? textIn(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;
