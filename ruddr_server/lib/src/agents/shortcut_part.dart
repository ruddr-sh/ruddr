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
/// message. Claude's is ClaudeShortcuts, Codex's CodexShortcuts, Cursor's
/// CursorShortcuts.
abstract base class ShortcutPart {
  const ShortcutPart();

  /// The flags after its program for a list's talk, for a chat whose role
  /// leaves out [leftOut]: no hook of yours or of Ruddr's runs for it
  /// (shortcuts/p1, the coordinator's ruling).
  List<String> flagsFor(LeftOut leftOut);

  /// What its talk's environment adds to the server's, for [leftOut], in
  /// [folder], a folder of the lists' own it may write in, as Cursor's
  /// copy of its config: written before each talk.
  Future<Map<String, String>> environmentFor(
    LeftOut leftOut,
    String folder,
  ) async => const {};

  /// Whether its talk says JSON-RPC 2.0 (AccountTalk), as ACP's does.
  bool get jsonRpc => false;

  /// Its lists, as it answers [talk], its program run in the folder they're
  /// for; the built-in commands its program doesn't list taken from
  /// [version], its CLI's, where its piece names them, as Codex's.
  ///
  /// Throws [AccountException] when a call fails.
  Future<AgentLists> read(AccountTalk talk, {String? version});
}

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
