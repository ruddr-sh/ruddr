import 'package:flutter/foundation.dart';
import 'package:ruddr_client/agent_name.dart';
import 'package:ruddr_client/efforts.dart';
import 'package:ruddr_client/interruption_words.dart' show InterruptionCause;
import 'package:ruddr_client/message_words.dart' show ChatId;

import 'answered_thread.dart';
import 'background_run.dart';
import 'box_draft.dart';
import 'chat_thread.dart';
import 'machine.dart' show UsageWindowKind;
import 'project.dart';
import 'shortcuts.dart' show MessageChip;
import 'thread.dart'
    show LiveStep, Pause, StepCall, StepWaits, ThreadItem, entriesOf;
import 'time_order.dart';

// A chat's id, and its name as the list shows it, which a message's words
// read too (A386).
export 'package:ruddr_client/message_words.dart' show ChatId, chatNameOf;

// Why a turn ended short, which a stop's call says too (S834).
export 'package:ruddr_client/interruption_words.dart' show InterruptionCause;

/// What a chat's agent is doing, as the window tells it apart.
enum AgentState {
  /// Waiting for a message: its turn ended, or it never started one.
  idle,

  /// Its turn is running.
  working,

  /// It stopped: an error, an exit, a start that told nothing for as long as
  /// one is given, or Claude's own dialog after an Allow? went unanswered.
  stopped,
}

/// Where a pick of what a chat's agent runs on, or a role you gave it,
/// stands as it applies, as its row tells it (S237; polish.md, *A model or
/// effort on its way*).
enum PickStep {
  /// Its compaction runs first, asked by the pick.
  compacting,

  /// The move that applies it is open, until its session runs on it.
  switching,
}

/// What a pause or a compaction of a chat's agent is at, as its row tells
/// it (SPEC §21, §22; S50).
enum Underway {
  /// Pausing, its turn still running.
  turnEnding,

  /// Pausing, compacting first.
  pauseCompacting,

  /// Pausing, its terminal on its way out.
  pausing,

  /// Compacting, on a `/compact` the server typed for you or the idle rule.
  compacting,
}

/// The program a chat's agent runs (SPEC §8), by the server's name for it:
/// what the app shows of it, its name, its mark and what it can do, is its
/// descriptor's ([AgentDescriptor], agents.dart), never a switch on it
/// (A147; other-agents.md, *The contract*).
@immutable
final class AgentKind {
  const AgentKind(this.name);

  /// Claude and Codex, as the server's registry names them: the agents the
  /// fake describes, and the tests'.
  static const claude = AgentKind('claude');
  static const codex = AgentKind('codex');

  /// The name the wire gives a kind it doesn't know, which no descriptor
  /// describes.
  static const unknown = AgentKind('unknown');

  /// Its name on the wire: `claude`.
  final String name;

  @override
  bool operator ==(Object other) => other is AgentKind && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'AgentKind($name)';
}

/// How a session brought in is coming (S100; agents.md, *No form*): where it
/// runs, it waits until it can come in, then resumes here.
enum ComingIn {
  /// Resuming here: in once its agent has loaded the session.
  loading,

  /// An idle Claude session, stopping where it runs, then resumed here.
  stopping,

  /// A busy Claude session: stopped where it runs once its turn there ends.
  afterTurn,

  /// A Codex session open elsewhere: resumed here once you close it there.
  onceClosed,

  /// Dropped onto a chat still coming in: in as its member once that one is.
  afterCoordinator,
}

/// The unit a member's agent is on, as its row in a project's Overview says
/// it (shell.md, *A project's Overview*): its [name], as `S79`, its [title],
/// and whether the agent [reviews] it, where it doesn't build it.
@immutable
class ChatUnit {
  const ChatUnit(this.name, this.title, {this.reviews = false});

  final String name;
  final String title;
  final bool reviews;

  @override
  bool operator ==(Object other) =>
      other is ChatUnit &&
      other.name == name &&
      other.title == title &&
      other.reviews == reviews;

  @override
  int get hashCode => Object.hash(name, title, reviews);

  @override
  String toString() => 'ChatUnit($name, $title${reviews ? ', reviews' : ''})';
}

/// What an agent starts on as far as it's named (A526): its model, by its
/// name, its effort, or both, each null for what the agent takes by itself,
/// as a new chat's start leaves it out. With both, it's what the agent runs
/// on ([RunsOn]).
@immutable
class StartsOn {
  const StartsOn({this.model, this.effort, this.id});

  final String? model;

  /// None (`''`) for a model that takes none, as Claude's Haiku 4.5 (S324).
  final String? effort;

  /// The id of the model it is, as the server tells it against its agent's
  /// lists, or as a pick carries it: a model is its id (L428), so the card
  /// marks it and compares a pick by it, never by [model], its label. Null
  /// from a server before L428, and in a pick of a model the lists name no
  /// id of.
  final String? id;

  /// As its tip and its line say it: `Opus · high`, or its model alone
  /// where it takes no effort, or either alone where only that is named.
  String get label => _named.join(' · ');

  /// As a move's line and tip say it (A458; design page 112): `sol, high`,
  /// or its model alone where it takes no effort, or either alone where only
  /// that is named.
  String get words => _named.join(', ');

  List<String> get _named => [
    ?model,
    if (effort case final effort? when effort.isNotEmpty) effort,
  ];

  @override
  bool operator ==(Object other) =>
      other is StartsOn &&
      other.model == model &&
      other.effort == effort &&
      other.id == id;

  @override
  int get hashCode => Object.hash(model, effort, id);

  @override
  String toString() => 'StartsOn($label)';
}

/// What an agent runs on (picker.md): one of its agent's models, by its
/// name, and an effort, none (`''`) for a model that takes none, as
/// Claude's Haiku 4.5 (S324); and the model's [id].
@immutable
class RunsOn extends StartsOn {
  const RunsOn(String model, String effort, {super.id})
    : super(model: model, effort: effort);

  @override
  String get model => super.model!;

  @override
  String get effort => super.effort!;

  @override
  String toString() => 'RunsOn($label)';
}

/// A role you gave a chat that waits for its agent's next launch (S133;
/// picker.md, *When a pick applies*; L215): at its idle moment, or its
/// resume. Its [role] is the role's name, or null for no role.
@immutable
class TakenRole {
  const TakenRole(this.role);

  final String? role;

  @override
  bool operator ==(Object other) => other is TakenRole && other.role == role;

  @override
  int get hashCode => role.hashCode;

  @override
  String toString() => 'TakenRole(${role ?? 'no role'})';
}

/// Another agent picked to take a chat over with its next message (A458;
/// other-agents.md, *A chat moves to another agent*; handover/p1 A): [kind],
/// on [runsOn], its model, its effort or both, none where none is known, in
/// [role], a role's name or null for none, and on [subscription], by its
/// name. A pick that leaves [subscription] out has the server choose it as
/// for a new chat (limits/p2 A), and the row it tells names the one it
/// chose; null for an agent that takes none. A pick of the chat's own agent
/// takes one waiting back.
@immutable
class NextAgent {
  const NextAgent(
    this.kind, {
    required this.runsOn,
    required this.role,
    this.subscription,
  });

  final AgentKind kind;
  final StartsOn? runsOn;
  final String? role;
  final String? subscription;

  /// It on [runsOn] instead, the subscription you picked kept.
  NextAgent on(StartsOn runsOn) =>
      NextAgent(kind, runsOn: runsOn, role: role, subscription: subscription);

  /// It on [subscription] instead.
  NextAgent onSubscription(String subscription) =>
      NextAgent(kind, runsOn: runsOn, role: role, subscription: subscription);

  @override
  bool operator ==(Object other) =>
      other is NextAgent &&
      other.kind == kind &&
      other.runsOn == runsOn &&
      other.role == role &&
      other.subscription == subscription;

  @override
  int get hashCode => Object.hash(kind, runsOn, role, subscription);

  @override
  String toString() =>
      'NextAgent(${kind.name}, ${runsOn?.label}, ${role ?? 'no role'}, '
      '$subscription)';
}

/// A model an agent lists (L274; other-agents.md, *Models from the agent*):
/// its [name], as a card shows it, the [efforts] it takes, in its agent's
/// order, none for one that takes none, as Claude's Haiku 4.5, and its
/// [id], which a pick of it carries (L428), null from a server before
/// L428.
@immutable
class ListedModel {
  const ListedModel(this.name, this.efforts, {this.id});

  final String name;
  final List<String> efforts;
  final String? id;

  @override
  bool operator ==(Object other) =>
      other is ListedModel &&
      other.name == name &&
      listEquals(other.efforts, efforts) &&
      other.id == id;

  @override
  int get hashCode => Object.hash(name, Object.hashAll(efforts), id);
}

/// An agent's models and efforts, as the server lists them (picker.md, *The
/// lists*): its main [models], the card's tabs, each by its name (`Opus`,
/// `terra`), its version the server's; the [efforts] they take, together;
/// and every model it lists, [listed], each with its own.
@immutable
class AgentModels {
  const AgentModels({
    required this.agent,
    required this.models,
    required this.efforts,
    this.ids,
    this.listed,
    this.own,
  });

  final AgentKind agent;
  final List<String> models;
  final List<String> efforts;

  /// Each of [models]' ids, in its order (L428): a tab named with no
  /// version is its family's latest. Null from a server before L428, whose
  /// tabs go by their names alone.
  final List<String>? ids;

  /// Every model the agent lists (L274), in its order, each by its name,
  /// the tabs' among them, with the efforts it takes: what ⋯ searches
  /// (picker.md, *Model*). Null while the server never read its list, or
  /// from a server before L274.
  final List<ListedModel>? listed;

  /// What the agent starts on when nothing names it: a new chat's default
  /// with no role, or with a role that names another agent. The server can
  /// name the model while its effort is unknown.
  final StartsOn? own;

  /// The model its card marks for [own], using its id when the list has ids.
  String? get ownModel => switch (own) {
    final own? => nameOf(own),
    null => null,
  };

  /// The id of the model [name], a tab or a listed one, as a pick of it
  /// carries it (L428); null where the server tells none, before L428.
  String? idOf(String name) {
    final ids = this.ids;
    final tab = models.indexOf(name);
    if (ids != null && tab >= 0 && tab < ids.length) return ids[tab];
    for (final each in listed ?? const <ListedModel>[]) {
      if (each.name == name && each.id != null) return each.id;
    }
    return null;
  }

  /// The model the card marks for [runsOn] (L428): the tab or the listed
  /// model whose id is its id, by its name; its id where none is, as a chat
  /// still on gpt-6.1-astra once astra is gpt-6.2-astra; its [RunsOn.model]
  /// where the server tells no ids, before L428.
  String? nameOf(StartsOn runsOn) => switch (runsOn.id) {
    final id? when ids != null => nameOfPicked(id),
    _ => runsOn.model,
  };

  /// How a pick of [name], a tab or a listed one, keeps it, as a new chat's
  /// draft and a new team's member do (A350): by its id ([idOf]), so a list
  /// read meanwhile never points it at another model; by [name] where the
  /// lists tell no ids, before L428.
  String pickOf(String name) => idOf(name) ?? name;

  /// The model the card marks for [picked], a model as a pick keeps it
  /// ([pickOf]; A350), worked out against these lists: the tab or the
  /// listed model whose id it is, by its name, as gpt-6.2-astra is
  /// GPT-6.2-Astra once astra is gpt-6.3-astra; [picked] itself where none
  /// is, as a model kept by its name, before L428, or one its agent no
  /// longer lists.
  String nameOfPicked(String picked) {
    if (ids case final ids?) {
      for (final (tab, each) in ids.indexed) {
        if (each == picked && tab < models.length) return models[tab];
      }
      for (final each in listed ?? const <ListedModel>[]) {
        if (each.id == picked) return each.name;
      }
    }
    return picked;
  }

  /// The efforts [model] takes (other-agents.md, *Each model carries its
  /// efforts*): those the agent lists for it, none where it lists none;
  /// for one it doesn't list, or none, or while its list was never read,
  /// [efforts].
  List<String> effortsOf(String? model) {
    for (final each in listed ?? const <ListedModel>[]) {
      if (each.name == model) return each.efforts;
    }
    return efforts;
  }

  /// The effort [model] runs at where [effort] is named for it, its own
  /// or one it takes from elsewhere, as a role's file, a launch's settings,
  /// a draft or the agent's own (the owner's ruling, A191 rounds 4 and 5).
  /// The model's own list decides first, whatever is known yet of the
  /// agent's own: [effort] where the model takes it, else `''`, none, as
  /// Haiku 4.5 at a role's high is, or at no effort known, so that none is
  /// what a card shows and what a pick carries ([effortWith]). Only while
  /// the model's own list is unknown, as for one the agent doesn't list or
  /// before its list is read, does [effort] stand as it is, null included.
  String? effortAt(String? model, String? effort) {
    final own = [
      for (final each in listed ?? const <ListedModel>[])
        if (each.name == model) each.efforts,
    ].firstOrNull;
    if (own == null) return effort;
    return own.contains(effort) ? effort : '';
  }

  /// The effort the picker carries to another model. An unnamed effort
  /// stays unknown for a model that takes effort. A model that takes none
  /// carries the empty effort, so the next pick takes its lowest.
  String? effortForCard(String? model, String? effort) =>
      model != null && effort == null
      ? effortWith(model, null)
      : effortAt(model, effort);

  /// The effort a start on [model] names, a model you picked or a role's
  /// file names with no effort beside it: [own]'s, as its card shows it
  /// there ([effortAt]), since the agent may keep another for that model, as
  /// Claude keeps one for each (S716). Null while [own] isn't known, where
  /// the card shows none and the agent takes its own.
  String? effortShownOn(String model) => switch (own?.effort) {
    final effort? => effortAt(model, effort),
    null => null,
  };

  /// The effort that goes with [model] once it's picked at [effort]
  /// (picker.md, *Effort*): [effort] where it takes it, else the highest
  /// it takes below it, else its lowest, as sol · max, then luna, is luna
  /// · xhigh, and a model picked from one that takes none, at `''`, takes
  /// its lowest; `''`, none, for one that takes none; null where [effort]
  /// is null, which names none.
  String? effortWith(String model, String? effort) {
    final takes = effortsOf(model);
    if (takes.isEmpty) return '';
    if (effort == null) return null;
    return nearestEffort(takes, effort, _levels());
  }

  /// Every effort its models take, lowest first ([effortLevels], L274):
  /// in the order each listed model's own efforts give them, [efforts],
  /// the tabs' together, settling only what no model's own list does.
  List<String> _levels() => effortLevels([
    for (final model in listed ?? const <ListedModel>[]) model.efforts,
  ], efforts);

  @override
  bool operator ==(Object other) =>
      other is AgentModels &&
      other.agent == agent &&
      listEquals(other.models, models) &&
      listEquals(other.efforts, efforts) &&
      listEquals(other.ids, ids) &&
      listEquals(other.listed, listed) &&
      other.own == own;

  @override
  int get hashCode => Object.hash(
    agent,
    Object.hashAll(models),
    Object.hashAll(efforts),
    switch (ids) {
      final ids? => Object.hashAll(ids),
      null => null,
    },
    switch (listed) {
      final listed? => Object.hashAll(listed),
      null => null,
    },
    own,
  );
}

/// Where an Allow? comes from (SPEC §10).
enum ApprovalKind {
  /// The agent's permission hook, which waits for your answer.
  hook,

  /// Claude's own dialog, shown when the hook gave up or never ran: Allow
  /// presses its Enter, and Deny its Esc (shell.md, *Claude's dialog on its
  /// card*).
  dialog,
}

/// What became of an Allow? that went (S31, SPEC §10).
enum ApprovalEnd {
  /// The agent took your Allow.
  allowed('Allowed'),

  /// The agent took your Deny.
  denied('Denied'),

  /// It went with no answer the agent took: its hook gave up, the agent moved
  /// on, or its terminal ended.
  noAnswer('No answer');

  const ApprovalEnd(this.label);

  /// What its line says became of the Allow?.
  final String label;
}

/// An Allow?: the agent asks to run something and waits for your answer
/// (SPEC §10).
@immutable
class Approval {
  const Approval({
    required this.id,
    required this.summary,
    required this.requestedAt,
    this.kind = ApprovalKind.hook,
    this.tool,
    this.screen,
    this.forward,
  });

  final String id;

  /// What it asks to run, such as a command.
  final String summary;

  final DateTime requestedAt;

  final ApprovalKind kind;

  /// The tool it asks for, such as Bash.
  final String? tool;

  /// What the agent's screen shows for Claude's own dialog, which its card
  /// shows.
  final String? screen;

  /// Why a member's Allow? reaches you: its coordinator's note, once the
  /// coordinator forwarded it, or the server's reason while the coordinator
  /// isn't running (S55). Null while it waits on the coordinator, and for
  /// an agent in no team (shell.md, *Needs you is what blocks*).
  final String? forward;

  /// This Allow? forwarded to you with [note].
  Approval forwarded(String note) => Approval(
    id: id,
    summary: summary,
    requestedAt: requestedAt,
    kind: kind,
    tool: tool,
    screen: screen,
    forward: note,
  );
}

/// Why an agent stopped (the shell page, failed).
enum AgentStop {
  /// An error ended it.
  error,

  /// Its program exited.
  exited,

  /// hc told nothing of its start for as long as one is given
  /// ([Chat.startLimit]; S677).
  noStatus,

  /// Claude showed its own dialog after an Allow? went unanswered.
  ownDialog,

  /// Ruddr tried to resume its interruption for 6 hours without getting
  /// through ([Interruption.waitsForYouSince]; agents.md, *Auto resume*):
  /// it waits for your Resume.
  interrupted,
}

/// What a chat a usage limit holds waits for, as the server decided it
/// (S219; subscriptions.md, *The switch, at the limit*): the reset of the
/// window that ran out where it runs; another subscription's five hours,
/// to move there as they reset; or room, when no subscription has any.
enum LimitWait {
  /// Its own window's reset, where it runs: "Waits for `Second`'s 5
  /// hours".
  itsReset,

  /// Another subscription's five hours, to move there as they reset.
  moveAt,

  /// Room, which no subscription has: "No subscription has usage left".
  room,
}

/// An agent's turn that ended short and that Ruddr resumes (S146;
/// agents.md, *Auto resume*), from its end until a later turn gets through:
/// why, since when, how many tries went in, and when the next goes.
@immutable
class Interruption {
  const Interruption({
    required this.cause,
    this.since,
    this.attempt = 0,
    this.nextTryAt,
    this.resetsAt,
    this.waitsForYouSince,
    this.switchingTo,
    this.answeredAt,
    this.window,
    this.waitsFor,
    this.waitsOn,
    this.waitsWindow,
    this.model,
    DateTime? resumesAt,
  }) : resumesAt = resumesAt ?? nextTryAt;

  final InterruptionCause cause;

  /// When the first end of this run of them was read, later by as long as the
  /// server's computer slept since: how long Ruddr tried counts from it.
  final DateTime? since;

  /// How many resumes Ruddr typed in since [since]: 0 before the first.
  final int attempt;

  /// When Ruddr tries next; null while it waits for your login, or for
  /// you.
  final DateTime? nextTryAt;

  /// A usage limit's reset; null for the other causes, or none known.
  final DateTime? resetsAt;

  /// When it came to wait for you: 6 hours of tries without getting
  /// through. Null before.
  final DateTime? waitsForYouSince;

  /// The subscription a usage limit's chat goes on with, by its name, from
  /// the limit until its turn gets through (S204; subscriptions.md, The
  /// switch, at the limit): its process restarts on it; null for every
  /// other.
  final String? switchingTo;

  /// When Ruddr answered the agent's usage-limit question for you, its
  /// option that waits and goes on at the reset (S182; agents.md, *Auto
  /// resume*): the agent goes on by itself at [resetsAt]; null while none
  /// was answered.
  final DateTime? answeredAt;

  /// A usage limit's (S219): which window of its subscription ran out;
  /// null for the other causes, or none known.
  final UsageWindowKind? window;

  /// A usage limit's, while it holds the chat and no move is under way
  /// (S219): what it waits for; null while it moves, for the other causes,
  /// and from a server before it.
  final LimitWait? waitsFor;

  /// The subscription it waits for, by its name: where it runs for
  /// [LimitWait.itsReset], the one it moves to for [LimitWait.moveAt];
  /// null for [LimitWait.room], which names none.
  final String? waitsOn;

  /// The window it waits for, of [waitsOn] (S221): for
  /// [LimitWait.itsReset], the one that holds it out where it runs the
  /// longest, which can be its week where its five hours ran out; for
  /// [LimitWait.moveAt], the other one's five hours; null for
  /// [LimitWait.room], and while none is known.
  final UsageWindowKind? waitsWindow;

  /// The model whose own week [window] or [waitsWindow] is, when either is
  /// [UsageWindowKind.model] (S502), by the name that week goes by, as
  /// Fable; for [InterruptionCause.notInPlan], the model its plan leaves
  /// out, as its agent names it, "GPT-6 Luna" (S506); null for the others,
  /// and from a server before S502.
  final String? model;

  /// Whether it waits for your Resume, past its 6 hours.
  bool get waitsForYou => waitsForYouSince != null;

  /// Whether Ruddr answered its limit's question, so its agent resumes at
  /// the reset by itself.
  bool get answered => answeredAt != null;

  /// When its agent resumes, as the server says it to every place (S855;
  /// L619): the minute of Ruddr's next try, [nextTryAt], or its limit's reset
  /// once its question was [answered], and its wait's line's. A limit whose
  /// try is going in keeps the minute it went in at. Null for none known.
  final DateTime? resumesAt;

  @override
  bool operator ==(Object other) =>
      other is Interruption &&
      other.cause == cause &&
      other.since == since &&
      other.attempt == attempt &&
      other.nextTryAt == nextTryAt &&
      other.resetsAt == resetsAt &&
      other.waitsForYouSince == waitsForYouSince &&
      other.switchingTo == switchingTo &&
      other.answeredAt == answeredAt &&
      other.window == window &&
      other.waitsFor == waitsFor &&
      other.waitsOn == waitsOn &&
      other.waitsWindow == waitsWindow &&
      other.model == model &&
      other.resumesAt == resumesAt;

  @override
  int get hashCode => Object.hash(
    cause,
    since,
    attempt,
    nextTryAt,
    resetsAt,
    waitsForYouSince,
    switchingTo,
    answeredAt,
    window,
    waitsFor,
    waitsOn,
    waitsWindow,
    model,
    resumesAt,
  );
}

/// Which Claude Code or Codex a chat's live agent runs, and the newer one
/// installed that it moves onto at its next rest (S147; agents.md, *Onto a
/// new Claude Code or Codex*), as its row tells them.
@immutable
class AgentVersion {
  const AgentVersion({this.runs, this.newer, this.moveFailure});

  /// The version its agent runs, as `2.1.300`; null when none is known.
  final String? runs;

  /// The newer version installed that it moves to, or that it couldn't
  /// move to ([moveFailure]); null while it runs the installed one.
  final String? newer;

  /// Why its agent couldn't come back on [newer], which its chat's line
  /// says; null otherwise.
  final String? moveFailure;

  /// Whether its agent runs an older version than the one installed, and
  /// moves onto it once it rests: one whose move failed doesn't, paused on
  /// its session since.
  bool get older => runs != null && newer != null && moveFailure == null;

  @override
  bool operator ==(Object other) =>
      other is AgentVersion &&
      other.runs == runs &&
      other.newer == newer &&
      other.moveFailure == moveFailure;

  @override
  int get hashCode => Object.hash(runs, newer, moveFailure);
}

/// What you're writing in a box, a chat's or any other's ([DraftPlace]), as
/// the server keeps it for every device (SPEC §6): the last one written
/// wins. With a chat's, the messages you staged in it (S118).
@immutable
class ChatDraft {
  const ChatDraft({
    required this.text,
    required this.version,
    this.at,
    this.images = const [],
    this.chips = const [],
    this.title = '',
    this.newChat,
    this.extra,
    this.staged = const [],
    this.write,
  });

  /// [box], as the server keeps it at [version].
  ChatDraft.of(
    BoxDraft box, {
    required int version,
    DateTime? at,
    List<StagedMessage> staged = const [],
    DraftWrite? write,
  }) : this(
         text: box.text,
         version: version,
         at: at,
         images: box.images,
         chips: box.chips,
         title: box.title,
         newChat: box.newChat,
         extra: box.extra,
         staged: staged,
         write: write,
       );

  /// Its text, empty when there's none.
  final String text;

  /// Its number, one more each write or clear, and each stage, bring back
  /// or discard, from any device.
  final int version;

  /// When you last typed or cleared what it holds, by the server's clock;
  /// null where the server didn't say.
  final DateTime? at;

  /// Its pictures, each in its place, and the skills, commands and files you
  /// picked in it (S748).
  final List<DraftImage> images;
  final List<MessageChip> chips;

  /// The title of a thread you're starting; empty for none.
  final String title;

  /// What a new chat you haven't started is set to; null for any other box.
  final NewChatDraft? newChat;

  /// What the app keeps beside its words ([BoxDraft.extra]).
  final String? extra;

  /// The chat's staged messages at [version], the newest first (S118).
  final List<StagedMessage> staged;

  /// Which write of which device's it is (S832); null for what no device
  /// wrote, as what a send leaves, or where the server doesn't say.
  final DraftWrite? write;

  /// What it holds, whichever its number.
  BoxDraft get box => BoxDraft(
    text: text,
    images: images,
    chips: chips,
    title: title,
    newChat: newChat,
    extra: extra,
  );
}

/// A message you staged in a chat (chat.md, *Stage a message, send
/// another, bring it back*; S118): the box's words, its pictures and its
/// chips, set aside on the chat's staged list until you bring it back or
/// discard it.
@immutable
class StagedMessage {
  const StagedMessage({
    required this.id,
    required this.text,
    required this.at,
    this.images = const [],
    this.chips = const [],
    this.extra,
  });

  /// Its number in its chat: that of the change that staged it.
  final int id;

  /// Its words, as the box held them.
  final String text;

  /// When the server staged it.
  final DateTime at;

  /// Its pictures, chips and what the app kept beside its words, as the
  /// box's draft held them (S748).
  final List<DraftImage> images;
  final List<MessageChip> chips;
  final String? extra;

  /// What it held, as its box did.
  BoxDraft get box =>
      BoxDraft(text: text, images: images, chips: chips, extra: extra);

  @override
  bool operator ==(Object other) =>
      other is StagedMessage &&
      other.id == id &&
      other.at == at &&
      other.box == box;

  @override
  int get hashCode => Object.hash(id, at, box);
}

/// An agent's context: the tokens it holds, against the window it is
/// measured by (SPEC §22), Claude's auto-compact window or Codex's model
/// window, when there is one: Claude's settings may set none for its model.
@immutable
class AgentContext {
  const AgentContext({required this.tokens, this.window});

  /// The idle rule's mark (SPEC §22), as the donut and its tip show it: the
  /// server compacts an agent over it once it has been idle for [idle].
  static const rule = 150000;

  /// How long the idle rule waits after the agent's turn ends, as its tip and
  /// its compaction's line say.
  static const idle = Duration(minutes: 50);

  final int tokens;

  /// The window, or null when Claude's settings set none for its model.
  final int? window;

  /// How much of the window it fills, from none to all of it, and none
  /// without a window.
  double get filled => switch (window) {
    final window? when window > 0 => (tokens / window).clamp(0, 1),
    _ => 0,
  };

  /// Where the idle rule's mark is in the window, from its start to its end,
  /// and at its start without a window.
  double get mark => switch (window) {
    final window? when window > 0 => (rule / window).clamp(0, 1),
    _ => 0,
  };

  @override
  bool operator ==(Object other) =>
      other is AgentContext && other.tokens == tokens && other.window == window;

  @override
  int get hashCode => Object.hash(tokens, window);
}

/// The project a folder holds: this round, its repository's name.
String projectOf(String folder) =>
    folder.split('/').where((part) => part.isNotEmpty).lastOrNull ?? folder;

/// A chat with its agent.
@immutable
class Chat {
  const Chat({
    required this.id,
    required this.name,
    this.titled = true,
    required this.project,
    this.projectId,
    this.palette = ProjectPalette.teal,
    this.state = AgentState.idle,
    this.approvals = const [],
    this.latest,
    this.latestWrittenAt,
    this.line,
    this.latestAt,
    this.running = false,
    this.command,
    this.commandSince,
    this.commandCode,
    this.background,
    this.seed,
    this.sendId,
    this.folder,
    this.kind = AgentKind.claude,
    this.agentId,
    this.hadTerminal = false,
    this.stop,
    this.stoppedAt,
    this.word,
    this.status,
    this.since,
    this.step,
    this.attention,
    this.stopForward,
    this.coordinator,
    this.memberName,
    this.members = const [],
    this.issues = const [],
    this.context,
    this.turnEndedAt,
    this.cacheWarmUntil,
    this.autoCompact = false,
    this.compactsAt,
    this.pausedAt,
    this.asleep = false,
    this.pausing = false,
    this.stopping = false,
    this.compactAsked = false,
    this.compactingSince,
    this.resuming = false,
    this.inPauseAll = false,
    this.sessionSince,
    this.createdAt,
    this.seenAt,
    this.answeredAt,
    this.newsAt,
    this.forYouAt,
    this.wroteAt,
    this.machineAtWork,
    this.machineTurnOpen,
    this.machineWaitsOnYou,
    this.turnSince,
    this.turnOverAt,
    this.unit,
    this.headline,
    this.startingSince,
    this.startLimit,
    this.startShows = false,
    this.role,
    this.runsOn,
    this.pick,
    this.takesRole,
    this.nextAgent,
    this.pickStep,
    this.newsThread,
    this.answeredThreads = const [],
    this.archivedAt,
    this.comingIn,
    this.handsOver = false,
    this.hasArtifacts = false,
    this.hasThreads = false,
    this.threadsWaiting = 0,
    this.hasRoutines = false,
    this.interruption,
    this.agentVersion,
    this.subscription,
    this.subscriptionPick,
    this.pinnedAt,
  });

  /// The chat each one draws as, when it is one whose [seenAt] alone moved
  /// since ([withSeen]); none for one that draws as itself.
  static final _drawnAs = Expando<Chat>('drawn as');

  /// This chat with [at] as when you last saw it, and nothing else moved
  /// ([copyWith]): it draws as this one does ([drawsAs]), as what you see
  /// of it reads every field but [seenAt], which the list's dot alone reads
  /// ([newsIn]). Going between Chats and Projects tells the server you saw
  /// the open chat (S82), and its view stands as it was through it (A181).
  Chat withSeen(DateTime at) {
    if (at == seenAt) return this;
    final seen = copyWith(seenAt: at);
    _drawnAs[seen] = _drawnAs[this] ?? this;
    return seen;
  }

  /// Each chat with its start showing, once made ([withStartShown]).
  static final _startShown = Expando<Chat>('start shown');

  /// This chat with its agent's start showing ([startShows]; A487): the same
  /// one each time, and for one whose [seenAt] alone moved since ([withSeen]),
  /// one that draws as that did ([drawsAs]).
  Chat withStartShown() {
    final drawn = _drawnAs[this] ?? this;
    final shown = _startShown[drawn] ??= drawn.copyWith(startShows: true);
    final at = seenAt;
    if (identical(drawn, this) || at == null) return shown;
    return _startShown[this] ??= shown.withSeen(at);
  }

  /// Whether this draws as [other]: the same chat, or one of them [other]
  /// with its [seenAt] alone moved ([withSeen]). A view of a chat builds
  /// again only once what it draws changed, as the chat area's and a row of
  /// the list do.
  bool drawsAs(Chat other) =>
      identical(this, other) ||
      identical(_drawnAs[this] ?? this, _drawnAs[other] ?? other);

  /// What [copyWith] takes for a field it leaves as it is.
  static const _same = Object();

  /// How long a chat you wrote in stays under Focus's Working and new after
  /// your last message there, unless it works or has news ([wroteAt];
  /// shell.md, Focus; three hours, design page 51).
  static const recentFor = Duration(hours: 3);

  /// How long a working agent goes without anything new, and with nothing
  /// running, before it shows quiet (shell.md, *Quiet marks, never calls*).
  static const quietAfter = Duration(minutes: 10);

  /// How long an agent's start lasts before it shows (A487): a quick one
  /// says nothing.
  static const startShownAfter = Duration(seconds: 5);

  final ChatId id;

  /// Its name as people read it: a member's [memberName], never its first
  /// prompt or its transcript's title (L200, L232); else Claude's title for
  /// the session, until you rename it.
  final String name;

  /// Whether its agent titled it yet. Until then its [name] says New chat,
  /// muted (the shell page, new).
  final bool titled;

  /// The project it works in, by its name: its folder's name until the
  /// server places it in one; none for a chat in no project.
  final String project;

  /// Its project, once the server placed it in one (SPEC §19).
  final ProjectId? projectId;

  /// The colours its avatars are drawn in: its project's (shell.md,
  /// *Avatars*), or no project's greys ([ProjectPalette.noProject]).
  final ProjectPalette palette;

  /// Whether it is in no project (agents.md, *Chats with no project*): in
  /// no project's greys, which only such a chat is drawn in, naming none.
  bool get inNoProject => palette == ProjectPalette.noProject;

  final AgentState state;

  /// The Allow? requests its agent waits on, oldest first.
  final List<Approval> approvals;

  /// The latest message, yours or the agent's; null before the first.
  final String? latest;

  /// When [latest] came: the last bubble's time, or the headline's when
  /// the headline is the newer; null when unknown. A thread's news holds
  /// the row's line only while it came after this (L187).
  final DateTime? latestWrittenAt;

  /// The line its row names at rest, as the server decides it (S380;
  /// shell.md, *Changed by Quiet chats*): the newest of your words and its
  /// agent's, never a failure's, Ruddr's line of a usage limit, its wait,
  /// a switch of subscription or a lost connection's run, and its
  /// headline, each as its thread draws it; null from a server before it,
  /// whose row names [latest].
  final ThreadItem? line;

  /// When the chat last had something new, a working agent's lines too,
  /// which its avatar's quiet reads ([quietFrom]); null when unknown. The
  /// list orders by [newsAt], and its row's time says it (chat-list/p3 A),
  /// and both read this where the server says none.
  final DateTime? latestAt;

  /// Whether its agent runs a command: a call with no result yet, or a
  /// background command that hasn't reported back.
  final bool running;

  /// The call its agent runs now, as its card names it, and since when; null
  /// while it runs none. The thread's live line names it once the turn
  /// ended, as a command left running (A162; chat.md, *Its next step*), and
  /// within a turn only while the agent's latest call polls it (S58, S321).
  final String? command;
  final DateTime? commandSince;

  /// Whether [command] is code, as its call's adapter marks its words
  /// (S426): the live line sets it as code, else in Geist, as the agent's
  /// words, as Claude's description of a Bash call it left running. Null
  /// from a server before S426, whose command the line sets as code, as it
  /// did before (chat.md, *One machine decides it*, 3).
  final bool? commandCode;

  /// All that its agent runs beside its turn, its subagents and the commands
  /// it left running, the oldest first; null from a server before A765, which
  /// tells the newest [command] alone. What runs of it is [inBackground]'s to
  /// say.
  final BackgroundRuns? background;

  /// What its avatar is drawn from. Step 2 draws one at random when the agent
  /// starts (SPEC §6); until then the chat's id stands in.
  final String? seed;

  /// The seed its avatar is drawn from.
  String get avatarSeed => seed ?? 'chat ${id.value}';

  /// The id the app sent its launch with (S629; A445): by it the window
  /// that launched it knows the chat it shows as a new chat, before its
  /// launch answers. None for one launched with none, and from a server
  /// before it.
  final String? sendId;

  /// The folder its agent works in, which a new chat can start in too.
  final String? folder;

  /// The program its agent runs.
  final AgentKind kind;

  /// Its agent's terminal in hc, such as t7, while it has one.
  final String? agentId;

  /// Whether its chat has had a terminal, as its row says (S32): from hc's
  /// answer to its launch, or its terminal joining, through its end, and
  /// while it's paused. A member whose terminal went before its transcript
  /// had anything has ended, on any device and after a restart.
  final bool hadTerminal;

  /// Why its agent stopped, while it is [AgentState.stopped].
  final AgentStop? stop;

  /// When its stop began, as its line in its thread has it once it's over,
  /// which the server keeps (S747); null for a stop whose line it doesn't
  /// keep, and from a server before it.
  final DateTime? stoppedAt;

  /// The agent's own status word, as hc reports it, such as blocked.
  final String? word;

  /// What the agent says it is doing, as hc reports it, which the thread's
  /// live line shows while it works (SPEC §9.6, *Between blocks*).
  final String? status;

  /// When the agent's status word last changed.
  final DateTime? since;

  /// What names its live line while its agent works on a turn, as the
  /// server's one machine decides it (S336; chat.md, *One machine decides
  /// it*, 3); null while it doesn't, and from a server that sends none or
  /// one of a kind the app doesn't know, whose line reads the thread
  /// ([entriesOf]).
  final LiveStep? step;

  /// What the agent's screen shows while it needs you for something no
  /// Allow? answers, such as a stop (SPEC §8.3).
  final String? attention;

  /// Why a member's stop reaches you, as [Approval.forward] says for an
  /// Allow?: its coordinator's note, or the server's reason, while it lasts.
  final String? stopForward;

  /// The chat of its coordinator, when its agent is a member of a team
  /// (SPEC §19): its chat opens in place of the coordinator's, with Back.
  final ChatId? coordinator;

  /// Its name in its team, when it is a member: `--name`, else its role,
  /// numbered when taken (SPEC §20).
  final String? memberName;

  /// Its members, when it is a coordinator, the oldest first, ended ones
  /// too.
  final List<Member> members;

  /// The numbers of its project's issues Start gave it, the oldest first,
  /// which its head names (A400; S579): none for none.
  final List<int> issues;

  /// Whether it is a team's (S367; state-r3/p1 A): a coordinator with a
  /// member, or a member. Its state is then its headline and Today and
  /// Next, with no list of items to read.
  bool get inTeam => coordinator != null || members.isNotEmpty;

  /// What its agent is named by, the same everywhere ([agentNameOf]; L454,
  /// L539): a member by its name in its team, and any other chat by its own
  /// name, one with members too.
  String get agentName => agentNameOf(memberName: memberName, chatName: name);

  /// Its agent's context (SPEC §22); null while the server doesn't know it,
  /// as before its first turn ends.
  final AgentContext? context;

  /// When its agent's last turn ended; null before the first did.
  final DateTime? turnEndedAt;

  /// Until when Claude's cache of its context is warm, an hour after its
  /// last turn ended; null for Codex's, and before Claude's first turn ends.
  final DateTime? cacheWarmUntil;

  /// Whether the idle rule compacts its agent (SPEC §22).
  final bool autoCompact;

  /// When the idle rule will compact its agent, as the server times it (SPEC
  /// §22); null whenever it won't.
  final DateTime? compactsAt;

  /// When its agent paused (SPEC §21): its terminal gone and its session
  /// kept, to resume. Null while it runs, once it ended, and while it's
  /// [asleep].
  final DateTime? pausedAt;

  /// Whether its agent is at rest with no process (S783; startup.md, *The
  /// agents after a restart*): Pause all or a restart ended it with nothing
  /// under way, its session kept. It reads as any chat at rest, never
  /// [paused], and starts with your message, as work comes for it, or as you
  /// open its terminal, [resuming] until that joins. False from a server
  /// before it, whose rows say paused.
  final bool asleep;

  /// Whether its agent is pausing, from the request until it paused: its
  /// turn ending, its compaction, then its terminal's end.
  final bool pausing;

  /// Whether your Stop is on its way to the turn it's at, from the frame you
  /// press it until that turn ends (A519): never the server's, only your
  /// act's on it.
  final bool stopping;

  /// Whether your Compact now is on its way, from the frame you press it
  /// until its compaction starts, which waits for its agent's next rest
  /// (A519; compaction.md, *Each compactor*): never the server's, only your
  /// act's on it.
  final bool compactAsked;

  /// When a `/compact` the server typed went in, whatever asked for it (you,
  /// the idle rule or its pause), until its compaction is done (S50); null
  /// otherwise, as for one typed in its terminal.
  final DateTime? compactingSince;

  /// What its agent's pause or compaction is at: its turn ending, then a
  /// compaction, then its terminal's end, for a pause, and a compaction for
  /// you or the idle rule; null while neither goes on, and once it paused.
  /// A switch at a limit's restart is none ([switchingTo]), though it ends
  /// its terminal as a pause does.
  Underway? get underway => switch (this) {
    Chat(paused: true) => null,
    Chat(switchingTo: _?) => null,
    Chat(pausing: true, compactingSince: _?) => Underway.pauseCompacting,
    Chat(pausing: true, turnOpen: true) => Underway.turnEnding,
    Chat(pausing: true) => Underway.pausing,
    Chat(compactingSince: _?) => Underway.compacting,
    // Asked at rest, it goes in at once.
    Chat(compactAsked: true, turnOpen: false) => Underway.compacting,
    _ => null,
  };

  /// Whether its paused agent, or one [asleep], is resuming, from Resume's
  /// mark until a terminal joins its chat, when it is neither any more.
  final bool resuming;

  /// Whether Pause all holds it (S95; shell.md, *A handbrake, not a
  /// button*): pausing with everything else, or paused so, until its agent
  /// is back, any resume ending it.
  final bool inPauseAll;

  /// When its agent's session began, as its newest transcript first tells
  /// it (S95): how long it has run, on Pause all's sheet; null while
  /// unread.
  final DateTime? sessionSince;

  /// When the chat was made, as its row says: for a session brought in, when
  /// it came in, its history from before then read as yours (quiet.md, *Only
  /// your words and the agent's replies to them are bubbles*). A chat the
  /// app started has nothing before it. Null when unknown.
  final DateTime? createdAt;

  /// When you last saw it (S82, chats.seen), on any device: as it showed in
  /// the chat area, and as it stopped showing. Null before you ever did, and
  /// where the server doesn't say. News after it marks its row in the list
  /// (round 2, rlist 4 and 5).
  final DateTime? seenAt;

  /// When a turn your message started last ended with its agent's reply
  /// (S82): an answer to you, which marks its row in the list until you see
  /// the chat, where an update its agent gives on its own doesn't (round 2,
  /// rlist 5 and 7). Null before one did.
  final DateTime? answeredAt;

  /// When it last had something for you (S89): its agent answered you, a
  /// decision, a check, an Allow?, a stop or a page of it came to you, or
  /// it was made or brought in; never a working agent's line, which moves
  /// its row no more (the owner, 2026-11-12: "Chats should only reorder
  /// when they have an update for me"). Null from a server before it.
  final DateTime? newsAt;

  /// When its agent's machine last had an event for you (S211;
  /// chat-list/p1 A): what calls you, its answer to a turn of yours, an
  /// Allow?, a stop, a decision or a check that came to wait on you, a
  /// page, or its reply in a thread. It moves [newsAt] with it, where your
  /// own message and the chat's start move [newsAt] alone. The list's dot
  /// reads it after [seenAt]; null from a server before it, and before its
  /// first, where the dot reads what came as it did before.
  final DateTime? forYouAt;

  /// When your last message in it went in, typed, queued or held (S292;
  /// ChatListRow.wroteAt), or the task you typed in New chat that made it;
  /// never what an agent writes. Focus keeps it under Working and new for
  /// [Chat.recentFor] after it (A217). Null before your first, and from a
  /// server before it.
  final DateTime? wroteAt;

  /// Whether its agent's machine stands at work (S211; chat-list/p2 A): its
  /// turn Starting, Working or Moving, or Compacting within a run; never a
  /// compaction at rest, nor a command left running in the background.
  /// Null from a server before it, where hc's word stands ([atWork]).
  final bool? machineAtWork;

  /// Whether its agent's turn is open, as its machine tells it (S379;
  /// ChatListRow.turnOpen): at work, and pausing while its pause waits for
  /// that turn's end, as its transcript reads it, whatever hc says. Null
  /// from a server before it ([turnOpen]).
  final bool? machineTurnOpen;

  /// Whether its agent's turn waits on you, as its machine tells it (L603;
  /// ChatListRow.waitsOnYou): on an Allow?, a question or a sign-in, and
  /// after your answer until it's at work again. Null from a server before
  /// it.
  final bool? machineWaitsOnYou;

  /// While its turn is open, when its agent went to work on it, as its
  /// machine tells it (S404; ChatListRow.turnSince; chat.md, *Its next
  /// step*, 4): the turn's start, or its return from a wait on you. Its live
  /// line counts from it, hc's word never moving it while the turn is open.
  /// Null while none is, and from a server before it, where hc's [since]
  /// stands for it.
  final DateTime? turnSince;

  /// When its agent's newest turn was over, however it ended: its own end,
  /// an interrupt of yours or a failure, where [turnEndedAt] is its own end
  /// alone, which its cache reads. Null before its first turn's end.
  final DateTime? turnOverAt;

  /// The unit it has in hand, a member's; null for none, and from a server
  /// before A480.
  final ChatUnit? unit;

  /// Its headline, whatever came since ([latest] is it only while it's the
  /// newer): the latest line of its state's Now; null for none.
  final String? headline;

  /// Since when its agent starts, whichever launch it's on, a first one, a
  /// resume or a fresh start, as its machine tells it (S677;
  /// ChatListRow.startingSince): until it's in, asks something, ends, or is
  /// called for telling nothing. Null otherwise, and from a server before
  /// it.
  final DateTime? startingSince;

  /// How long a start that tells nothing is given before it's called, while
  /// it starts and once it stopped so ([AgentStop.noStatus]), as the server
  /// says (S677; ChatListRow.startLimitSeconds); null otherwise, and from a
  /// server before it.
  final Duration? startLimit;

  /// Whether its start has lasted [startShownAfter], as [chatsProvider] tells
  /// it, one clock for every place that shows it ([starting]).
  final bool startShows;

  /// Whether its agent's start shows (A487): it has lasted
  /// [startShownAfter], and nothing tells more of it, as a turn its
  /// transcript opened, a pause you asked for, its switch at a limit, whose
  /// restart it is ([switchingTo]), or its stop. Its live line and its row
  /// say "Starting…", and it counts as at work ([works]).
  bool get starting =>
      startShows &&
      startingSince != null &&
      !turnOpen &&
      underway == null &&
      switchingTo == null &&
      state != AgentState.stopped &&
      !archived;

  /// Whether your Start fresh is on its way, whose own words, "Starting
  /// fresh…", stand at its thread's foot and on its row (A426).
  bool get startsFresh => switch (line) {
    Pause(:final starting) => starting,
    _ => false,
  };

  /// The role its agent started in, as `coordinator`; null for none, and
  /// where the server doesn't say.
  final String? role;

  /// What its agent runs on as its session runs (picker.md); null where the
  /// server doesn't say.
  final RunsOn? runsOn;

  /// What you picked for it to run on while it worked or was paused, which
  /// waits for its turn's end or its resume (picker.md, *When a pick
  /// applies*); null with none waiting.
  final RunsOn? pick;

  /// The role you gave it that waits for its agent's next launch, at its
  /// idle moment or its resume (S133; L215); null with none waiting.
  final TakenRole? takesRole;

  /// Another agent you picked to take it over with your next message
  /// (A458; other-agents.md, *A chat moves to another agent*), its model,
  /// its effort, its role and its subscription; null with none waiting, and
  /// from a server before S650.
  final NextAgent? nextAgent;

  /// Whether it moves to another agent now (A525): from the message that
  /// moves it, while the agent it had ends its turn, until the next one is
  /// in, whatever its row goes through meanwhile. What waits for its agent
  /// waits for the next one. False from a server before it.
  final bool handsOver;

  /// Whether a pick of yours waits for it to take: what it runs on, its
  /// role (L215), or another agent (A458), as the ring on its avatar says.
  bool get pickWaits => pick != null || takesRole != null || nextAgent != null;

  /// Where what waits in [pick] or [takesRole] stands as it applies
  /// (S237): compacting, then switching; null while it waits, and with
  /// none.
  final PickStep? pickStep;

  /// The thread its row's line names with its news until you read it
  /// (threads.md, *The list's dot*): the latest with a message of its
  /// agent's you haven't read, in a thread you wrote in or one its agent
  /// started; null for none.
  final ChatThread? newsThread;

  /// The threads where its agent answered words of yours, and you haven't
  /// read its answer (S356; threads.md, *A reply to your note says where it
  /// is*): a note's on its review or one of its pages, or a decision's, the
  /// newest answer first. Its row's line names the newest until you read
  /// it, as [newsThread]'s kin. None from a server before it.
  final List<AnsweredThread> answeredThreads;

  /// When you archived it (S101; agents.md, *Archived chats wait at the
  /// list's foot*): its agent paused, and the chat at the list's foot until
  /// Reopen; null for every chat not archived.
  final DateTime? archivedAt;

  /// How its session, brought in, is coming (S100), until its agent is in;
  /// null for every chat in.
  final ComingIn? comingIn;

  /// Whether its agent's record holds an artifact (S113), which gives it
  /// the Pages door with no page (pages/p2 A): false until the server has
  /// read it, and from a server before it.
  final bool hasArtifacts;

  /// Whether it has a thread, open or resolved, and how many of its
  /// threads wait on you, as its row tells them (S377): what its Threads
  /// door stands on until its model brings its threads, as Pages' stands
  /// on [hasArtifacts]. None from a server before it.
  final bool hasThreads;
  final int threadsWaiting;

  /// Whether it has a routine, on or off (S682), which its clock stands on
  /// from the first frame. None from a server before it.
  final bool hasRoutines;

  /// Its agent's turn that ended short, which Ruddr resumes (S146), as its
  /// row tells it; null for none.
  final Interruption? interruption;

  /// Which Claude Code or Codex its live agent runs, and the newer one it
  /// moves onto (S147); null with no live agent, or none known.
  final AgentVersion? agentVersion;

  /// Whether its agent runs an older Claude Code or Codex than the one
  /// installed, which it moves onto once it rests (S147), as the Pause all
  /// panel lists it: none of an archived chat.
  bool get onOlderVersion => !archived && (agentVersion?.older ?? false);

  /// The subscription its agent's process runs on, by its name (S221;
  /// subscriptions.md, *Pin a subscription*), which its card's Subscription
  /// row marks; null for an agent that takes no subscription, and from a
  /// server before it.
  final String? subscription;

  /// The subscription you, or its coordinator, picked for it to move to at
  /// its next rest, by its name, which its card marks until it moves; null
  /// with none waiting.
  final String? subscriptionPick;

  /// When you pinned it to its [subscription] (S221): the pin holds it there
  /// through every limit, each waiting for its reset. Null while unpinned.
  final DateTime? pinnedAt;

  /// Whether you pinned it to its [subscription].
  bool get pinned => pinnedAt != null;

  /// Its [interruption] as the chat shows it, while it waits for its next
  /// try: none while its agent is pausing or held by Pause all, or its chat
  /// archived, which calls every resume off; nor while its turn runs, the
  /// one a resume started, which the server keeps the interruption open for
  /// until it ends (L212), nor while that resume's start shows ([starting];
  /// A487). A command it left running in the background is
  /// no such turn: it still waits for its try. A paused agent's row keeps
  /// one only from a restart's pause, whatever stopped its turn (S233; a
  /// pause of yours closes it): the restart's own, or one already open at
  /// the restart, as a limit's wait, from which it goes on by itself
  /// (startup/p2 A; startup.md, *The agents after a restart*), shown
  /// wherever an interrupted chat shows.
  Interruption? get interrupted =>
      pausing ||
          inPauseAll ||
          archived ||
          starting ||
          state == AgentState.working
      ? null
      : interruption;

  /// Whether its agent rests paused until you resume it or write to it:
  /// paused, but not while it shows the interruption a restart's pause kept
  /// ([interrupted]; startup/p2 A), its avatar unfaded as an interrupted
  /// one's: with the gray dot while it goes on by itself (design page 41,
  /// section 4), and stopped for your Resume in Needs you once Ruddr gave
  /// up on it past its 6 hours (S146). It stands with the paused in the
  /// list all the same ([needsYouFirst]).
  bool get restsPaused => paused && interrupted == null;

  /// Whether a usage limit holds it (S219; subscriptions.md, *The switch,
  /// at the limit*), in a wait and in a move alike, while its interruption
  /// shows ([interrupted]): its avatar wears the gray dot wherever it
  /// stands, over news, and Resume all now passes it by.
  bool get heldByLimit => interrupted?.cause == InterruptionCause.usageLimit;

  /// Whether Resume all now passes it by, while its interruption shows
  /// ([interrupted]): a usage limit holds it ([heldByLimit]), or the model
  /// it ran on isn't in its plan (A348), which a resume would only meet
  /// again until you pick another model.
  bool get resumeAllPasses =>
      heldByLimit || interrupted?.cause == InterruptionCause.notInPlan;

  /// Its [interrupted] while a usage limit holds it in a wait, as the
  /// server decided it (S219): what it waits for and when it goes on, which
  /// the team, the list and Interrupted say alike; none while it moves, nor
  /// from a server before it.
  Interruption? get limitWait => switch (interrupted) {
    final it?
        when it.cause == InterruptionCause.usageLimit &&
            it.waitsFor != null &&
            it.switchingTo == null =>
      it,
    _ => null,
  };

  /// The subscription its agent goes on with while it switches at a limit
  /// (S204; subscriptions.md, *The switch, at the limit*), by its name:
  /// from its limit, through its process's restart, the end and the
  /// resume its working line says nothing of, until its turn goes on, as
  /// its machine tells it ([atWork]); and the one you picked for it, while
  /// it rests, hc and its machine alike telling it at rest (shell.md, *At
  /// work*), through the relaunch its rest takes there (S221; A166), until
  /// it runs there. Null otherwise, for an archived chat, and for one with
  /// no process to move, which starts there ([toResume]).
  String? get switchingTo => archived || toResume || atWork
      ? null
      : interruption?.switchingTo ??
            (state == AgentState.idle && !pausing && !inPauseAll
                ? subscriptionPick
                : null);

  /// Whether it is archived.
  bool get archived => archivedAt != null;

  /// Whether its agent is paused, resuming or not.
  bool get paused => pausedAt != null;

  /// Whether its agent has no process, its session kept, so that a resume
  /// brings it back: [paused], or at rest all the same ([asleep]).
  bool get toResume => paused || asleep;

  /// Whether its agent's stop needs you on its own: it stopped, and not at
  /// Claude's own dialog, whose Allow? stands for the stop it caused.
  bool get stopNeedsYou =>
      state == AgentState.stopped &&
      !(stop == AgentStop.ownDialog &&
          approvals.any((approval) => approval.kind == ApprovalKind.dialog));

  /// Its Allow?s that reach you, which Needs you lists: a member's goes to
  /// its coordinator first, and reaches you once it carries a forward
  /// (shell.md, *Needs you is what blocks*).
  Iterable<Approval> get approvalsReachingYou =>
      approvals.where((approval) => reachesYou(approval.forward));

  /// Whether its agent's stop reaches you on its own ([stopNeedsYou]), as
  /// Needs you lists it: a member's once it carries a forward.
  bool get stopReachesYou => stopNeedsYou && reachesYou(stopForward);

  /// Whether an Allow? or a stop of its agent's that carries [forward]
  /// reaches you: any of a chat in no team, and a member's once forwarded.
  bool reachesYou(String? forward) => coordinator == null || forward != null;

  /// When its agent shows quiet unless something new comes first: null while
  /// it isn't at work ([atWork]), as its machine tells it once it does,
  /// runs a command, or anything beside its turn ([background]), as a subagent,
  /// or has no activity yet.
  DateTime? get quietFrom => switch (latestAt) {
    final at? when atWork && !running && !(background?.isNotEmpty ?? false) =>
      at.add(quietAfter),
    _ => null,
  };

  /// Whether its agent is quiet at [now]: working, with nothing running and
  /// nothing new for [quietAfter].
  bool quietAt(DateTime now) => switch (quietFrom) {
    final from? => !now.isBefore(from),
    null => false,
  };

  /// What its agent runs beside its turn now, whether a turn of its own runs
  /// or not (A765): what its server lists, or, from one that tells one command
  /// alone, that one, once its turn ended ([runsInBackground]).
  BackgroundRuns get inBackground => switch (background) {
    final listed? => listed,
    null when runsInBackground && command != null => BackgroundRuns([
      BackgroundCommand(
        id: 'command',
        words: command,
        since: commandSince,
        code: commandCode,
      ),
    ], listed: false),
    null => BackgroundRuns.none,
  };

  /// Whether its live line says its turn's [step]: while it's at work on that
  /// turn, and nothing stands there in its place, a pause or a compaction, a switch at a
  /// limit, that limit's wait or an end short of its turn as its agent rests,
  /// your Stop on its way, or its agent's start. The line itself has them in
  /// this order ([LiveLine]).
  bool get saysStep =>
      atWork &&
      turnOpen &&
      underway == null &&
      switchingTo == null &&
      !stopping &&
      !starting &&
      (state != AgentState.idle || limitWait == null && interrupted == null);

  /// Which command it left running its live line names now, by its id, as its
  /// [step] polls it and the line says that step ([saysStep]); null for none.
  String? get polled => switch (step) {
    StepWaits(:final run?, thread: null) when saysStep => run,
    _ => null,
  };

  /// What its agent runs beside its turn that its live line doesn't say itself
  /// (A765): all of [inBackground] but the command [polled] there, so that none
  /// is said twice.
  BackgroundRuns get besideStep => switch (polled) {
    final polled? => inBackground.without(polled),
    null => inBackground,
  };

  /// The subagent that the call its [step] is started, while it works, for the
  /// step to say how many do in the place of that one's task, which its own line
  /// says (held/p1 A; chat.md, *What runs under its agent*, 2); null for any
  /// other step.
  StartedSubagent? get startedByStep => switch (step) {
    StepCall(:final run?) when inBackground.named(run) is Subagent => (
      id: run,
      atWork: inBackground.subagents.length,
    ),
    _ => null,
  };

  /// What its agent left running once its turn ended ([runsInBackground]), as
  /// its row in Chats, its step in its team and that one's word's tip say it
  /// in one line (A765): one by its own words, more by how many they are.
  /// Null while nothing runs, and while a turn of its own does, whose step
  /// those say.
  LeftRunning? get leftRunning =>
      runsInBackground ? inBackground.inOneLine : null;

  /// Whether its agent left something running in the background that hasn't
  /// reported back, a command or a subagent, once its turn ended (S58, A765;
  /// shell.md, *Quiet marks, never calls*): as its machine tells it ([machineAtWork]; chat-list/p2
  /// A), at rest, whatever hc says, its working the command's (A162); from
  /// a server before it, while hc says it's done or idle. One paused,
  /// pausing or resuming, stopped or waiting on you runs none: what runs
  /// then is its turn's, as the command you just allowed, until its machine
  /// tells it at work again ([machineWaitsOnYou]; L603). Its
  /// row's line, its thread's foot and its step in the team's strip
  /// say what runs, and its team's word reads running, its avatar moving
  /// ([works]; team-words/p1 A), but it holds no place in the list, which
  /// orders by turns alone (chat-list/p2 A).
  bool get runsInBackground => switch (this) {
    Chat(paused: true) || Chat(pausing: true) || Chat(resuming: true) => false,
    _ when !(background?.isNotEmpty ?? running) => false,
    Chat(approvals: [_, ...]) ||
    Chat(machineWaitsOnYou: true) ||
    Chat(state: AgentState.stopped) => false,
    Chat(machineAtWork: final atWork?) => !atWork,
    Chat(state: AgentState.idle, word: 'done' || 'idle') => true,
    _ => false,
  };

  /// Whether its agent is at work: on a turn of its own, as its machine
  /// tells it ([machineAtWork]; chat-list/p2 A), whatever hc says, or as hc
  /// says from a server before it, which tells none. The one test of it
  /// (A162): its row stands among the chats at work, and its thread's live
  /// line says what it does, with its Stop and its stop key; never once its
  /// turn ended, whatever it left running in the background, nor through a
  /// move begun at rest, which its machine counts at rest (L237). Its
  /// avatar moves for more ([works]).
  bool get atWork => machineAtWork ?? state == AgentState.working;

  /// Whether its agent's turn is open, as its machine alone tells it
  /// ([machineTurnOpen]; S379, the coordinator's ruling): at work on it,
  /// or pausing while its pause waits for that turn's end, which its
  /// machine counts at rest (shell.md, *At work is the agent's own turn*);
  /// from a server before it, at work or pausing. Its turn's readers read
  /// it: its pause's step ([underway]), where a message you send goes,
  /// behind the turn; the live line's step and its Stop; the composer's
  /// stop key; the team strip's word, and its avatar ([works]). Its row's
  /// place reads [atWork]; Focus's Working and the phone's working count
  /// leave a pausing chat out, as its pause ends its work there.
  bool get turnOpen => machineTurnOpen ?? (atWork || pausing);

  /// Whether its agent works, for which its avatar moves (shell.md, *An
  /// avatar moves while its agent works*; team-words/p1 A): its own turn
  /// runs ([turnOpen]), a pause's too till that turn ends, so its avatar and
  /// its team word read one status (S379), never while it's paused; or its
  /// start shows ([starting]; A487); or something it left running does
  /// ([runsInBackground]), as a test run it waits on, or a subagent.
  bool get works => (turnOpen && !paused) || starting || runsInBackground;

  /// This chat with what [state], [approvals], [latest], [latestAt],
  /// [running], [command], [background], [stop], [stoppedAt], [word],
  /// [status], [since], its context, its compaction, its terminal, its pause or its stop's
  /// forward says
  /// changed: [step], [compactsAt], [agentId], [pausedAt], [compactingSince]
  /// and [stopForward] take null, as an agent that pauses, resumes or ends a
  /// compaction has them, and a stop that ends; so do [pick], [newsThread],
  /// [subscriptionPick] and [pinnedAt] when given null, as a move and an
  /// unpin leave them. [palette] draws it in its project's
  /// colours, as one tried on it; [project] and [folder] place it where its
  /// project moved, as a rename moves it (S129); [kind] on the agent that
  /// took it over (A458).
  Chat copyWith({
    String? name,
    bool? titled,
    String? project,
    String? folder,
    ProjectPalette? palette,
    AgentKind? kind,
    AgentState? state,
    List<Approval>? approvals,
    String? latest,
    DateTime? latestWrittenAt,
    ThreadItem? line,
    DateTime? latestAt,
    bool? running,
    String? command,
    DateTime? commandSince,
    bool? commandCode,
    BackgroundRuns? background,
    AgentStop? stop,
    DateTime? stoppedAt,
    String? word,
    String? status,
    DateTime? since,
    Object? step = _same,
    AgentContext? context,
    DateTime? turnEndedAt,
    DateTime? cacheWarmUntil,
    bool? autoCompact,
    Object? compactsAt = _same,
    Object? agentId = _same,
    bool? hadTerminal,
    Object? pausedAt = _same,
    bool? asleep,
    bool? pausing,
    bool? stopping,
    bool? compactAsked,
    Object? compactingSince = _same,
    bool? resuming,
    bool? inPauseAll,
    DateTime? sessionSince,
    Object? stopForward = _same,
    DateTime? seenAt,
    DateTime? answeredAt,
    DateTime? newsAt,
    DateTime? forYouAt,
    DateTime? wroteAt,
    bool? machineAtWork,
    bool? machineTurnOpen,
    bool? machineWaitsOnYou,
    Object? turnSince = _same,
    DateTime? turnOverAt,
    Object? unit = _same,
    Object? headline = _same,
    Object? startingSince = _same,
    Duration? startLimit,
    bool? startShows,
    Object? runsOn = _same,
    Object? role = _same,
    Object? pick = _same,
    Object? takesRole = _same,
    Object? nextAgent = _same,
    Object? pickStep = _same,
    Object? newsThread = _same,
    List<AnsweredThread>? answeredThreads,
    Object? archivedAt = _same,
    Object? comingIn = _same,
    List<Member>? members,
    List<int>? issues,
    bool? handsOver,
    bool? hasArtifacts,
    bool? hasThreads,
    int? threadsWaiting,
    bool? hasRoutines,
    Object? interruption = _same,
    Object? agentVersion = _same,
    Object? subscription = _same,
    Object? subscriptionPick = _same,
    Object? pinnedAt = _same,
  }) => Chat(
    id: id,
    name: name ?? this.name,
    titled: titled ?? this.titled,
    project: project ?? this.project,
    projectId: projectId,
    palette: palette ?? this.palette,
    state: state ?? this.state,
    approvals: approvals ?? this.approvals,
    latest: latest ?? this.latest,
    latestWrittenAt: latestWrittenAt ?? this.latestWrittenAt,
    line: line ?? this.line,
    latestAt: latestAt ?? this.latestAt,
    running: running ?? this.running,
    command: command ?? this.command,
    commandSince: commandSince ?? this.commandSince,
    commandCode: commandCode ?? this.commandCode,
    background: background ?? this.background,
    seed: seed,
    sendId: sendId,
    folder: folder ?? this.folder,
    kind: kind ?? this.kind,
    agentId: identical(agentId, _same) ? this.agentId : agentId as String?,
    hadTerminal: hadTerminal ?? this.hadTerminal,
    stop: stop ?? this.stop,
    stoppedAt: stoppedAt ?? this.stoppedAt,
    word: word ?? this.word,
    status: status ?? this.status,
    since: since ?? this.since,
    step: identical(step, _same) ? this.step : step as LiveStep?,
    attention: attention,
    stopForward: identical(stopForward, _same)
        ? this.stopForward
        : stopForward as String?,
    coordinator: coordinator,
    memberName: memberName,
    members: members ?? this.members,
    context: context ?? this.context,
    turnEndedAt: turnEndedAt ?? this.turnEndedAt,
    cacheWarmUntil: cacheWarmUntil ?? this.cacheWarmUntil,
    autoCompact: autoCompact ?? this.autoCompact,
    compactsAt: identical(compactsAt, _same)
        ? this.compactsAt
        : compactsAt as DateTime?,
    pausedAt: identical(pausedAt, _same)
        ? this.pausedAt
        : pausedAt as DateTime?,
    asleep: asleep ?? this.asleep,
    pausing: pausing ?? this.pausing,
    stopping: stopping ?? this.stopping,
    compactAsked: compactAsked ?? this.compactAsked,
    compactingSince: identical(compactingSince, _same)
        ? this.compactingSince
        : compactingSince as DateTime?,
    resuming: resuming ?? this.resuming,
    inPauseAll: inPauseAll ?? this.inPauseAll,
    sessionSince: sessionSince ?? this.sessionSince,
    createdAt: createdAt,
    seenAt: seenAt ?? this.seenAt,
    answeredAt: answeredAt ?? this.answeredAt,
    newsAt: newsAt ?? this.newsAt,
    forYouAt: forYouAt ?? this.forYouAt,
    wroteAt: wroteAt ?? this.wroteAt,
    machineAtWork: machineAtWork ?? this.machineAtWork,
    machineTurnOpen: machineTurnOpen ?? this.machineTurnOpen,
    machineWaitsOnYou: machineWaitsOnYou ?? this.machineWaitsOnYou,
    turnSince: identical(turnSince, _same)
        ? this.turnSince
        : turnSince as DateTime?,
    turnOverAt: turnOverAt ?? this.turnOverAt,
    unit: identical(unit, _same) ? this.unit : unit as ChatUnit?,
    headline: identical(headline, _same) ? this.headline : headline as String?,
    startingSince: identical(startingSince, _same)
        ? this.startingSince
        : startingSince as DateTime?,
    startLimit: startLimit ?? this.startLimit,
    startShows: startShows ?? this.startShows,
    role: identical(role, _same) ? this.role : role as String?,
    runsOn: identical(runsOn, _same) ? this.runsOn : runsOn as RunsOn?,
    pick: identical(pick, _same) ? this.pick : pick as RunsOn?,
    takesRole: identical(takesRole, _same)
        ? this.takesRole
        : takesRole as TakenRole?,
    nextAgent: identical(nextAgent, _same)
        ? this.nextAgent
        : nextAgent as NextAgent?,
    pickStep: identical(pickStep, _same)
        ? this.pickStep
        : pickStep as PickStep?,
    newsThread: identical(newsThread, _same)
        ? this.newsThread
        : newsThread as ChatThread?,
    answeredThreads: answeredThreads ?? this.answeredThreads,
    archivedAt: identical(archivedAt, _same)
        ? this.archivedAt
        : archivedAt as DateTime?,
    comingIn: identical(comingIn, _same)
        ? this.comingIn
        : comingIn as ComingIn?,
    handsOver: handsOver ?? this.handsOver,
    hasArtifacts: hasArtifacts ?? this.hasArtifacts,
    hasThreads: hasThreads ?? this.hasThreads,
    threadsWaiting: threadsWaiting ?? this.threadsWaiting,
    hasRoutines: hasRoutines ?? this.hasRoutines,
    interruption: identical(interruption, _same)
        ? this.interruption
        : interruption as Interruption?,
    agentVersion: identical(agentVersion, _same)
        ? this.agentVersion
        : agentVersion as AgentVersion?,
    subscription: identical(subscription, _same)
        ? this.subscription
        : subscription as String?,
    subscriptionPick: identical(subscriptionPick, _same)
        ? this.subscriptionPick
        : subscriptionPick as String?,
    pinnedAt: identical(pinnedAt, _same)
        ? this.pinnedAt
        : pinnedAt as DateTime?,
    issues: issues ?? this.issues,
  );

  /// This chat with its agent at work again, as after you answered what
  /// stopped it: no stop, and nothing on its screen for you, hc's word
  /// standing for its machine's until the server tells it.
  Chat resumed() => Chat(
    id: id,
    name: name,
    titled: titled,
    project: project,
    projectId: projectId,
    palette: palette,
    state: AgentState.working,
    approvals: approvals,
    latest: latest,
    latestWrittenAt: latestWrittenAt,
    line: line,
    latestAt: latestAt,
    running: running,
    command: command,
    commandSince: commandSince,
    commandCode: commandCode,
    background: background,
    seed: seed,
    sendId: sendId,
    folder: folder,
    kind: kind,
    agentId: agentId,
    hadTerminal: hadTerminal,
    word: 'working',
    coordinator: coordinator,
    memberName: memberName,
    members: members,
    context: context,
    turnEndedAt: turnEndedAt,
    cacheWarmUntil: cacheWarmUntil,
    autoCompact: autoCompact,
    inPauseAll: inPauseAll,
    sessionSince: sessionSince,
    createdAt: createdAt,
    seenAt: seenAt,
    answeredAt: answeredAt,
    newsAt: newsAt,
    forYouAt: forYouAt,
    wroteAt: wroteAt,
    turnOverAt: turnOverAt,
    unit: unit,
    headline: headline,
    role: role,
    runsOn: runsOn,
    pick: pick,
    takesRole: takesRole,
    nextAgent: nextAgent,
    pickStep: pickStep,
    newsThread: newsThread,
    answeredThreads: answeredThreads,
    archivedAt: archivedAt,
    comingIn: comingIn,
    handsOver: handsOver,
    hasArtifacts: hasArtifacts,
    hasThreads: hasThreads,
    threadsWaiting: threadsWaiting,
    hasRoutines: hasRoutines,
    agentVersion: agentVersion,
    subscription: subscription,
    subscriptionPick: subscriptionPick,
    pinnedAt: pinnedAt,
    issues: issues,
  );
}

/// One member of a coordinator's team (SPEC §19, §20): its chat, and its name
/// in the team.
@immutable
class Member {
  const Member({required this.chat, required this.name});

  final ChatId chat;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Member && other.chat == chat && other.name == name;

  @override
  int get hashCode => Object.hash(chat, name);

  @override
  String toString() => 'Member(${chat.value}, $name)';
}

/// The chat [chat] is listed by: its coordinator's, when [chats] have it,
/// else its own.
Chat listedChatOf(Chat chat, List<Chat> chats) => switch (chat.coordinator) {
  final coordinator? =>
    chats.where((each) => each.id == coordinator).firstOrNull ?? chat,
  null => chat,
};

/// When each of [chats]' teams last had something for you, by its chat
/// (shell.md, *One list by activity*): the latest [Chat.newsAt] of a chat
/// and of its members among [chats], which the list orders by and its row's
/// time says (chat-list/p3 A). Where the server says none, a chat's
/// [Chat.latestAt] stands for its own, and its members add nothing, as the
/// list was before; null with none known.
Map<ChatId, DateTime?> teamNewsOf(List<Chat> chats) => _teamLatestOf(
  chats,
  (chat) => chat.newsAt,
  own: (chat) => chat.newsAt ?? chat.latestAt,
);

/// When you last wrote in each of [chats]' teams, by its chat: the latest
/// [Chat.wroteAt] of a chat and of its members among [chats], as its row
/// stands for them (shell.md, *One list by activity*), which keeps it under
/// Focus's Working and new a while (A217); null before your first.
Map<ChatId, DateTime?> teamWroteOf(List<Chat> chats) =>
    _teamLatestOf(chats, (chat) => chat.wroteAt);

/// The latest of [at] of each of [chats] and of its members among [chats],
/// by its chat, its own read by [own] when given; null with none known.
Map<ChatId, DateTime?> _teamLatestOf(
  List<Chat> chats,
  DateTime? Function(Chat chat) at, {
  DateTime? Function(Chat chat)? own,
}) {
  final byId = {for (final chat in chats) chat.id: chat};
  return {
    for (final chat in chats)
      chat.id:
          [
            (own ?? at)(chat),
            for (final member in chat.members)
              if (byId[member.chat] case final known?) at(known),
          ].nonNulls.fold<DateTime?>(
            null,
            (newest, at) => newest == null || at.isAfter(newest) ? at : newest,
          ),
  };
}

/// [chats] by when their teams last had something for you, the latest first
/// (shell.md, *One list by activity*; the owner, 2026-11-12: "Chats should
/// only reorder when they have an update for me"), as [teamNewsOf] says.
/// Chats with none known follow, and ties keep their order.
List<Chat> byActivity(List<Chat> chats) {
  final news = teamNewsOf(chats);
  final ordered = chats.indexed.toList()
    ..sort((a, b) {
      final (aIndex, aChat) = a;
      final (bIndex, bChat) = b;
      final byTime = laterFirst(news[aChat.id], news[bChat.id]);
      return byTime != 0 ? byTime : aIndex.compareTo(bIndex);
    });
  return [for (final (_, chat) in ordered) chat];
}

/// [chats] as the rail lists them, what needs you first (chat-list/p1 A):
/// those [dotted] says carry a dot that calls you, then those at work, then
/// the rest, each part [byActivity]. A team is at work while any of its
/// agents is (n1 on chat-list/p2), its members among [chats]. Paused ones,
/// and one pausing, come last whatever their dot, below the rest (L112; the
/// owner, 2026-11-14: "on pause, move them below"), and go back among the
/// others as they resume, one going on by itself from a restart's pause
/// too (startup/p2 A). With no [dotted], no row leads for its dot, as the
/// lists that keep no dots order.
List<Chat> needsYouFirst(List<Chat> chats, {bool Function(Chat chat)? dotted}) {
  final byId = {for (final chat in chats) chat.id: chat};
  bool held(Chat chat) => chat.paused || chat.pausing;
  bool teamAtWork(Chat chat) =>
      chat.atWork ||
      chat.members.any((member) => byId[member.chat]?.atWork ?? false);
  final parted = [
    for (final chat in byActivity(chats))
      (
        switch (chat) {
          _ when held(chat) => 3,
          _ when dotted?.call(chat) ?? false => 0,
          _ when teamAtWork(chat) => 1,
          _ => 2,
        },
        chat,
      ),
  ];
  return [
    for (var part = 0; part < 4; part++)
      for (final (inPart, chat) in parted)
        if (inPart == part) chat,
  ];
}

/// [chats] as a view draws them: the same as another while each draws as
/// the other's does at its place ([Chat.drawsAs]), whenever you saw them.
/// What a view selects from the list, so that it builds once what it draws
/// changes, and never for a change elsewhere in the list (A181).
@immutable
class DrawnChats {
  const DrawnChats(this.chats);

  final List<Chat> chats;

  @override
  bool operator ==(Object other) =>
      other is DrawnChats &&
      other.chats.length == chats.length &&
      [
        for (var i = 0; i < chats.length; i++) chats[i].drawsAs(other.chats[i]),
      ].every((same) => same);

  @override
  int get hashCode => Object.hashAll([for (final chat in chats) chat.id]);
}
