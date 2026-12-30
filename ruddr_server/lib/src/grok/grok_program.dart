// Grok's mark below, `_mark`, is LobeHub Icons 1.107.0's grok.svg, its path
// as LobeHub draws it (@lobehub/icons-static-svg;
// github.com/lobehub/lobe-icons at 979a584). LobeHub's notice:
//
// MIT License
//
// Copyright (c) 2023 LobeHub
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import '../agents/agent_program.dart';
import '../agents/left_out.dart';
import '../agents/model_part.dart';
import '../agents/no_effort.dart';
import '../agents/shortcut_part.dart';
import '../agents/outside_sessions.dart';
import '../agents/settings_file.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart';
import '../machine/system_reader.dart';
import '../projects/agent_keeps.dart';
import '../shell_word.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/launch_reads.dart';
import '../transcripts/transcript_mirror.dart';
import '../transcripts/turn_failures.dart';
import 'grok_adapter.dart';
import 'grok_box.dart';
import 'grok_dialog.dart';
import 'grok_keeps.dart';
import 'grok_mirror.dart';
import 'grok_models.dart';
import 'grok_reads.dart';
import 'grok_sessions.dart';
import 'grok_shortcuts.dart';
import 'grok_slash_commands.dart';
import 'grok_stops.dart';
import 'grok_usage.dart';
import '../transcripts/goal_book.dart' show GoalFact;
import 'grok_goals.dart' show grokGoalFacts;

/// Grok behind the agents' contract (S317; other-agents.md, What each agent
/// offers; design page 58): Grok Build's CLI, `grok`, in a terminal in hc
/// as the others run. It tells hc its state and its step's words itself,
/// its Allow? is its own dialog, and nothing of Ruddr's is in its home: its
/// launch carries its role, as its session's own instructions, with
/// Ruddr's skills; its new session's id, which the server picks; and
/// `--trust`, so it never stops at its trust question (grok/p1 B). It
/// writes its conversation into its session's store, which the server
/// follows live into a transcript of its own, through Ruddr's reader on
/// Grok's own Node ([GrokMirror]; grok/p2 B). Its account is read through
/// its CLI (S318): its models, its usage, its log in, its skills; its
/// subscriptions come in S319.
final class GrokProgram extends AgentProgram {
  const GrokProgram();

  @override
  AgentKind get kind => AgentKind.grok;

  @override
  String get name => 'Grok';

  @override
  String get productName => 'Grok Build';

  /// LobeHub Icons 1.107.0's Grok mark (MIT, © LobeHub): Simple Icons has
  /// none of Grok's or xAI's.
  @override
  String get mark => _mark;

  // 1. Launch and resume.

  @override
  String get command => 'grok';

  @override
  int get latestLaunch => 1;

  /// A new session: its model and effort, its role and Ruddr's skills as
  /// its own instructions (`--rules`), the session the server picked for
  /// it (`-s`), and `--trust` (grok/p1 B), which saves its folder in your
  /// Grok's own list for good, as its question's Yes would. A resume names
  /// its session alone (`--resume`), which comes back on the model,
  /// effort and instructions it ran with, and its model and effort only on
  /// a pick, as each launch that names them writes them as your default
  /// (p9 C); its permission mode both, as a resume starts in Grok's own,
  /// and the tools its role leaves out both, `--disallowed-tools`, which
  /// holds for its process alone (S386).
  @override
  List<String> launchArgv(LaunchAsked asked) {
    final (
      hooksDirectory: _,
      :model,
      :effort,
      :permissionMode,
      :picked,
      :session,
      :newSession,
      cwd: _,
      :instructions,
      quiet: _,
      :skillsText,
      :leftOut,
      settings: _,
      rulesFolder: _,
      loginFlags: _,
    ) = asked;
    final rules = [?instructions, ?skillsText].join('\n\n');
    final names = session == null || picked;
    return [
      command,
      if (names && model != null) ...['-m', model],
      if (names && effort != null) ...['--effort', effort],
      if (permissionMode != null) ...['--permission-mode', permissionMode],
      if (leftOut.tools.isNotEmpty) ...[
        '--disallowed-tools',
        leftOut.tools.join(','),
      ],
      if (session != null) ...[
        resumeWord,
        session,
      ] else ...[
        if (rules.isNotEmpty) ...['--rules', rules],
        if (newSession != null) ...['-s', newSession],
      ],
      '--trust',
    ];
  }

  @override
  String get resumeWord => '--resume';

  @override
  bool get picksSession => true;

  /// Its `--resume`'s ([resumedIn]), else its `-s`, a new session's.
  @override
  ({String id, bool resumed})? sessionIn(List<String> argv) {
    if (resumedIn(argv) case final id?) return (id: id, resumed: true);
    final at = argv.indexOf('-s');
    return at < 0 || at + 1 == argv.length
        ? null
        : (id: argv[at + 1], resumed: false);
  }

  @override
  ({String? model, String? effort, String? permissionMode}) choicesIn(
    List<String> argv,
  ) {
    String? model;
    String? effort;
    String? permissionMode;
    for (var i = 0; i + 1 < argv.length; i++) {
      final value = argv[i + 1];
      switch (argv[i]) {
        case '-m' || '--model':
          model = value;
        case '--effort' || '--reasoning-effort':
          effort = value;
        case '--permission-mode':
          permissionMode = value;
        default:
          continue;
      }
      i++;
    }
    return (model: model, effort: effort, permissionMode: permissionMode);
  }

  /// Its grok.com connectors, when its role leaves them out (S386): its
  /// managed MCPs, which it fetches as it starts, and their gateway's
  /// tools, both off for its process alone, as its config reference names
  /// the variables.
  @override
  Map<String, String> launchEnv(LeftOut leftOut) => leftOut.connectors
      ? const {
          'GROK_MANAGED_MCPS_ENABLED': 'false',
          'GROK_MANAGED_MCP_GATEWAY_TOOLS_ENABLED': 'false',
        }
      : const {};

  // 2. Its role and Ruddr's skills.

  /// Its tools, which `--disallowed-tools` removes, by Grok's own names,
  /// and its grok.com connectors ([launchEnv]), S386. No skill: Grok turns
  /// one off only in your own `~/.grok/config.toml`, `[skills] disabled`,
  /// which every Grok reads, and the overlay a process can be given,
  /// `GROK_CONFIG`, drops `skills` (S386's probe of 2.0.9's `inspect`).
  @override
  LeftOut leftOutOf(AgentRole role) => LeftOut(
    tools: role.toolsOff ?? const [],
    connectors: role.connectorsOff ?? false,
  );

  /// Its terminal takes no plugin: Ruddr's skills go in its launch's
  /// instructions, with its role, and as text once they change.
  @override
  bool get takesSkillsAsText => true;

  /// A resume keeps the instructions its session began with, so a role
  /// given since reaches it as a message, with its skills.
  @override
  bool get roleChangesAsText => true;

  // 3. Its transcript, read live.

  @override
  TranscriptAdapter adapter({
    bool wholeToolText = false,
    String? home,
    String? logins,
    OnUnread? unread,
  }) => GrokAdapter(unread: unread);

  @override
  TranscriptMirror get mirror => const GrokMirror();

  /// The files its calls wrote and the folders its shell ran in, as its
  /// reader's lines name them ([grokWork]).
  @override
  LineWork? workOf(String line) => grokWork(line);

  @override
  LineTokens? tokensOf(String line) => grokTokens(line);

  /// Its store's goal, its goal's calls, its loops' commands and firings,
  /// and its turns (S531; S530's probe).
  @override
  List<GoalFact> goalFactsOf(String line) => grokGoalFacts(line);

  /// 1 since your `/goal` tells its words are yours, which the strip shows
  /// where its images are in them (S790): a goal read before keeps none.
  @override
  int get goalFactsRule => 1;

  @override
  bool get keepsGoals => true;

  @override
  bool get keepsLoops => true;

  @override
  Set<String> get goalWords => grokGoalWords;

  /// Its goal paused while it works, resumed while it's paused: 2.0.25
  /// refuses a clear, "Clearing a goal isn't supported" (S530's probe).
  @override
  List<GoalAction> goalActionsOf(ChatGoalState state) => switch (state) {
    ChatGoalState.working => const [GoalAction.pause],
    ChatGoalState.paused => const [GoalAction.resume],
    _ => const [],
  };

  /// Every loop of Grok's runs as a command of its process, which ends
  /// with it: a resume drops each, at an interval or at its own pace
  /// (S530; S541's probe of 2.0.25, where `/loop` set it again).
  @override
  bool get resumeDropsTimedLoops => true;

  /// Grok pauses its active goal as its process ends, and its resume comes
  /// back paused, until `/goal resume` or your message (S530; S541's probe
  /// of 2.0.25, where `/goal resume` put it back going).
  @override
  bool get endPausesGoal => true;

  /// Its stop pauses its active goal as your `/goal pause` does, with nothing
  /// in its store to tell the two apart (S530's probe; [grokPausedBy]).
  @override
  bool get stopPausesGoal => true;

  @override
  ChoicesReader choicesReader() => GrokChoices();

  @override
  bool get versionOnEveryLine => false;

  /// What it left running past its turn, its commands and its subagents
  /// in the background, until each reports back (S453; [GrokCommands]).
  @override
  BackgroundReader backgroundReaderOf(String path) => GrokCommands(path);

  @override
  bool get marksCompactionTrigger => false;

  @override
  bool get transcriptTellsCallEnds => false;

  // 4. Its state, where its transcript is, and how it stops.

  /// What it reports to hc beside its state: its step's words, as
  /// "Waiting for response…", a call's own words, "Compacting".
  @override
  StepWords get stepWords => StepWords.reported;

  /// Each step's own words (S699's probe, on 2.0.25): "Waiting for
  /// response…" and "Thinking" between its steps, "Responding" as it writes,
  /// "Compacting" through a compaction, and a call's own words while it
  /// runs. Its store holds what a step made as its words change.
  @override
  AgentStep stepIn(String? words) => switch (words) {
    null || '' || 'Waiting for response…' || 'Thinking' => AgentStep.none,
    'Responding' => AgentStep.message,
    'Compacting' => AgentStep.compaction,
    _ => AgentStep.call,
  };

  /// Its session's own files name its model and effort, which its
  /// transcript's `runs_on` lines carry ([GrokMirror]).
  @override
  bool get labelsRunsOn => false;

  /// `GROK_HOME`, else `~/.grok`.
  @override
  String? homeIn(Map<String, String> environment, String? home) =>
      switch (environment['GROK_HOME']) {
        final grok? when grok.isNotEmpty => grok,
        _ => home == null ? null : '$home/.grok',
      };

  @override
  SessionStore sessionsIn(String home, SystemReader processes) =>
      GrokSessions(home, processes);

  @override
  bool get recordsRuns => false;

  /// The server labels its terminal with the session its command line
  /// names ([sessionIn]; TranscriptMirrors), before Grok opened it, or
  /// when it stops at its sign-in and never does: the Grok that has it
  /// open holds its lease (GrokSessions.holders), which says it. S388's
  /// probe, grok 2.0.9: a resume held it 4 s in, nothing typed; signed
  /// out, it held none in 25 s.
  @override
  bool get labelSaysLoaded => false;

  /// Its sessions, counted on the disk as their folders' (GrokKeeps; S388),
  /// nothing of its moved or rewritten by a rename.
  @override
  FolderKeeps folderKeepsIn(
    Map<String, String> environment,
    String? home, {
    int? userId,
    void Function(String message)? log,
  }) => GrokKeeps(home: homeIn(environment, home), log: log);

  /// A turn that failed ends at hc's error, in its words (S359;
  /// [grokStopAt]).
  @override
  TurnFailure? stopAtError(ErrorRest rest) => grokStopAt(rest);

  /// Ctrl+C: Grok's Esc never cancels a turn, and its Ctrl+C does, which
  /// pauses its goal and holds its loop's firings too (S530's probe,
  /// 2.0.25: hc's interrupt pressed Esc, and a `sleep 30` turn went on).
  @override
  String get stopKey => 'ctrl+c';

  // 5. Its asks, and whether its limit asks a question.

  /// What its mode doesn't run asks on its own dialog, which it tells hc
  /// as a permission it's blocked on, so its Allow? is that dialog's card,
  /// answered by its keys ([dialogAnswer]).
  @override
  bool get hasAllowHook => true;

  /// Its dialog's own names: Run for a command, Edit for a file's change.
  @override
  ToolKind askedKind(String tool) => switch (tool) {
    'Run' => ToolKind.run,
    'Edit' => ToolKind.edit,
    _ => grokToolKind(tool),
  };

  /// Its dialog's keys, read off the options its [screen] shows
  /// ([GrokDialog]); a deny's [reason] goes into its box after them.
  @override
  ({List<String> keys, String? words})? dialogAnswer({
    required bool allow,
    required String screen,
    String? reason,
  }) => const GrokDialog().answerOn(screen, allow: allow, reason: reason);

  @override
  bool get dialogTakesWords => true;

  /// What its words name while its dialog asks ([GrokDialog.askIn]): a
  /// file's tool and the file; a command's, nothing. Its card reads its
  /// screen ([dialogAskOn]), these where that names neither.
  @override
  ({String tool, String summary})? dialogAskIn(String words) =>
      const GrokDialog().askIn(words);

  /// What its dialog asks, as its screen shows it ([GrokDialog.askOn];
  /// S430's probe, 2.0.15): Edit and the file, or Run and the command,
  /// whole.
  @override
  ({String tool, String summary})? Function(String screen)? get dialogAskOn =>
      const GrokDialog().askOn;

  // 6. Its commands.

  @override
  bool get compactsWhenIdle => false;

  @override
  String get compactLine => '/compact';

  @override
  LostEnter get lostEnter =>
      const LostEnter('Grok', grokBox, pasted: '[Pasted: ');

  /// One command for both, its model with Grok's own setting, as its own
  /// picker writes it, so it asks nothing after (S317's probe); its model
  /// alone for one that takes no effort ([noEffort]), as Composer 2.5,
  /// which its session then names with no effort (S318's probe). A model
  /// by its context, `grok-4.7[context=500k]` (GrokModels), takes that
  /// setting in the same bracket ([withSetting]), which moves the session
  /// to that context either way (S499's probe).
  @override
  List<PickStep> pickSteps(({String model, String effort}) pick) => [
    (
      command: pick.effort == noEffort
          ? '/model ${withSetting(pick.model, 'fast=false')}'
          : '/model ${withSetting(pick.model, 'fast=false')} ${pick.effort}',
      modelAlone: false,
      unlessNamed: false,
    ),
  ];

  /// Its `/model` and `/effort` write the pick into `~/.grok/config.toml`
  /// as your default (2026-12-03; other-agents.md, *A chat's model becomes
  /// your default*).
  @override
  bool get switchSavesDefault => true;

  /// Its launch with `-m` or `--effort` writes the pick there too.
  @override
  bool get launchSavesDefault => true;

  /// [model], an id as Grok takes it, with [setting] among its settings,
  /// in its one bracket (S499's probe of 2.0.21: `-m` and `/model` take
  /// `grok-4.7[context=500k,fast=false]`): `composer-2.5[fast=false]` for
  /// `composer-2.5`, `grok-4.7[context=500k,fast=false]` for
  /// `grok-4.7[context=500k]`.
  static String withSetting(String model, String setting) => model.endsWith(']')
      ? '${model.substring(0, model.length - 1)},$setting]'
      : '$model[$setting]';

  // 7. Its models and their efforts.

  /// Its `grok models`, each model's efforts from its model cache
  /// (GrokModels).
  @override
  ModelPart get models => const GrokModels();

  /// Its `config.toml`'s `[models]` default and effort (GrokSettings).
  @override
  AgentSettings settingsIn(
    String? home, {
    void Function(String message)? log,
  }) => GrokSettings(
    grokConfigFile(home == null ? null : '$home/config.toml', log: log),
  );

  @override
  bool get windowInSettings => false;

  /// Its reader's `runsOn`, what its session runs on, names it (S348).
  @override
  bool get windowApart => true;

  // 8. Its usage windows.

  /// Its `grok usage --json`: one month (GrokAccount).
  @override
  AccountPart get account => const GrokAccount();

  // 9. Its version and log in.

  /// Its login, `auth.json` in its home.
  @override
  String loginFileIn(String home) => '$home/auth.json';

  @override
  String get loginHow => 'Run `grok login` in a terminal';

  /// `grok login` (S580's probe, 2.0.25): a menu of its two ways first
  /// ([signInWays]), then its page's address printed ([ownLoginPageAfter]),
  /// opened by no browser of its own, and its sign-in waited for by asking
  /// its own server, with nothing back on localhost.
  @override
  List<String> get ownLoginFlags => const ['login'];

  /// Its menu's two, in its order: "Sign in with Grok Build", a Cursor
  /// account, and "Sign in with Grok", the Grok account a SuperGrok plan
  /// is on ("SuperGrok plans aren't available for Cursor sign-ins yet", in
  /// its own words).
  @override
  List<OwnSignInWay> get signInWays => const [
    (id: 'cursor', name: 'Cursor account', line: 'Sign in with Grok Build'),
    (id: 'grok', name: 'Grok account', line: 'Sign in with Grok'),
  ];

  @override
  String get ownLoginPageAfter => 'Open this URL in a browser to sign in:';

  /// Its login written to [file] (S319), as `grok login` writes it where
  /// `GROK_AUTH_PATH` names (grok/c3), the path one word in quotes, so the
  /// command pasted still names it where Ruddr's folder has a space, as a
  /// Mac's `Application Support` does (S351).
  @override
  String loginHowWith(String file) =>
      'Run `$loginFileVariable=${shellWord(file)} grok login` in a terminal';

  /// Logged out, it stays on its own sign-in screen once its login works
  /// again (S318's probe), so its try relaunches it.
  @override
  bool get staysAtSignIn => true;

  // 11. Its subscriptions.

  /// The variable that names the login file a Grok process signs in with
  /// (S319's probe): each file gets a daemon of its own in the one Grok
  /// home, its sessions shared, so a session made on one resumes on another
  /// as it ran; with no file, the home's own `auth.json`.
  static const loginFileVariable = 'GROK_AUTH_PATH';

  @override
  String get credentialVariable => loginFileVariable;

  /// A login file, which its own login writes and refreshes in place.
  @override
  bool get credentialIsFile => true;

  /// `grok login --device-auth`, which writes the login where
  /// `GROK_AUTH_PATH` names, its locks beside it (grok/c3): it asks in its
  /// terminal whether you sign in with Cursor or with Grok, then prints a
  /// link that opens wherever you are, and opens nothing by itself (S411's
  /// probe of 2.0.21; grok-subs/p1 A).
  @override
  List<String> get signInFlags => const ['login', '--device-auth'];

  /// Its sign-in asks Cursor or Grok first, its link after (A449).
  @override
  bool get signInAsksHow => true;

  /// `grok logout`, which signs the login where `GROK_AUTH_PATH` names out
  /// (S411): it says "No cached session to log out of." and ends with 0
  /// for one signed out already, and writes an empty login and its locks
  /// there, which its folder's removal takes.
  @override
  List<String> get signOutFlags => const ['logout'];

  // 12. Its skills and commands.

  /// Its `grok inspect --json`, its built-in commands its piece's
  /// (GrokShortcuts, GrokSlashCommands).
  @override
  ShortcutPart get shortcuts => const GrokShortcuts();

  @override
  Set<String> keptCommands(String? version) =>
      GrokSlashCommands.keptFor(version);

  /// Its `/model` and `/effort`, which save your default: its card picks
  /// for it (picker.md).
  @override
  Set<String> get cardCommands => const {'model', 'effort'};

  /// `@path`, which its terminal attaches itself, pasted too (S318's
  /// probe).
  @override
  String get fileMark => '@';
}

const _mark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path '
    'fill-rule="evenodd" d="'
    'M9.27 15.29l7.978-5.897c.391-.29.95-.177 1.137.272.98 2.369.542 '
    '5.215-1.41 7.169-1.951 1.954-4.667 2.382-7.149 1.406l-2.711 1.257c3.889 '
    '2.661 8.611 2.003 11.562-.953 2.341-2.344 3.066-5.539 2.388-8.42l.006.007'
    'c-.983-4.232.242-5.924 2.75-9.383.06-.082.12-.164.179-.248l-3.301 '
    '3.305v-.01L9.267 15.292M7.623 16.723c-2.792-2.67-2.31-6.801.071-9.184 '
    '1.761-1.763 4.647-2.483 7.166-1.425l2.705-1.25a7.808 7.808 0 00-1.829-1'
    'A8.975 8.975 0 005.984 5.83c-2.533 2.536-3.33 6.436-1.962 9.764 1.022 '
    '2.487-.653 4.246-2.34 6.022-.599.63-1.199 1.259-1.682 1.925l7.62-6.815'
    '"/></svg>';
