// Antigravity's mark below, `_mark`, is LobeHub Icons 1.107.0's
// antigravity.svg, its path as LobeHub draws it (@lobehub/icons-static-svg;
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

import 'dart:convert';
import 'dart:math' show max;

import '../agents/agent_program.dart';
import '../agents/effort_slugs.dart';
import '../agents/launch_choices.dart';
import '../agents/left_out.dart';
import '../agents/outside_sessions.dart';
import '../agents/settings_file.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart' show AccountPart;
import '../machine/system_reader.dart';
import '../projects/agent_keeps.dart';
import '../shell_word.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_addresses.dart' show ShellSaid;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/launch_reads.dart';
import '../transcripts/session_titles.dart';
import '../transcripts/turn_failures.dart';
import 'antigravity_adapter.dart';
import 'antigravity_dialog.dart';
import 'antigravity_keeps.dart';
import 'antigravity_reads.dart';
import 'antigravity_sessions.dart';
import 'antigravity_settings.dart';
import 'antigravity_shortcuts.dart';
import 'antigravity_stops.dart';
import 'antigravity_titles.dart';
import 'antigravity_usage.dart';
import 'antigravity_models.dart';
import '../agents/model_part.dart';

/// Antigravity behind the agents' contract (S259; other-agents.md, What
/// each agent offers): its CLI, `agy`, in a terminal in hc as the others
/// run. Nothing of Ruddr's is in its home (S259's answer, Q1 B): its role
/// and Ruddr's skills are the rules of a plugin of Ruddr's, in a folder of
/// the chat's own that its launch adds to its session (agy-instructions/p1
/// A; S337), which it reads at each turn, so nothing is typed of them. It
/// runs no hook of Ruddr's (Q2 A): it tells hc its
/// state itself, its Allow? is its own dialog, and a status line of its
/// session's alone, which its launch names, labels its terminal with its
/// conversation. Its launches update it in the background, as yours do
/// (Q3 A).
final class AntigravityProgram extends AgentProgram {
  const AntigravityProgram();

  @override
  AgentKind get kind => AgentKind.antigravity;

  @override
  String get name => 'Antigravity';

  @override
  String get productName => 'Antigravity CLI';

  /// LobeHub Icons 1.107.0's Antigravity mark (MIT, © LobeHub): Simple Icons
  /// has none of Antigravity's own.
  @override
  String get mark => _mark;

  // 1. Launch and resume.

  @override
  String get command => 'agy';

  /// 35, its rules' folder (S337): its launch adds it, and no longer types
  /// its role and the skills.
  @override
  int get latestLaunch => 35;

  /// Its status line for its session alone, `--settings`, which agy never
  /// saves (S259's probe): `hooks/antigravity/statusline.sh`, given the
  /// conversation it resumes; in the same settings, the folder it runs in
  /// trusted, as you chose it (SPEC §8.3; L314): agy 1.5.22 trusts only the very folder you
  /// trusted, so a launch in a folder inside it would stop at "Do you trust
  /// the contents of this project?" before the agent starts, and agy has no
  /// flag for it (L313's probe); the folder of its rules ([rulesFiles]),
  /// added to its session with `--add-dir` and trusted too (S337's probe);
  /// its model at its effort, one slug ([EffortSlugs.slugOf]), which a
  /// launch doesn't save as your default; and the conversation it resumes.
  /// The tools its role leaves out are deny rules of agy's own,
  /// `action(target)` as `mcp(github/*)`, in the same settings'
  /// `permissions`, after your own [LaunchAsked.settings]' (S386): the
  /// session's take the place of yours, so yours come with them whole.
  @override
  List<String> launchArgv(LaunchAsked asked) {
    final (
      :hooksDirectory,
      :model,
      :effort,
      permissionMode: _,
      picked: _,
      :session,
      newSession: _,
      :cwd,
      instructions: _,
      quiet: _,
      skillsText: _,
      :leftOut,
      :settings,
      :rulesFolder,
      loginFlags: _,
    ) = asked;
    final statusLine = [
      shellWord('$hooksDirectory/$statusLineScript'),
      ?session,
    ].join(' ');
    return [
      command,
      '--settings',
      jsonEncode({
        'statusLine': {'type': 'command', 'command': statusLine},
        if (cwd != null || rulesFolder != null)
          'trustedWorkspaces': [?cwd, ?rulesFolder],
        if (leftOut.tools.isNotEmpty)
          'permissions': denying(settings?['permissions'], leftOut.tools),
      }),
      if (rulesFolder != null) ...['--add-dir', rulesFolder],
      if (model != null) ...['--model', EffortSlugs.slugOf(model, effort)],
      if (session != null) ...[resumeWord, session],
    ];
  }

  /// Its slug holds both, `gemini-4-hydrogen-high`.
  @override
  bool get namesBothInOne => true;

  /// It names its conversation in its first turn (the contract kit's
  /// recording).
  @override
  bool get namesAtFirstTurn => true;

  @override
  String get resumeWord => '--conversation';

  /// The script its status line runs, in the hooks' folder.
  static const statusLineScript = 'antigravity/statusline.sh';

  /// The agent its status line runs your own for, agy's, from its settings
  /// (`ruddr hook statusline`).
  @override
  Map<String, String> launchEnv(LeftOut leftOut) => const {
    AgentProgram.agentKindVariable: 'antigravity',
  };

  @override
  LaunchChoices choicesIn(List<String> argv) {
    // Its effort is part of its model's name.
    final slug = launchChoicesIn(argv, model: const ['--model']).model;
    if (slug == null) return (model: null, effort: null, permissionMode: null);
    final (:model, :effort) = EffortSlugs.split(slug);
    return (model: model, effort: effort, permissionMode: null);
  }

  // 2. Its role and Ruddr's skills.

  /// Its tools, as its own deny rules for the session ([launchArgv]),
  /// S386. No skill: one comes with its plugin, which `agy plugin disable`
  /// turns off for every agy, and a customization folder's `skills.json`
  /// excludes never filter yours, as its agy-customizations docs say
  /// (json_configs.md); its `--settings` takes no key for one. No
  /// connectors: it has none beyond the MCP servers you set, which
  /// `agy mcp disable` turns off for every agy.
  @override
  LeftOut leftOutOf(AgentRole role) =>
      LeftOut(tools: role.toolsOff ?? const []);

  /// Your own settings, `settings.json` in its home: a missing one is no
  /// settings of yours.
  @override
  ({String path, bool optional})? leftOutSettingsIn(
    String hooksDirectory,
    String? home,
  ) => home == null ? null : (path: '$home/settings.json', optional: true);

  /// Its tools, as deny rules merged with your settings' (S386).
  @override
  bool leftOutChangesSettings(LeftOut leftOut) => leftOut.tools.isNotEmpty;

  /// Its role and Ruddr's skills are the rules of Ruddr's plugin `ruddr`,
  /// in the folder its launch adds (agy-instructions/p1 A; S337): plain
  /// Markdown, always on while the plugin is, as agy's own docs say, and
  /// read again at each turn and through a compaction (S337's probe). The
  /// folder holds that plugin alone.
  @override
  Map<String, String> rulesFiles(String rules) => {
    '.agents/plugins/ruddr/plugin.json': jsonEncode({
      'name': 'ruddr',
      'description': "Ruddr's role and skills for this chat.",
    }),
    '.agents/plugins/ruddr/rules/AGENTS.md': rules.endsWith('\n')
        ? rules
        : '$rules\n',
  };

  // 3. Its transcript, read live.

  @override
  TranscriptAdapter adapter({
    bool wholeToolText = false,
    String? home,
    String? logins,
    OnUnread? unread,
    bool ofSubagent = false,
    int? ownFrom,
  }) => AntigravityAdapter(unread: unread);

  @override
  String get timeField => 'created_at';

  /// The files its calls wrote, as its steps' calls name them
  /// ([antigravityWork]).
  @override
  LineWork? workOf(String line) => antigravityWork(line);

  @override
  List<ShellSaid> shellSaidOn(String line) => antigravityShellSaid(line);

  @override
  LineTokens? tokensOf(String line) => antigravityTokens(line);

  @override
  ChoicesReader choicesReader() => AntigravityChoices();

  @override
  bool get versionOnEveryLine => false;

  /// Its commands that outlived their call's wait (S732).
  @override
  BackgroundReader backgroundReaderOf(String path) => AntigravityTasks(path);

  /// Its conversation's own folder, `brain/<id>`, which its [transcript] is in
  /// too (S732).
  @override
  String? commandsPrintIn(String named, {required String transcript}) {
    final at = transcript.indexOf('/.system_generated/');
    if (at < 0) return null;
    final folder = transcript.substring(0, at);
    return named.startsWith('$folder/') ? folder : null;
  }

  @override
  bool get marksCompactionTrigger => false;

  // 4. Its state, where its transcript is, and how it stops.

  /// Its newest progress note in the turn, the words of a step of its
  /// model's that calls a tool, which its transcript labels so
  /// (AntigravityAdapter; other-agents.md, part 4, as Codex's): it reports
  /// hc its state alone while it works (S259's live run).
  @override
  StepWords get stepWords => StepWords.progressNotes;

  /// By the row it works under, "⣷ Generating..." (S732's probe, on
  /// 1.6.4): the words it writes stand right above it, each paragraph
  /// indented, and its transcript holds them once they're whole, with the
  /// calls they end in. While it thinks or waits for its model, what stands
  /// there is its last call, or your message: that is drawn as you wrote it,
  /// from its "> " on, each paragraph past its first indented as its own words
  /// are. So with nothing but [asked] from there down to the row, or, that
  /// start scrolled off, on all of the screen above it, it has written none.
  @override
  AgentStep stepOn(String screen, {String? asked}) {
    final lines = screen.split('\n');
    final row = lines.lastIndexWhere(_workingRow.hasMatch);
    if (row < 0) return AgentStep.none;
    final above = lines
        .take(row)
        .toList()
        .reversed
        .skipWhile((line) => line.trim().isEmpty)
        .takeWhile((line) => line.trim().isNotEmpty)
        .toList()
        .reversed;
    if (above.isEmpty || !above.first.startsWith('  ')) return AgentStep.none;
    if (asked == null) return AgentStep.message;
    final yours = asked.replaceAll(_spaces, '');
    final from = lines.take(row).toList().lastIndexWhere(_yourRow.hasMatch);
    final drawn = lines
        .getRange(max(from, 0), row)
        .join()
        .replaceAll(_spaces, '');
    final waits = from < 0 ? yours.endsWith(drawn) : drawn == '>$yours';
    return waits ? AgentStep.none : AgentStep.message;
  }

  static final _workingRow = RegExp(r'^[\u2801-\u28ff] ');
  static final _yourRow = RegExp('^> ');
  static final _spaces = RegExp(r'\s+');

  @override
  String? Function(String line) get askedOnScreen => antigravityAsked;

  /// Its status line names its model by its name alone; its transcript
  /// names the slug it runs on ([AntigravityChoices]).
  @override
  bool get labelsRunsOn => false;

  /// `~/.gemini/antigravity-cli`.
  @override
  String? homeIn(Map<String, String> environment, String? home) =>
      home == null ? null : '$home/.gemini/antigravity-cli';

  @override
  SessionStore sessionsIn(String home, SystemReader processes) =>
      AntigravitySessions(home, processes);

  @override
  bool get recordsRuns => false;

  /// Its status line labels its terminal with the conversation agy names
  /// in its input (`ruddr.s.<id>`), once agy runs it, as Claude's
  /// SessionStart hook labels Claude's.
  @override
  bool get labelSaysLoaded => true;

  /// Its sessions, counted on the disk as their folders' (AntigravityKeeps; S388),
  /// nothing of its moved or rewritten by a rename.
  @override
  FolderKeeps folderKeepsIn(
    Map<String, String> environment,
    String? home, {
    int? userId,
    void Function(String message)? log,
  }) => AntigravityKeeps(home: homeIn(environment, home), log: log);

  /// A turn that failed ends at hc's error, its tries in it its
  /// transcript's (S359; [antigravityStopAt]).
  @override
  TurnFailure? stopAtError(ErrorRest rest) => antigravityStopAt(rest);

  // 5. Its asks, and whether its limit asks a question.

  /// What its own mode doesn't run asks on its own dialog, which agy tells
  /// hc as a permission it's blocked on, so its Allow? is that dialog's
  /// card, answered by its keys ([dialogAnswer]; other-agents/p12 A).
  @override
  bool get hasAllowHook => true;

  @override
  ToolKind askedKind(String tool) => antigravityToolKind(tool);

  /// Its dialog's keys, read off the options its [screen] shows
  /// ([AntigravityDialog]); a deny's [reason] goes after them, at the
  /// question it asks then, or an empty line to skip it.
  @override
  ({List<String> keys, String? words})? dialogAnswer({
    required bool allow,
    required String screen,
    String? reason,
  }) => switch (const AntigravityDialog().keyOn(screen, allow: allow)) {
    final key? => (keys: [key], words: allow ? null : reason?.trim() ?? ''),
    null => null,
  };

  // 6. Its commands.

  @override
  bool get compactsWhenIdle => false;

  /// A call you deny on its dialog gets no result, nor its turn an end:
  /// agy writes no step for it (S259's probe). Nor does one your Esc stops
  /// (S732's probe): hc's rest ends either.
  @override
  bool get transcriptEndsEveryCall => false;

  @override
  String get compactLine => '/compact';

  @override
  LostEnter get lostEnter => const LostEnter(
    'Antigravity',
    antigravityBox,
    pasted: '[Pasted text #',
  );

  @override
  bool Function(String screen) get panelOn => antigravityPanelOn;

  /// None: a typed `/model` saves your default model (S259's probe), so a
  /// pick goes in as a relaunch ([picksByRelaunch]).
  @override
  List<PickStep> pickSteps(({String model, String effort}) pick) => const [];

  /// Its launch names the model with its effort (`--model <slug>`) and
  /// saves nothing of yours, so a pick goes in as a relaunch at its rest,
  /// its conversation resumed on it.
  @override
  bool get picksByRelaunch => true;

  // 7. Its models and their efforts.

  @override
  ModelPart get models => const AntigravityModels();

  @override
  AgentSettings settingsIn(
    String? home, {
    void Function(String message)? log,
  }) => const AntigravitySettings();

  @override
  bool get windowInSettings => false;

  // 8. Its usage windows.

  /// Its `agy usage`, by model group (AntigravityAccount).
  @override
  AccountPart get account => const AntigravityAccount();

  // 9. Its version and log in.

  /// Its login's token, `antigravity-oauth-token`, in its home.
  @override
  String loginFileIn(String home) => '$home/antigravity-oauth-token';

  @override
  String get loginHow => 'Run `agy` in a terminal and follow its login link';

  /// `agy login` (S580's probe): with a display named, it opens its page
  /// through `xdg-open`, and its page comes back to it on localhost.
  @override
  List<String> get ownLoginFlags => const ['login'];

  /// With no display named, its login says "Browser sign-in isn't
  /// available here (no graphical display available)" and asks for a code
  /// pasted into its terminal (S580's probe).
  @override
  Map<String, String> get ownLoginEnvironment => const {'DISPLAY': ':0'};

  // 10. Its sessions' titles.

  /// Its conversations' titles, `annotations/<conversation>.pbtxt` in its
  /// home (L337; AntigravityTitles).
  @override
  TitleIndex titleIndexIn(String home, {void Function(String message)? log}) =>
      AntigravityTitles(home, log: log);

  // 12. Its skills and commands.

  /// Its `/skills`, and its ACP agent's commands (AntigravityShortcuts).
  @override
  ShortcutPart get shortcuts => const AntigravityShortcuts();

  /// Its `/model` and `/effort`, whose pickers are in its terminal, and
  /// whose choice saves your default: its card picks for it (picker.md).
  @override
  Set<String> keptCommands(String? version) => const {'model', 'effort'};

  @override
  Set<String> get cardCommands => const {'model', 'effort'};
}

const _mark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path '
    'fill-rule="evenodd" d="'
    'M21.751 22.607c1.34 1.005 3.35.335 1.508-1.508C17.73 15.74 18.904 1 '
    '12.037 1 5.17 1 6.342 15.74.815 21.1c-2.01 2.009.167 2.511 1.507 1.506 '
    '5.192-3.517 4.857-9.714 9.715-9.714 4.857 0 4.522 6.197 9.714 9.715z'
    '"/></svg>';
