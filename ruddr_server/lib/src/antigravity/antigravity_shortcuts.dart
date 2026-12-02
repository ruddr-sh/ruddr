import '../agents/left_out.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../transcripts/adapter.dart' show stringOf;

/// Antigravity's skills (S259; shortcuts.md, Each agent lists its own;
/// S259's answer 3, A): its `/skills` command, run headless in the folder
/// they're for, `agy -p /skills --output-format json`, which runs no turn
/// and makes no conversation (S259's probe). It answers one line, each
/// skill by its name and description, and whether it's agy's own. It lists
/// no commands: those its terminal runs, typed whole, still go. Its ACP
/// agent, which lists both, makes an empty conversation in your history
/// for each list, so it isn't asked.
final class AntigravityShortcuts extends ShortcutPart {
  const AntigravityShortcuts();

  @override
  List<String> flagsFor(LeftOut leftOut) => const [
    '-p',
    '/skills',
    '--output-format',
    'json',
  ];

  @override
  Future<AgentLists> read(AccountTalk talk, {String? version}) async {
    final answer = await talk.next(
      (message) =>
          message.containsKey('command') || message.containsKey('status'),
    );
    if (answer['status'] case final String status when status != 'SUCCESS') {
      throw AccountException(
        stringOf(answer['error']) ?? 'its /skills ended $status',
      );
    }
    final listed = switch (answer['command']) {
      {'name': 'skills', 'data': {'skills': final Object? skills}} => objectsIn(
        skills,
      ),
      _ => const <Map<String, Object?>>[],
    };
    return (
      skills: eachOnce([
        for (final skill in listed)
          if (textIn(skill['name']) case final name?)
            AgentShortcut(
              kind: ShortcutKind.skill,
              name: name,
              description: textIn(skill['description']) ?? '',
              source: skill['builtin'] == true
                  ? ShortcutSource.agent
                  : ShortcutSource.unknown,
            ),
      ]),
      commands: const <AgentShortcut>[],
    );
  }
}
