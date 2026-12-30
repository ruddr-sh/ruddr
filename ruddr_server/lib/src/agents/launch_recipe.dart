import 'dart:convert';

import 'package:ruddr_client/text_way.dart';
import 'package:serverpod/serverpod.dart' show Uuid;

import '../generated/protocol.dart';
import '../machine/login_shell.dart';
import '../machine/this_machine.dart';
import '../transcripts/launch_reads.dart' show LaunchChoices;
import 'agent_programs.dart';
import 'left_out.dart';
import 'no_effort.dart';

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
  /// (§20); the [skillsText] an agent with no plugins is taught
  /// (TaughtSkills), in Codex's developer instructions after the role's
  /// body.
  /// What Claude's role leaves out ([leftOut], S121): its skills and tools
  /// in the hooks' settings, [settings] as read from their file, passed
  /// whole as one JSON in the file's place, as Claude takes one
  /// `--settings`; its connectors in its environment. Without [settings],
  /// the file goes as it is, leaving out the connectors alone. What Grok's
  /// leaves out (S386): its tools, each removed with `--disallowed-tools`,
  /// and its grok.com connectors, its managed MCPs off in its environment.
  /// What Antigravity's leaves out (S386): its tools, as deny rules of its
  /// own in its session's `--settings`, with your own [settings]'
  /// permissions, which the session's take the place of. What Codex's
  /// leaves out (S124), before its resume: its skills,
  /// each off in one `-c skills.config=[…]`, which adds to what Codex's
  /// own config turns off; and its apps for the connectors, then its
  /// features, each a `-c features.<name>=false`, but for those the
  /// installed Codex doesn't have ([LeftOut.unknown]; S631), as it refuses
  /// to start on one, so a name mistyped or dropped in a role never stops
  /// its agents; and so each feature Ruddr turns off itself
  /// ([LeftOut.byRuddr]; L661). A Codex resume passes its [cwd], the
  /// folder hc runs it in, as `-C` (S129): Codex resumes a session in the
  /// folder it recorded while that path is there, as a renamed project's old
  /// path is, a link to its new one.
  /// An [effort] of a model that takes none ([noEffort]) names none, as no
  /// [effort] does (S324).
  /// A resume on a pick that waited ([picked], S85) names it; one as it ran
  /// names no more than its program needs to come back as it ran. A fresh
  /// launch of an agent whose launch names its new session
  /// (AgentProgram.picksSession) starts [newSession], else a new id of
  /// the recipe's, which the agent's session is from then
  /// (AgentProgram.sessionIn).
  /// Its terminal is labelled with the recipe's [version] (§8.6), and with
  /// [cliVersion], the version of its program installed as it launches,
  /// when known (S147; [cliLabel]).
  ///
  /// It goes through the login shell of [paths], in that shell's form, and
  /// is given their full paths (S267; [LaunchPaths]).
  ///
  /// On a subscription other than Main (S203; subscriptions.md), its
  /// [credential]: the subscription's id, on the terminal's
  /// [subscriptionLabel], and the file that holds its token, which the
  /// launch's login shell reads into its process's own environment and
  /// removes before the agent starts (LoginShell.credential), so the token
  /// is never in its command line, nor in hc's records, which keep a
  /// terminal's whole environment as `terminal.run` gives it; or, for an
  /// agent whose subscriptions are login files (S319;
  /// AgentProgram.credentialIsFile), that file in its variables
  /// (AgentProgram.loginEnvironment), paths and no secret, its process
  /// reading and refreshing the file in place: Grok's in its own variable,
  /// Codex's home that holds it, its databases those of [mainHome], its
  /// agent's Main's home (S572). Its launch's login shell sets them again
  /// once your profile ran (LoginShell.keeping), and it takes the
  /// [loginFlags] its login gave as it was readied
  /// (AgentProgram.readyLogin). With none, it runs on Main, the stored
  /// login, as before.
  ///
  /// What the agent would draw in its terminal that Ruddr never shows is
  /// off, and how many times it tries a request that fails is named, as
  /// your own settings in [mainHome], its agent's home, leave each (S680,
  /// S716; AgentProgram.launchWaysIn).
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
    bool picked = false,
    String? session,
    String? newSession,
    String? cwd,
    String? instructions,
    String? token,
    bool quiet = false,
    String? skillsText,
    LeftOut leftOut = const LeftOut(),
    Map<String, Object?>? settings,
    String? rulesFolder,
    ({int subscription, String file})? credential,
    String? mainHome,
    List<String> loginFlags = const [],
    String? cliVersion,
    LaunchPaths paths = const LaunchPaths(),
  }) {
    final agent = programOf(kind);
    if (agent == null) throw ArgumentError.value(kind, 'kind');
    if (credential != null && !takesCredential(kind)) {
      throw ArgumentError.value(credential, 'credential', '$kind takes none');
    }
    final program = agent.launchArgv((
      hooksDirectory: hooksDirectory,
      model: model,
      effort: effort == noEffort ? null : effort,
      permissionMode: permissionMode,
      picked: picked,
      session: session,
      newSession: session == null && agent.picksSession
          ? newSession ?? const Uuid().v4()
          : null,
      cwd: cwd,
      instructions: instructions,
      quiet: quiet,
      skillsText: skillsText,
      leftOut: leftOut,
      settings: settings,
      rulesFolder: rulesFolder,
      loginFlags: credential == null ? const [] : loginFlags,
    ));
    // A login file is named where the program reads it, set again after
    // the profile; a token goes in through the shell, which reads and
    // removes its file.
    final login = switch (credential) {
      (:final file, subscription: _) when agent.credentialIsFile =>
        agent.loginEnvironment(file, home: mainHome),
      _ => const <String, String>{},
    };
    return LaunchRecipe(
      argv: switch (credential) {
        (:final file, subscription: _) when login.isEmpty => [
          ...paths.shell.credential(
            agent.credentialVariable!,
            reached: paths.reachedOf(kind),
          ),
          file,
          ...program,
        ],
        _ when login.isNotEmpty => [
          ...paths.shell.keeping(login.keys, reached: paths.reachedOf(kind)),
          ...program,
        ],
        _ => [...paths.shell.reaching(paths.reachedOf(kind)), ...program],
      },
      env: {
        'RUDDR_AGENT': '1',
        'RUDDR_HOOKS': hooksDirectory,
        'RUDDR_TOKEN': ?token,
        ...paths.env,
        ...paths.programEnv(kind),
        if (agent.textWay != TextWay.piped)
          TextWay.variable: agent.textWay.name,
        ...agent.launchEnv(leftOut),
        ...agent.launchWaysIn(mainHome),
        ...LoginShell.keptEnvironment(login),
      },
      labels: {
        'app': 'ruddr',
        'ruddr.agent': kind.name,
        chatLabel: '$chatId',
        versionLabel: '$version',
        if (credential case (:final subscription, file: _))
          subscriptionLabel: '$subscription',
        cliLabel: ?cliVersion,
        LaunchPaths.pathsLabel: ?paths.mark,
      },
    );
  }

  /// Whether [kind]'s launches take a credential of the subscriptions
  /// Ruddr keeps (S203, S319, S572; other-agents.md, part 11): those of
  /// each agent whose program names its [AgentProgram.credentialVariable],
  /// Claude's tokens, Grok's login files and Codex's homes, each holding
  /// its login file, as `CODEX_ACCESS_TOKEN` is Agent Identity's and a
  /// ChatGPT login is one account in its home's `auth.json` (L491). Any
  /// other agent launches on its own login.
  static bool takesCredential(AgentKind kind) =>
      programOf(kind)?.credentialVariable != null;

  /// The label of a terminal launched on a subscription other than Main
  /// (S203): its id. Main's have none.
  static const subscriptionLabel = 'ruddr.subscription';

  /// The label of a terminal the server runs to read a subscription's
  /// windows with no message (S223; TokenReads), in place of a chat's
  /// [chatLabel]: the read's own key, which no other read shares, of this
  /// server or one before it. [subscriptionLabel] names its subscription.
  static const readLabel = 'ruddr.read';

  /// The label of the terminal the server runs for you to sign a new
  /// subscription in (S351; SignIns), in place of a chat's [chatLabel]:
  /// the name of the sign-in's own folder, which no other shares.
  static const signInLabel = 'ruddr.signIn';

  /// The label that names the chat a terminal is the agent of.
  static const chatLabel = 'ruddr.chat';

  /// The label of a terminal of yours a chat started (S378; ChatTerminals),
  /// in place of a chat's [chatLabel]: the id of its team's chat, the
  /// coordinator's, whichever of the team's chats started it. It's no
  /// agent's.
  static const terminalLabel = 'ruddr.terminal';

  /// The variable the token of a launch on another subscription goes in
  /// (S203; LoginShell.credential): that of the agent whose subscriptions
  /// are tokens ([tokenAgent]: Claude's), by the name it had before
  /// each agent said its own (S180), as S179's contract suite reads it.
  static String get credentialVariable =>
      programOf(tokenAgent)!.credentialVariable!;

  /// The label that carries the version of the agent's program installed
  /// as its terminal was launched (S147): what it runs until its
  /// transcript names its own, as a resumed agent writes nothing before
  /// its next turn, and Codex names its version only as its session
  /// starts (S147's probe).
  static const cliLabel = 'ruddr.cli';

  /// The launch's version (SPEC §8.6): one more with each change that gives
  /// an agent something its launch didn't, a variable, a flag, a settings
  /// file, a hook or a skill. A live agent launched under an older one is
  /// relaunched under this one with its next work (S782). 1 is the token's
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
  /// new`, which changes Claude's launch alone, as 27 and 28 did; 30
  /// `ruddr unit done`'s last words in the CLI's skill (L254), which, as
  /// 19 and 20, changes neither kind's latest: no running agent needs
  /// them, as `done` prints what comes next itself; 31 the CLI's skill's
  /// wake at a time, `ruddr wake at` (S297), which changes neither kind's
  /// latest either: a running Claude loads the skill's new text with its
  /// next work, as any change of a Ruddr skill it loaded, and
  /// Codex's taught copy follows its hash; 32 where a page's file goes,
  /// `.ruddr/pages/`, which git doesn't list, in the CLI's skill (S305),
  /// and 33 the reviewer's findings and pass in the CLI's skill (S310), a
  /// blocker's `meets:` or `regression:` from round 2 and a pass's nits and
  /// flags, which changed only the launch of Cursor, gone since (S316), as
  /// it read the skill from its plugin as it started: neither changes
  /// either kind's latest, as 31's, a running Claude loading the new text
  /// as it idles; 34 a review's open in the CLI's skill (L341), its
  /// description naming a pull request you open and its body opening that
  /// PR's review in the same turn, and the quiet skill's `·` a whole
  /// message alone, never after words (L340), which changes neither kind's
  /// latest either, as 33's; 35 Antigravity's rules' folder (S337), which
  /// its launch adds with `--add-dir` in place of its role and the skills
  /// typed as its first message, which changes Antigravity's launch alone;
  /// 36 your housekeeping in the CLI's skill (S358; agents-cli/p2 A),
  /// `ruddr chat` and `ruddr project` when you ask, which changes neither
  /// kind's latest, as 33's: a running Claude loads the skill's new text
  /// as it idles, and Codex's taught copy follows its hash; 37 round 3
  /// of the state (S367; state-r3/p1 A, p4 A): the quiet skill's text, a
  /// team's agent writing its headline alone, which a running Claude loads
  /// as it idles, and the coordinator role's lines, its headline alone and
  /// an edge the owner would meet as a unit, which a running Claude takes
  /// only as the prompt its launch appends, at its relaunch: it changes
  /// Claude's latest; 38 the navigator's `ruddr rows`, `add`, `mark` and
  /// `ls`, in the members' rule (S372), which changes Codex's launch alone,
  /// as 22 did: Codex reads its rule only as it starts, and the navigator
  /// is Codex's; 39 a claude.ai doc beside an artifact (L376; pages.md,
  /// *Ruddr pages first*): the settings' hook turns back a doc's birth
  /// through the claude.ai Docs connector as it does an artifact's
  /// publish, one nudge per session for both, and the CLI's skill names
  /// the doc, which changes Claude's launch alone, as 28 did, Codex taking
  /// the skill's line by its taught copy, with no such connector to hook;
  /// 40 a change you ask an agent to review in the CLI's skill (S514), its
  /// review opened first and each point a note on its lines, which changes
  /// neither kind's latest, as 36's: a running Claude loads the skill's new
  /// text as it idles, and Codex's taught copy follows its hash; 41
  /// Codex's subscriptions (S572): a launch on one runs in its own home,
  /// its hooks' state as Main's, and every Codex launch keeps
  /// `cli_resume_account_check` off once Codex has had a login besides
  /// Main, which changes neither kind's latest: only a launch on another
  /// login, a resume or a switch, needs them, and each is a launch anew;
  /// 42 how Codex gives a call its text (S609), its launch's variable
  /// [TextWay.variable], which the CLI's help and refusals read, which
  /// changes Codex's launch alone: the CLI's skill holds Codex's lines no
  /// more, which a running Claude loads as it idles; 43 Claude's
  /// suggestion of your next message turned off unless you chose it
  /// (S680; AgentProgram.launchWaysIn), which changes neither kind's
  /// latest, as 41's: a running Claude takes it at its next launch, a
  /// resume or a switch, and none is relaunched for it; 44 a
  /// member's done for any unit of its, whichever it has in hand, in the
  /// CLI's skill (S688), which changes neither kind's latest, as 40's; 45 a
  /// routine's set in that skill (S682), its description naming what you
  /// ask for at a time that comes back, which changes neither kind's
  /// latest, as 40's; 46 when a routine starts fresh in it (S705), which
  /// changes neither kind's latest, as 40's; 47 how many times Claude tries
  /// a request that fails before its turn stops, 10 unless you named how
  /// many (S716; AgentProgram.launchWaysIn), which changes neither kind's
  /// latest, as 43's: a running Claude takes it at its next launch; 48 the
  /// Stop hook that brings an agent's last words where its own record can't
  /// take them (S749), in the settings, which changes Claude's launch alone:
  /// a running one has none of it until its relaunch; 49 a screen that
  /// exists drawn from its capture, in the CLI's skill (L663; pages.md, *A
  /// drawing stays true to the app*), which changes neither kind's latest,
  /// as 40's; 50 a round's states shot in one call, in that skill (S810),
  /// which changes neither kind's latest, as 40's; 51 the skills' words as
  /// the calls do now, each rule once (L702), which changes neither kind's
  /// latest, as 40's; 52 a project archived, reopened and deleted, in the
  /// CLI's skill (S837), which changes neither kind's latest, as 40's; 53
  /// Claude's settings naming its hooks' folder by `RUDDR_HOOKS` alone,
  /// without its name from before the rename (S898), which changes neither
  /// kind's latest: every launch since the rename gives it; 54 your ask on a
  /// pull request or an issue, `<ruddr-ask>` (S900), as your message, in the
  /// CLI's skill (L734), which changes neither kind's latest, as 40's; 55 your
  /// note answered whole in its thread, its turn ended with `·` alone, in both
  /// skills (S941), which changes neither kind's latest, as 40's; 56 a draft
  /// you edited read with `ruddr note show`, never pasted by you, in the CLI's
  /// skill (S979), which changes neither kind's latest, as 40's.
  static const version = 56;

  /// The newest [version] that changed [kind]'s launch: an agent of [kind]
  /// launched under an older one is behind (§8.6). Codex's is 42, its way
  /// to give a call its text (S609), 38 the
  /// navigator's `ruddr rows` in the members' rule (S372), 26 that rule
  /// without their compaction (S175), as 25 was with it (S165), 22 for
  /// their sends (L161) and 18 for their `ruddr unit` verbs (S107): 4 to
  /// 17, 21, 23 and 24 changed only Claude's plugins and settings, and
  /// Codex's taught copy of the skills follows their hash (S45) with no
  /// relaunch, as 27 to 34, 36 and 37 do. Antigravity's is 35, its
  /// rules' folder (S337), its first since 1. Claude's is 48, its Stop
  /// hook (S749), 39 the hook on the claude.ai Docs connector's births
  /// (L376), 37 the
  /// coordinator role's round 3 lines (S367), 29 the kit's
  /// page (S208), 28 pages on their chat and the Artifact hook (L227), 27
  /// the quiet skill's
  /// first rule (L224), 26 the CLI's skill without its
  /// own compaction (S175), as 25 was with it (S165), 24 its ask to be
  /// woken (S157), 23 the skill a core (S122) and 21 a review's
  /// calls (S115): 18's and 22's `--file` only add a
  /// way its here-documents already have, its settings allowing
  /// `ruddr agent` already, 19's, 20's and 30's sentences come with
  /// the lines that need them (S110, L131b, L254), and 31's to 34's
  /// skill reaches a running Claude as it idles (S297, S305, S310, L341,
  /// L340).
  ///
  /// Each agent's program says its own ([AgentProgram.latestLaunch]); a
  /// kind the server doesn't know is behind under any older [version].
  static int latestFor(AgentKind kind) =>
      programOf(kind)?.latestLaunch ?? version;

  /// The label that carries the version an agent was launched under.
  static const versionLabel = 'ruddr.launch';

  /// The label that carries what its home gave the agent's launch, its
  /// program's mark of it (AgentProgram.homeMark, S189); none for nothing.
  static const homeLabel = 'ruddr.home';

  /// The labels Claude's status line puts on its terminal at once when its
  /// model or effort changes (S48; hooks/statusline.sh): its input's
  /// `model.id` and `effort.level`, none for a model that takes no effort.
  static const modelLabel = 'ruddr.model';
  static const effortLabel = 'ruddr.effort';

  /// Beside them, when the line that named them came (S989): what tells
  /// whether an answer in its transcript is newer.
  static const modelAtLabel = 'ruddr.model-at';

  /// The label the server sets on an agent that takes its role as text as
  /// its session is summarized (other-agents/p8 B; S259), from its
  /// transcript's compaction line: when, in milliseconds since the epoch;
  /// and the one it sets once its role went in again after it, to that
  /// summary's time.
  static const summarizedLabel = 'ruddr.summarized';
  static const roleAfterLabel = 'ruddr.role-after';

  /// The version a terminal with [labels] was launched under: its label's,
  /// else, from before the label, 1 when its launch gave it a token
  /// ([hasToken]: its chat keeps the token's hash), else 0.
  static int versionOf(Map<String, String> labels, {required bool hasToken}) =>
      int.tryParse(labels[versionLabel] ?? '') ?? (hasToken ? 1 : 0);

  /// The model, effort and permission mode a launch of [kind] passed in
  /// [argv], its command line as hc keeps it, as its program reads them
  /// (AgentProgram.choicesIn): Claude's `--model`, `--effort` and
  /// `--permission-mode`, Codex's `-m`, `-c model_reasoning_effort=` and
  /// `-a`; null for one it didn't pass, and each for a kind the server
  /// doesn't know.
  static LaunchChoices choicesIn(
    AgentKind kind,
    List<String> argv,
  ) =>
      programOf(kind)?.choicesIn(argv) ??
      (model: null, effort: null, permissionMode: null);

  /// The session a launch of [kind] resumed, as [argv], its command line as
  /// hc keeps it, names it (S314; AgentProgram.resumedIn): Claude's and
  /// Grok's `--resume`, Codex's `resume`, Antigravity's `--conversation`.
  /// Null for a fresh launch's, and for a kind the server doesn't know.
  static String? resumedIn(AgentKind kind, List<String> argv) =>
      programOf(kind)?.resumedIn(argv);

  final List<String> argv;
  final Map<String, String> env;
  final Map<String, String> labels;
}

/// What each agent's launch on this machine is given (S267; platform.md,
/// What every machine needs): the login shell it goes through ([shell]),
/// and full paths, so that neither its hooks nor the agent lean on PATH:
/// the server's address, in `RUDDR_SERVER`, the agents' CLI's, in
/// `RUDDR_CLI`, and hc's, in `RUDDR_HC`, each left out when it isn't known.
/// Its shell finds the CLI and hc by their names too, where the profile left
/// them off PATH ([reached]). None of them for a land, whose checks run
/// Ruddr's own tests, which never see the server running.
final class LaunchPaths {
  const LaunchPaths({
    this.shell = LoginShell.bash,
    this.server,
    this.cli,
    this.hc,
    this.hcAdded,
    this.agents,
  });

  /// The login shell, in its form.
  final LoginShell shell;

  /// The server's address, `http://localhost:<port>/`; null for none known.
  final String? server;

  /// The agents' CLI's full path (ThisMachine.cli); null for none found.
  final String? cli;

  /// hc's full path, as the server's start found it; null for none found.
  final String? hc;

  /// Where Ruddr added hc since the server started without it (S580;
  /// MachineAdds), which a launch is given in [hc]'s place; null while it
  /// hasn't.
  final String? Function()? hcAdded;

  /// hc's full path now: [hc], else [hcAdded]'s.
  String? get _hcNow => hc ?? hcAdded?.call();

  /// Each agent's own program's full path, as the machine finds it now
  /// (S580; MachineAdds.commandOf), by its kind; null for one not found,
  /// and for none known. A launch of it, a sign-in's and a login read's,
  /// reaches it by its folder where your login shell's PATH holds none of
  /// its name, as an installer may put it in a usual place your profile
  /// doesn't name ([reachedOf]).
  final String? Function(AgentKind kind)? agents;

  /// The variable that names the full path of the agent's own program a
  /// launch runs ([agents]).
  static const programVariable = 'RUDDR_AGENT_PROGRAM';

  /// What a run of [kind]'s own program is given of its full path
  /// ([agents]): [programVariable], for [reachedOf]; none while it isn't
  /// known. It stays out of [mark], which tells what the server's start
  /// gave every launch.
  Map<String, String> programEnv(AgentKind kind) => {
    programVariable: ?agents?.call(kind),
  };

  /// [kind]'s own program by its name, by [programVariable] ([programEnv]),
  /// once its full path is known; none before.
  Map<String, String> programReached(AgentKind kind) => {
    if (programOf(kind)?.command case final command?
        when agents?.call(kind) != null)
      command: programVariable,
  };

  /// [reached], with [kind]'s own program ([programReached]).
  Map<String, String> reachedOf(AgentKind kind) => {
    ...reached,
    ...programReached(kind),
  };

  /// The variable that names the server's address, as the CLI reads it
  /// (localServerAddress).
  static const serverVariable = 'RUDDR_SERVER';

  /// The variable that names the CLI's full path, as the machine reads it.
  static const cliVariable = ThisMachine.cliVariable;

  /// The variable that names hc's full path, as the machine reads it.
  static String get hcVariable => Tool.hc.variable;

  /// What the launch's environment is given of them.
  Map<String, String> get env => {
    serverVariable: ?server,
    cliVariable: ?cli,
    hcVariable: ?_hcNow,
  };

  /// The CLI and hc, by their names, each by the variable that names its
  /// path, those known (LoginShell.reaching).
  Map<String, String> get reached => {
    if (cli != null) 'ruddr': cliVariable,
    if (_hcNow != null) 'hc': hcVariable,
  };

  /// The variables of [env], each left out of a land's environment, whose
  /// checks never see the server running.
  static List<String> get variables => [
    serverVariable,
    cliVariable,
    hcVariable,
    programVariable,
  ];

  /// What a launch was given of them, as its terminal's [pathsLabel] keeps
  /// it, [env] as JSON; null for none. One running whose mark isn't the
  /// server's now, as after a restart on another port, is behind
  /// (AgentService.behind).
  String? get mark => env.isEmpty ? null : jsonEncode(env);

  /// The label that carries the [mark] of what an agent's launch was given.
  static const pathsLabel = 'ruddr.paths';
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
