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
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';

final class LiveAgent {
  const LiveAgent({
    required this.kind,
    required this.model,
    required this.picked,
    required this.typed,
    required this.shell,
    required this.refusedLogin,
    this.ownHome,
    this.loggedOutEnv = _none,
    this.recordsTerminals = true,
    this.askingMode = 'default',
    this.askingFlags = const [],
    this.asksOutside = false,
    this.hookTerminals = false,
    this.recordsTrust = false,
    this.ownCli,
    this.talkHome,
    this.launchKeeps,
    this.updaterOff = const {},
    this.dialogMode,
    this.asking = 'touch notes.txt',
    this.history,
    this.stopsSooner = const {},
  });

  /// The agent a kit named [name] records.
  static LiveAgent named(String name) => switch (name) {
    'claude' => claude,
    'codex' => codex,
    'antigravity' => antigravity,
    'grok' => grok,
    _ => throw ArgumentError.value(name, 'agent', 'no live run of it'),
  };

  static const claude = LiveAgent(
    kind: AgentKind.claude,
    model: 'claude-haiku-5-5',
    picked: 'claude-sonnet-5-5',
    typed: ['/compact', '/model claude-sonnet-5-5', '/effort medium'],
    shell: 'the Bash tool',
    refusedLogin: _claudeRefused,
    loggedOutEnv: _claudeLoggedOut,
    hookTerminals: true,
    recordsTrust: true,
    stopsSooner: {'CLAUDE_CODE_MAX_RETRIES': '10'},
  );

  static const codex = LiveAgent(
    kind: AgentKind.codex,
    model: 'gpt-6-luna',
    picked: 'gpt-6-luna',
    typed: ['/compact', '/model gpt-6-luna --reasoning=medium'],
    shell: 'your shell tool',
    refusedLogin: _codexRefused,
    ownHome: codexHome,
    loggedOutEnv: _codexLoggedOut,
    askingMode: null,
    askingFlags: codexAsksYou,
    asksOutside: true,
  );

  /// Antigravity (S259): its pick a relaunch, which types nothing
  /// (AgentProgram.picksByRelaunch);
  /// its run in a home of its own ([antigravityHome]), whose folder it
  /// trusts and whose update it checked just now, and on a copy of its CLI
  /// ([antigravityCli]), which its updater may replace, never yours (S259's
  /// answer, Q3 A); its terminals unrecorded, which no test plays.
  static const antigravity = LiveAgent(
    kind: AgentKind.antigravity,
    model: 'gemini-4-hydrogen',
    picked: 'gemini-4-hydrogen',
    typed: [],
    shell: 'your shell tool',
    refusedLogin: _antigravityLoggedOut,
    ownHome: antigravityHome,
    loggedOutEnv: _antigravityLoggedOutEnv,
    recordsTerminals: false,
    ownCli: antigravityCli,
    talkHome: antigravityIn,
    launchKeeps: (
      file: '.gemini/antigravity-cli/settings.json',
      key: 'trustedWorkspaces',
    ),
  );

  /// Grok (S317): on Grok 4.7, as the plan of its login includes no GPT-6
  /// Luna now (S505's run: "GPT-6 Luna is not included in your weekly
  /// usage"); its pick one command of its own, typed, of the model at a
  /// context, as its list names each model of more than one, its 500k, so
  /// the pick changes both its context and its effort (S499); its run in a
  /// home of its own ([grokHome]), whose update it checked just now, on a
  /// copy of its CLI ([grokCli]), which its updater may replace, never
  /// yours, with its updater off (AGENTS.md, hc); its transcript the one
  /// the server writes as it follows its session's store, with what its
  /// session's files tell at each rest (TranscriptMirrors), which the run
  /// writes as the server does, its store kept at each phase's end
  /// ([history]); its Allow? its own dialog,
  /// in its `default` mode, where a command that writes a file asks, as
  /// `touch` doesn't (S317's probe); its account read in a home of the
  /// run's, logged out in one of no login ([_grokLoggedOutEnv]), and its
  /// refused login its launch in such a home, on its sign-in, as the server
  /// writes its transcript (S318; tool/live/stops.dart); its terminals
  /// unrecorded, which no test plays.
  static const grok = LiveAgent(
    kind: AgentKind.grok,
    model: 'grok-4.7',
    picked: 'grok-4.7[context=500k]',
    typed: ['/compact', '/model grok-4.7[context=500k,fast=false] medium'],
    shell: 'your shell tool',
    refusedLogin: _grokLogin,
    ownHome: grokHome,
    loggedOutEnv: _grokLoggedOutEnv,
    recordsTerminals: false,
    ownCli: grokCli,
    talkHome: grokIn,
    updaterOff: grokUpdaterOff,
    dialogMode: 'default',
    asking: 'printf probe > notes.txt',
    history: grokSessionFolder,
  );

  final AgentKind kind;

  /// Its cheapest model its login's plan includes, which the run launches
  /// it on.
  final String model;

  /// What a pick picks, at effort `medium`, as the agent's models list
  /// names it: a model of its own where it has one, so the pick switches
  /// both.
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

  /// What its account's reader's environment takes to read it in [home], a
  /// home of no login, which it readies as every home of the run's is, as
  /// Antigravity's update checked just now.
  final Map<String, String> Function(String home) loggedOutEnv;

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

  /// The settings file in its home, by its path there, and its key, that
  /// its launch leaves as they were, for an agent whose launch passes
  /// settings for its session alone: Antigravity's `trustedWorkspaces`,
  /// which its `--settings` sets to its folder and agy never saves (L314).
  /// The key alone, as agy rewrites the rest of the file as it starts: it
  /// drops the run's own `toolPermission` (L314's probe). The run fails
  /// when its launch changed the key; null checks none.
  final ({String file, String key})? launchKeeps;

  /// Whether a launch in a folder it doesn't trust starts at a trust
  /// dialog of its own, which the run records, answered each way
  /// (tool/live/trust.dart): Claude's.
  final bool recordsTrust;

  /// A copy in [scratch] of [cli], the run's resolved CLI, which the run
  /// launches in its place, for an agent whose launches may replace the
  /// CLI they run from: Antigravity's updater (S259's answer, Q3 A); null
  /// runs the one resolved.
  final Future<String> Function(String scratch, String cli)? ownCli;

  /// Makes [home], a scratch home for its headless talk, its lists' and
  /// its version's, logged in as [owner]'s is, for an agent whose talk
  /// needs its login and finds it under its home alone, as Antigravity's
  /// `/skills` does, or whose update must be checked just now, as its
  /// version's must (Kit.updatesItself); null for one that needs none.
  final Future<void> Function(String home, String owner)? talkHome;

  /// What every run of its CLI exports so its updater stays off, its
  /// version's read too: Grok's (AGENTS.md, hc); none for one whose copy
  /// keeps it off itself.
  final Map<String, String> updaterOff;

  /// The permission mode its Allow?'s session runs in, for an agent whose
  /// Allow? is its own dialog, where its own mode may ask nothing: Grok's
  /// `default`; null for the one its launch gives it.
  final String? dialogMode;

  /// The command its Allow?'s turn asks it to run, on `notes.txt`, which
  /// its mode asks you about: `touch notes.txt`, but for Grok's, whose
  /// `default` mode runs `touch` unasked.
  final String asking;

  /// The folder its store of session [session] is in under [home], its
  /// own folder, for an agent whose transcript the server writes as it
  /// follows that store (AgentProgram.mirror), as Grok's: the run keeps it
  /// at each phase's end, its kit's `history/`; null for another.
  final String Function(String home, String session)? history;

  /// What its lost connection's session exports so it stops its turn within
  /// minutes (tool/live/stops.dart): Claude's tries, 10, as 2.1.358 made 22
  /// over 61 minutes with none named (S710); none for one that does by
  /// itself.
  final Map<String, String> stopsSooner;

  String get name => kind.name;
}

Map<String, String> _none(String _) => const {};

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

/// Antigravity's headless start in a home of no login: it prints a login
/// link and waits for the login, writing no conversation (S259's probe).
Headless _antigravityLoggedOut(String home, String prompt, String cli) => (
  argv: [cli, '--model', 'gemini-4-hydrogen-low', '-p', prompt],
  env: {'HOME': home},
  files: const {},
  transcripts: '$home/.gemini/antigravity-cli/brain',
  waitsForLogin: true,
);

/// Antigravity's account read in [home], a home of no login, whose update
/// it checked just now ([antigravityChecked]), as every agy the run starts
/// runs (AGENTS.md, hc): its read of a logged-out account too.
Map<String, String> _antigravityLoggedOutEnv(String home) {
  antigravityChecked(home);
  return {'HOME': home};
}

/// Marks Antigravity's update checked just now in [home]: its
/// `last_check.timestamp`, written fresh, so no agy started there updates
/// its CLI for 15 minutes (S259's probe). Every home a live run makes for
/// it holds one ([antigravityIn], [_antigravityLoggedOutEnv]).
void antigravityChecked(String home) =>
    File(
        '$home/.gemini/antigravity-cli/last_check.timestamp',
      )
      ..createSync(recursive: true)
      ..writeAsStringSync('');

/// Antigravity's folder in [home], a scratch home of the run's, made from
/// [owner]'s (AGENTS.md, hc: a probe's agent runs on a copy of its
/// settings, with the owner's login linked): a copy of [owner]'s
/// `settings.json` that trusts the system's temporary folder, where each
/// scratch core's work folder is, so no trust dialog asks, and runs in its
/// Default mode, so a command asks, `ls` aside; its onboarding,
/// done, as the owner's is, so none asks either; a link to their login;
/// and its update checked just now, so no launch of the run updates its
/// CLI for 15 minutes (S259's probe). Nothing of the owner's is written.
Future<void> antigravityIn(String home, String owner) async {
  final own = '$owner/.gemini/antigravity-cli';
  final folder = await Directory(
    '$home/.gemini/antigravity-cli/cache',
  ).create(recursive: true);
  final mine = folder.parent.path;
  final settings = File('$own/settings.json');
  final json = settings.existsSync()
      ? jsonDecode(await settings.readAsString()) as Map
      : <String, Object?>{};
  final trusted = (json['trustedWorkspaces'] ??= <Object?>[]) as List;
  if (!trusted.contains(Directory.systemTemp.path)) {
    trusted.add(Directory.systemTemp.path);
  }
  // A command asks, as Allow?'s turn's `touch` must: its Default mode, which
  // reviews each, where yours may be its Auto mode, which runs one in its
  // sandbox unasked (S259's live run); but the first turn's `ls`, allowed,
  // as yours may not, and the image's read, which lies outside its folder.
  json['agentMode'] = '';
  json['toolPermission'] = 'request-review';
  json['allowNonWorkspaceAccess'] = true;
  final permissions = (json['permissions'] ??= <String, Object?>{}) as Map;
  final allowed = (permissions['allow'] ??= <Object?>[]) as List;
  if (!allowed.contains('command(ls)')) allowed.add('command(ls)');
  allowed.removeWhere((each) => '$each'.startsWith('command(touch'));
  await File('$mine/settings.json').writeAsString(jsonEncode(json));
  final onboarding = File('$own/cache/onboarding.json');
  if (onboarding.existsSync()) {
    await onboarding.copy('${folder.path}/onboarding.json');
  }
  await Link(
    '$mine/antigravity-oauth-token',
  ).create('$own/antigravity-oauth-token');
  antigravityChecked(home);
}

/// A home for a live run's Antigravity, made in [scratch] from [owner]'s
/// ([antigravityIn]); what its processes export: `HOME`, so its sessions,
/// its account's reads and its lists run there, never in the owner's.
Future<Map<String, String>> antigravityHome(
  String scratch,
  String owner,
  String cli,
) async {
  final home = '$scratch/antigravity-home';
  await antigravityIn(home, owner);
  return {'HOME': home};
}

/// A copy of [cli], Antigravity's, in [scratch], which the run launches:
/// its updater replaces the CLI it runs from (S259's probe).
Future<String> antigravityCli(String scratch, String cli) async {
  final folder = await Directory(
    '$scratch/antigravity-cli',
  ).create(recursive: true);
  final copy = await File(cli).copy('${folder.path}/agy');
  final made = await Process.run('chmod', ['755', copy.path]);
  if (made.exitCode != 0) throw StateError('chmod: ${made.stderr}');
  return copy.path;
}

/// Grok's refused login isn't headless: logged out, its terminal stays on
/// its sign-in, which the run records as the server writes its transcript
/// (S318; recordLogin's mirrored login).
Headless _grokLogin(String home, String prompt, String cli) =>
    throw UnsupportedError('Grok\'s refused login is its terminal\'s');

/// What Grok's account's reader exports in [home], a home of no login:
/// `HOME` and `GROK_HOME` there, its update checked just now, and its
/// updater off (AGENTS.md, hc).
Map<String, String> _grokLoggedOutEnv(String home) {
  grokChecked('$home/.grok', _grokVersionOf(Platform.environment['HOME']!));
  return {'HOME': home, 'GROK_HOME': '$home/.grok', ...grokUpdaterOff};
}

/// Marks Grok's update checked just now in its folder [grokHome]: its
/// `agent-host-version.json`, written fresh with its version, [version],
/// so no grok started there looks for an update meanwhile (AGENTS.md, hc).
void grokChecked(
  String grokHome,
  String version,
) => File('$grokHome/agent-host-version.json')
  ..createSync(recursive: true)
  ..writeAsStringSync(
    '${jsonEncode({'version': version, 'checked_at': DateTime.now().millisecondsSinceEpoch ~/ 1000})}\n',
  );

/// What turns Grok's updater off (AGENTS.md, hc).
const grokUpdaterOff = {'GROK_DISABLE_AUTOUPDATER': '1'};

/// Grok's folder in [home], a scratch home of the run's, made from
/// [owner]'s (AGENTS.md, hc: a probe's Grok runs with a scratch `HOME` and
/// `GROK_HOME`, the owner's `~/.grok/auth.json` linked): its login linked,
/// and its update checked just now. Nothing of the owner's is written: a
/// launch that names its model writes it as the default of this folder's.
/// Its version is the owner's own file's, of the CLI the run copied
/// ([grokCli]).
Future<void> grokIn(String home, String owner) async {
  final grok = await Directory('$home/.grok').create(recursive: true);
  await Link('${grok.path}/auth.json').create('$owner/.grok/auth.json');
  grokChecked(grok.path, _grokVersionOf(owner));
}

/// The version [owner]'s Grok names in its own file, of the CLI the run
/// copied ([grokCli]); `0` for none.
String _grokVersionOf(String owner) {
  final installed = File('$owner/.grok/agent-host-version.json');
  return installed.existsSync()
      ? (jsonDecode(installed.readAsStringSync()) as Map)['version'] as String
      : '0';
}

/// A home for a live run's Grok, made in [scratch] from [owner]'s
/// ([grokIn]); what its processes export: `HOME` and `GROK_HOME`, so its
/// sessions, its default model and its daemon stay there, never in the
/// owner's; its updater off; and XDG folders of its own beside it.
Future<Map<String, String>> grokHome(
  String scratch,
  String owner,
  String cli,
) async {
  final home = '$scratch/grok-home';
  await grokIn(home, owner);
  return {
    'HOME': home,
    'GROK_HOME': '$home/.grok',
    ...grokUpdaterOff,
    'XDG_CONFIG_HOME': '$home/.config',
    'XDG_DATA_HOME': '$home/.local/share',
    'XDG_STATE_HOME': '$home/.local/state',
    'XDG_CACHE_HOME': '$home/.cache',
  };
}

/// A copy of [cli], Grok's, in [scratch], which the run launches, named
/// `grok` as the server's recipe names it: the file its link resolves to,
/// `~/.grok/downloads/agent-host-<version>-<os>`, whose updater replaces
/// what the installed one links to (AGENTS.md, hc).
Future<String> grokCli(String scratch, String cli) async {
  final folder = await Directory('$scratch/grok-cli').create(recursive: true);
  final copy = await File(
    File(cli).resolveSymbolicLinksSync(),
  ).copy('${folder.path}/grok');
  final made = await Process.run('chmod', ['755', copy.path]);
  if (made.exitCode != 0) throw StateError('chmod: ${made.stderr}');
  return copy.path;
}
