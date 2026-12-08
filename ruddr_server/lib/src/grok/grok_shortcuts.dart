import '../agents/left_out.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import 'grok_slash_commands.dart';

/// Grok's skills and commands (S318; shortcuts.md, Each agent lists its
/// own; probed on 2.0.9): `grok inspect --json`, run in the folder they're
/// for, which starts no session and spends no tokens, prints the
/// configuration it finds there as one JSON object over its lines, its
/// `skills` among it, each by its `name`, `description`, `source` and
/// whether you can run it as a command, `userInvocable`; the commands its
/// `commands/` folders hold are among them. A skill you can't run isn't
/// listed, as `/` runs none. Its built-in commands are its piece's, for its
/// version (GrokSlashCommands).
///
/// A folder Grok doesn't trust hides its project's skills, and `inspect`
/// takes no `--trust`: its talk runs with its folder trust off,
/// `GROK_FOLDER_TRUST=0`, for its process alone, as a chat's launch
/// trusts its folder (S318's answer), and writes nothing.
final class GrokShortcuts extends ShortcutPart {
  const GrokShortcuts();

  @override
  List<String> flagsFor(LeftOut leftOut) => const ['inspect', '--json'];

  @override
  Map<String, String> environmentFor(LeftOut leftOut) => const {
    'GROK_FOLDER_TRUST': '0',
  };

  @override
  Future<AgentLists> read(
    AccountTalk talk, {
    String? version,
    required TalkAgain again,
  }) async {
    final answer = await talk.printedObject();
    if (answer == null) {
      throw const AccountException('Grok\'s inspect answered no JSON');
    }
    final listed = switch (answer) {
      {'skills': final Object? skills} => objectsIn(skills),
      _ => throw const AccountException('Grok\'s inspect listed no skills'),
    };
    return (
      skills: eachOnce([
        for (final skill in listed)
          if (skill['userInvocable'] == true)
            if (textIn(skill['name']) case final name?)
              AgentShortcut(
                kind: ShortcutKind.skill,
                name: name,
                description: textIn(skill['description']) ?? '',
                source: sourceOf(skill['source']),
              ),
      ]),
      commands: GrokSlashCommands.of(version),
    );
  }

  /// Where a skill comes from, as its [source] says, by its `type`: yours
  /// (`user`), the folder's (`project`), Grok's own (`bundled`), as the
  /// probe's were; a plugin's (`plugin`), or synced from your workspace's
  /// skill store (`server`), as its guide names them.
  static ShortcutSource sourceOf(Object? source) => switch (source) {
    {'type': 'user'} => ShortcutSource.user,
    {'type': 'project'} => ShortcutSource.project,
    {'type': 'bundled'} => ShortcutSource.agent,
    {'type': 'plugin'} => ShortcutSource.plugin,
    {'type': 'server'} => ShortcutSource.synced,
    _ => ShortcutSource.unknown,
  };
}
