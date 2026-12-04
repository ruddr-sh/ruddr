import 'dart:io';

import '../agents/agent_program.dart';
import '../agents/effort_slugs.dart';
import '../agents/left_out.dart';
import '../agents/outside_sessions.dart';
import '../agents/settings_file.dart';
import '../agents/shortcut_part.dart';
import '../generated/protocol.dart';
import '../machine/provider_accounts.dart' show AccountPart;
import '../machine/system_reader.dart';
import '../projects/agent_keeps.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/launch_reads.dart';
import 'cursor_adapter.dart';
import 'cursor_hooks.dart';
import 'cursor_reads.dart';
import 'cursor_sessions.dart';
import 'cursor_settings.dart';
import 'cursor_shortcuts.dart';
import 'cursor_usage.dart';

/// Cursor behind the agents' contract (S187; other-agents.md, What each
/// agent offers): its CLI, `cursor-agent`, in a terminal in hc as the
/// others run, launched through `hooks/cursor/launch.sh`, which gives its
/// hooks its terminal and follows its store into its chat's transcript.
final class CursorProgram extends AgentProgram {
  const CursorProgram();

  @override
  AgentKind get kind => AgentKind.cursor;

  @override
  String get name => 'Cursor';

  @override
  String get productName => 'Cursor Agent';

  /// Cursor's own mark, filled, as Simple Icons 15 draws it (CC0).
  @override
  String get mark => _mark;

  // 1. Launch and resume.

  @override
  String get command => 'cursor-agent';

  /// 33, the reviewer's findings and pass in the ruddr skill (S310), as
  /// 32, where a page's file goes (S305): Cursor reads its plugins' skills
  /// as it starts (`--plugin-dir`), so a skill's change reaches a running
  /// Cursor by its relaunch, with no line telling it, as a running
  /// Claude's has (S289); 1 until 32, which left a Cursor launched before
  /// 27 to 31 on their old skill.
  @override
  int get latestLaunch => 33;

  /// Its launch (`hooks/cursor/launch.sh`), then Cursor's own arguments:
  /// its plugins, each for its session alone (other-agents.md, *Nothing of
  /// Ruddr's is global*), the hooks' that report its status and Ruddr's
  /// skills', and for a chat's own agent the quiet skill's; the folder it
  /// runs in trusted, as you chose it; its model at its effort, one slug
  /// ([EffortSlugs.slugOf]); and the chat it resumes.
  @override
  List<String> launchArgv(LaunchAsked asked) {
    final (
      :hooksDirectory,
      :model,
      :effort,
      permissionMode: _,
      :session,
      cwd: _,
      instructions: _,
      :quiet,
      skillsText: _,
      leftOut: _,
      hooksSettings: _,
    ) = asked;
    return [
      '$hooksDirectory/$launchScript',
      '--plugin-dir',
      '$hooksDirectory/cursor',
      '--plugin-dir',
      '$hooksDirectory/plugin',
      if (quiet) ...['--plugin-dir', '$hooksDirectory/quiet'],
      '--trust',
      if (model != null) ...['--model', EffortSlugs.slugOf(model, effort)],
      if (session != null) ...[resumeWord, session],
    ];
  }

  @override
  String get resumeWord => '--resume';

  /// The script its terminal runs, in the hooks' folder.
  static const launchScript = 'cursor/launch.sh';

  /// The agent its hooks act for (`hooks/cursor/on-event.sh`), as Ruddr's
  /// other hooks, which Cursor runs too from Claude Code's settings, act
  /// only for theirs.
  @override
  Map<String, String> launchEnv(LeftOut leftOut) => const {
    AgentProgram.agentKindVariable: 'cursor',
  };

  @override
  ({String? model, String? effort, String? permissionMode}) choicesIn(
    List<String> argv,
  ) {
    for (var i = 0; i + 1 < argv.length; i++) {
      if (argv[i] != '--model') continue;
      final (:model, :effort) = EffortSlugs.split(argv[i + 1]);
      return (model: model, effort: effort, permissionMode: null);
    }
    return (model: null, effort: null, permissionMode: null);
  }

  // 2. Its role and Ruddr's skills.

  @override
  LeftOut leftOutOf(AgentRole role) => const LeftOut();

  /// The prompt's and the stop's entries in your own `hooks.json`, without
  /// which Cursor runs neither of its plugin's hooks, added where missing
  /// with no OK asked ([installCursorEventHooks]; other-agents/p11 A, L242).
  /// A file that isn't Cursor's hooks object is left as it is, and the
  /// launch goes on, its path and why in the log.
  @override
  Future<void> prepareLaunch(
    String home,
    void Function(String line) log,
  ) async {
    final file = '$home/hooks.json';
    try {
      final done = await installCursorEventHooks(cursorHome: home);
      if (done == CursorHooksInstall.installed) {
        log('cursor: added the prompt\'s and the stop\'s entries to $file');
      }
    } on FormatException catch (error) {
      log(
        'cursor: left $file as it is, with no prompt\'s or stop\'s '
        'entries: ${error.message}',
      );
    } on FileSystemException catch (error) {
      log(
        'cursor: no prompt\'s or stop\'s entries in $file: '
        '${error.message}, ${error.path}',
      );
    }
  }

  /// Its role is the chat's first message, and goes again after each
  /// summary (other-agents/p8 B): no rule file of Cursor's reaches its
  /// session alone.
  @override
  bool get takesRoleAsText => true;

  /// Its `preCompact` hook labels its summary (`hooks/cursor/on-event.sh`).
  @override
  bool get hookTellsSummary => true;

  // 3. Its transcript, read live.

  @override
  TranscriptAdapter adapter({bool wholeToolText = false}) =>
      const CursorAdapter();

  @override
  LineWork? workOf(String line) => cursorWork(line);

  @override
  ChoicesReader choicesReader() => CursorChoices();

  @override
  bool get versionOnEveryLine => false;

  @override
  BackgroundReader backgroundReaderOf(String path) => NoBackground(path);

  @override
  bool get marksCompactionTrigger => false;

  // 4. Its state, where its transcript is, and how it stops.

  /// None (S255): its hooks tell hc its state alone, and its store marks
  /// none of its words a progress note.
  @override
  StepWords get stepWords => StepWords.none;

  @override
  bool get labelsRunsOn => false;

  /// `~/.cursor`.
  @override
  String? homeIn(Map<String, String> environment, String? home) =>
      home == null ? null : '$home/.cursor';

  @override
  SessionStore sessionsIn(String home, SystemReader processes) =>
      CursorSessions(home, processes);

  @override
  bool get recordsRuns => false;

  /// Its launch labels its terminal with its chat (`ruddr.s.<id>`), as
  /// Claude's SessionStart hook labels Claude's.
  @override
  bool get labelsItsSession => true;

  @override
  FolderKeeps? folderKeepsIn(
    Map<String, String> environment,
    String? home, {
    int? userId,
    void Function(String message)? log,
  }) => null;

  // 5. Its asks, and whether its limit asks a question.

  /// What its allowlist doesn't hold asks on its own screen, which its
  /// hooks tell hc as a permission it's blocked on (`hooks/cursor/
  /// allow.sh`), so its Allow? is its own dialog's card, answered by its
  /// keys ([dialogAnswer]; other-agents/p12 A). Your allowlist, and your
  /// approval mode, decide what asks: Ruddr sets nothing of yours.
  @override
  bool get hasAllowHook => true;

  /// Its dialog's keys (S187's probe), whatever its [screen] shows, as
  /// they choose its options by their own letters: `y` runs the command
  /// once; `n` skips it, then asks what to tell the agent instead, which
  /// takes your reason, or an empty line to skip it with none.
  @override
  ({List<String> keys, String? words}) dialogAnswer({
    required bool allow,
    required String screen,
    String? reason,
  }) => allow
      ? (keys: const ['y'], words: null)
      : (keys: const ['n'], words: reason?.trim() ?? '');

  // 6. Its commands.

  @override
  bool get compactsWhenIdle => false;

  @override
  bool get compactTakesFocus => false;

  /// `/summarize`, bare: its focus goes after it.
  @override
  String compactLine(String focus) => '/summarize';

  /// None: its `/model` takes no effort, only its own picker sets one
  /// (S187's probe), so a pick goes in as a relaunch ([picksByRelaunch]).
  @override
  List<PickStep> pickSteps(({String model, String effort}) pick) => const [];

  /// Its launch names the model with its effort (`--model <slug>`), so a
  /// pick goes in as a relaunch at its rest, its chat resumed on it, its
  /// context kept (other-agents, S187 answer).
  @override
  bool get picksByRelaunch => true;

  // 7. Its models and their efforts.

  @override
  AgentSettings settingsIn(
    String? home, {
    void Function(String message)? log,
  }) => CursorSettings(
    cursorConfigFile(home == null ? null : '$home/cli-config.json', log: log),
  );

  @override
  bool get windowInSettings => false;

  // 8. Its usage windows.

  /// Its dashboard endpoint, as your Cursor status line reads it (p2 A).
  @override
  AccountPart get account => const CursorAccount();

  // 9. Its version and log in.

  /// Its login, `~/.config/cursor/auth.json`, in the home its own,
  /// `~/.cursor`, is in.
  @override
  String loginFileIn(String home) =>
      '${home.endsWith('/.cursor') ? home.substring(0, home.length - '/.cursor'.length) : '$home/..'}'
      '/.config/cursor/auth.json';

  @override
  String get loginHow => 'Run `cursor-agent login` in a terminal';

  // 12. Its skills and commands.

  /// Its ACP agent's `available_commands_update` (CursorShortcuts).
  @override
  ShortcutPart get shortcuts => const CursorShortcuts();

  /// Its `/model`, whose picker is in its terminal: its card picks for it
  /// (picker.md). Its terminal's other built-ins, which its ACP agent
  /// doesn't list, the box never offers.
  @override
  Set<String> keptCommands(String? version) => const {'model'};

  @override
  Set<String> get cardCommands => const {'model'};
}

const _mark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="'
    'M11.503.131 1.891 5.678a.84.84 0 0 0-.42.726v11.188'
    'c0 .3.162.575.42.724l9.609 5.55a1 1 0 0 0 .998 0l9.61-5.55'
    'a.84.84 0 0 0 .42-.724V6.404a.84.84 0 0 0-.42-.726L12.497.131'
    'a1.01 1.01 0 0 0-.996 0M2.657 6.338h18.55c.263 0 .43.287.297.515'
    'L12.23 22.918c-.062.107-.229.064-.229-.06V12.335'
    'a.59.59 0 0 0-.295-.51l-9.11-5.257c-.109-.063-.064-.23.061-.23'
    '"/></svg>';
