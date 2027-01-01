import 'dart:convert';
import 'dart:io';

import '../agents/agent_program.dart';
import '../agents/launch_choices.dart';
import '../agents/left_out.dart';
import '../agents/limit_questions.dart';
import '../agents/trust_questions.dart';
import '../agents/outside_sessions.dart';
import '../agents/settings_file.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart' show AccountPart;
import '../machine/system_reader.dart';
import '../machine/usage_reading.dart';
import '../projects/agent_keeps.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_addresses.dart' show ShellSaid;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/entry.dart' show Enqueued, ImagedLine, TranscriptEntry;
import '../transcripts/launch_reads.dart';
import '../transcripts/subagent_runs.dart' show SubagentRecords;
import '../transcripts/typed_images.dart' show LineImages;
import 'claude_adapter.dart';
import 'claude_dialog.dart';
import 'claude_limit_question.dart';
import 'claude_trust_question.dart';
import 'claude_login_plan.dart';
import 'claude_box.dart';
import 'claude_history.dart';
import 'claude_keeps.dart';
import 'claude_left_out.dart';
import 'claude_reads.dart';
import 'claude_sessions.dart';
import 'claude_retries.dart';
import 'claude_settings.dart';
import 'claude_suggestions.dart';
import 'claude_shortcuts.dart';
import 'claude_step.dart';
import 'claude_subagents.dart';
import 'claude_usage.dart';
import 'claude_models.dart';
import '../agents/model_part.dart';
import '../agents/no_effort.dart';
import '../transcripts/goal_book.dart' show GoalFact;
import 'claude_goals.dart' show claudeGoalFacts, claudeGoalWords;

/// Claude Code behind the agents' contract (S180; other-agents.md, What
/// each agent offers): its folder's pieces, as they ran before the
/// contract.
final class ClaudeProgram extends AgentProgram {
  const ClaudeProgram();

  @override
  AgentKind get kind => AgentKind.claude;

  @override
  String get name => 'Claude';

  @override
  String get productName => 'Claude Code';

  /// Claude's own mark, filled, as Simple Icons 13.21.0 draws Anthropic's
  /// Claude (CC0): the app's `Glyphs.claude`.
  @override
  String get mark => _mark;

  // 1. Launch and resume.

  @override
  String get command => 'claude';

  @override
  int get latestLaunch => 48;

  @override
  List<String> launchArgv(LaunchAsked asked) {
    final (
      :hooksDirectory,
      :model,
      :effort,
      :permissionMode,
      picked: _,
      :session,
      newSession: _,
      cwd: _,
      :instructions,
      :quiet,
      skillsText: _,
      :leftOut,
      :settings,
      rulesFolder: _,
      loginFlags: _,
    ) = asked;
    return [
      'claude',
      '--settings',
      if (leftOut.changesSettings && settings != null)
        jsonEncode(leftOut.settingsWith(settings))
      else
        '$hooksDirectory/$settingsFile',
      '--plugin-dir',
      '$hooksDirectory/plugin',
      if (quiet) ...['--plugin-dir', '$hooksDirectory/quiet'],
      if (model != null) ...['--model', model],
      if (effort != null) ...['--effort', effort],
      if (permissionMode != null) ...['--permission-mode', permissionMode],
      if (instructions != null) ...['--append-system-prompt', instructions],
      if (session != null) ...[resumeWord, session],
    ];
  }

  @override
  String get resumeWord => '--resume';

  /// The hooks' settings every Claude launch loads, in the hooks' folder
  /// (§8.1): their hooks, allow rules and status line.
  static const settingsFile = 'claude-settings.json';

  /// The hooks' settings ([settingsFile]), which every launch loads: a
  /// missing file can't be merged.
  @override
  ({String path, bool optional})? leftOutSettingsIn(
    String hooksDirectory,
    String? home,
  ) => (path: '$hooksDirectory/$settingsFile', optional: false);

  @override
  Map<String, String> launchEnv(LeftOut leftOut) => leftOut.env;

  /// Its suggestion of your next message, off unless your settings chose
  /// it ([ClaudeSuggestions]; S680), and its tries of a request that fails,
  /// 10 unless they name how many ([ClaudeRetries]; S716).
  @override
  Map<String, String> launchWaysIn(String? home) => {
    ...ClaudeSuggestions.offIn(home),
    ...ClaudeRetries.namedFor(home),
  };

  @override
  LaunchChoices choicesIn(List<String> argv) => launchChoicesIn(
    argv,
    model: const ['--model'],
    effort: const ['--effort'],
    permissionMode: const ['--permission-mode'],
  );

  // 2. Its role and Ruddr's skills.

  @override
  LeftOut leftOutOf(AgentRole role) => LeftOut(
    skills: role.skillsOff ?? const [],
    tools: role.toolsOff ?? const [],
    connectors: role.connectorsOff ?? false,
  );

  /// Its skills and tools, merged into the hooks' settings it loads.
  @override
  bool leftOutChangesSettings(LeftOut leftOut) => leftOut.changesSettings;

  // 3. Its transcript, read live.

  @override
  TranscriptAdapter adapter({
    bool wholeToolText = false,
    String? home,
    String? logins,
    OnUnread? unread,
    bool ofSubagent = false,
    int? ownFrom,
  }) => ClaudeAdapter(
    toolLimit: wholeToolText ? null : toolTextLimit,
    unread: unread,
    ofSubagent: ofSubagent,
  );

  @override
  TranscriptEntry imagedAs(ImagedLine line, LineImages known) =>
      ClaudeAdapter.imagedAs(line, known);

  @override
  Enqueued enqueuedAs(Enqueued enqueued, LineImages known) =>
      ClaudeAdapter.enqueuedAs(enqueued, known);

  @override
  LineWork? workOf(String line) => claudeWork(line);

  @override
  List<ShellSaid> shellSaidOn(String line) => claudeShellSaid(line);

  @override
  LineTokens? tokensOf(String line) => claudeTokens(line);

  @override
  bool get statusLineNamesTranscript => true;

  @override
  Future<DateTime?> subagentsWroteAt(String transcript) =>
      claudeSubagentsWroteAt(transcript);

  /// Its `goal_status` lines, its turns, and its loops' calls, results
  /// and firings (S531; L182, L461).
  @override
  List<GoalFact> goalFactsOf(String line) => claudeGoalFacts(line);

  @override
  bool get keepsGoals => true;

  @override
  bool get keepsLoops => true;

  @override
  Set<String> get goalWords => claudeGoalWords;

  /// Its goal waits for a message once its turn is stopped, after a resume
  /// too (L182): the turn of Ruddr's own line goes on with it (S787).
  @override
  bool get stopPausesGoal => true;

  @override
  bool get resumesGoalByCommand => false;

  /// Its goal cleared, however it stands: Claude's `/goal` has no pause
  /// (L182).
  @override
  List<GoalAction> goalActionsOf(ChatGoalState state) => const [
    GoalAction.clear,
  ];

  @override
  ChoicesReader choicesReader() => ClaudeChoices();

  @override
  bool get versionOnEveryLine => true;

  @override
  BackgroundReader backgroundReaderOf(String path) => BackgroundTasks(path);

  @override
  SubagentRecords subagentRecordsOf(String transcript) =>
      ClaudeSubagents(transcript);

  /// `<its temporary folder>/claude-<user>/<project>/<session>/tasks`, for the
  /// session of [transcript] (S974's probe, on Claude Code 2.1.358).
  @override
  String? commandsPrintIn(String named, {required String transcript}) {
    final session = transcript.split('/').last.replaceAll('.jsonl', '');
    final folder = RegExp(
      '^(/.+/claude-\\d+)/[^/]+/${RegExp.escape(session)}/tasks/[^/]+\$',
    ).firstMatch(named)?[1];
    return folder != null &&
            _temporary.contains(folder.substring(0, folder.lastIndexOf('/')))
        ? folder
        : null;
  }

  /// Where Claude Code may keep its temporary folder.
  static final _temporary = {
    '/tmp',
    '/private/tmp',
    Directory.systemTemp.path,
    ?Platform.environment['CLAUDE_CODE_TMPDIR'],
  };

  @override
  bool get commandsBringItBack => true;

  @override
  Future<String?> skillNameOf(String folder) => pluginSkillNameOf(folder);

  @override
  bool get marksCompactionTrigger => true;

  /// Its `cleanupPeriodDays` (ClaudeHistory).
  @override
  HistoryRule get historyRule => const ClaudeHistory();

  // 4. Its state, where its transcript is, and how it stops.

  /// Its record through hc, which says what it's doing (S255).
  @override
  StepWords get stepWords => StepWords.reported;

  /// By its working row ([ClaudeStep]).
  @override
  AgentStep stepOn(String screen, {String? asked}) =>
      const ClaudeStep().on(screen);

  @override
  bool get labelsRunsOn => true;

  @override
  SessionStore sessionsIn(String home, SystemReader processes) =>
      ClaudeSessions(home, processes);

  @override
  bool get recordsRuns => true;

  @override
  bool get labelSaysLoaded => true;

  @override
  FolderKeeps folderKeepsIn(
    Map<String, String> environment,
    String? home, {
    int? userId,
    void Function(String message)? log,
  }) => ClaudeKeeps.of(environment, home, userId: userId, log: log);

  @override
  ProjectDisk withNamedSessions(ProjectDisk disk, int? bytes) =>
      disk.copyWith(claudeSessions: bytes);

  /// `CLAUDE_CONFIG_DIR`, else `~/.claude` ([claudeHomeIn]).
  @override
  String? homeIn(Map<String, String> environment, String? home) =>
      claudeHomeIn(environment, home);

  // 5. Its asks, and whether its limit asks a question.

  /// Its permission hook (`hooks/on-permission.sh`).
  @override
  bool get hasAllowHook => true;

  /// Its permission hook asks as it calls, blocked on its question (S31).
  @override
  bool get hasPermissionHook => true;

  @override
  ToolKind askedKind(String tool) => claudeToolKind(tool);

  /// Its own dialog's keys, by the options its screen shows (ClaudeDialog):
  /// its trust of a folder, and a tool's prompt once its hook gave up. Its
  /// dialog takes no words.
  @override
  ({List<String> keys, String? words})? dialogAnswer({
    required bool allow,
    required String screen,
    String? reason,
  }) => switch (const ClaudeDialog().keysOn(screen, allow: allow)) {
    final keys? => (keys: keys, words: null),
    null => null,
  };

  @override
  bool get asksToTellStatus => true;

  /// Its ask tool's hook (`hooks/on-ask.sh`).
  @override
  bool get asksQuestions => true;

  @override
  LimitQuestion get limitQuestion => const ClaudeLimitQuestion();

  @override
  TrustQuestion get trustQuestion => const ClaudeTrustQuestion();

  // 6. Its commands.

  @override
  bool get compactsWhenIdle => true;

  @override
  String get compactLine => '/compact';

  /// [text] as Claude takes it typed:
  ///
  /// - **Without its Bidi_Control characters** (S335): a paste holding any
  ///   of them, U+061C, U+200E, U+200F, U+202A to U+202E or U+2066 to
  ///   U+2069, loses the Enter after it, at rest or working, however long
  ///   after it comes, and Claude's line keeps none of them
  ///   (docs/probes/s335-probe.txt).
  /// - **Each blank line between its words with a zero-width space,
  ///   U+200B, after what white space it holds** (S369): a paste that holds
  ///   a line Claude attaches an image from loses every line that holds
  ///   nothing but white space, wherever that line stands
  ///   (docs/probes/s78-probe.txt, s369-probe.md); one that holds U+200B
  ///   it keeps, and its line drops that character, as it drops every
  ///   U+200B (s335-probe.txt), so the message reaches Claude with its
  ///   blank lines, each as it was. A paste with no such line kept them
  ///   anyway, and its line is the same. A command goes without: over a
  ///   character it can't show, Claude takes that out of a command ("Removed 1
  ///   invisible character"), and its Enter with it (2.1.358, S786's probe).
  @override
  String typable(String text, {bool asCommand = false}) {
    final shown = text.replaceAll(_bidiControls, '');
    return asCommand ? shown : _blankLinesKept(shown);
  }

  static final _bidiControls = RegExp(r'\p{Bidi_Control}', unicode: true);

  /// [text] with a zero-width space after the white space of each line
  /// that holds nothing else, between two that hold something, before a
  /// `\r` that ends it ([typable]).
  static String _blankLinesKept(String text) {
    final lines = text.split('\n');
    bool blank(String line) => line.trim().isEmpty;
    final first = lines.indexWhere((line) => !blank(line));
    final last = lines.lastIndexWhere((line) => !blank(line));
    if (first < 0 || first == last) return text;
    String kept(String line) => line.endsWith('\r')
        ? '${line.substring(0, line.length - 1)}\u200B\r'
        : '$line\u200B';
    return [
      for (final (index, line) in lines.indexed)
        index > first && index < last && blank(line) ? kept(line) : line,
    ].join('\n');
  }

  @override
  LostEnter get lostEnter => const ClaudeLostEnter();

  @override
  bool Function(String screen) get panelOn => claudePanelOn;

  @override
  QueuePull get queuePull => const ClaudeQueuePull();

  /// `/model <id>`, then `/effort <level>`; `/model <id>` alone for a
  /// model that takes no effort ([noEffort], S324).
  @override
  List<PickStep> pickSteps(({String model, String effort}) pick) => [
    (command: '/model ${pick.model}', modelAlone: true, unlessNamed: true),
    if (pick.effort != noEffort)
      (command: '/effort ${pick.effort}', modelAlone: false, unlessNamed: true),
  ];

  /// Its `/model` and `/effort` save the pick as your default for new
  /// sessions (probed; AGENTS.md, hc; other-agents.md, *A chat's model
  /// becomes your default*); its `--model` and `--effort` at a launch
  /// don't.
  @override
  bool get switchSavesDefault => true;

  /// Whether [screen], an agent's, shows Claude asking to confirm a switch of
  /// its model or effort (S85's second probe: "Switch model?", "Change effort
  /// level?", the second asked no more by 2.1.356 and later), whose first
  /// choice, focused, says yes, at its foot: the last lines, so a question
  /// answered higher up in what hc reads is none.
  @override
  bool asksToSwitch(String screen) {
    final lines = screen.trimRight().split('\n');
    final foot = lines.skip(lines.length > 12 ? lines.length - 12 : 0);
    return foot.any(
      (line) =>
          line.contains('Switch model?') ||
          line.contains('Change effort level?'),
    );
  }

  // 7. Its models and their efforts.

  @override
  ModelPart get models => const ClaudeModels();

  @override
  AgentSettings settingsIn(
    String? home, {
    void Function(String message)? log,
  }) => ClaudeSettings(
    claudeSettingsFile(home == null ? null : '$home/settings.json', log: log),
  );

  @override
  bool get windowInSettings => true;

  /// `/autocompact <tokens>`, or `/autocompact auto`, which saves it for the
  /// model its session runs on and applies it there at once (S596;
  /// docs/probes/s596-probe.md).
  @override
  String? windowCommand(String setting) => '/autocompact $setting';

  // 8. Its usage windows.

  @override
  AccountPart get account => const ClaudeAccount();

  @override
  UsageReading? usageOfLimits(String? label) => ClaudeUsage.ofLabel(label);

  /// Its prompt cache's hour.
  @override
  Duration get cacheLife => const Duration(hours: 1);

  // 9. Its version and log in.

  @override
  String loginFileIn(String home) => '$home/.credentials.json';

  @override
  String get loginHow => 'Run `claude` in a terminal and type `/login`';

  /// `claude auth login` (S580's probe, 2.1.355): it opens its page
  /// through `BROWSER`, and its page comes back to it on localhost.
  @override
  List<String> get ownLoginFlags => const ['auth', 'login'];

  /// A token from `claude setup-token` can't be logged in again: a new one
  /// takes its place (subscriptions.md, Add a subscription).
  @override
  String loginHowWithToken(String name) =>
      'Make $name a new token with `claude setup-token`, signed in as its '
      'account, and add it again in Providers';

  // 11. Its subscriptions.

  /// The variable Claude takes a subscription's token from (S203): it
  /// outranks the stored login, and a bad one fails, never falling back to
  /// it. Its file descriptor's variable is no way: Claude reads it only in
  /// a self-hosted runner, so a launch given it runs on the stored login.
  static const tokenVariable = 'CLAUDE_CODE_OAUTH_TOKEN';

  @override
  String get credentialVariable => tokenVariable;

  /// Its config's login's ([ClaudeLoginPlan]).
  @override
  Future<SubscriptionPlan?> loginPlanIn(
    Map<String, String> environment,
    String? home,
  ) async => switch (claudeConfigIn(environment, home)) {
    final config? => ClaudeLoginPlan.read(config),
    null => null,
  };

  // 12. Its skills and commands.

  /// Its `initialize`, its /skills menu and its `reload_skills`, headless
  /// (ClaudeShortcuts).
  @override
  ShortcutPart get shortcuts => const ClaudeShortcuts();

  /// What 2.1.332 keeps, each typed bare in its terminal (S230's probe):
  /// bound to its terminal, as its `system/init` names them
  /// (`terminal_slash_commands`), and `exit`; and those that open a dialog
  /// or a panel there until you answer or close it. `/goal` goes to the
  /// agent, as the box's ◎ sets it (goals/p1 A): with a condition, or
  /// `clear`, it asks nothing in its terminal (L182).
  @override
  Set<String> keptCommands(String? version) => const {
    'doctor',
    'color',
    'focus',
    'reload-plugins',
    'exit',
    'config',
    'model',
    'effort',
    'fast',
    'usage',
    'mcp',
    'autocompact',
    'advisor',
    'usage-credits',
    'extra-usage',
    'auto-mode-setup',
  };

  @override
  Set<String> get cardCommands => const {'model', 'effort'};

  /// `@path`, which Claude Code reads and attaches itself (p3 A).
  @override
  String get fileMark => '@';
}

const _mark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="'
    'm4.7144 15.9555 4.7174-2.6471.079-.2307-.079-.1275h-.2307'
    'l-.7893-.0486-2.6956-.0729-2.3375-.0971-2.2646-.1214-.5707-.1215-.5343-.7042.0546-.3522.4797-.3218.686.0608 1.5179.1032 2.2767.1578 1.6514.0972 2.4468.255'
    'h.3886l.0546-.1579-.1336-.0971-.1032-.0972L6.973 9.8356'
    'l-2.55-1.6879-1.3356-.9714-.7225-.4918-.3643-.4614-.1578-1.0078.6557-.7225.8803.0607.2246.0607.8925.686 1.9064 1.4754 2.4893 1.8336.3643.3035.1457-.1032.0182-.0728-.164-.2733-1.3539-2.4467-1.445-2.4893-.6435-1.032-.17-.6194'
    'c-.0607-.255-.1032-.4674-.1032-.7285L6.287.1335 6.6997 0'
    'l.9957.1336.419.3642.6192 1.4147 1.0018 2.2282 1.5543 3.0296.4553.8985.2429.8318.091.255'
    'h.1579v-.1457'
    'l.1275-1.706.2368-2.0947.2307-2.6957.0789-.7589.3764-.9107.7468-.4918.5828.2793.4797.686-.0668.4433-.2853 1.8517-.5586 2.9021-.3643 1.9429'
    'h.2125'
    'l.2429-.2429.9835-1.3053 1.6514-2.0643.7286-.8196.85-.9046.5464-.4311'
    'h1.0321'
    'l.759 1.1293-.34 1.1657-1.0625 1.3478-.8804 1.1414-1.2628 1.7-.7893 1.36.0729.1093.1882-.0183 2.8535-.607 1.5421-.2794 1.8396-.3157.8318.3886.091.3946-.3278.8075-1.967.4857-2.3072.4614-3.4364.8136-.0425.0304.0486.0607 1.5482.1457.6618.0364'
    'h1.621'
    'l3.0175.2247.7892.522.4736.6376-.079.4857-1.2142.6193-1.6393-.3886-3.825-.9107-1.3113-.3279'
    'h-.1822v.1093'
    'l1.0929 1.0686 2.0035 1.8092 2.5075 2.3314.1275.5768-.3218.4554-.34-.0486-2.2039-1.6575-.85-.7468-1.9246-1.621'
    'h-.1275v.17'
    'l.4432.6496 2.3436 3.5214.1214 1.0807-.17.3521-.6071.2125-.6679-.1214-1.3721-1.9246'
    'L14.38 17.959'
    'l-1.1414-1.9428-.1397.079-.674 7.2552-.3156.3703-.7286.2793-.6071-.4614-.3218-.7468.3218-1.4753.3886-1.9246.3157-1.53.2853-1.9004.17-.6314-.0121-.0425-.1397.0182-1.4328 1.9672-2.1796 2.9446-1.7243 1.8456-.4128.164-.7164-.3704.0667-.6618.4008-.5889 2.386-3.0357 1.4389-1.882.929-1.0868-.0062-.1579'
    'h-.0546'
    'l-6.3385 4.1164-1.1293.1457-.4857-.4554.0608-.7467.2307-.2429 1.9064-1.3114'
    'Z'
    '"/></svg>';
