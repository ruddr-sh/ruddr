import 'dart:io';

import 'package:ruddr_client/text_way.dart';

import '../agents/agent_program.dart';
import '../agents/feature_part.dart';
import '../agents/launch_choices.dart';
import '../agents/launch_recipe.dart' show tomlString;
import '../agents/left_out.dart';
import '../agents/no_effort.dart';
import '../agents/outside_sessions.dart';
import '../agents/settings_file.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart' show AccountPart;
import '../machine/system_reader.dart';
import '../machine/usage_reading.dart';
import '../projects/agent_keeps.dart';
import '../shell_word.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_addresses.dart' show ShellSaid;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/goal_book.dart' show GoalFact, GoalStands;
import '../transcripts/launch_reads.dart';
import '../transcripts/session_titles.dart';
import '../transcripts/subagent_runs.dart' show SubagentRecords;
import 'codex_adapter.dart';
import 'codex_box.dart';
import 'codex_goals.dart';
import 'codex_slash_commands.dart';
import 'codex_hooks.dart';
import 'codex_homes.dart';
import 'codex_keeps.dart';
import 'codex_leaves.dart' show leaveCodexHome;
import 'codex_left_out.dart';
import 'codex_reads.dart';
import 'codex_sessions.dart';
import 'codex_settings.dart';
import 'codex_shortcuts.dart';
import 'codex_subagents.dart';
import 'codex_usage.dart';
import 'codex_thread_names.dart';
import 'codex_models.dart';
import '../agents/model_part.dart';

/// Codex behind the agents' contract (S180; other-agents.md, What each
/// agent offers): its folder's pieces, as they ran before the contract.
final class CodexProgram extends AgentProgram {
  const CodexProgram();

  @override
  AgentKind get kind => AgentKind.codex;

  @override
  String get name => 'Codex';

  @override
  String get productName => 'Codex';

  /// OpenAI's own mark, filled, as Simple Icons 13.21.0 draws it (CC0):
  /// the app's `Glyphs.codex`.
  @override
  String get mark => _mark;

  // 1. Launch and resume.

  @override
  String get command => 'codex';

  @override
  int get latestLaunch => 42;

  @override
  List<String> launchArgv(LaunchAsked asked) {
    final (
      hooksDirectory: _,
      :model,
      :effort,
      :permissionMode,
      picked: _,
      :session,
      newSession: _,
      :cwd,
      :instructions,
      quiet: _,
      :skillsText,
      :leftOut,
      settings: _,
      rulesFolder: _,
      :loginFlags,
    ) = asked;
    final developer = [?instructions, ?skillsText].join('\n\n');
    return [
      'codex',
      '--no-daemon',
      '-c',
      'check_for_update_on_startup=false',
      ...loginFlags,
      if (model != null) ...['-m', model],
      if (effort != null) ...['-c', 'model_reasoning_effort=$effort'],
      if (permissionMode != null) ...['-a', permissionMode],
      if (developer.isNotEmpty) ...[
        '-c',
        'developer_instructions=${tomlString(developer)}',
      ],
      ...leftOut.codexFlags,
      if (session != null) ...[
        if (cwd != null) ...['-C', cwd],
        resumeWord,
        session,
      ],
    ];
  }

  @override
  String get resumeWord => 'resume';

  @override
  LaunchChoices choicesIn(List<String> argv) => launchChoicesIn(
    argv,
    model: const ['-m'],
    effort: const ['-c model_reasoning_effort='],
    permissionMode: const ['-a'],
  );

  // 2. Its role and Ruddr's skills.

  /// Ruddr's own rules beside yours, for a Codex member's `ruddr unit`
  /// verbs and its sends (S107, L161), and the navigator's `ruddr rows`
  /// (S372): written before each launch, as Codex reads its rules only as
  /// it starts, and only when it differs.
  @override
  Future<void> prepareHome(String home, void Function(String line) log) async {
    try {
      if (await installCodexUnitRule(codexHome: home)) {
        log(
          'codex: wrote $home/rules/ruddr.rules: a Codex member runs '
          'its `ruddr unit` verbs, its sends and its `ruddr rows` with no '
          'approval',
        );
      }
    } on FileSystemException catch (error) {
      log(
        'codex: no rule for the members\' `ruddr unit` verbs and sends: '
        '${error.message}, ${error.path}',
      );
    }
  }

  /// Its hooks and their trust, and the rules above ([leaveCodexHome]).
  @override
  Future<void> leaveHome(String home, void Function(String line) log) =>
      leaveCodexHome(home, log);

  @override
  bool get takesSkillsAsText => true;

  /// From a file: its rule, [codexUnitRule], matches a command's own words
  /// only (S107).
  @override
  TextWay get textWay => TextWay.file;

  @override
  bool get compactsForNewRole => true;

  @override
  LeftOut leftOutOf(AgentRole role) => LeftOut(
    skills: role.skillsOff ?? const [],
    connectors: role.connectorsOff ?? false,
    features: [
      for (final feature in role.featuresOff ?? const <String>[])
        if (CodexLeftOut.featureName.hasMatch(feature)) feature,
    ],
    unknown: [
      for (final feature in role.featuresOff ?? const <String>[])
        if (!CodexLeftOut.featureName.hasMatch(feature)) feature,
    ],
  );

  @override
  FeaturePart get features => const CodexFeatures();

  // 3. Its transcript, read live.

  @override
  TranscriptAdapter adapter({
    bool wholeToolText = false,
    String? home,
    String? logins,
    OnUnread? unread,
    bool ofSubagent = false,
    int? ownFrom,
  }) => CodexAdapter(
    toolLimit: wholeToolText ? null : toolTextLimit,
    home: home,
    logins: logins,
    unread: unread,
    ofSubagent: ofSubagent,
    ownFrom: ownFrom,
  );

  @override
  String? get wordsInFileMark => codexGoalFile;

  @override
  LineWork? workOf(String line) => codexWork(line);

  @override
  List<ShellSaid> shellSaidOn(String line) => codexShellSaid(line);

  @override
  DateTime? turnStartOn(String line) => codexTurnStart(line);

  @override
  String get turnStartMark => codexTurnStarts;

  @override
  LineTokens? tokensOf(String line) => codexTokens(line);

  @override
  List<GoalFact> goalFactsOf(String line) => codexGoalFacts(line);

  /// 1 since its lines are read for its goal: before S534 they told none.
  @override
  int get goalFactsRule => 1;

  @override
  bool get keepsGoals => true;

  /// Where one of its account's models has its persistent mode, a new
  /// session's `/goal` opens that mode's menu, and its goal's words go in as a
  /// message (openai/codex #67314, seen on 0.180). A list never read tells
  /// neither.
  @override
  bool setsGoals(List<ReadModel>? models) =>
      models != null &&
      !models.any((model) => model.efforts.contains('persistent'));

  @override
  bool get goalsByModels => true;

  @override
  bool get stopPausesGoal => true;

  @override
  bool get storeTellsGoal => true;

  @override
  GoalStands? goalHeldIn(String home, String session, {String? logins}) =>
      codexGoalHeld(home, session, logins: logins);

  @override
  Map<String, DateTime> goalsHeldAt(String home, List<String> sessions) =>
      codexGoalsHeldAt(home, sessions);

  @override
  Set<String> get goalWords => codexGoalWords;

  /// Past its budget it only clears: resumed, it stops there again.
  @override
  List<GoalAction> goalActionsOf(ChatGoalState state) => switch (state) {
    ChatGoalState.working => const [GoalAction.pause, GoalAction.clear],
    ChatGoalState.paused ||
    ChatGoalState.blocked => const [GoalAction.resume, GoalAction.clear],
    _ => const [GoalAction.clear],
  };

  @override
  ChoicesReader choicesReader() => CodexChoices();

  /// Its thread is named as its first turn begins.
  @override
  bool get namesAtFirstTurn => true;

  @override
  bool get versionOnEveryLine => false;

  @override
  BackgroundReader backgroundReaderOf(String path) => CodexCommands(path);

  @override
  SubagentRecords subagentRecordsOf(String transcript) =>
      CodexSubagents(transcript);

  @override
  bool get subagentsMayEndUntold => true;

  @override
  CommandRecord? commandRecordOf(String line) =>
      CodexAdapter.commandRecordOf(line);

  @override
  bool get marksCompactionTrigger => false;

  // 4. Its state, where its transcript is, and how it stops.

  /// Its newest progress note in the turn, its `AgentMessage` with `phase:
  /// commentary` (S255): it reports hc its state alone.
  @override
  StepWords get stepWords => StepWords.progressNotes;

  /// By its working row (S699's probe, on 0.180.0), "• Working (3s • esc to
  /// interrupt)", its thinking's own heading in Working's place: it stands
  /// while Codex waits for its model, thinks or writes a call, says
  /// "Compacting context" through a compaction, and is gone while a message
  /// streams, which its rollout holds once it's whole.
  @override
  AgentStep stepOn(String screen, {String? asked}) {
    final row = screen.split('\n').where(_workingRow.hasMatch).lastOrNull;
    return switch (row) {
      null => AgentStep.message,
      final row when row.contains('Compacting context') => AgentStep.compaction,
      _ => AgentStep.none,
    };
  }

  static final _workingRow = RegExp(r'^[•◦] .*\(.*\besc to interrupt\)');

  @override
  bool get labelsRunsOn => false;

  @override
  SessionStore sessionsIn(String home, SystemReader processes) =>
      CodexSessions(home, processes);

  @override
  bool get recordsRuns => false;

  @override
  bool get labelSaysLoaded => false;

  @override
  FolderKeeps folderKeepsIn(
    Map<String, String> environment,
    String? home, {
    int? userId,
    void Function(String message)? log,
  }) => CodexKeeps.of(environment, home, log: log);

  @override
  ProjectDisk withNamedSessions(ProjectDisk disk, int? bytes) =>
      disk.copyWith(codexSessions: bytes);

  /// `codex app-server`, Codex Desktop's daemon.
  @override
  bool runsInItsApp(List<String> command) => command.contains('app-server');

  @override
  FoundPlace get appPlace => FoundPlace.codexDesktop;

  /// `CODEX_HOME`, else `~/.codex` ([codexHomeIn]).
  @override
  String? homeIn(Map<String, String> environment, String? home) =>
      codexHomeIn(environment, home);

  // 5. Its asks, and whether its limit asks a question.

  /// Its permission hook, the PermissionRequest entry the installer puts
  /// in its `hooks.json` and trusts (S189; codexPermissionEntry), asks
  /// through Allow? for its shell's commands as it runs, before any screen
  /// of its own, while hc reports Codex working. A permission it's blocked
  /// on is its own screen, forwarded to you ([hasAllowHook] false): one
  /// its hook doesn't run for, a Codex started before it or without it,
  /// and a wait past its timeout.
  @override
  String get askingState => 'working';

  /// Its hook calls a command Bash.
  @override
  ToolKind askedKind(String tool) =>
      tool == 'Bash' ? ToolKind.run : codexToolKind(tool);

  /// That hook's asks, which its descriptor names beside its forwarded
  /// screen (S385).
  @override
  bool get hasPermissionHook => true;

  /// Its permission hook in its home's `hooks.json`, which it reads only as
  /// it starts (S189): a Codex launched before the installer added it, or
  /// after it went, is behind its home, and relaunches at its next idle
  /// moment.
  @override
  String? homeMark(String home) =>
      codexPermissionHookIn(home) ? 'permission-hook' : null;

  // 6. Its commands.

  @override
  bool get compactsWhenIdle => false;

  @override
  String get compactLine => '/compact';

  /// `/model <id> --reasoning=<level>`; `/model <id>` alone for a model
  /// that takes no effort ([noEffort], S324).
  @override
  List<PickStep> pickSteps(({String model, String effort}) pick) => [
    (
      command: pick.effort == noEffort
          ? '/model ${pick.model}'
          : '/model ${pick.model} --reasoning=${pick.effort}',
      modelAlone: false,
      unlessNamed: false,
    ),
  ];

  /// With a space after a last word that opens a list of Codex's over its
  /// box, as `$tide` and `@harbor.md` do: with none, Enter picks from that
  /// list, and [text] stays in the box, a file's name there without its `@`;
  /// a `$name` it has no skill of takes no Enter at all (S752's probe of
  /// 0.180.0). Its line has no such space.
  @override
  String typable(String text, {bool asCommand = false}) =>
      _opensList.hasMatch(text) ? '$text ' : text;

  static final _opensList = RegExp(r'(?:^|\s)[$@]\S+$');

  /// All but the few it refuses then, "'/plan' is disabled while a task is in
  /// progress.", and leaves in its box (0.180's probe, S791).
  @override
  bool takesAtWork(String name, String? version) =>
      !CodexSlashCommands.refusedAtWorkFor(version).contains(name);

  @override
  LostEnter get lostEnter =>
      const LostEnter('Codex', codexBox, pasted: '[Pasted Content ');

  @override
  bool Function(String screen) get panelOn => codexPanelOn;

  @override
  List<String>? ownAnswer(
    String screen, {
    bool resumesGoal = false,
    bool setsGoal = false,
  }) => codexGoalAnswer(screen, resumes: resumesGoal, replaces: setsGoal);

  @override
  bool asksOnResume(ChatGoalState state) => codexAsksToResume(state);

  /// Its `/model` saves the pick as your default (probed; other-agents.md,
  /// *A chat's model becomes your default*); its launch flags don't.
  @override
  bool get switchSavesDefault => true;

  // 7. Its models and their efforts.

  @override
  ModelPart get models => const CodexModels();

  @override
  AgentSettings settingsIn(
    String? home, {
    void Function(String message)? log,
  }) => CodexSettings(
    codexConfigFile(home == null ? null : '$home/config.toml', log: log),
  );

  @override
  bool get windowInSettings => false;

  // 8. Its usage windows.

  @override
  AccountPart get account => const CodexAccount();

  /// Its rollouts under `sessions/` (CodexRollouts).
  @override
  UsageFiles usageFilesIn(
    String home, {
    DateTime Function()? now,
    void Function(String message)? log,
  }) => CodexRollouts('$home/sessions', now: now, log: log);

  // 9. Its version and log in.

  /// `codex update` (S436's probe, 0.169.0 to 0.177.3): its standalone
  /// install runs Codex's own `install.sh` with no prompt and needs no
  /// terminal, about 12 s with a download and 1.4 s on the latest; its
  /// launches keep `check_for_update_on_startup=false`, since its "Update
  /// available" screen blocks a start (SPEC §8.2).
  @override
  List<String> get updateArgs => const ['update'];

  @override
  String loginFileIn(String home) => '$home/auth.json';

  @override
  String get loginHow => 'Run `codex login` in a terminal';

  /// Its login in the home that holds [file] (S572), as `codex login`
  /// writes it where `CODEX_HOME` names, the path one word in quotes.
  @override
  String loginHowWith(String file) =>
      'Run `$homeVariable=${shellWord(File(file).parent.path)} codex login` '
      'in a terminal';

  /// `codex login` (S580's probe, 0.179.0): it opens its page through
  /// `BROWSER`, and its page comes back to it on 127.0.0.1:1455.
  @override
  List<String> get ownLoginFlags => const ['login'];

  /// Its library opens the page itself on macOS, whatever `BROWSER` says
  /// (S580).
  @override
  bool get opensOwnPageOnMac => true;

  // 10. Its sessions' titles.

  /// Its session index, `session_index.jsonl` beside its sessions (S197).
  @override
  TitleIndex titleIndexIn(String home, {void Function(String message)? log}) =>
      CodexThreadNames(home, log: log);

  // 11. Its subscriptions.

  /// The variable that names the home a Codex process runs in (L491): a
  /// subscription's, its own folder, its `auth.json` its login; none for
  /// Main's, `~/.codex`, as launched before S572.
  static const homeVariable = 'CODEX_HOME';

  /// The variable that names where Codex keeps its databases: Main's home,
  /// so a session goes on in every home as it ran (L491, 2).
  static const databasesVariable = 'CODEX_SQLITE_HOME';

  @override
  String get credentialVariable => homeVariable;

  /// A login file, `auth.json` in a home of its own, which its own login
  /// writes and refreshes in place, its lock beside it (L491, 1.1).
  @override
  bool get credentialIsFile => true;

  /// The home that holds [file], in `CODEX_HOME`, its databases Main's
  /// [home]'s in `CODEX_SQLITE_HOME`.
  @override
  Map<String, String> loginEnvironment(String file, {String? home}) => {
    homeVariable: File(file).parent.path,
    databasesVariable: ?home,
  };

  /// Its home's links to Main's made again (CodexHomes.link), and its
  /// launch's flags, its hooks' state as Main's (CodexHomes.hookStates).
  @override
  Future<List<String>> readyLogin(
    String file, {
    String? home,
    void Function(String message)? log,
  }) async {
    if (home == null) return const [];
    final own = File(file).parent.path;
    await CodexHomes.link(own, home, log: log);
    return CodexHomes.hookStates(own, home, log: log);
  }

  /// A rollout Codex names under a subscription's home, through its link
  /// to Main's sessions, at Main's own path ([CodexHomes.mainPathOf]).
  @override
  String keptTranscriptOf(
    String path, {
    required String logins,
    String? home,
  }) => home == null
      ? path
      : CodexHomes.mainPathOf(path, logins: logins, main: home);

  /// `codex login --device-auth`, which writes `auth.json` where
  /// `CODEX_HOME` names: it prints a link and a code, and opens nothing by
  /// itself (0.180's `login`).
  @override
  List<String> get signInFlags => const ['login', '--device-auth'];

  /// `codex logout`, which signs the login of the home `CODEX_HOME` names
  /// out.
  @override
  List<String> get signOutFlags => const ['logout'];

  // 12. Its skills and commands.

  /// Its app server's `skills/list`, and its piece's commands
  /// (CodexShortcuts, CodexSlashCommands).
  @override
  ShortcutPart get shortcuts => const CodexShortcuts();

  @override
  Set<String> keptCommands(String? version) =>
      CodexSlashCommands.keptFor(version);

  @override
  Set<String> keptAlone(String? version) =>
      CodexSlashCommands.keptAloneFor(version);

  /// Its `/model`, which takes its reasoning too.
  @override
  Set<String> get cardCommands => const {'model'};

  @override
  String get skillMark => r'$';
}

const _mark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="'
    'M22.2819 9.8211'
    'a5.9847 5.9847 0 0 0-.5157-4.9108 6.0462 6.0462 0 0 0-6.5098-2.9'
    'A6.0651 6.0651 0 0 0 4.9807 4.1818'
    'a5.9847 5.9847 0 0 0-3.9977 2.9 6.0462 6.0462 0 0 0 .7427 7.0966 5.98 5.98 0 0 0 .511 4.9107 6.051 6.051 0 0 0 6.5146 2.9001'
    'A5.9847 5.9847 0 0 0 13.2599 24'
    'a6.0557 6.0557 0 0 0 5.7718-4.2058 5.9894 5.9894 0 0 0 3.9977-2.9001 6.0557 6.0557 0 0 0-.7475-7.0729'
    'zm-9.022 12.6081a4.4755 4.4755 0 0 1-2.8764-1.0408'
    'l.1419-.0804 4.7783-2.7582a.7948.7948 0 0 0 .3927-.6813v-6.7369'
    'l2.02 1.1686a.071.071 0 0 1 .038.052v5.5826'
    'a4.504 4.504 0 0 1-4.4945 4.4944zm-9.6607-4.1254'
    'a4.4708 4.4708 0 0 1-.5346-3.0137l.142.0852 4.783 2.7582'
    'a.7712.7712 0 0 0 .7806 0l5.8428-3.3685v2.3324'
    'a.0804.0804 0 0 1-.0332.0615L9.74 19.9502'
    'a4.4992 4.4992 0 0 1-6.1408-1.6464zM2.3408 7.8956'
    'a4.485 4.485 0 0 1 2.3655-1.9728V11.6a.7664.7664 0 0 0 .3879.6765'
    'l5.8144 3.3543-2.0201 1.1685a.0757.0757 0 0 1-.071 0l-4.8303-2.7865'
    'A4.504 4.504 0 0 1 2.3408 7.872zm16.5963 3.8558'
    'L13.1038 8.364 15.1192 7.2a.0757.0757 0 0 1 .071 0l4.8303 2.7913'
    'a4.4944 4.4944 0 0 1-.6765 8.1042v-5.6772a.79.79 0 0 0-.407-.667z'
    'm2.0107-3.0231l-.142-.0852-4.7735-2.7818a.7759.7759 0 0 0-.7854 0'
    'L9.409 9.2297V6.8974a.0662.0662 0 0 1 .0284-.0615l4.8303-2.7866'
    'a4.4992 4.4992 0 0 1 6.6802 4.66zM8.3065 12.863l-2.02-1.1638'
    'a.0804.0804 0 0 1-.038-.0567V6.0742'
    'a4.4992 4.4992 0 0 1 7.3757-3.4537l-.142.0805L8.704 5.459'
    'a.7948.7948 0 0 0-.3927.6813zm1.0976-2.3654'
    'l2.602-1.4998 2.6069 1.4998v2.9994l-2.5974 1.4997-2.6067-1.4997Z'
    '"/></svg>';
