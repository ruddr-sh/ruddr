import 'dart:convert';

import '../generated/protocol.dart';
import 'left_out.dart';

/// How a chat's agent starts in hc (SPEC §8): its argv, environment and
/// labels for `terminal.run`.
final class LaunchRecipe {
  const LaunchRecipe({
    required this.argv,
    required this.env,
    required this.labels,
  });

  /// The recipe for [kind] in chat [chatId], with the hook scripts in
  /// [hooksDirectory] (an absolute path), and Claude's plugin, which
  /// teaches the agents' CLI (§20), in its `plugin`, with, for the agent
  /// you talk to in a chat, its own and never a member's ([quiet]), the
  /// quiet skill's, in its `quiet` (quiet.md, Every chat's own agent runs
  /// quiet); its [model], [effort] and
  /// [permissionMode] (Claude's `--permission-mode`, Codex's approval
  /// policy), and the [session] it resumes (§8.5): a Claude session id or a
  /// Codex thread id, the [instructions] it gets as its own (§19), a role's
  /// body: Claude's appended system prompt, Codex's developer instructions,
  /// and the [token] its calls of the agents' CLI carry, in RUDDR_TOKEN
  /// (§20); Codex's [codexSkills], the skills' text (CodexSkills), go in its
  /// developer instructions after the role's body, as it has no plugins.
  /// What Claude's role leaves out ([leftOut], S121): its skills and tools
  /// in the hooks' settings, [hooksSettings] as read from their file,
  /// passed whole as one JSON in the file's place, as Claude takes one
  /// `--settings`; its connectors in its environment. Without
  /// [hooksSettings], the file goes as it is, leaving out the connectors
  /// alone. What Codex's leaves out (S124), before its resume: its skills,
  /// each off in one `-c skills.config=[…]`, which adds to what Codex's
  /// own config turns off; and its apps for the connectors, then its
  /// features, each a `-c features.<name>=false`. That is what Codex's
  /// `--disable` sets, but a name Codex doesn't know passes, where
  /// `--disable` refuses the launch, so a mistyped name in a role never
  /// stops its agents. A Codex resume passes its [cwd], the folder hc
  /// runs it in, as `-C` (S129): Codex resumes a session in the folder
  /// it recorded while that path is there, as a renamed project's old
  /// path is, a link to its new one.
  /// Its terminal is labelled with the recipe's [version] (§8.6), and with
  /// [cliVersion], the version of its program installed as it launches,
  /// when known (S147; [cliLabel]).
  ///
  /// On a subscription other than Main (S203; subscriptions.md), its
  /// [credential]: the subscription's id, on the terminal's
  /// [subscriptionLabel], and the file that holds its token, which the
  /// launch's login shell reads into its process's own environment and
  /// removes before the agent starts ([credentialShell]), so the token is
  /// never in its command line, nor in hc's records, which keep a
  /// terminal's whole environment as `terminal.run` gives it. With none,
  /// it runs on Main, the stored login, as before.
  ///
  /// Throws [ArgumentError] for an unknown kind, or a [credential] for a
  /// kind that takes none ([takesCredential]).
  ///
  /// A launch's first task isn't in argv: it is typed once the agent is
  /// ready (§8.3), since hc refuses every other send while a first turn
  /// from argv runs.
  factory LaunchRecipe.forAgent({
    required AgentKind kind,
    required int chatId,
    required String hooksDirectory,
    String? model,
    String? effort,
    String? permissionMode,
    String? session,
    String? cwd,
    String? instructions,
    String? token,
    bool quiet = false,
    String? codexSkills,
    LeftOut leftOut = const LeftOut(),
    Map<String, Object?>? hooksSettings,
    ({int subscription, String file})? credential,
    String? cliVersion,
  }) {
    final developer = [?instructions, ?codexSkills].join('\n\n');
    final claude = kind == AgentKind.claude;
    if (credential != null && !takesCredential(kind)) {
      throw ArgumentError.value(credential, 'credential', '$kind takes none');
    }
    final program = switch (kind) {
      AgentKind.claude => [
        'claude',
        '--settings',
        if (leftOut.changesSettings && hooksSettings != null)
          jsonEncode(leftOut.settingsWith(hooksSettings))
        else
          '$hooksDirectory/$settingsFile',
        '--plugin-dir',
        '$hooksDirectory/plugin',
        if (quiet) ...['--plugin-dir', '$hooksDirectory/quiet'],
        if (model != null) ...['--model', model],
        if (effort != null) ...['--effort', effort],
        if (permissionMode != null) ...['--permission-mode', permissionMode],
        if (instructions != null) ...['--append-system-prompt', instructions],
        if (session != null) ...['--resume', session],
      ],
      AgentKind.codex => [
        'codex',
        '--no-daemon',
        '-c',
        'check_for_update_on_startup=false',
        if (model != null) ...['-m', model],
        if (effort != null) ...['-c', 'model_reasoning_effort=$effort'],
        if (permissionMode != null) ...['-a', permissionMode],
        if (developer.isNotEmpty) ...[
          '-c',
          'developer_instructions=${tomlString(developer)}',
        ],
        if (leftOut.skills.isNotEmpty) ...[
          '-c',
          'skills.config=[${[for (final skill in leftOut.skills) '{name=${tomlString(skill)},enabled=false}'].join(',')}]',
        ],
        for (final feature in leftOut.codexFeatures) ...[
          '-c',
          'features.$feature=false',
        ],
        if (session != null) ...[
          if (cwd != null) ...['-C', cwd],
          'resume',
          session,
        ],
      ],
      AgentKind.unknown => throw ArgumentError.value(kind, 'kind'),
    };
    return LaunchRecipe(
      argv: switch (credential) {
        null => [...loginShell, ...program],
        (:final file, subscription: _) => [
          ...credentialShell,
          file,
          ...program,
        ],
      },
      env: {
        'RUDDR_AGENT': '1',
        'RUDDR_HOOKS': hooksDirectory,
        'RUDDR_TOKEN': ?token,
        if (claude) ...leftOut.env,
      },
      labels: {
        'app': 'ruddr',
        'ruddr.agent': kind.name,
        'ruddr.chat': '$chatId',
        versionLabel: '$version',
        if (credential case (:final subscription, file: _))
          subscriptionLabel: '$subscription',
        cliLabel: ?cliVersion,
      },
    );
  }

  /// Whether [kind]'s program takes its subscription's credential by
  /// process (S203; other-agents.md, part 11): Claude's, by
  /// `CLAUDE_CODE_OAUTH_TOKEN`. Codex's doesn't, for a personal plan:
  /// `CODEX_ACCESS_TOKEN` is Agent Identity's, and its ChatGPT login is one
  /// account in `auth.json`.
  static bool takesCredential(AgentKind kind) => kind == AgentKind.claude;

  /// The variable Claude takes a subscription's token from (S203): it
  /// outranks the stored login, and a bad one fails, never falling back to
  /// it. Its file descriptor's variable is no way: Claude reads it only in
  /// a self-hosted runner, so a launch given it runs on the stored login.
  static const credentialVariable = 'CLAUDE_CODE_OAUTH_TOKEN';

  /// The label of a terminal launched on a subscription other than Main
  /// (S203): its id. Main's have none.
  static const subscriptionLabel = 'ruddr.subscription';

  /// Through a login shell, as [loginShell], for a launch on another
  /// subscription (S203): `$0` names the file that holds its token, read
  /// into [credentialVariable] and removed, and `"$@"` is the agent's
  /// command. A file gone or empty ends it before the agent starts, with
  /// 78, so it never runs on the stored login in its subscription's place.
  /// `command` keeps an alias of your profile's, as an `rm -i`, from
  /// running in place of `cat` and `rm`.
  static const credentialShell = [
    '/bin/bash',
    '-lic',
    '$credentialVariable=\$(command cat -- "\$0") && '
        '[ -n "\$$credentialVariable" ] || exit 78; '
        'command rm -f -- "\$0"; export $credentialVariable; exec "\$@"',
  ];

  /// The label that carries the version of the agent's program installed
  /// as its terminal was launched (S147): what it runs until its
  /// transcript names its own, as a resumed agent writes nothing before
  /// its next turn, and Codex names its version only as its session
  /// starts (S147's probe).
  static const cliLabel = 'ruddr.cli';

  /// The hooks' settings every Claude launch loads, in the hooks' folder
  /// (§8.1): their hooks, allow rules and status line.
  static const settingsFile = 'claude-settings.json';

  /// The launch's version (SPEC §8.6): one more with each change that gives
  /// an agent something its launch didn't, a variable, a flag, a settings
  /// file, a hook or a skill. A live agent launched under an older one is
  /// relaunched under this one at its next idle moment. 1 is the token's
  /// (§20), 2 Claude's plugin with the CLI's skill, 3 the state's calls in
  /// that skill with their allow rule, the quiet skill for a chat's own
  /// agent (quiet.md), and the status line that records Claude's windows
  /// (§23), 4 the quiet skill's lone `·` (S53), 5 the pages' calls in the
  /// CLI's skill with their allow rule (S52), 6 a member's asks through
  /// its coordinator in that skill (S55), 7 detach in that skill (S67), 8
  /// a send to any chat by its number in that skill (S68), 9 a job left
  /// running in the owner's turn answering them in the quiet skill (S69),
  /// 10 the state written only where it changed, in one response, in that
  /// skill (S73), 11 the AskUserQuestion hook that opens decisions in the
  /// settings (S66), 12 a decision withdrawn and a page dropped in the
  /// CLI's skill (S83), 13 a check's Approve in that skill (S86), 14 an
  /// answer that ends in a choice as its decision, the turn ending with `·`
  /// alone, in the quiet skill and the CLI's (L108), 15 the units' calls,
  /// the coordinator's, a member's and a reviewer's, in the CLI's (S79),
  /// 16 a chat's threads, their tag and their calls, in the CLI's with
  /// their allow rule (S94), and 17 the state's own calls, `item`, `next`,
  /// `done`, `fact` and `flag`, and a unit's `--fix` and the item its units
  /// make, in the CLI's (S102), each of which changed Claude's launch alone
  /// ([latestFor]); 18 is Codex's, the members' rule for their `ruddr unit`
  /// verbs, which Codex reads only as it starts, with `--file` in the CLI's
  /// skill (S107); 19 is the coordinator's `findings` on a passed unit in
  /// the CLI's skill (S110), and 20 one screen's captures at the same state
  /// in every option, in that skill's capture paragraph (L131b), neither of
  /// which changes either kind's latest: no running agent needs them, as a
  /// failed land's line names that call when it's needed, and a capture's
  /// line names each option with none at a state as it comes; 21 is a
  /// review's calls, `ruddr review open` and its notes on lines answered
  /// with `ruddr note reply`, in the CLI's skill with their allow rule
  /// (S115), which changes Claude's launch: an agent asked for a review
  /// knows no call that opens one; 22 is Codex's again, the members' rule
  /// for their sends, `ruddr agent send` to any target, with its `--file`
  /// in the CLI's skill (L161); 23 the CLI's skill a core, what help can't
  /// say and each unit's calls, the rest in `ruddr --help` by group and
  /// command (S122), which changes Claude's launch; 24 the CLI's skill's
  /// ask to be woken once a unit's land ends or another agent rests,
  /// `ruddr wake land` and `ruddr wake rest`, in place of a held call or
  /// loop (S157), which changes Claude's launch: an agent that waits on
  /// either knows no call that wakes it, as no line names one; 25 an
  /// agent's own compaction, `ruddr agent compact` with its focus, in the
  /// CLI's skill, and its `--file` in the members' rule (S165), which
  /// changes both kinds' launches: an agent knows no call that compacts it,
  /// and Codex reads its rule only as it starts; 26 that own compaction
  /// out again, its line in the CLI's skill and its rule in the members'
  /// (S175; rollback/p1 A), which changes both kinds' launches, forward,
  /// never back to 24's: an agent launched under 25 drops the line and the
  /// rule, which a coordinator alone now has a use for; 27 the quiet
  /// skill's first rule, what they see in Ruddr beside the final message
  /// (L224; quiet.md, *Kept by Ruddr, not by an agent's memory*), which
  /// changes Claude's launch alone, as 4, 9 and 14 did; 28 pages on their
  /// chat (L227; pages.md, *Ruddr pages first*): the CLI's skill leads
  /// with them and says where they go, and the settings' hook on Artifact
  /// turns a session's first claude.ai publish back once, which changes
  /// Claude's launch alone, Codex taking the skill's lines by its taught
  /// copy, with no such tool to hook; 29 the kit's page (S208; pages.md,
  /// *The kit*): the CLI's skill starts HTML from it with `ruddr page
  /// new`, which changes Claude's launch alone, as 27 and 28 did.
  static const version = 29;

  /// The newest [version] that changed [kind]'s launch: an agent of [kind]
  /// launched under an older one is behind (§8.6). Codex's is 26, the
  /// members' rule without their compaction (S175), as 25 was with it
  /// (S165), 22 for their sends (L161) and 18 for their `ruddr unit` verbs
  /// (S107): 4 to 17, 21, 23 and 24 changed only Claude's plugins and
  /// settings, and Codex's taught copy of the skills follows their hash
  /// (S45) with no relaunch, as 27 to 29 do. Claude's is 29, the kit's
  /// page (S208), 28 pages on their chat and the Artifact hook (L227), 27
  /// the quiet skill's
  /// first rule (L224), 26 the CLI's skill without its
  /// own compaction (S175), as 25 was with it (S165), 24 its ask to be
  /// woken (S157), 23 the skill a core (S122) and 21 a review's
  /// calls (S115): 18's and 22's `--file` only add a
  /// way its here-documents already have, its settings allowing
  /// `ruddr agent` already, and 19's and 20's sentences come with the lines
  /// that need them (S110, L131b).
  static int latestFor(AgentKind kind) => switch (kind) {
    AgentKind.codex => 26,
    AgentKind.claude || AgentKind.unknown => 29,
  };

  /// The label that carries the version an agent was launched under.
  static const versionLabel = 'ruddr.launch';

  /// The labels Claude's status line puts on its terminal at once when its
  /// model or effort changes (S48; hooks/statusline.sh): its input's
  /// `model.id` and `effort.level`, none for a model that takes no effort.
  static const modelLabel = 'ruddr.model';
  static const effortLabel = 'ruddr.effort';

  /// The version a terminal with [labels] was launched under: its label's,
  /// else, from before the label, 1 when its launch gave it a token
  /// ([hasToken]: its chat keeps the token's hash), else 0.
  static int versionOf(Map<String, String> labels, {required bool hasToken}) =>
      int.tryParse(labels[versionLabel] ?? '') ?? (hasToken ? 1 : 0);

  /// The model, effort and permission mode a launch of [kind] passed in
  /// [argv], its command line as hc keeps it: Claude's `--model`,
  /// `--effort` and `--permission-mode`, Codex's `-m`,
  /// `-c model_reasoning_effort=` and `-a`; null for one it didn't pass.
  static ({String? model, String? effort, String? permissionMode}) choicesIn(
    AgentKind kind,
    List<String> argv,
  ) {
    String? model;
    String? effort;
    String? permissionMode;
    for (var i = 0; i + 1 < argv.length; i++) {
      final (flag, value) = (argv[i], argv[i + 1]);
      switch ((kind, flag)) {
        case (AgentKind.claude, '--model') || (AgentKind.codex, '-m'):
          model = value;
        case (AgentKind.claude, '--effort'):
          effort = value;
        case (AgentKind.codex, '-c')
            when value.startsWith('model_reasoning_effort='):
          effort = value.substring('model_reasoning_effort='.length);
        case (AgentKind.claude, '--permission-mode') || (AgentKind.codex, '-a'):
          permissionMode = value;
        default:
          continue;
      }
      i++;
    }
    return (model: model, effort: effort, permissionMode: permissionMode);
  }

  /// Through a login shell (D12): hc's PATH lacks `~/.local/bin`. `exec`
  /// makes the agent the terminal's program, and `"$0" "$@"` passes its
  /// arguments without quoting them again.
  static const loginShell = ['/bin/bash', '-lic', r'exec "$0" "$@"'];

  final List<String> argv;
  final Map<String, String> env;
  final Map<String, String> labels;
}

/// [text] as a TOML basic string, for a Codex `-c` value: Codex reads a
/// value as TOML, and only one that isn't TOML as the raw text, so a text
/// that looks like a number, a list or a quoted string would change.
String tomlString(String text) {
  final out = StringBuffer('"');
  for (final rune in text.runes) {
    switch (rune) {
      case 0x22:
        out.write(r'\"');
      case 0x5c:
        out.write(r'\\');
      case 0x09:
        out.write(r'\t');
      case 0x0a:
        out.write(r'\n');
      case 0x0d:
        out.write(r'\r');
      case < 0x20 || 0x7f:
        out.write('\\u${rune.toRadixString(16).padLeft(4, '0')}');
      default:
        out.writeCharCode(rune);
    }
  }
  out.write('"');
  return out.toString();
}
