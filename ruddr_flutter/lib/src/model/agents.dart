import 'package:flutter/foundation.dart';

import 'chat.dart';

/// What an agent may lack, as its descriptor says it can do it (S180;
/// other-agents.md, *The contract*: "What an agent lacks is a capability it
/// says it lacks, once"), and each piece shows the absence its own way.
enum AgentCan {
  /// Allow? from its permission hook; without it, its screen is forwarded.
  allowHook,

  /// A question it asks as a decision, from its ask tool's hook.
  questions,

  /// Its usage limit asks a question, which Ruddr answers to wait and go
  /// on.
  limitQuestion,

  /// Its subscriptions are tokens you paste, a credential per process
  /// (S203; subscriptions.md, *Providers*): Claude's, from `claude
  /// setup-token`, each on a plan (S222). Providers adds one by its token
  /// and weighs them by plan in one bar.
  subscriptions,

  /// Resets its account holds, which you can spend on a window.
  resets,

  /// Its cache, warm for a while after its latest request; without it, its
  /// cache is unknown.
  warmCache,

  /// It deletes its own transcripts after a while, as its settings say.
  historyExpiry,

  /// Up takes back what its queue holds, to edit.
  queuePull,

  /// It lists its skills and commands, for a box's `$` and `/` (S230;
  /// shortcuts.md, *Each agent lists its own*).
  lists,

  /// Its subscriptions are login files its own login writes, a credential
  /// per process, each read on its own (S319, S383): Grok's, and Codex's,
  /// each a login in a home of its own (S572). Providers signs one in by
  /// its agent's own login, names each by its tier as read, and adds none
  /// by a token.
  loginSubscriptions,

  /// A switch of its model or effort in its session, as a running chat's
  /// pick goes in, saves the pick as your default for its every new
  /// session, in Ruddr or not (L446; other-agents.md, *A chat's model
  /// becomes your default*): Claude's, Codex's and Grok's. Its card says
  /// so.
  switchSavesDefault,

  /// Its launch on a model or an effort, a paused chat's resume or a new
  /// chat's start, saves it as your default too (L446): Grok's. Its card
  /// says so.
  launchSavesDefault,

  /// It keeps a goal it works toward until it's met, which the box's ◎
  /// sets (S531; goals.md, *The box's ◎ sets one*): Claude's and Grok's,
  /// and Codex's on an account whose models leave it one (S534;
  /// [AgentDescriptor.canOn]).
  goals,

  /// It runs your words again at an interval, or at its own pace, until
  /// it's stopped, which the box's ◎ sets as its `/loop` (S531; goals.md):
  /// Claude's and Grok's.
  loops,

  /// It takes a running chat over from another agent, and gives one up to
  /// another, with your next message (S650, A458; other-agents.md, *A chat
  /// moves to another agent*): a running chat's card offers the agents
  /// that do while its own does; with none, as from a server before S650,
  /// its Agent row stays locked.
  takesOver,

  /// Its sign-in ([loginSubscriptions]) asks in its terminal how you sign
  /// in before it prints its link (A449): Grok's, Cursor or Grok. Add says
  /// to pick there first; without it, the link and its code come at once,
  /// as Codex's do.
  signInMenu,
}

/// An agent Ruddr runs, as the server's registry describes it (S180, A147;
/// other-agents.md, *The contract*): the app draws each agent from this,
/// never from a switch on its kind.
@immutable
class AgentDescriptor {
  const AgentDescriptor({
    required this.kind,
    required this.name,
    required this.program,
    required this.mark,
    this.can = const {},
    this.goalsOn,
    this.compactsWhenIdle = false,
    this.skillMark,
    this.commandMark,
    this.fileMark,
    this.here = true,
    this.signedIn = true,
  });

  /// What the app shows for [kind] when no descriptor describes it (A147):
  /// "Agent", in a mark none can read, which draws as a terminal's, with
  /// nothing an agent may lack.
  const AgentDescriptor.unknown(this.kind)
    : name = 'Agent',
      program = 'Agent',
      mark = '',
      can = const {},
      goalsOn = null,
      compactsWhenIdle = false,
      skillMark = null,
      commandMark = null,
      fileMark = null,
      here = true,
      signedIn = true;

  final AgentKind kind;

  /// Its name, as the window writes it: `Claude`.
  final String name;

  /// Its program's name, as its version goes with it: `Claude Code
  /// 2.1.330` (S147; L238).
  final String program;

  /// Its own mark, an SVG on its grid (p2 n2).
  final String mark;

  /// What it can do of what an agent may lack ([AgentCan]).
  final Set<AgentCan> can;

  /// The accounts, by their names, whose chats' goal it sets, for an agent
  /// whose goal an account's models may take (S534), as Codex; null for any
  /// other, and from a server before S534.
  final Set<String>? goalsOn;

  /// What it can do on [account], one of its subscriptions by its name: what
  /// it [can] on its Main, but for its goal, set there or not ([goalsOn]). On
  /// none known, as on its Main.
  Set<AgentCan> canOn(String? account) => switch (goalsOn) {
    final accounts? when account != null => {
      for (final each in can)
        if (each != AgentCan.goals) each,
      if (accounts.contains(account)) AgentCan.goals,
    },
    _ => can,
  };

  /// Whether the idle rule compacts it when its chat doesn't say (SPEC §22;
  /// L238).
  final bool compactsWhenIdle;

  /// The mark it takes before a skill's name, a command's at a message's
  /// start, and a file's path, in a message for it (S230; shortcuts.md,
  /// *What the agent gets*), from which a bubble draws your chips back:
  /// Claude's `/`, `/` and `@`; Codex's `$`, `/` and none; Antigravity's
  /// `/`, `/` and none. None for a file that goes as its path alone, which
  /// draws back as words, and none for a skill's or a command's of an
  /// agent that lists none.
  final String? skillMark;
  final String? commandMark;
  final String? fileMark;

  /// Whether its program is on the PC, so that it can run there (A652); true
  /// too where the server doesn't say, as one from before A652.
  final bool here;

  /// Whether its own login is in there, as the server last read it (A652);
  /// true too while it isn't read.
  final bool signedIn;

  @override
  bool operator ==(Object other) =>
      other is AgentDescriptor &&
      other.kind == kind &&
      other.name == name &&
      other.program == program &&
      other.mark == mark &&
      setEquals(other.can, can) &&
      setEquals(other.goalsOn, goalsOn) &&
      other.compactsWhenIdle == compactsWhenIdle &&
      other.skillMark == skillMark &&
      other.commandMark == commandMark &&
      other.fileMark == fileMark &&
      other.here == here &&
      other.signedIn == signedIn;

  @override
  int get hashCode => Object.hash(
    kind,
    name,
    program,
    mark,
    Object.hashAllUnordered(can),
    Object.hashAllUnordered(goalsOn ?? const {}),
    compactsWhenIdle,
    skillMark,
    commandMark,
    fileMark,
    here,
    signedIn,
  );

  @override
  String toString() => 'AgentDescriptor(${kind.name}, $name)';
}

/// Every agent the server's registry lists, in its order (A147), as the app
/// read them once it started.
@immutable
class Agents {
  const Agents(this.all);

  /// None described: before the registry is read, each agent stands as
  /// [AgentDescriptor.unknown].
  static const none = Agents([]);

  final List<AgentDescriptor> all;

  /// [kind]'s descriptor, or what stands for one the registry doesn't
  /// describe.
  AgentDescriptor of(AgentKind kind) {
    for (final agent in all) {
      if (agent.kind == kind) return agent;
    }
    return AgentDescriptor.unknown(kind);
  }

  /// Each agent's kind, in the registry's order.
  List<AgentKind> get kinds => [for (final agent in all) agent.kind];

  /// Those on the PC, in the registry's order (A652): what each list of
  /// agents to run on holds.
  List<AgentDescriptor> get here => [
    for (final agent in all)
      if (agent.here) agent,
  ];

  /// [kind]'s descriptor while it's none of those on the PC; null for one
  /// that is, and for none.
  AgentDescriptor? notHere(AgentKind? kind) => switch (kind) {
    final kind? when !of(kind).here => of(kind),
    _ => null,
  };

  /// What a new chat, role or team member runs on where you chose no agent,
  /// and its role's file or its team's template names none that's on the PC
  /// ([agentOn]; A652): the first in the registry's order that's there and
  /// signed in, else the first that's there, as the server says it too
  /// (AgentsHere.first). With none there, the registry's first; none while
  /// none is described, as before the registry is read.
  AgentKind? get first {
    final here = this.here;
    return (here.where((agent) => agent.signedIn).firstOrNull ??
            here.firstOrNull ??
            all.firstOrNull)
        ?.kind;
  }

  /// Where [kind] stands in the registry's order; one it doesn't list
  /// stands after them all.
  int rankOf(AgentKind kind) {
    final at = all.indexWhere((agent) => agent.kind == kind);
    return at < 0 ? all.length : at;
  }

  /// [kinds]' names, in the registry's order, as a sentence lists them:
  /// "Claude and Codex", "Claude, Codex and Plover"; each with [suffix],
  /// as "'s".
  String namesOf(Iterable<AgentKind> kinds, {String suffix = ''}) {
    final names = [
      for (final kind in {
        ...kinds,
      }.toList()..sort((a, b) => rankOf(a).compareTo(rankOf(b))))
        '${of(kind).name}$suffix',
    ];
    return switch (names) {
      [] => '',
      [final only] => only,
      [...final rest, final last] => '${rest.join(', ')} and $last',
    };
  }

  @override
  bool operator ==(Object other) =>
      other is Agents && listEquals(other.all, all);

  @override
  int get hashCode => Object.hashAll(all);
}

/// The agent what starts runs on (A147's ruling): [chosen], the one you
/// picked, else the one its role's file or its team's template names, while
/// it's on the PC; else [Agents.first] once [agents] is read (A652); none
/// while it loads with none chosen. New chat and New team's rows read it
/// alike, and a launch waits for it ([launchAgentOf]). With no agent on the
/// PC, [chosen] stands, and its start says why it can't.
AgentKind? agentOn(AgentKind? chosen, Agents? agents) => switch (agents) {
  null => chosen,
  final agents when chosen == null => agents.first,
  final agents when agents.of(chosen).here || agents.here.isEmpty => chosen,
  final agents => agents.first,
};
