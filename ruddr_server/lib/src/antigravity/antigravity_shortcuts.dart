import '../agents/left_out.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../transcripts/adapter.dart' show stringOf;

/// Antigravity's skills and commands (S259, S389; shortcuts.md, Each agent
/// lists its own; S259's answer 3, A), each asked in the folder they're
/// for:
///
/// - its skills from its `/skills` command, run headless, `agy -p /skills
///   --output-format json`, which runs no turn and makes no conversation
///   (S259's probe): it answers one line, each skill by its name and
///   description, and whether it's agy's own;
/// - its commands from its ACP agent, `agy acp`, which sends
///   `available_commands_update` once asked for a new session, its own
///   commands by their names and descriptions, some of its skills among
///   them, which stay its skills; no prompt goes in. A new session is a
///   conversation in your history, so once its agent ended, agy's own
///   `conversations clean` removes it, whether or not its commands came
///   (S389's probe on agy 1.5.26: in 1.9 s, then 0.3 s). Its clean leaves
///   the conversation's folder in its brain, two empty folders, as it
///   leaves every conversation's it removes. An ACP that fails leaves its
///   skills listed, with none of its commands.
final class AntigravityShortcuts extends ShortcutPart {
  const AntigravityShortcuts();

  @override
  List<String> flagsFor(LeftOut leftOut) => const [
    '-p',
    '/skills',
    '--output-format',
    'json',
  ];

  /// Its ACP agent, which lists its commands.
  static const acpFlags = ['acp'];

  /// agy's own removal of its conversation [id], asking nothing.
  static List<String> cleanFlags(String id) => [
    'conversations',
    'clean',
    '--yes',
    id,
  ];

  @override
  Future<AgentLists> read(
    AccountTalk talk, {
    String? version,
    required TalkAgain again,
  }) async {
    final skills = await _skills(talk);
    final opened = <String>{};
    var listed = const <Map<String, Object?>>[];
    try {
      listed = await again(acpFlags, (acp) => _commands(acp, opened));
    } on AccountException {
      // Its ACP didn't list them: its skills, which its /skills answered,
      // come all the same, with none of its commands (S389 r2), as the
      // box's `$` list never waits on what its `/` list reads.
    } finally {
      for (final id in opened) {
        await again(cleanFlags(id), (clean) => clean.printedWhole());
      }
    }
    final named = {for (final skill in skills) skill.name};
    return (
      skills: skills,
      commands: eachOnce([
        for (final command in listed)
          if (textIn(command['name']) case final name?
              when !named.contains(name))
            AgentShortcut(
              kind: ShortcutKind.command,
              name: name,
              description: textIn(command['description']) ?? '',
              source: ShortcutSource.unknown,
            ),
      ]),
    );
  }

  /// Its skills, as its `/skills` answers [talk].
  static Future<List<AgentShortcut>> _skills(AccountTalk talk) async {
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
    return eachOnce([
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
    ]);
  }

  /// The commands its ACP agent lists as [acp] asks it for a new session,
  /// in its own folder, where its talk runs, so no path is in what's said;
  /// the session it opened added to [opened] as soon as its reply or its
  /// commands' update names it, whichever comes first, so a talk that ends
  /// between them, or before its list, leaves none behind.
  static Future<List<Map<String, Object?>>> _commands(
    AccountTalk acp,
    Set<String> opened,
  ) async {
    await acp.call('initialize', {
      'protocolVersion': 1,
      'clientCapabilities': {
        'fs': {'readTextFile': false, 'writeTextFile': false},
        'terminal': false,
      },
    });
    final update = acp.next((message) {
      switch (message) {
        case {
          'method': 'session/update',
          'params':
              {
                'update': {'sessionUpdate': 'available_commands_update'},
              } &&
              final Map params,
        }:
          if (textIn(params['sessionId']) case final id?) opened.add(id);
          return true;
        default:
          return false;
      }
    });
    final Map<String, Object?> session;
    try {
      session = await acp.call('session/new', {
        'cwd': '.',
        'mcpServers': <Object?>[],
      });
    } on Object {
      update.ignore();
      rethrow;
    }
    if (textIn(session['sessionId']) case final id?) opened.add(id);
    return switch (await update) {
      {
        'params': {
          'update': {'availableCommands': final Object? commands},
        },
      } =>
        objectsIn(commands),
      _ => const <Map<String, Object?>>[],
    };
  }
}
