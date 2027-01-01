import 'package:meta/meta.dart';
import 'package:ruddr_client/text_way.dart';

import '../generated/protocol.dart';
import '../machine/provider_accounts.dart' show AccountPart;
import 'model_part.dart';
import '../machine/system_reader.dart';
import '../machine/usage_reading.dart';
import '../transcripts/adapter.dart';
import '../transcripts/chat_addresses.dart' show ShellSaid;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/entry.dart' show Enqueued, ImagedLine, TranscriptEntry;
import '../transcripts/launch_reads.dart';
import '../transcripts/session_titles.dart';
import '../transcripts/subagent_runs.dart';
import '../transcripts/transcript_mirror.dart';
import '../transcripts/turn_failures.dart';
import '../transcripts/typed_images.dart' show LineImages;
import 'feature_part.dart';
import 'left_out.dart';
import 'limit_questions.dart';
import 'trust_questions.dart';
import 'outside_sessions.dart';
import '../projects/agent_keeps.dart';
import 'server_hc.dart';
import 'settings_file.dart';
import 'shortcut_part.dart';
import '../transcripts/goal_book.dart' show GoalFact, GoalStands;

/// How many columns an agent's terminal needs for the readers of its
/// screen (S228; terminal.md, *Its size*): the parts below that read it,
/// its limit's question ([AgentProgram.limitQuestion]), its queue's box
/// ([AgentProgram.queuePull]), its dialog's answer
/// ([AgentProgram.dialogAnswer]) and the picks' question
/// ([AgentProgram.asksToSwitch]). Their longest line, the limit
/// question's wait with its reset, is about 68: at 56, Claude 2.1.332
/// wraps it, its reset on the next line. Each size of a terminal the
/// server relays says whether it's narrower than this
/// (live_terminal.dart), and the app says so.
const readersColumns = 100;

/// The agents' contract (S180; other-agents.md, *The contract*): the twelve
/// parts any agent offers, which Ruddr's pieces speak to, never naming an
/// agent. Each agent's folder implements it, `lib/src/<agent>/`, with its
/// launch, its transcript reader, its hooks' writers, its usage and models
/// readers; the registry lists them ([programOf], agent_programs.dart).
/// Adding an agent adds a folder, its kit and a row in the registry, and
/// nothing above them changes.
///
/// What an agent lacks it says once, by the part that would do it, which
/// [can] reads, and each piece shows the absence its own way: with no
/// Allow? hook, its screen is forwarded.
abstract base class AgentProgram {
  const AgentProgram();

  // Who it is: the descriptor the app draws it from.

  /// Its kind on the wire.
  AgentKind get kind;

  /// Its name, as the app and Ruddr's lines name it: Claude, Codex.
  String get name;

  /// Its program's name, as a version line names it: Claude Code, Codex.
  String get productName;

  /// Its own mark, an SVG on a 24-unit grid (p2 n2).
  String get mark;

  /// What it can do of what an agent may lack, each as the one part that
  /// does it says, there or not: its Allow? hook ([hasAllowHook]), its
  /// permission hook's asks while it works ([hasPermissionHook]), its
  /// questions ([asksQuestions]), its limit's question ([limitQuestion]),
  /// its subscriptions, every agent's that takes a credential by process
  /// ([credentialVariable]; S383): tokens you paste, or login files where
  /// that's its credential ([credentialIsFile]), its account's resets
  /// (AccountPart.resets), its warm cache ([cacheLife]), its history's
  /// expiry ([historyRule]), its queue's pull ([queuePull]), its lists
  /// ([shortcuts]), each of a role's keys its launch leaves out what it
  /// names by ([leftOutOf] of a role that sets them all, S386), where
  /// a pick saves your default ([switchSavesDefault],
  /// [launchSavesDefault]), its loop ([keepsLoops]; S531), its sign-in's
  /// menu ([signInAsksHow]; A449), and that it takes a chat over from another
  /// agent, as each does (S656). Its goal, which its account's models may
  /// take from it, is its [descriptorFor] them.
  @nonVirtual
  Set<AgentCan> get can => {
    if (hasAllowHook) AgentCan.allowHook,
    if (hasPermissionHook) AgentCan.permissionHook,
    if (asksQuestions) AgentCan.questions,
    if (limitQuestion != null) AgentCan.limitQuestion,
    if (credentialVariable != null)
      credentialIsFile ? AgentCan.loginSubscriptions : AgentCan.subscriptions,
    if (signInFlags != null && signInAsksHow) AgentCan.signInMenu,
    if (account?.resets != null) AgentCan.resets,
    if (cacheLife != null) AgentCan.warmCache,
    if (historyRule != null) AgentCan.historyExpiry,
    if (queuePull != null) AgentCan.queuePull,
    if (shortcuts != null) AgentCan.lists,
    ...leftOutOf(_everyKey).keysTaken,
    if (switchSavesDefault) AgentCan.switchSavesDefault,
    if (launchSavesDefault) AgentCan.launchSavesDefault,
    if (keepsLoops) AgentCan.loops,
    AgentCan.takesOver,
  };

  /// A role that sets each key a role's file can leave out by, to a name
  /// any agent's switch takes ([can]).
  static final _everyKey = AgentRole(
    name: 'every-key',
    agent: AgentKind.unknown,
    skillsOff: const ['x'],
    toolsOff: const ['x'],
    connectorsOff: true,
    featuresOff: const ['x'],
  );

  /// The descriptor of it the app reads (`agents.descriptors`), its Main
  /// listing [models], null for a list never read: what it [can] do, and
  /// whether its goal is set there ([setsGoals]; S534); with the accounts whose
  /// chats set one, [goalsOn], for one whose goal goes by each one's models
  /// (ModelReads.goalsOn). Whether it's [here] and [signedIn] is this
  /// machine's (AgentsHere; A652).
  AgentDescriptor descriptorFor(
    List<ReadModel>? models, {
    List<String>? goalsOn,
    bool? here,
    bool? signedIn,
  }) => AgentDescriptor(
    kind: kind,
    name: name,
    program: productName,
    mark: mark,
    can: [
      for (final each in AgentCan.values)
        if (each == AgentCan.goals ? setsGoals(models) : can.contains(each))
          each,
    ],
    goalsOn: goalsOn,
    here: here,
    signedIn: signedIn,
    compactsWhenIdle: compactsWhenIdle,
    skillMark: shortcuts == null ? null : skillMark,
    commandMark: shortcuts == null ? null : commandMark,
    fileMark: fileMark,
  );

  // 1. Launch and resume.

  /// Its program, as its launch names it and as the machine finds it on
  /// its PATH: `claude`, `codex`.
  String get command;

  /// The newest launch version that changed its launch (SPEC §8.6;
  /// LaunchRecipe.latestFor): one launched under an older one is behind.
  int get latestLaunch;

  /// A mark of what its [home] gives a launch of it that the agent reads
  /// only as it starts, which its terminal carries
  /// (LaunchRecipe.homeLabel); null for nothing. One running whose mark
  /// isn't its home's now is behind its home, as one under an older launch
  /// is (§8.6; AgentService.behind): Codex's permission hook, which the
  /// installer adds to its `hooks.json` with your OK, at any time (S189).
  String? homeMark(String home) => null;

  /// Its program's command line for a launch of [asked], after the shell
  /// that runs it (LaunchRecipe.forAgent).
  List<String> launchArgv(LaunchAsked asked);

  /// Whether its launch names its model and its effort in one word, as
  /// Antigravity's slug does, so that neither goes alone: the server fills
  /// in the other (ModelLists.filledIn; A526).
  bool get namesBothInOne => false;

  /// Whether its launch names the new session it starts, which the server
  /// picks for it ([LaunchAsked.newSession]), as Grok's `-s` does (S317).
  /// Else the agent picks its own.
  bool get picksSession => false;

  /// Whether it names its session only as its first turn begins, as Codex
  /// and Antigravity do (S770): at rest with none named, it has begun
  /// nothing. Else it names it as it starts.
  bool get namesAtFirstTurn => false;

  /// The session [argv], its command line as hc keeps it, starts or
  /// resumes, where it names it: Grok's `-s` or `--resume` (S317), which
  /// the server labels its terminal with as its hooks would
  /// (TranscriptMirrors); null for one that names none, as an agent's whose
  /// hooks tell its session.
  ({String id, bool resumed})? sessionIn(List<String> argv) => null;

  /// What its launch's environment adds for what its role leaves out
  /// ([leftOut]), beside Ruddr's own variables.
  Map<String, String> launchEnv(LeftOut leftOut) => const {};

  /// What its launch's environment sets of the agent's own ways, each as
  /// your own settings in its [home] leave it, one you chose there yours:
  /// Claude's suggestion of your next message, which Ruddr never shows, off
  /// (S680), and how many times it tries a lost connection before Ruddr
  /// takes over (S716). Nothing for an agent with none.
  Map<String, String> launchWaysIn(String? home) => const {};

  /// The variable that names which agent a launch is, for the hooks that
  /// more than one agent runs, and the CLI's status line (`ruddr hook
  /// statusline`), which Claude's and Antigravity's call.
  static const agentKindVariable = 'RUDDR_AGENT_KIND';

  /// The model, effort and permission mode a launch passed in [argv], its
  /// command line as hc keeps it; null for one it didn't pass.
  LaunchChoices choicesIn(List<String> argv);

  /// The word its command line names the session it resumes after, as
  /// [launchArgv] writes it: Claude's and Grok's `--resume`, Codex's
  /// `resume`, Antigravity's `--conversation`.
  String get resumeWord;

  /// The session a launch resumed, as [argv], its command line as hc keeps
  /// it, names it after [resumeWord] (S314): the one its agent runs on
  /// from its start, as a resume keeps its session's id (§8.5), before the
  /// agent reports it, which Codex does only as its first turn begins.
  /// Null for a fresh launch's, which names none.
  String? resumedIn(List<String> argv) {
    final at = argv.indexOf(resumeWord);
    return at < 0 || at + 1 == argv.length ? null : argv[at + 1];
  }

  // 2. Its role and Ruddr's skills.

  /// Prepares its [home] before each launch of it, and by nothing else
  /// (S952; AgentService), logging to [log] what it wrote or couldn't: Codex's rule that lets a member run
  /// its `ruddr unit` verbs and its sends with no approval (S107, L161).
  Future<void> prepareHome(String home, void Function(String line) log) async {}

  /// Takes what Ruddr wrote of its own in its [home] back out of it, as Ruddr
  /// is removed (L709), logging to [log] what went, and what couldn't and
  /// why: Codex's alone, as the others are given all of Ruddr's at their
  /// launch. What you chose through Ruddr, as a model, or a folder it trusts,
  /// is yours, and stays.
  Future<void> leaveHome(String home, void Function(String line) log) async {}

  /// What [role]'s agents leave out on it (S121, S124, S386): of a role's
  /// keys, those it has a switch for, each through it; a key it has none
  /// for leaves out nothing, and its descriptor says it can't ([can]).
  LeftOut leftOutOf(AgentRole role);

  /// How it's asked which of the features a launch turns off it has (S631;
  /// FeatureReads), a role's and Ruddr's own (L661), for one that refuses
  /// to start on a name it doesn't know, as Codex does; null for an agent
  /// that starts on any.
  FeaturePart? get features => null;

  /// The settings file its launch passes merged with what its role leaves
  /// out (leftOutChangesSettings), under the hooks' folder [hooksDirectory]
  /// or its own [home], and whether a missing one reads as no settings
  /// ([optional]): Claude's the hooks' `claude-settings.json`, which every
  /// launch loads (§8.1), and Antigravity's your own `settings.json`, whose
  /// permissions its `--settings` takes with the role's (S386). Null for an
  /// agent whose launch merges none, and for one whose [home] the server
  /// didn't find.
  ({String path, bool optional})? leftOutSettingsIn(
    String hooksDirectory,
    String? home,
  ) => null;

  /// Whether Ruddr's skills reach it as text in its instructions
  /// (TaughtSkills), for an agent with no plugins, as Codex: its session is
  /// typed them again when they change, and a role may start it fresh then
  /// (StartsFresh.onSkillsChange). Claude's plugins teach it.
  bool get takesSkillsAsText => false;

  /// How it gives one of Ruddr's calls its text (S609): piped in, unless its
  /// rule runs a call unasked by the call's own words alone, as Codex's
  /// (docs/probes/s107-probe.txt), which a here-document keeps off it. The
  /// skills it's taught as text, what a call prints and its launch's variable
  /// ([TextWay.variable]), which the CLI's help and refusals read, all name
  /// this way alone.
  TextWay get textWay => TextWay.piped;

  /// The name its Skill tool loads the skill in [folder] by, a skill of
  /// one of Ruddr's plugins, as the plugin's files tell (S289;
  /// SkillLines); null for an agent that loads no skill by name, and for a
  /// plugin whose files name none. A file it can't read throws.
  Future<String?> skillNameOf(String folder) async => null;

  /// Whether its role's body reaches it as text typed into its session,
  /// its first message, and again after each summary its hooks label its
  /// terminal with (LaunchRecipe.summarizedLabel; other-agents/p8 B), as
  /// Antigravity's did (S259) until its folder of rules ([rulesFiles],
  /// S337); Claude's, Codex's and Grok's launches give it them.
  bool get takesRoleAsText => false;

  /// Whether its launch gives it its role and Ruddr's skills
  /// ([takesSkillsAsText]) in its own instructions, which a resume keeps as
  /// its session began, so a role or skills that changed since go in as
  /// text, one message of both, as Grok's do (S317; other-agents.md,
  /// *Grok's role is its launch's `--rules`*); Antigravity's are the rules
  /// of its folder, which it reads at each turn ([rulesFiles], S337).
  bool get roleChangesAsText => false;

  /// The files of the folder of Ruddr's its launch adds to its session
  /// ([LaunchAsked.rulesFolder]), by their paths in it: a plugin whose
  /// rules are [rules], its role's body, where it has one, then Ruddr's
  /// skills (S337), as Antigravity's, which reads the rules of a plugin in
  /// a folder `--add-dir` adds again at each turn, and through a
  /// compaction (S337's probe). Ruddr writes the folder whole at each
  /// launch and at each change of its role or the skills, and types
  /// nothing of them. Null for an agent its launch or its messages give
  /// them.
  Map<String, String>? rulesFiles(String rules) => null;

  /// Whether its transcript ends every call it starts, with the call's
  /// result or its turn's end, as Claude's and Codex's do; not
  /// Antigravity's, which writes neither for a call you deny on its dialog
  /// (S259, round 2), nor ends a turn your Esc stopped (S732): at its rest,
  /// its chat's row runs none of its calls (ChatList), and its record's turn
  /// is over.
  bool get transcriptEndsEveryCall => true;

  /// Whether its status line names the file its session's transcript is in
  /// now (S778; SessionStarts.named), as Claude's does.
  bool get statusLineNamesTranscript => false;

  /// When a subagent of the session whose transcript is [transcript] last
  /// wrote (S823): each has a file of its own, as Claude's do, whose answers
  /// the session's own transcript doesn't hold. Null for an agent whose
  /// subagents keep none, or a session with none.
  Future<DateTime?> subagentsWroteAt(String transcript) async => null;

  /// Whether its transcript tells when each call ended, as every agent's
  /// does but Grok's, whose store keeps its calls without their results
  /// (grok/p2 B): there, the newest call with nothing after it is the one
  /// its agent ran as its terminal ended in a call (S699).
  bool get transcriptTellsCallEnds => true;

  /// Whether a relaunch onto a changed role compacts it once it's in
  /// (S133), as Codex's, whose resume keeps a session's first developer
  /// instructions.
  bool get compactsForNewRole => false;

  /// Whether what [leftOut] leaves out changes the settings its launch
  /// passes ([leftOutSettingsIn]), so a launch reads them to pass them
  /// changed: Claude's skills and tools (S121), Antigravity's tools (S386).
  bool leftOutChangesSettings(LeftOut leftOut) => false;

  // 3. Its transcript, read live.

  /// Its transcripts' reader; one whose items carry each tool's text whole
  /// when [wholeToolText] (adapterFor). [home] is its agent's own home, Main's,
  /// and [logins] the folder its subscriptions' own are in, where the server
  /// knows them, for what its lines leave in a file of one of them, as Codex's
  /// do a long goal's words (S786). [unread] hears each name its lines hold that
  /// it neither reads nor leaves out on purpose (S848; passedOver). One made
  /// [ofSubagent] reads a subagent's own transcript, its lines alone
  /// ([SubagentRecords]; S976): what its agent asked of it is that agent's
  /// message, never yours, and what's before the ordinal [ownFrom], a copy of
  /// that agent's own lines, none of its ([SubagentRecord]).
  TranscriptAdapter adapter({
    bool wholeToolText = false,
    String? home,
    String? logins,
    OnUnread? unread,
    bool ofSubagent = false,
    int? ownFrom,
  });

  /// [line], a message whose images its transcript doesn't name
  /// ([TranscriptEntry.imaged]), read again by which they are, [known] from what
  /// Ruddr typed (S919): Claude's alone.
  TranscriptEntry imagedAs(ImagedLine line, LineImages known) =>
      throw UnsupportedError('its transcript names its images');

  /// [enqueued], as [imagedAs] reads a line.
  Enqueued enqueuedAs(Enqueued enqueued, LineImages known) => enqueued;

  /// What a line of its transcript that leaves what was said in a file of its
  /// agent's holds, as written, which [adapter] reads it from (S786): a cheap
  /// test, for a search of its lines' own bytes (S805; FindScan). Null for an
  /// agent whose lines hold all that was said.
  String? get wordsInFileMark => null;

  /// The field of its transcript's lines that says when each was written: its
  /// first line's is when its session began (S1001; firstTimeIn).
  String get timeField => 'timestamp';

  /// What [line] of its transcript tells of its work (S130; workOf).
  LineWork? workOf(String line);

  /// What [line] of its transcript says of the shell commands it ran (S1027;
  /// chat_addresses.dart), each whole: none for any other line, and never what
  /// one printed for an agent whose record holds none of it, as Grok's.
  List<ShellSaid> shellSaidOn(String line);

  /// When the turn that [line] of its transcript starts began (S1027), for an agent
  /// whose record may name a command by one id at its start and by another, or none,
  /// at its end ([shellSaidOn]); null for any other line, and for any other agent.
  DateTime? turnStartOn(String line) => null;

  /// What a line that [turnStartOn] tells anything of holds, as written: a cheap
  /// test, for a search of its transcript's own bytes (S1050). Null for an agent
  /// whose lines tell none.
  String? get turnStartMark => null;

  /// What [line] of its transcript tells of a request's tokens (S357;
  /// tokensOf): input, cache and output together, as its record gives
  /// them.
  LineTokens? tokensOf(String line);

  /// What [line] of its transcript tells of its goal or its loop (S531;
  /// GoalBook), in order; none for an agent that has neither, or a line
  /// that tells nothing of them.
  List<GoalFact> goalFactsOf(String line) => const [];

  /// The rule [goalFactsOf] reads by, raised as it tells what it didn't
  /// before, so a transcript read by another is read anew (S534).
  int get goalFactsRule => 0;

  /// Whether it keeps a goal Ruddr reads, its facts [goalFactsOf] tells
  /// (S531): Claude's, Grok's and Codex's.
  bool get keepsGoals => false;

  /// Whether its `/goal` sets one where its account lists [models], null for
  /// a list never read (S534; AgentCan.goals): Codex's sets none where one of
  /// them has its persistent mode. A goal it keeps already shows all the same.
  bool setsGoals(List<ReadModel>? models) => keepsGoals;

  /// Whether [setsGoals] goes by the models, so each of its accounts' own are
  /// read (S534; ModelReads.followAccounts): Codex's.
  bool get goalsByModels => false;

  /// The goal of its session [session], as its own store in [home], its
  /// home, holds it now (S534): one of a null state for none, its words from a
  /// file of one of its homes too, as [adapter] reads them. Null for an agent
  /// whose lines alone tell its goal, and where its store can't be read.
  GoalStands? goalHeldIn(String home, String session, {String? logins}) => null;

  /// When the goal of each of [sessions] that isn't over last changed in its
  /// own store under [home], by its session: what [goalHeldIn] tells of each,
  /// in one read of that store for them all (S868), made off the server's
  /// loop. None for a session with none there.
  Map<String, DateTime> goalsHeldAt(String home, List<String> sessions) =>
      const {};

  /// Whether its own store tells its goal as it stands ([goalHeldIn]), its
  /// lines only who changed it (S534): Codex's.
  bool get storeTellsGoal => false;

  /// Whether it keeps a loop Ruddr reads, its facts [goalFactsOf] tells
  /// (S531; AgentCan.loops): Claude's and Grok's.
  bool get keepsLoops => false;

  /// The words its `/goal` takes for itself rather than a goal's
  /// condition, as `clear`, which set no goal (A375): none for an agent
  /// whose goal Ruddr doesn't read.
  Set<String> get goalWords => const {};

  /// What its goal takes from the strip standing [state], each its
  /// `/goal`'s (S531; ChatGoal.actions), in the strip's order: none for an
  /// agent whose goal Ruddr doesn't read.
  List<GoalAction> goalActionsOf(ChatGoalState state) => const [];

  /// Whether a resume drops its loops at an interval too, which Ruddr sets
  /// again with their words and their interval, as it sets again a loop at
  /// its own pace (S541; goals.md, A resume brings each back as it ran):
  /// Grok's, each of whose loops runs as a command of its process, which
  /// ends with it (S530). Claude's resume drops its loop at its own pace
  /// alone, its cron jobs coming back with its session (L461, S532).
  bool get resumeDropsTimedLoops => false;

  /// Whether its process's end pauses its goal, active until then, which a
  /// resume puts back going with its `/goal resume` (S541; S530's probe):
  /// Grok's. Its goal's pause by you stays as it was.
  bool get endPausesGoal => false;

  /// Whether the stop of its turn, with its [stopKey], pauses its goal, which
  /// the resume after a pause of Ruddr's puts back going with its `/goal
  /// resume` (S534): Codex's and Grok's; or, with none, with a line of
  /// Ruddr's (S787; [resumesGoalByCommand]): Claude's, which waits for a
  /// message once its turn is stopped (L182).
  bool get stopPausesGoal => false;

  /// Whether its `/goal resume` puts its goal back going. Claude has none: a
  /// turn goes on toward its goal, whatever starts it (L182).
  bool get resumesGoalByCommand => true;

  /// A reader of the choices its transcript names it last ran with, from
  /// the transcript's end (launchNamedIn).
  ChoicesReader choicesReader();

  /// Whether its transcript names its version near its end, where nearly
  /// every line names it, rather than once at its start (S147;
  /// versionNamedIn).
  bool get versionOnEveryLine;

  /// The reader of the commands it left running in the background, as its
  /// transcript at [path] tells (S58; BackgroundReader).
  BackgroundReader backgroundReaderOf(String path);

  /// Where its program keeps a record of its own of each subagent of the
  /// session whose transcript is [transcript] (S975; [SubagentRuns]), which
  /// [backgroundReaderOf] reads as it reads that one. Null for an agent
  /// whose subagents' records aren't known, as Grok's and Antigravity's.
  SubagentRecords? subagentRecordsOf(String transcript) => null;

  /// Whether a subagent's end may stand in its own transcript alone, its agent's
  /// telling none, as of one of Codex's that failed (S977;
  /// TranscriptService.leftRunning).
  bool get subagentsMayEndUntold => false;

  /// The folder its program writes what a command it left running prints in,
  /// for the session whose transcript is [transcript], where the file [named]
  /// for one is under it by its path (S976; command_output.dart): one its
  /// record names anywhere else is never read. Null for that, and for an agent
  /// that keeps none.
  String? commandsPrintIn(String named, {required String transcript}) => null;

  /// What [line], the record of a command it left running, tells of it once it
  /// ended (S976), for an agent that keeps what it printed there alone, as
  /// Codex; null for any other line, and any other agent.
  CommandRecord? commandRecordOf(String line) => null;

  /// Whether a command it left running brings it back as it ends, its end
  /// starting its next turn, as Claude's task notice does: its role's
  /// fresh start waits for each (S156, S368). Codex's record of one lands
  /// after its turn and starts none (its kit's cell_left_running.jsonl),
  /// so it's idle at rest whatever it left running, and those end with the
  /// session its fresh start leaves; Antigravity and Grok keep none.
  bool get commandsBringItBack => false;

  /// How the server writes its transcript itself, for an agent that writes
  /// none of its own conversation as lines, as Grok's (S317; grok/p2 B):
  /// following what the agent keeps of its session, and at each rest hc
  /// reports what it keeps beside it (TranscriptMirrors), into a file of
  /// the server's own that its session is labelled with. Null for an agent
  /// whose own transcript is read.
  TranscriptMirror? get mirror => null;

  /// Whether its compaction lines mark what started them, its own
  /// (`auto`) or a `/compact` (`manual`), as Claude's do: one that marks
  /// none, as Codex's, is its own when no record typed it (§22).
  bool get marksCompactionTrigger;

  /// How it deletes its transcripts after a period, which each of its
  /// chats' notice counts down to (SPEC §9.1; HistoryExpiry), as Claude
  /// Code does; null for an agent that keeps them.
  HistoryRule? get historyRule => null;

  // 4. Its state, where its transcript is, and how it stops.

  /// Where its words for what it does now come from (S255; live-line/p1
  /// A; other-agents.md, part 4), which name each step on its chat's line
  /// (chat.md, *Its next step*). Its chat's row carries them in its
  /// status's message, the one field the app reads them from for every
  /// agent (ChatList).
  StepWords get stepWords;

  /// The step its agent is on in its turn, as [words], what it reports to
  /// hc, name it, for an agent whose words name each step (S699; other-
  /// agents.md, part 4), as Grok's: what a pause lets finish. Null for one
  /// whose words don't: its transcript's calls tell it, else its screen
  /// ([stepOn]).
  AgentStep? stepIn(String? words) => null;

  /// The step [screen], its terminal's as hc reads it, shows its agent on
  /// while it works and none of its calls runs (S699), which its transcript
  /// can't tell yet, as it holds a message only once it's whole. An agent
  /// whose words to hc name each step is told by them ([stepIn]).
  /// [asked] is the message its turn began with, given where its screen
  /// draws it as it draws its agent's words ([askedOnScreen]).
  AgentStep stepOn(String screen, {String? asked}) => AgentStep.none;

  /// How a line of its transcript tells the message it was given, whole, as
  /// its screen draws it, null for any other line; for an agent whose screen
  /// draws that as its own words, so that [stepOn] needs it to tell them
  /// apart (S732), as Antigravity's. Null for every other.
  String? Function(String line)? get askedOnScreen => null;

  /// Whether its hooks label its terminal with the model and effort it
  /// runs on, at once as they change (S48), as Claude's status line does;
  /// else its transcript names them, as Codex's does.
  bool get labelsRunsOn;

  /// Where it keeps its settings and sessions, as it finds the folder
  /// itself from [environment], the server's, and [home], the user's home;
  /// null without one.
  String? homeIn(Map<String, String> environment, String? home);

  /// Where it keeps its sessions under its [home], read only (SPEC §8.5):
  /// its transcripts, and how one of them runs outside the app.
  SessionStore sessionsIn(String home, SystemReader processes);

  /// Whether its records name each running session's process and its
  /// state, so Ruddr can stop one where it runs once it's idle (§8.5), as
  /// Claude's do; else only the processes that hold a session tell it
  /// runs, as Codex's writer locks do (SessionStore.holders).
  bool get recordsRuns;

  /// Whether its terminal's label of a session, `ruddr.s.<id>`, says it
  /// loaded that session (§8.5, In only once loaded), as Claude's
  /// SessionStart hook and Antigravity's status line label it with the
  /// session their agent names; else a process of its terminal holding
  /// the session says it, as Codex's writer lock and Grok's lease do
  /// (S388): Grok's label comes from its command line, before Grok holds
  /// the session, or when it stops at its sign-in and never does.
  bool get labelSaysLoaded;

  /// What it keeps by a folder's path, which a project's rename moves
  /// with its folder (S129) and the disk's walk counts as the project's
  /// (S144), as it finds its own in [environment], the server's, and
  /// [home], the user's, for the user of id [userId], the server's, as
  /// the system's reader tells it (S271); null for an agent that keeps
  /// nothing so.
  FolderKeeps? folderKeepsIn(
    Map<String, String> environment,
    String? home, {
    int? userId,
    void Function(String message)? log,
  });

  /// [disk] with [bytes], its sessions' for the project, in the wire's
  /// field named after it, from before ProjectDisk.agentSessions (S180;
  /// SPEC §12.1): Claude's claudeSessions, Codex's codexSessions; as it
  /// is for an agent with none.
  ProjectDisk withNamedSessions(ProjectDisk disk, int? bytes) => disk;

  /// Whether [command], the command line of a process that holds one of
  /// its sessions, is its own desktop app's, whose daemon holds them, as
  /// Codex Desktop's `codex app-server` (S100): the session runs there.
  bool runsInItsApp(List<String> command) => false;

  /// Its own app's place as FoundAgent.place says it, from before `where`
  /// named it for any agent (S180): Codex's codexDesktop.
  FoundPlace get appPlace => FoundPlace.desktop;

  /// Why its turn stopped, for an agent whose transcript writes no end of a
  /// turn that failed (S359; agents.md, Auto resume; other-agents.md, How
  /// it stops), as Antigravity's and Grok's: each tries again in its turn
  /// itself, then hc says `error`, in its words, and that rest ends the
  /// turn. Read from [rest], hc's words and the lines of its own failures
  /// the turn drew, by its own words alone; a failure of no cause, one
  /// Ruddr doesn't resume, waits for you. Null for an agent whose
  /// transcript tells its turn's failure itself, as Claude's and Codex's
  /// do: hc's error waits for that line (ChatList).
  TurnFailure? stopAtError(ErrorRest rest) => null;

  /// The key that stops its turn, by hc's names (S535): Ruddr's Pause,
  /// Pause all, a limit's wait, a restart and the box's Stop press it
  /// (TurnStop.stopTurn). hc's own, Esc ([ServerHc.interruptKey]), which
  /// Claude, Codex and Antigravity take.
  String get stopKey => ServerHc.interruptKey;

  // 5. Its asks, and whether its limit asks a question.

  /// Whether a permission it's blocked on comes to you as Allow?'s card:
  /// its hook's ask, which holds it until you answer (S31), as Claude's
  /// does, or its own dialog's, answered by its keys ([dialogAnswer]), as
  /// Antigravity's (other-agents/p12 A); else a permission it's blocked on is
  /// its screen, forwarded to you, as Codex's, whose hook asks while it
  /// works ([askingState], S189).
  bool get hasAllowHook => false;

  /// Whether its permission hook asks through Allow? while it works, before
  /// any screen of its own, holding it until you answer (S31, S189; S385):
  /// Claude's and Codex's, hc reporting it as [askingState] says while
  /// its hook holds the ask. What its hook doesn't ask is a permission
  /// it's blocked on, shown as [hasAllowHook] says: Claude's own dialog's
  /// card, Codex's screen. Apart from [hasAllowHook], which older apps read
  /// as that block's card alone (SPEC §12.1).
  bool get hasPermissionHook => false;

  /// What answers its own Allow? dialog, which its card shows (S31;
  /// other-agents/p12 A), as [screen], its screen as hc reads it, shows
  /// the dialog (S226): the keys that [allow] what it asks, or deny it, by
  /// hc's names, then, for a deny where its dialog takes them, the words
  /// typed after them, [reason]'s, or none to skip. Null when its screen
  /// shows no option for that answer, so none is keyed blind, and for an
  /// agent with no dialog of its own.
  ({List<String> keys, String? words})? dialogAnswer({
    required bool allow,
    required String screen,
    String? reason,
  }) => null;

  /// Whether the words of its dialog's answer ([dialogAnswer]) go into the
  /// dialog itself while it still asks, typed past hc's block, as Grok's
  /// reject takes your words in its own box (S317's probe); else they go
  /// once hc reports it out of its block, at the question it asks then, as
  /// Antigravity's.
  bool get dialogTakesWords => false;

  /// What kind of call an Allow?'s card names as [tool] (S744), by the names
  /// its hook and its own dialog give: what a pause's line says of one it
  /// took waiting for it (waitedWords).
  ToolKind askedKind(String tool) => ToolKind.other;

  /// What its own dialog asks, for its card, as [words], those it reports
  /// to hc while it's blocked on it, name it: the tool, and what it asks
  /// to run or change; null for words that name no tool, whose card shows
  /// them as they are. Claude's and Antigravity's say
  /// `approve <tool>: <what>` (S259).
  ({String tool, String summary})? dialogAskIn(String words) =>
      switch (_approve.firstMatch(words)) {
        final match? => (tool: match[1]!, summary: match[2]!),
        null => null,
      };

  static final _approve = RegExp(
    r'^approve ([^:]+):\s*(.*)$',
    caseSensitive: false,
  );

  /// What its own dialog asks, read off its screen as hc reads it while the
  /// dialog shows, for an agent whose words to hc don't name it, as
  /// Grok's for a command (S430): null for one whose card reads its words
  /// alone ([dialogAskIn]), as Claude's and Antigravity's. Its card waits
  /// for that read, which the server keeps in its terminal's
  /// `ruddr.asked.<turn>` label (pending_approvals.dart, [askedPrefix]),
  /// and reads its words where the screen names neither.
  ({String tool, String summary})? Function(String screen)? get dialogAskOn =>
      null;

  /// The state hc reports its agent in while its permission hook holds an
  /// ask on Allow?'s card (S31): Claude's `blocked`, as it shows its
  /// question as it asks; Codex's `working`, as its hook runs before any
  /// screen of its own (S189). An ask whose agent has been out of it a
  /// while, with no answer taken, is one it moved past (§10).
  String get askingState => 'blocked';

  /// Whether it asks its terminal once, as it starts, whether that takes its
  /// status, and tells none for as long as it runs where no answer comes in
  /// time, as Claude does (`OSC 7501;?`, 2 s; S763's probe): one whose hc
  /// stood still then is told by its screen ([queuePull]), and starts again.
  bool get asksToTellStatus => false;

  /// Whether its ask tool's hook makes its question a decision, as
  /// Claude's does.
  bool get asksQuestions => false;

  /// Its usage limit's question, which Ruddr answers for you (S182); null
  /// when its limit asks nothing, and Ruddr tries it at the reset.
  LimitQuestion? get limitQuestion => null;

  /// Its question about the folder it starts in, which Ruddr answers Yes for
  /// you where a trust of its own would reach further than the folder you
  /// asked for ([FolderKeeps.trustsInside]; S612); null for an agent with no
  /// such folder.
  TrustQuestion? get trustQuestion => null;

  /// Whether one of its readers knows the dialog [screen], its own as hc reads
  /// it, shows: its call's ([dialogAnswer], [dialogAskOn]), its folder's trust, its limit's
  /// or a panel of its own (S848).
  bool knowsDialogOn(String screen) =>
      dialogAnswer(allow: true, screen: screen) != null ||
      dialogAnswer(allow: false, screen: screen) != null ||
      trustQuestion?.yesOn(screen) != null ||
      (limitQuestion?.asksOn(screen) ?? false) ||
      dialogAskOn?.call(screen) != null ||
      (panelOn?.call(screen) ?? false);

  // 6. Its commands.

  /// Whether the idle rule compacts it unless its chat says otherwise (SPEC
  /// §22, compaction-path/p3 A): on for Claude, off for Codex.
  bool get compactsWhenIdle;

  /// The line typed for its compaction (§22): its bare `/compact`, every
  /// agent's alike. Its focus never goes in it, but after it, as a note
  /// once it compacted (S483 A): a long paste of Claude's folds into
  /// "[Pasted text]", which it then takes as a message, never a command.
  String get compactLine;

  /// The commands that switch it onto [pick] (S85; picker.md, The pick is
  /// typed, p9 D), typed one after another at its rest, as Picks types
  /// them: Claude's `/model <id>` then `/effort <level>`, each skipped
  /// while its session names it; Codex's one
  /// `/model <id> --reasoning=<level>`, for its session only.
  List<PickStep> pickSteps(({String model, String effort}) pick);

  /// Whether a pick goes in as a relaunch at its rest, its session resumed
  /// on the pick, rather than typed ([pickSteps]) (S259): Antigravity's,
  /// whose launch names both. False for Claude's and Codex's, which switch
  /// in their session.
  bool get picksByRelaunch => false;

  /// Whether a switch in its session onto a pick ([pickSteps]) saves the
  /// pick as your default for its every new session, in Ruddr or not, as
  /// its probes saw (other-agents/p9 C; other-agents.md, *A chat's model
  /// becomes your default*; L446): a running chat's card says so.
  bool get switchSavesDefault => false;

  /// Whether its launch on a pick, a paused chat's resume or a new chat's
  /// start, saves the pick as your default too, as its probes saw (L446):
  /// a paused or new chat's card says so.
  bool get launchSavesDefault => false;

  /// Whether [screen], its own as hc reads it, asks to confirm a switch of
  /// its model or effort at its foot, which Enter, its first choice,
  /// answers yes (S85's second probe); Codex's `/model` asks nothing.
  bool asksToSwitch(String screen) => false;

  /// [text] as it's typed into it, so that its line holds what was meant
  /// (S335, S369): every message, note, command and answer the server
  /// types goes so. [text] as it is for an agent that takes it so; Claude's
  /// without what loses its Enter, and with each blank line kept through its
  /// paste; Codex's with no list of its own open to take its Enter (S752). With
  /// [asCommand], [text] is a command and its words, which its box reads as one
  /// (S786).
  String typable(String text, {bool asCommand = false}) => text;

  /// How its box may keep a message typed into it, as Claude's does over a
  /// pasted image (L103) or a Bidi_Control character (S335), and Codex's a
  /// command it doesn't know (S752): Ruddr types each message without what
  /// loses its Enter ([typable]), holds the lane for one of yours until it's
  /// out of the box or its line shows it went in, and reads its screen for
  /// one held in its box; null for an agent whose box Ruddr can't read.
  LostEnter? get lostEnter => null;

  /// How its screen shows a panel or a menu of its own, open in its terminal,
  /// which takes what's typed next while hc calls it at rest, as Claude's
  /// `/config` and Codex's `/status` open there (S775): what Ruddr has for it
  /// waits, and its chat says it stands at its own dialog. Told by what every
  /// one of them draws, never by a box missing, which a new version may draw
  /// another way; null for an agent whose panels Ruddr doesn't know.
  bool Function(String screen)? get panelOn => null;

  /// The keys that answer the question of its own [screen] shows, by hc's
  /// names, where Ruddr has its answer (S534), as Codex's of a paused goal on a
  /// resume, which its [panelOn] tells as a panel; null for any other. That
  /// goal goes on where Ruddr puts it back going ([resumesGoal]), and stays
  /// paused otherwise; and one Ruddr set ([setsGoal]) takes the place of the
  /// goal that stood, while one you set in its terminal is yours to answer for.
  List<String>? ownAnswer(
    String screen, {
    bool resumesGoal = false,
    bool setsGoal = false,
  }) => null;

  /// Whether it asks one of its goal, standing [state], as it resumes the
  /// session that has it (S534; [ownAnswer]): drawn a moment after hc calls it
  /// at rest, so what's for it waits that moment.
  bool asksOnResume(ChatGoalState state) => false;

  /// How Up takes its queued messages back into its input box (S57;
  /// QueuePulls); null for an agent whose queue isn't verified, and Up
  /// takes nothing back.
  QueuePull? get queuePull => null;

  // 7. Its models and their efforts.

  /// How it's asked for its models, each with its own efforts (L274;
  /// other-agents.md, *Models from the agent*): its own program, headless;
  /// null for an agent whose list isn't read, which models.yaml's alone
  /// give.
  ModelPart? get models => null;

  /// Its own settings under its [home], read only (S98, §22): what they
  /// name of its own default, and the context window they give a model.
  AgentSettings settingsIn(String? home, {void Function(String message)? log});

  /// Whether its settings give its context window, as Claude's do; else
  /// its transcript tells its own, as Codex's does (§22).
  bool get windowInSettings;

  /// Whether its transcript tells its context window on a line apart from
  /// its readings, the one its session runs with from there, as Grok's
  /// `runsOn` does (S348), rather than with each reading, as Codex's.
  bool get windowApart => false;

  /// Its own command that sets the auto-compact window its running session
  /// compacts at to [setting], as its settings save it (S596;
  /// docs/probes/s596-probe.md): Claude's `/autocompact 600000` or
  /// `/autocompact auto`, as a running Claude takes its settings' windows
  /// as it starts, and keeps them, but by that command. Null for an agent
  /// with none: Codex's limit, `model_auto_compact_token_limit`, is a key
  /// of its config that none of its commands sets; Grok's window is its
  /// model's context, which a pick sets; Antigravity's settings set none.
  String? windowCommand(String setting) => null;

  // 8. Its usage windows.

  /// How its account is read through its own program (S145; AccountPart):
  /// its windows, and its resets or its tokens' check where it has them;
  /// null for an agent whose account Ruddr can't read.
  AccountPart? get account => null;

  /// How long its cache stays warm after its latest request, which its
  /// chat's row shows (S152), as Claude's prompt cache's hour; null for an
  /// agent whose cache Ruddr doesn't tell.
  Duration? get cacheLife => null;

  /// Its windows from a terminal's `ruddr.limits` label
  /// (MachineService.limitsLabel), as Claude's status line sets it
  /// (`hooks/statusline.sh`); null for none, as for an agent whose
  /// terminals set none.
  UsageReading? usageOfLimits(String? label) => null;

  /// What reads its windows from its sessions under its [home], as Codex's
  /// newest rollout (S194); null for an agent whose sessions hold none.
  UsageFiles? usageFilesIn(
    String home, {
    DateTime Function()? now,
    void Function(String message)? log,
  }) => null;

  // 9. Its version and log in.

  /// What updates its program (S436; other-agents.md, *Its updates*): the
  /// arguments Ruddr runs its [command] with, outside any chat, through
  /// the login shell, as the server starts and a day after each run
  /// (AgentVersions): Codex's `update`. Null for an agent that updates
  /// itself as it runs, as Claude Code, Grok and Antigravity do.
  List<String>? get updateArgs => null;

  /// The file its login writes under its [home], whose change says it may
  /// work again (S146; AutoResume.loginFiles): Claude's
  /// `.credentials.json`, Codex's `auth.json`; null for none.
  String? loginFileIn(String home) => null;

  /// What you do to log it in again, as its login check says it (S168):
  /// "Run `claude` in a terminal and type `/login`".
  String get loginHow;

  /// What you do to log in its subscription whose login file is [file]
  /// (S319; [credentialIsFile]), as that subscription's login check says
  /// it; [loginHow] for an agent whose subscriptions aren't login files.
  String loginHowWith(String file) => loginHow;

  /// What you do to log in its subscription [name] whose credential is a
  /// token (S371; [credentialVariable]), as that subscription's login
  /// check says it; [loginHow] for an agent whose subscriptions aren't
  /// tokens.
  String loginHowWithToken(String name) => loginHow;

  /// What signs its own login in, the one it keeps for itself, never a
  /// subscription's (S580; startup.md, The first minutes;
  /// `machine.signInAgent`), its program's flags: a sign-in in your
  /// browser, which its login opens through `BROWSER`, `xdg-open` or
  /// `open`, Ruddr's own there (SignIns.signInOwn), or prints, then
  /// waits for: Claude's `auth login`, Codex's `login`, Grok's `login`,
  /// Antigravity's `login`. Null for an agent Ruddr can't sign in so.
  List<String>? get ownLoginFlags => null;

  /// What its own login's environment adds for it to sign in in a browser
  /// (S580's probe), as Antigravity's `DISPLAY`: with no display named, it
  /// asks for a code pasted into its terminal instead. Ruddr's own
  /// `xdg-open` takes the address, so no window comes of it.
  Map<String, String> get ownLoginEnvironment => const {};

  /// Whether its own login opens its page itself on macOS, whatever
  /// `BROWSER` and `open` say (S580), as Codex's library does there: its
  /// sign-in answers no address, and the app opens nothing.
  bool get opensOwnPageOnMac => false;

  /// The kinds of account its own login signs in with, for an agent that
  /// takes more than one, in its login's own order (S580;
  /// Machine.signInWays): each with the words of its line in the menu its
  /// login shows first, which Ruddr picks it by, as Grok Build's Cursor
  /// account and Grok account. None for an agent with one way.
  List<OwnSignInWay> get signInWays => const [];

  /// The words its own login prints its page's address after, on a line
  /// of their own, the address on the next (S580's probe), as Grok's "Open
  /// this URL in a browser to sign in:", for a login that opens no
  /// browser: its address is read from its terminal's screen. Null for
  /// one whose address comes through its browser.
  String? get ownLoginPageAfter => null;

  /// What marks the picked line of the menu its own login shows first
  /// ([signInWays]), as Grok's `▶`.
  String get signInMenuMark => '▶';

  /// Whether its terminal, its login refused, stays at its own sign-in
  /// once its login works again, as Grok's does (S318's probe): its try
  /// relaunches it on its session, as a switch of subscriptions does
  /// (S204), and types nothing into its sign-in. False for one whose
  /// stopped turn takes "Continue where you stopped." as it is.
  bool get staysAtSignIn => false;

  // 10. Its sessions' titles.

  /// The index it keeps its sessions' titles in beside them, under its
  /// [home] (S197; SessionTitles); null for an agent that keeps them in its
  /// transcript, or keeps none.
  TitleIndex? titleIndexIn(String home, {void Function(String message)? log}) =>
      null;

  // 11. Its subscriptions.

  /// The variable its process takes a subscription's credential from, for
  /// an agent that can take one: Claude's token, Grok's login file's path,
  /// Codex's home, the folder that holds its login file (S572;
  /// [credentialIsFile], [loginEnvironment]); null otherwise.
  String? get credentialVariable => null;

  /// Whether a subscription's credential is a login file of its own, which
  /// its process is given by [credentialVariable] ([loginEnvironment]), and
  /// which its own login writes and refreshes in place (S319's probe:
  /// Grok's; L491: Codex's, in its home); else a token its launch's login
  /// shell reads in and removes (LoginShell.credential), as Claude's.
  bool get credentialIsFile => false;

  /// What a process of it on the subscription whose login file is [file]
  /// is given in its own environment (S319, S572), for an agent whose
  /// subscriptions are login files ([credentialIsFile]), its Main's
  /// [home], as the server found it, what that subscription shares: the
  /// file itself in [credentialVariable], as Grok's `GROK_AUTH_PATH`. A
  /// profile may set any of them itself, so each run sets them again once
  /// the profile ran (LoginShell.keeping).
  Map<String, String> loginEnvironment(String file, {String? home}) => {
    credentialVariable!: file,
  };

  /// Readies the subscription whose login file is [file], its Main's
  /// [home] beside it, for a process of it to start on, as each one about
  /// to start does, a launch, a read, its sign-in and its sign-out (S572):
  /// nothing for an agent whose login file is the whole of it, as Grok's.
  /// Returns the flags a launch on it adds to its program's own
  /// (LaunchAsked.loginFlags); none for one that adds none. Never throws:
  /// what fails is logged, and the flags it couldn't make are left out.
  Future<List<String>> readyLogin(
    String file, {
    String? home,
    void Function(String message)? log,
  }) async => const [];

  /// Where Ruddr keeps a transcript its SessionStart hook names at [path]
  /// (S572's round 1): its own path, unless the agent names it through one
  /// of its subscriptions' own folders, under [logins], its login folders,
  /// where it's Main's, in [home], which outlives that folder once its
  /// subscription is removed, as Codex's home links Main's sessions.
  String keptTranscriptOf(
    String path, {
    required String logins,
    String? home,
  }) => path;

  /// What signs a subscription of its own in from Ruddr (S351;
  /// SignIns), its program's flags, run on the new subscription's login
  /// file ([loginEnvironment]), which it writes there once you signed in:
  /// Grok's `login --device-auth` (S411), Codex's (S572). Null for an
  /// agent whose subscriptions aren't login files ([credentialIsFile]), or
  /// that Ruddr can't sign in.
  List<String>? get signInFlags => null;

  /// Whether its sign-in ([signInFlags]) asks in its terminal how you sign
  /// in before it prints its link (A449; [AgentCan.signInMenu]): Grok's,
  /// Cursor or Grok (S411's probe of 2.0.21). Providers' Add says to pick
  /// there first. False for one whose link and code come at once, as
  /// Codex's `login --device-auth` prints them (0.180).
  bool get signInAsksHow => false;

  /// What signs one of its subscriptions out as it's removed (S411;
  /// Subscriptions.remove), its program's flags, run on the subscription's
  /// login file ([loginEnvironment]): Grok's and Codex's `logout`. Null
  /// for an agent whose subscriptions aren't login files, or whose program
  /// signs none out.
  List<String>? get signOutFlags => null;

  /// The plan of its stored login (S222; subscriptions.md, A subscription's
  /// plan), as its own files under [home], the user's, or where
  /// [environment] moves them, name it: Claude's Main's; null for an agent
  /// whose subscriptions have no plan, or a login whose plan can't be read.
  Future<SubscriptionPlan?> loginPlanIn(
    Map<String, String> environment,
    String? home,
  ) async => null;

  // 12. Its skills and commands.

  /// How it's asked for its skills and commands (S230; shortcuts.md, Each
  /// agent lists its own): headless, with its chat's own launch flags;
  /// null for an agent that can't list, which [can] says
  /// ([AgentCan.lists]).
  ShortcutPart? get shortcuts => null;

  /// The commands its terminal keeps, by name with no mark, as its CLI's
  /// [version] has them (shortcuts/p2 A): those bound to its terminal, and
  /// those that ask for answers in it, or hold it until you close what
  /// they show. A message from the box never takes one.
  Set<String> keptCommands(String? version) => const {};

  /// The commands its terminal keeps typed alone, as its CLI's [version] has
  /// them, and runs with words after them (S775): Codex's `/goal` opens a menu,
  /// and `/goal <words>` sets one.
  Set<String> keptAlone(String? version) => const {};

  /// Whether its CLI, on [version], takes the command [name] as its agent works,
  /// to run it then or once its turn ends (S791). One it refuses then, as Codex's
  /// `/plan`, waits in its chat's line until its agent is at rest.
  bool takesAtWork(String name, String? version) => true;

  /// Of [keptCommands], those its card does (picker.md): typed whole, they
  /// open the card.
  Set<String> get cardCommands => const {};

  /// The mark it takes before a skill's name in a message (p3 A): Claude's
  /// and Antigravity's `/`, Codex's `$`.
  String get skillMark => '/';

  /// The mark it takes before a command's name, at a message's start.
  String get commandMark => '/';

  /// The mark it takes before a file's path, as Claude's `@`; null for a
  /// path alone, as Codex and Antigravity take it.
  String? get fileMark => null;

  /// The skill [name] as a message names it for it.
  @nonVirtual
  String skillIn(String name) => '$skillMark$name';

  /// The command [name] as a message starts with it for it.
  @nonVirtual
  String commandIn(String name) => '$commandMark$name';

  /// The file at [path] as a message names it for it, its path whole, never
  /// its contents (n7): after its [fileMark], quoted where the path holds a
  /// space, as Claude's `@"…"` reads one; else the path alone.
  String fileIn(String path) => switch (fileMark) {
    null => path,
    final mark when path.contains(RegExp(r'\s')) => '$mark"$path"',
    final mark => '$mark$path',
  };
}

/// How an agent deletes its transcripts (SPEC §9.1; AgentProgram.
/// historyRule): a transcript goes at the agent's first start after its
/// last write plus a period its settings name.
abstract interface class HistoryRule {
  /// The settings file that names its period, under [home], the server's;
  /// null without one, and the period is then [kept].
  String? settingsIn(String? home);

  /// The period it keeps a transcript when its settings name none.
  Duration get kept;

  /// The period [text], its settings file at [path], names, else [kept],
  /// logging to [log] why it couldn't read one, never what the file holds.
  Duration periodIn(
    String text,
    String path,
    void Function(String message) log,
  );
}

/// Where an agent's words for what it does now come from (S255;
/// AgentProgram.stepWords).
enum StepWords {
  /// What it reports to hc beside its state, as Claude's record says what
  /// it's doing.
  reported,

  /// Its newest progress note in the turn under way, which its transcript
  /// labels (ChatTail.words), as Codex's, which reports hc its state
  /// alone, until its next step: none from the turn's start until its
  /// first note, none from a call it makes after the note, its chat's line
  /// then naming that call (S321), and none once the turn ends.
  progressNotes,
}

/// What an agent is on in its turn (S699; shell.md, *A handbrake, not a
/// button*): what a pause lets it finish, within its minute.
enum AgentStep {
  /// None it would lose: it thinks, or waits for its model.
  none,

  /// A call it runs, a subagent's or a workflow's run too: a command, until
  /// its result is in its transcript.
  call,

  /// A message it writes, until it's whole in its transcript.
  message,

  /// A compaction, until its context is the summary.
  compaction,
}

/// How an agent's input box gives its queued messages back (S57;
/// AgentProgram.queuePull): its box as hc reads the screen, and the keys
/// that pull the queue into it and then empty it.
abstract interface class QueuePull {
  /// The text in its box on [screen]: empty for an empty one; null when
  /// the screen shows none.
  String? boxOn(String screen);

  /// The keys that take its queued messages back into its empty box, then
  /// clear the [lines] they fill, and do nothing past them, in one
  /// `terminal.keys` call.
  List<String> keysFor(int lines);
}

/// How an agent's box may keep a message typed into it, its Enter lost, as
/// Claude's (L103, S335), or taken for nothing, as Codex's keeps a command it
/// doesn't know (S752; AgentProgram.lostEnter). What the server does with one
/// is every agent's alike: what differs is how each draws its box.
base class LostEnter {
  const LostEnter(this.agent, this.boxOn, {this.pasted});

  /// The agent's name, as [stillInBox] tells it.
  final String agent;

  /// The text in its box on a screen: empty for an empty one; null when the
  /// screen shows none, as under a menu or a panel of its own.
  final String? Function(String screen) boxOn;

  /// What its box shows at its start in place of a long paste's words; null
  /// where none was seen.
  final String? pasted;

  /// Whether [screen] shows a paste still going into its box.
  bool pasting(String screen) => false;

  /// Whether it takes an image's path out of a message, and marks the image
  /// ahead of its words ([afterImages]); one that doesn't keeps the path as
  /// text.
  bool get marksImages => false;

  /// Whether [line], a message's, is the path of an image it takes out of it so,
  /// wherever the image is ([marksImages]).
  bool attaches(String line) => false;

  /// What's in its [box] after the marks of a message's images; null with
  /// none.
  String? afterImages(String box) => null;

  /// Whether [screen] shows the message of [words] and [images] still in its
  /// box, its paste over: its images' marks, then its words, or a paste of
  /// them; a message with no images is its words alone, from the box's start.
  /// Where [command], the start of its words, went in apart (S786;
  /// commandApart), the marks and the paste stand behind that name.
  /// The box and the words are compared as a line is ([lineForm]): each run
  /// of white space one space, as the box wraps a message too.
  bool heldIn(
    String screen,
    String words, {
    int images = 0,
    String? command,
  }) {
    if (pasting(screen)) return false;
    final box = switch (boxOn(screen)) {
      final box? => lineForm(box),
      null => null,
    };
    if (box == null) return false;
    final said = lineForm(words);
    if (_shows(box, said, images: images)) return true;
    final name = command == null ? null : lineForm(command);
    return name != null &&
        box.startsWith(name) &&
        said.startsWith(name) &&
        _shows(
          box.substring(name.length).trimLeft(),
          said.substring(name.length).trimLeft(),
          images: images,
        );
  }

  /// Whether [screen] shows its box holding [words] and nothing else, a paste
  /// over: a command Ruddr typed, with none of yours beside it (S853).
  bool holdsAlone(String screen, String words) =>
      !pasting(screen) &&
      switch (boxOn(screen)) {
        final box? => lineForm(box) == lineForm(words),
        null => false,
      };

  /// Whether [box] starts with the marks of [images], then [said], or a paste.
  bool _shows(String box, String said, {required int images}) {
    final marked = marksImages && images > 0;
    final rest = (marked ? afterImages(box) : box)?.trim();
    if (rest == null) return false;
    if (said.isEmpty) return marked && rest.isEmpty;
    if (pasted case final mark? when rest.startsWith(mark)) return true;
    return rest.startsWith(said.length > 40 ? said.substring(0, 40) : said);
  }

  /// Why a message of yours is refused while its box still holds one of
  /// yours that wasn't sent (S335), as typed after it, it would join it.
  String get stillInBox =>
      'a message you sent before still stands in $agent\'s terminal: send it '
      'again, or clear it there';
}

/// A kind of account an agent's own login signs in with (S580;
/// AgentProgram.signInWays): its [id], as `machine.signInAgent` takes it,
/// its [name] as the app shows it, and the words its [line] in its login's
/// menu reads, whole, which Ruddr picks it by.
typedef OwnSignInWay = ({String id, String name, String line});

/// One command of a pick (AgentProgram.pickSteps): its text; whether its
/// session naming the pick's model alone takes it, else the model and the
/// effort; and whether it's typed only while the session names otherwise.
typedef PickStep = ({String command, bool modelAlone, bool unlessNamed});

/// What a launch asks of an agent's program (LaunchRecipe.forAgent): the
/// hooks' folder, its model, effort and permission mode, whether a resume
/// comes back on a pick ([picked]) rather than as it ran, the session it
/// resumes in [cwd], or the new one it starts, which the server picked
/// for an agent whose launch names it ([newSession];
/// AgentProgram.picksSession), its role's [instructions], whether it runs
/// [quiet], the skills' text for an agent with no plugins ([skillsText]),
/// what its role leaves out, the [settings] its launch passes merged with
/// it, as read from their file (AgentProgram.leftOutSettingsIn), and the
/// folder Ruddr wrote its rules in for an agent that reads them
/// there ([rulesFolder]; AgentProgram.rulesFiles), else null; and the
/// flags its subscription's own login adds ([loginFlags];
/// AgentProgram.readyLogin), none on Main.
typedef LaunchAsked = ({
  String hooksDirectory,
  String? model,
  String? effort,
  String? permissionMode,
  bool picked,
  String? session,
  String? newSession,
  String? cwd,
  String? instructions,
  bool quiet,
  String? skillsText,
  LeftOut leftOut,
  Map<String, Object?>? settings,
  String? rulesFolder,
  List<String> loginFlags,
});
