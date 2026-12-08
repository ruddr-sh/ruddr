import '../agents/left_out.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import 'codex_slash_commands.dart';
import 'codex_left_out.dart';
import 'codex_usage.dart';

/// Codex's skills and commands (S230; shortcuts.md, Each agent lists its
/// own; probed on 0.169): its app server, which starts no thread, answers
/// `skills/list` with the skills of the folder it runs in, each with where
/// it comes from and whether it's on, what the chat's role leaves out off
/// as its launch's `-c` flags turn it off (CodexLeftOut); a skill that's
/// off isn't listed. No call lists its built-in commands, which live in
/// its TUI: its piece names them, for its version (CodexSlashCommands).
final class CodexShortcuts extends ShortcutPart {
  const CodexShortcuts();

  @override
  List<String> flagsFor(LeftOut leftOut) => [
    'app-server',
    '-c',
    'check_for_update_on_startup=false',
    ...leftOut.codexFlags,
  ];

  @override
  Future<AgentLists> read(
    AccountTalk talk, {
    String? version,
    required TalkAgain again,
  }) async {
    await CodexAccount.initialize(talk);
    // No folder named: its own, where the talk runs.
    final listed = await talk.call('skills/list', {});
    final skills = [
      for (final entry in objectsIn(listed['data']))
        for (final skill in objectsIn(entry['skills']))
          if (skill['enabled'] != false)
            if (textIn(skill['name']) case final name?)
              AgentShortcut(
                kind: ShortcutKind.skill,
                name: name,
                description:
                    textIn(skill['shortDescription']) ??
                    textIn(skill['description']) ??
                    '',
                source: switch ((skill['pluginId'], skill['scope'])) {
                  (final String _, _) => ShortcutSource.plugin,
                  (_, 'user') => ShortcutSource.user,
                  (_, 'repo') => ShortcutSource.project,
                  (_, 'system') => ShortcutSource.agent,
                  (_, 'admin') => ShortcutSource.admin,
                  _ => ShortcutSource.unknown,
                },
                plugin: switch (skill['pluginId']) {
                  final String id => id.split('@').first,
                  _ => null,
                },
              ),
    ];
    return (skills: eachOnce(skills), commands: CodexSlashCommands.of(version));
  }
}
