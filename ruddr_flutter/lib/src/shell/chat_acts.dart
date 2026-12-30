import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_model.dart';
import '../model/project.dart' show Project;
import '../model/thread.dart' show Pause, ThreadItem;

// What your acts on a chat make of its row, as the server will once it
// takes them (A426): each shows in the frame of the press wherever the row
// is read, the list, the header, the panel, Projects and a team's rows
// alike ([chatsProvider]), and stands until the server answered it and its
// row tells it ([Acts]).

/// [chat] named [name], folded, as you keep it (shell.md, *Names are yours
/// to change*): yours from the frame you keep it, until its row says it. A
/// null [name] clears yours, and the row's name shows as the server tells
/// it, over a rename of yours still on its way, until its agent's title
/// comes.
Touch<Chat> naming(ChatId chat, String? name) => switch (name) {
  final name? => Touch(
    chatActs,
    chat,
    makes: (row) => row.copyWith(name: name, titled: true),
    shows: (row) => row.name == name,
  ),
  null => Touch.fromTold(
    chatActs,
    chat,
    makes: (made, told) => made.copyWith(name: told.name, titled: told.titled),
    shows: (_) => true,
  ),
};

/// [chat]'s idle rule turned [on], or off (SPEC §22).
Touch<Chat> turningIdleRule(ChatId chat, {required bool on}) => Touch(
  chatActs,
  chat,
  makes: (row) => row.copyWith(autoCompact: on),
  shows: (row) => row.autoCompact == on,
);

/// [chat]'s agent asked to pause (SPEC §21), a coordinator's members whose
/// agents run with it, as [chats] list them, as the server marks them from
/// the request on (S379; A426's answer 1 of round 1): each pausing from the
/// frame you ask, until its row says it pauses or paused, or, a member's,
/// that its agent no longer runs.
List<Touch<Chat>> pausing(ChatId chat, List<Chat>? chats) => [
  Touch(
    chatActs,
    chat,
    makes: (row) => row.copyWith(pausing: true, resuming: false),
    shows: (row) => row.pausing || row.paused,
  ),
  for (final member in pausedWith(chat, chats))
    Touch(
      chatActs,
      member.id,
      makes: (row) => row.copyWith(pausing: true, resuming: false),
      shows: (row) => row.pausing || row.paused || !_runs(row),
    ),
];

/// The members [chat]'s pause takes with it, as [chats] list them: a
/// coordinator's whose agents run (S379), none for a chat with no team.
List<Chat> pausedWith(ChatId chat, List<Chat>? chats) => [
  for (final member in _teamOf(chat, chats).skip(1))
    if (chats?.where((each) => each.id == member).firstOrNull case final row?
        when _runs(row))
      row,
];

/// Whether [row]'s agent runs: its terminal live, paused or pausing not,
/// nor archived, as the server's pause of a team asks (S379).
bool _runs(Chat row) =>
    row.agentId != null && !row.paused && !row.pausing && !row.archived;

/// [chat]'s paused agent, or one at rest with no process ([Chat.asleep]),
/// asked to resume (SPEC §21): resuming from the frame you ask, until its row
/// says it resumes or is up.
Touch<Chat> resuming(ChatId chat) => Touch(
  chatActs,
  chat,
  makes: (row) => row.copyWith(resuming: true, pausing: false),
  shows: (row) => row.resuming || (!row.toResume && !row.pausing),
);

/// [chat]'s agent's stop key pressed in the turn it's at since [since]
/// (SPEC §9.6; A519): stopping from the frame you press it, until its row
/// says that turn ended, or that what you queued began the next.
Touch<Chat> stoppingTurn(ChatId chat, {required DateTime? since}) {
  bool ended(Chat row) => !row.turnOpen || row.turnSince != since;
  return Touch(
    chatActs,
    chat,
    makes: (row) => ended(row) ? row : row.copyWith(stopping: true),
    shows: ended,
  );
}

/// [row]'s agent asked to compact (compaction.md, *Each compactor*; A519):
/// asked from the frame you ask, until its row says its compaction started,
/// which waits for its next rest, or that one came and went, as its context
/// holds less than it did, or that its agent stopped with its terminal gone,
/// which the server compacts no more.
Touch<Chat> compactingNow(Chat row) {
  final held = row.context?.tokens;
  bool started(Chat row) =>
      row.compactingSince != null ||
      row.archived ||
      (row.state == AgentState.stopped && row.agentId == null) ||
      (held != null && (row.context?.tokens ?? held) < held);
  return Touch(
    chatActs,
    row.id,
    makes: (row) => started(row) ? row : row.copyWith(compactAsked: true),
    shows: started,
  );
}

/// [chat]'s agent, stopped, asked to go on on its session from its stop's
/// card (unbuilt/p1 (4)): the card takes no other press until the row says
/// it stopped no more, and nothing else shows until then.
Touch<Chat> resumingStop(ChatId chat) => Touch(
  chatActs,
  chat,
  makes: (row) => row,
  shows: (row) => row.state != AgentState.stopped,
);

/// Whether [one] names the model and the effort [picked] does, or the one
/// of them it names (A526): the model by their ids where both carry one, as
/// a pick is a model's id (L428), else by their models' names.
bool _sameRun(StartsOn? one, StartsOn picked) =>
    one != null &&
    (picked.effort == null || one.effort == picked.effort) &&
    (picked.model == null ||
        (one.id != null && picked.id != null
            ? one.id == picked.id
            : one.model == picked.model));

/// [chat]'s agent picked to run on [runsOn] (picker.md): it waits on its
/// row from the frame you pick it, for its rest, its turn's end or its
/// resume, and what it runs on already takes a waiting pick away; until
/// its row says it runs on it or waits for it.
Touch<Chat> picking(ChatId chat, RunsOn runsOn) => Touch(
  chatActs,
  chat,
  makes: (row) =>
      row.copyWith(pick: _sameRun(row.runsOn, runsOn) ? null : runsOn),
  shows: (row) => _sameRun(row.pick ?? row.runsOn, runsOn),
);

/// [chat] given [role], a role's name or null for none (S133; L215): it
/// waits on its row from the frame you give it, for its agent's next
/// launch, and its own role again calls off one waiting.
Touch<Chat> givingRole(ChatId chat, String? role) => Touch(
  chatActs,
  chat,
  makes: (row) =>
      row.copyWith(takesRole: role == row.role ? null : TakenRole(role)),
  shows: (row) => (row.takesRole?.role ?? row.role) == role,
);

/// [chat]'s agent picked to move to the subscription named [subscription]
/// at its next rest (S221; A166): it waits on its row from the frame you
/// pick it, and the one it runs on takes a waiting pick away.
Touch<Chat> movingTo(ChatId chat, String subscription) => Touch(
  chatActs,
  chat,
  makes: (row) => row.copyWith(
    subscriptionPick: subscription == row.subscription ? null : subscription,
  ),
  shows: (row) => (row.subscriptionPick ?? row.subscription) == subscription,
);

/// [chat] pinned to its subscription [at], or unpinned, not [pinned]
/// (S221).
Touch<Chat> pinning(
  ChatId chat, {
  required bool pinned,
  required DateTime at,
}) => Touch(
  chatActs,
  chat,
  makes: (row) => row.copyWith(pinnedAt: pinned ? row.pinnedAt ?? at : null),
  shows: (row) => row.pinned == pinned,
);

/// [chat] picked to be taken over by [next] with your next message (A458;
/// S650): it waits on its row from the frame you pick it, and the chat's
/// own agent picked takes one waiting back; until its row says that agent
/// waits, in that role, on what you picked of what it runs on, or that
/// none does. What you left out, the server fills in.
Touch<Chat> pickingAgent(ChatId chat, NextAgent next) => Touch(
  chatActs,
  chat,
  makes: (row) => row.copyWith(nextAgent: next.kind == row.kind ? null : next),
  shows: (row) => switch (row.nextAgent) {
    null => next.kind == row.kind,
    final waits =>
      waits.kind == next.kind &&
          waits.role == next.role &&
          (next.runsOn == null || _sameRun(waits.runsOn, next.runsOn!)) &&
          (next.subscription == null ||
              waits.subscription == next.subscription),
  },
);

/// The lines where each chat's agent started fresh, as its model holds
/// them, by the chat: what a Start fresh of yours waits for (A426).
typedef FreshLines = ({ChatId chat, Set<String> lines});

/// The chats' fresh lines your Start fresh waits for on its way, by their
/// chats ([FreshLines]; A426).
const freshActs = ActsOn<FreshLines>('fresh lines');

/// The ids of the lines where [model]'s agent started fresh, as its turn
/// holds them; none for a chat with no model.
Set<String> freshLinesOf(ChatModel? model) => {
  for (final item in model?.turn.items ?? const <ThreadItem>[])
    if (item case Pause(fresh: true)) item.id,
};

/// Tells [acts] each chat's fresh lines as [models] hold them
/// ([freshActs]): [relisted] once every chat the server listed again has
/// its model whole again, as after a dropped connection, whose word then
/// stands on a Start fresh whose answer came or was lost (A426).
void heardFreshLines(
  Acts acts,
  Map<ChatId, ChatModel> models, {
  bool relisted = false,
}) => acts.heard<FreshLines>(
  freshActs,
  [
    for (final MapEntry(key: chat, value: model) in models.entries)
      (chat: chat, lines: freshLinesOf(model)),
  ],
  (held) => held.chat,
  relisted: relisted,
);

/// What stands for [chat]'s fresh line while your Start fresh is on its way
/// ([Pause.starting]).
Pause startingFreshLine(ChatId chat, {required DateTime at}) => Pause(
  id: 'fresh:starting:${chat.value}',
  at: at,
  resumed: true,
  fresh: true,
  starting: true,
);

/// [chat] asked [at] to start fresh (agents.md, *Start fresh*; A426): from
/// the frame you ask, "Starting fresh…" stands at its thread's foot and on
/// its row's line, until a fresh line comes in its model that wasn't among
/// [lines], those it held as you asked, and the server's row tells it.
List<Touch<Object>> startingFresh(
  ChatId chat, {
  required Set<String> lines,
  required DateTime at,
}) => [
  Touch<Chat>(
    chatActs,
    chat,
    makes: (row) => row.copyWith(line: startingFreshLine(chat, at: at)),
    shows: (_) => true,
  ),
  Touch<FreshLines>(
    freshActs,
    chat,
    makes: (held) => held,
    shows: (held) => held.lines.difference(lines).isNotEmpty,
  ),
];

/// The chats [chat] takes with it as it's archived or deleted: itself, and
/// a coordinator's members, as [chats] list them.
List<ChatId> _teamOf(ChatId chat, List<Chat>? chats) => [
  chat,
  for (final member
      in chats?.where((each) => each.id == chat).firstOrNull?.members ??
          const <Member>[])
    member.chat,
];

/// [chat] archived [at], a coordinator's members with it, as [chats] list
/// them (S101; agents.md, *Archived chats wait at the list's foot*): each
/// paused, at the list's foot, from the frame you archive it.
List<Touch<Chat>> archiving(
  ChatId chat,
  List<Chat>? chats, {
  required DateTime at,
}) => [for (final each in _teamOf(chat, chats)) chatPutAway(each, at)];

/// [chat] archived [at], by its own Archive, its coordinator's or its
/// project's: [withProject], [at] stands whatever its row says until the
/// project's is told too, as the two are one instant ([Project.putAway]).
Touch<Chat> chatPutAway(ChatId chat, DateTime at, {bool withProject = false}) =>
    Touch(
      chatActs,
      chat,
      makes: (row) => row.copyWith(
        archivedAt: withProject ? at : row.archivedAt ?? at,
        pausedAt: row.pausedAt ?? at,
        asleep: false,
        pausing: false,
        resuming: false,
      ),
      shows: (row) => row.archived,
    );

/// Archived [chat] reopened, a coordinator's members with it, as [chats]
/// list them: back in its place from the frame you reopen it, its session
/// resuming.
List<Touch<Chat>> reopening(ChatId chat, List<Chat>? chats) => [
  for (final each in _teamOf(chat, chats)) chatBack(each),
];

/// Archived [chat] back, its session resuming, by its own Reopen, its
/// coordinator's or its project's.
Touch<Chat> chatBack(ChatId chat) => Touch(
  chatActs,
  chat,
  makes: (row) => row.copyWith(archivedAt: null, resuming: row.paused),
  shows: (row) => !row.archived,
);

/// [chat] deleted, a coordinator's members with it, as [chats] list them:
/// gone from the frame you delete it.
List<Touch<Chat>> deleting(ChatId chat, List<Chat>? chats) => [
  for (final each in _teamOf(chat, chats)) Touch.removes(chatActs, each),
];

/// [chat]'s Allow? [approval] answered (SPEC §10): it leaves its chat from
/// the frame you answer it, and every count with it, and an agent stopped
/// at Claude's own dialog works again, as the server will make it.
Touch<Chat> answeringAllow(ChatId chat, Approval approval) => Touch(
  chatActs,
  chat,
  makes: (row) {
    final left = row.copyWith(
      approvals: [
        for (final asked in row.approvals)
          if (asked.id != approval.id) asked,
      ],
    );
    return approval.kind == ApprovalKind.dialog &&
            row.stop == AgentStop.ownDialog &&
            row.approvals.any((asked) => asked.id == approval.id)
        ? left.resumed()
        : left;
  },
  shows: (row) => !row.approvals.any((asked) => asked.id == approval.id),
);

/// What an act on an Allow? is for ([Act.what]), which its card's buttons
/// read: one answer, however often they're pressed.
typedef AllowAnswer = ({ChatId chat, String approval});

/// Whether an act of yours on chat [id] has been on its way past
/// [Acts.wait], its answer not come: its row says "On its way" in its
/// time's place, in the list, in Projects and in a team's rows (A426's
/// answer 1, as a new chat's row does, A425's answer 2).
final chatActLateProvider = Provider.family<bool, ChatId>(
  (ref, id) =>
      ref.watch(actsProvider.select((acts) => lateIn(acts, chatActs, id))),
);
