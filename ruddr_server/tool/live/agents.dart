// What a live run needs to know of each agent to drive it as the server
// does (S183): its cheapest model, what a pick picks and the commands
// Picks types for it, how a prompt names its shell tool, how it runs
// headless in a home of no login, how it asks you to run a command, and,
// for an agent whose run can't use the owner's home, the home it runs in.
// The suite's checks know none of this: they read the kit (test/contract).
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:ruddr_server/src/codex/codex_usage.dart';
import 'package:ruddr_server/src/cursor/cursor_hooks.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';

final class LiveAgent {
  const LiveAgent({
    required this.kind,
    required this.model,
    required this.picked,
    required this.typed,
    required this.shell,
    required this.refusedLogin,
    required this.modelsTalk,
    this.home,
    this.ownHome,
    this.launchEnv = _noExports,
    this.loggedOutEnv = _none,
    this.runFlags = const [],
    this.recordsTerminals = true,
    this.askingMode = 'default',
    this.askingFlags = const [],
    this.asksOutside = false,
    this.hookTerminals = false,
    this.recordsTrust = false,
  });

  /// The agent a kit named [name] records.
  static LiveAgent named(String name) => switch (name) {
    'claude' => claude,
    'codex' => codex,
    'cursor' => cursor,
    _ => throw ArgumentError.value(name, 'agent', 'no live run of it'),
  };

  static const claude = LiveAgent(
    kind: AgentKind.claude,
    model: 'claude-haiku-5-5',
    picked: 'claude-sonnet-5-5',
    typed: ['/compact', '/model claude-sonnet-5-5', '/effort medium'],
    shell: 'the Bash tool',
    refusedLogin: _claudeRefused,
    modelsTalk: [
      (
        message: {
          'type': 'control_request',
          'request_id': 'ruddr-1',
          'request': {'subtype': 'initialize'},
        },
        answer: 'ruddr-1',
      ),
    ],
    loggedOutEnv: _claudeLoggedOut,
    hookTerminals: true,
    recordsTrust: true,
  );

  static const codex = LiveAgent(
    kind: AgentKind.codex,
    model: 'gpt-6-luna',
    picked: 'gpt-6-luna',
    typed: ['/compact', '/model gpt-6-luna --reasoning=medium'],
    shell: 'your shell tool',
    refusedLogin: _codexRefused,
    modelsTalk: [
      (
        message: {
          'id': 1,
          'method': 'initialize',
          'params': {
            'clientInfo': {'name': 'ruddr', 'title': 'Ruddr', 'version': '1'},
          },
        },
        answer: 1,
      ),
      (message: {'method': 'initialized'}, answer: null),
      (message: {'id': 2, 'method': 'model/list', 'params': {}}, answer: 2),
    ],
    ownHome: codexHome,
    loggedOutEnv: _codexLoggedOut,
    askingMode: null,
    askingFlags: codexAsksYou,
    asksOutside: true,
  );

  /// Cursor (S187): its pick a relaunch, which types nothing
  /// (AgentProgram.picksByRelaunch); its models list none Ruddr reads yet;
  /// its run in a home of its own ([cursorHome]), as a probe's Cursor
  /// runs (AGENTS.md, hc), since every `--model` launch writes its
  /// default and a launch can update its CLI, which the run's own flag
  /// keeps from it; its CLI given to its launch, `hooks/cursor/launch.sh`;
  /// its terminals unrecorded, which no test plays yet.
  static const cursor = LiveAgent(
    kind: AgentKind.cursor,
    model: 'gpt-5.6-luna',
    picked: 'gpt-5.6-luna',
    typed: [],
    shell: 'your shell tool',
    refusedLogin: _cursorLoggedOut,
    modelsTalk: [],
    home: cursorHome,
    launchEnv: _cursorExports,
    loggedOutEnv: _cursorLoggedOutEnv,
    runFlags: ['--disable-auto-update'],
    recordsTerminals: false,
  );

  final AgentKind kind;

  /// Its cheapest model, which the run launches it on.
  final String model;

  /// What a pick picks, at effort `medium`: a model of its own where it
  /// has one, so the pick switches both.
  final String picked;

  /// The commands Picks types for the pick, in order: its compaction
  /// first, as its session had a turn; none for an agent whose pick is a
  /// relaunch.
  final List<String> typed;

  /// How a prompt names its shell tool.
  final String shell;

  /// How it runs once, headless, in [home], a scratch home of no login of
  /// its own, on [prompt], its CLI [cli], the run's resolved one.
  final Headless Function(String home, String prompt, String cli) refusedLogin;

  /// What the run tells its account's program for its models list, in
  /// order: each message, and for a request, the id its answer carries;
  /// none for an agent whose list Ruddr doesn't read.
  final List<({Map<String, Object?> message, Object? answer})> modelsTalk;

  /// The home it runs in, made in [scratch] from the owner's [owner], for
  /// an agent that can't run in the owner's own; null runs it there.
  final Future<String> Function(String scratch, String owner)? home;

  /// A home of the run's own for an agent that reads its home from a
  /// variable, made in [scratch] from the owner's [owner] with [cli], the
  /// run's resolved CLI: what every one of its processes in the run
  /// exports, its session's, its terminals' and its account's, so none
  /// writes the owner's (Codex's `CODEX_HOME`); null runs them in the
  /// owner's.
  final Future<Map<String, String>> Function(
    String scratch,
    String owner,
    String cli,
  )?
  ownHome;

  /// What its launches' login shells export besides the run's own, its CLI
  /// [cli] and its home [home]: for Cursor's launch, a script, its CLI's
  /// path, and where its config and its lines are in its home.
  final Map<String, String> Function(String cli, String home) launchEnv;

  /// What its account's reader's environment takes to read it in [home], a
  /// home of no login.
  final Map<String, String> Function(String home) loggedOutEnv;

  /// The flags the run's own launches of it add to the server's, which
  /// no recording holds: Cursor's that keeps a launch from updating the
  /// CLI it runs.
  final List<String> runFlags;

  /// Whether the run records its terminals under `script`, which the
  /// launch's scratch-core tests play: Claude's and Codex's.
  final bool recordsTerminals;

  /// The permission mode a session runs in to ask you to run a command
  /// (Claude's `default`, which asks for any); null for the server's own.
  final String? askingMode;

  /// What a session that asks you adds after the server's command line,
  /// which no recording of its launch holds: Codex's that names you its
  /// reviewer, as your config may name its auto-review, which decides
  /// before you ([codexAsksYou]).
  final List<String> askingFlags;

  /// Whether it asks you only for a command outside its folder, as Codex's
  /// sandbox runs one that stays in it; Claude asks for any.
  final bool asksOutside;

  /// Whether the run records a terminal for each way Allow? answers its
  /// hook, which the hook's scratch-core test plays, running the hook where
  /// it ran: an agent whose command line names its hooks, Claude's
  /// `--settings`. Codex reads its own from its home, which no player
  /// runs; its session records its hook's Allow?.
  final bool hookTerminals;

  /// Whether a launch in a folder it doesn't trust starts at a trust
  /// dialog of its own, which the run records, answered each way
  /// (tool/live/trust.dart): Claude's.
  final bool recordsTrust;

  String get name => kind.name;
}

Map<String, String> _none(String _) => const {};

Map<String, String> _noExports(String _, String _) => const {};

/// A headless run: its command line, its environment besides the run's
/// own, the files its home holds, where in its home it writes its
/// transcript, and whether it waits for a login once it wrote it, so the
/// run ends it then.
typedef Headless = ({
  List<String> argv,
  Map<String, String> env,
  Map<String, String> files,
  String transcripts,
  bool waitsForLogin,
});

Headless _claudeRefused(String home, String prompt, String cli) => (
  argv: [cli, '-p', '--model', 'haiku', prompt],
  env: {
    'CLAUDE_CONFIG_DIR': home,
    'ANTHROPIC_API_KEY': 'sk-ant-api03-madeup-${'0' * 80}',
  },
  files: const {},
  transcripts: '$home/projects',
  waitsForLogin: false,
);

Headless _codexRefused(String home, String prompt, String cli) => (
  argv: [cli, 'exec', '--skip-git-repo-check', '-m', 'gpt-6-luna', prompt],
  env: {'CODEX_HOME': home},
  files: {
    'auth.json':
        '{"auth_mode":"apikey","OPENAI_API_KEY":"sk-madeup-${'0' * 48}"}',
  },
  transcripts: '$home/sessions',
  waitsForLogin: false,
);

/// Cursor's logged-out start, as the server launches it in a home of no
/// login: its launch ends its turn on the login in its transcript, then
/// waits for one (`hooks/cursor/launch.sh`), which the run ends: no
/// prompt goes in.
Headless _cursorLoggedOut(String home, String prompt, String cli) => (
  argv: [
    '/bin/sh',
    '${Directory.current.path}/hooks/cursor/launch.sh',
    '--trust',
    '--model',
    'gpt-5.6-luna-low',
    ...LiveAgent.cursor.runFlags,
  ],
  env: {
    'HOME': home,
    'XDG_CONFIG_HOME': '$home/.config',
    'XDG_STATE_HOME': '$home/state',
    'RUDDR_CURSOR_CLI': cli,
  },
  files: const {},
  transcripts: '$home/state/ruddr/cursor',
  waitsForLogin: true,
);

Map<String, String> _claudeLoggedOut(String home) => {
  'CLAUDE_CONFIG_DIR': home,
};

Map<String, String> _codexLoggedOut(String home) => {'CODEX_HOME': home};

/// What makes Codex ask you, rather than its auto-review, which your config
/// may name and which decides before you (other-agents/p12 A): you as its
/// reviewer.
const codexAsksYou = ['-c', 'approvals_reviewer="user"'];

/// A home for a live run's Codex, made in [scratch] from [owner]'s (S189;
/// AGENTS.md, hc: a probe's Codex runs in a scratch `CODEX_HOME` with the
/// login linked): a copy of [owner]'s `~/.codex/config.toml`, a link to
/// their login beside it, and Ruddr's entries in its own `hooks.json`,
/// written and trusted as the installer writes and trusts them
/// ([installCodexHooks], [trustCodexHook]), through Codex's own app server
/// run by [cli], so its sessions run Ruddr's hooks and start with no review
/// of them. Nothing of the owner's is written: what Codex writes as it
/// runs, its sessions, history and logs, stays in the run's home. What its
/// processes export: `CODEX_HOME`.
Future<Map<String, String>> codexHome(
  String scratch,
  String owner,
  String cli,
) async {
  final home = await Directory('$scratch/codex-home').create(recursive: true);
  final config = File('$owner/.codex/config.toml');
  if (config.existsSync()) await config.copy('${home.path}/config.toml');
  await Link('${home.path}/auth.json').create('$owner/.codex/auth.json');
  const entries = [codexSessionStartEntry, codexPermissionEntry];
  await installCodexHooks(codexHome: home.path, entries: entries);
  final folder = await Directory('$scratch/codex-trust').create();
  final trusts = await talkWith(
    [cli, ...CodexAccount.readFlags],
    'Codex',
    (talk) async {
      await CodexAccount.initialize(talk);
      return [
        for (final entry in entries)
          await trustCodexHook(talk, entry: entry, cwd: folder.path),
      ];
    },
    folder: folder.path,
    wait: const Duration(minutes: 1),
    environment: {'CODEX_HOME': home.path},
  );
  if (trusts.contains(CodexHookTrust.notListed)) {
    throw StateError(
      'Codex lists no entry of Ruddr\'s in ${home.path}: $trusts',
    );
  }
  return {'CODEX_HOME': home.path};
}

Map<String, String> _cursorLoggedOutEnv(String home) => {
  'HOME': home,
  'XDG_CONFIG_HOME': '$home/.config',
};

Map<String, String> _cursorExports(String cli, String home) => {
  'RUDDR_CURSOR_CLI': cli,
  'XDG_CONFIG_HOME': '$home/.config',
  // Its lines there too, past the core's own folder, which goes as it stops.
  'XDG_STATE_HOME': '$home/.local/state',
};

/// A home for a live run's Cursor, made in [scratch] from [owner]'s
/// (AGENTS.md, hc: a probe's Cursor runs on a copy of its config, with
/// the owner's login linked): a copy of [owner]'s `~/.cursor/
/// cli-config.json` where Cursor reads it under XDG_CONFIG_HOME,
/// `.config/cursor/`, which the run's core sets to its own; a link to
/// their login beside it; and Ruddr's entries in its own
/// `~/.cursor/hooks.json` (other-agents/p11 A), so its prompt's and
/// stop's hooks run. Nothing of the owner's is written.
Future<String> cursorHome(String scratch, String owner) async {
  final home = await Directory('$scratch/cursor-home').create(recursive: true);
  final config = await Directory(
    '${home.path}/.config/cursor',
  ).create(recursive: true);
  final copied = await File(
    '$owner/.cursor/cli-config.json',
  ).copy('${config.path}/cli-config.json');
  // The `ls` of its first turn allowed, as yours may not be, and what its
  // allowlist doesn't hold asks, as Allow?'s turn's `touch` must: yours
  // may let a review of its own run it (S187's probe, `auto-review`).
  final settings = jsonDecode(await copied.readAsString()) as Map;
  final permissions = (settings['permissions'] ??= <String, Object?>{}) as Map;
  final allowed = (permissions['allow'] ??= <Object?>[]) as List;
  if (!allowed.contains('Shell(ls)')) allowed.add('Shell(ls)');
  allowed.removeWhere((each) => '$each'.startsWith('Shell(touch'));
  settings['approvalMode'] = 'allowlist';
  await copied.writeAsString(jsonEncode(settings));
  await Link(
    '${config.path}/auth.json',
  ).create('$owner/.config/cursor/auth.json');
  await installCursorEventHooks(cursorHome: '${home.path}/.cursor');
  return home.path;
}
