import 'dart:async';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../backend/fake_backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/machine.dart';
import '../model/page.dart';
import '../model/role.dart' show TeamTemplate;
import '../model/shortcuts.dart';
import '../model/thread.dart';
import 'demo_script.dart';
import 'demo_terminal.dart';
import 'demo_world.dart';

/// A step of an agent's turn: what it writes, a beat after the step before.
typedef _Step = void Function();

/// An agent's turn, its steps made as it starts, from its chat as it is
/// then.
typedef _Turn = List<_Step> Function();

/// The backend a demo runs on (phone.md, *A demo*; A382's map, §3): the
/// app's fake, holding the demo's world as the clock gives it when the
/// demo opens, and taking what you do as the fake takes it, in memory. It
/// starts nothing outside the phone. Claude and Codex are its agents, Grok
/// none, as its sign-in can't end in a demo; it has no machine, its band
/// standing where the machine's figures would, unless [machine] gives it
/// one, as the stores' pictures do (L499). Its decisions' captures are the
/// app's own pictures ([DemoWorld.captures]), read from [bundle] as they
/// are first asked for.
///
/// Its agents answer as agents do, scripted ([DemoScript]; A390). A message
/// of yours that goes in puts its chat to work, then its thinking, its
/// calls and its reply come a beat apart, Claude's blocks of a message
/// together and Codex's items one by one (SPEC §9.7), and the chat goes
/// idle. What you send while it works, or while it waits on your Allow?,
/// queues, and goes in as its next turn once that turn ends; a chat at work
/// as the demo opens works on until a message of yours waits behind it. A
/// new chat is ready a beat after it starts, as each of a team you start
/// is, its terminal with it; then it answers its task, and its
/// reply titles it from your task's first words, unless you named it. An
/// Allow? you allow goes on to its call and a reply, one you deny brings a
/// reply saying it won't; an answered decision's agent settles it on your
/// answer a beat later, and your note on a decision or a page gets its
/// reply as it reaches the agent. Interrupt ends the turn there, and so
/// does its agent's going, its chat deleted, archived or paused. Once the
/// demo [end]s, no step comes.
class DemoBackend extends FakeBackend with DemoTerminals {
  /// The demo on its world as [clock] reads the time now.
  DemoBackend({
    Clock clock = const Clock(),
    Machine machine = const Machine(),
    AssetBundle? bundle,
  }) : this._(clock, clock.now(), machine, bundle ?? rootBundle);

  DemoBackend._(Clock clock, DateTime now, Machine machine, AssetBundle bundle)
    : this._on(DemoWorld.at(now), clock, machine, bundle);

  DemoBackend._on(DemoWorld world, Clock clock, Machine machine, this._bundle)
    : _clock = clock,
      super(
        chats: DemoTerminals.withTerminals(world.chats),
        threads: world.threads,
        projects: DemoWorld.projects,
        decisions: world.decisions,
        decisionViews: world.decisionViews,
        states: world.states,
        pages: [world.welcomePage, world.searchReviewRow],
        pageViews: {
          DemoWorld.welcomePageId: world.welcomeView,
          DemoWorld.searchReviewId: world.searchReviewView,
        },
        pageFiles: world.pageFiles,
        reviews: {DemoWorld.searchReviewId: world.searchReview},
        reviewOpens: {DemoWorld.searchId: world.searchReviewRow},
        reviewFiles: DemoWorld.reviewFiles,
        machine: machine,
        clock: clock,
        described: FakeAgents.all,
      );

  /// The time between an agent's steps: about a second (A390, the owner's).
  static const beat = Duration(seconds: 1);

  final Clock _clock;

  final AssetBundle _bundle;

  /// Each of the world's captures, once its read from the app's assets
  /// has started, or once another was put in its place.
  final _read = <(DecisionId, String), Future<void>>{};

  @override
  Future<Uint8List> capture(DecisionId id, String name) async {
    if (DemoWorld.captures[(id, name)] case final asset?) {
      await (_read[(id, name)] ??= _bundle
          .load(asset)
          .then(
            (data) => super.setCapture(id, name, Uint8List.sublistView(data)),
          ));
    }
    return super.capture(id, name);
  }

  @override
  void setCapture(DecisionId id, String name, Uint8List bytes) {
    _read[(id, name)] ??= Future.value();
    super.setCapture(id, name, bytes);
  }

  /// The chats whose agent is at a turn of the demo's, and the timer of each
  /// one's next step.
  final _taking = <ChatId>{};
  final _nextStep = <ChatId, Timer>{};

  /// The turns that wait behind each chat's turn under way, in order.
  final _behind = <ChatId, List<_Turn>>{};

  /// The new chats' readies, each on its timer, by its chat.
  final _readies = <ChatId, Timer>{};

  /// Your task for each chat started in the demo, by its chat, which its
  /// agent answers first and titles it from with its reply.
  final _tasks = <ChatId, String>{};

  /// The chats whose agent answered a message of yours already.
  final _answered = <ChatId>{};

  /// Whether the agent of each chat's session that Start fresh left had
  /// answered a message of yours, which Undo puts back with it (A399).
  final _answeredLeft = <ChatId, bool>{};

  /// The lines of your notes and answers their agents took, by their ids,
  /// as `decision:1:n3`: one written again is taken once.
  final _heard = <String>{};

  /// The chat whose message of yours [send] writes now, queued, while its
  /// agent waits on your Allow?.
  ChatId? _behindAllow;

  var _ended = false;
  var _made = 0;

  /// Ends the demo: no turn's step comes after it, nor a new chat's ready,
  /// and nothing you do after it starts one.
  void end() {
    _ended = true;
    for (final chat in {..._taking, ..._nextStep.keys, ..._readies.keys}) {
      _stop(chat);
    }
    _behind.clear();
  }

  /// As the fake writes it, and the demo's agents take what reaches them
  /// there, as the server types it into theirs: a message of yours that
  /// went in starts its agent's turn on it, and one that queued behind the
  /// turn its chat was at as the demo opened lets that turn end; your
  /// answer or note on a decision, as its line comes, its settle or its
  /// reply; your notes on a page, as their lines come, at once or as they
  /// go, sent or switched to go at once, their replies.
  @override
  void write(
    ChatId chat,
    List<ThreadItem> items, {
    List<String> gone = const [],
    List<String> pulled = const [],
  }) {
    final taken = chat == _behindAllow
        ? [for (final item in items) _queued(item)]
        : items;
    super.write(chat, taken, gone: gone, pulled: pulled);
    if (_ended) return;
    final replies = <_Step>[];
    final noted = <(PageId, String)>{};
    for (final item in taken) {
      switch (item) {
        case DecisionLine(:final decision, :final entry)
            when _heard.add(item.id):
          _tookOn(decision, entry);
        case PageLine(:final page, entry: PageEntry(:final note?))
            when _heard.add(item.id) && noted.add((page, note)):
          replies.add(
            () => replyInPageNote(
              page,
              note,
              DemoScript.pageReplies[page] ?? DemoScript.noted,
            ),
          );
        default:
      }
    }
    if (replies.isNotEmpty) _take(chat, () => replies);
    if (taken.any((item) => item is YourMessage && !item.queued)) {
      _take(chat, () => _answerOf(chat));
    } else if (taken.any(
          (item) => item is YourMessage && item.queued && !item.held,
        ) &&
        !_taking.contains(chat) &&
        (_rowOf(chat)?.atWork ?? false)) {
      _take(
        chat,
        () => [
          () => _endRunning(chat),
          ..._stepsOf(chat, DemoScript.ends[chat] ?? _again(chat)),
        ],
      );
    }
  }

  /// Sends as the fake does; to a chat whose agent waits on your Allow?, a
  /// turn it is at, yours queues behind that turn, as behind any: nothing
  /// is typed into an agent blocked on you (SPEC §10).
  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) {
    _behindAllow = (_rowOf(chat)?.approvals.isNotEmpty ?? false) ? chat : null;
    try {
      // The fake writes yours before its first wait, so in this call.
      return super.send(
        chat,
        text,
        images: images,
        keepsDraft: keepsDraft,
        chips: chips,
        sendId: sendId,
        stopsLoop: stopsLoop,
      );
    } finally {
      _behindAllow = null;
    }
  }

  /// [item], a message of yours typed, as queued instead; anything else as
  /// it is.
  static ThreadItem _queued(ThreadItem item) => switch (item) {
    YourMessage(queued: false, held: false) => YourMessage(
      id: item.id,
      at: item.at,
      text: item.text,
      images: item.images,
      queued: true,
      sendId: item.sendId,
      goal: item.goal,
    ),
    _ => item,
  };

  /// Replaces the chats, as the fake does; a chat whose agent went with
  /// them, its row deleted, archived or paused, ends its turn there: what
  /// it ran comes back, and none of its steps, its ready or the turns
  /// behind it come after.
  @override
  set chats(List<Chat> chats) {
    super.chats = chats;
    for (final chat in {..._taking, ..._behind.keys, ..._readies.keys}) {
      final row = _rowOf(chat);
      if (row != null && !_gone(row)) continue;
      _stop(chat);
      if (row != null) _endRunning(chat);
    }
  }

  /// [chat]'s session left it, as the fake's Start fresh or its Undo takes
  /// it (A399): the turn its agent was at ends there, what it ran coming
  /// back, and none of its steps or the turns behind it come after.
  /// Whether its agent answered you is the session's too: a fresh one's
  /// hasn't yet.
  @override
  void sessionLeft(ChatId chat, FakeSession session, {required bool kept}) {
    super.sessionLeft(chat, session, kept: kept);
    _stop(chat);
    _endRunning(chat);
    final answered = _answered.remove(chat);
    if (kept) _answeredLeft[chat] = answered;
  }

  /// Puts the session Start fresh left back as the fake does, with whether
  /// its agent had answered you.
  @override
  Future<void> undoFresh(ChatId chat) async {
    await super.undoFresh(chat);
    if (_answeredLeft.remove(chat) ?? false) _answered.add(chat);
  }

  /// Whether [row]'s agent has gone, archived or paused, and takes no turn.
  static bool _gone(Chat row) => row.paused || row.archivedAt != null;

  /// [chat]'s agent's turns end: its step to come, its ready and the turns
  /// behind it never come.
  void _stop(ChatId chat) {
    _nextStep.remove(chat)?.cancel();
    _readies.remove(chat)?.cancel();
    _behind.remove(chat);
    _taking.remove(chat);
  }

  /// Starts a chat as the fake does, its agent ready a beat later, when your
  /// task goes in.
  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    final id = await super.launch(
      kind: kind,
      folder: folder,
      task: task,
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      images: images,
      name: name,
      chips: chips,
      sendId: sendId,
    );
    _tasks[id] = task;
    if (!_ended) {
      _readies[id] = Timer(beat, () {
        _readies.remove(id);
        ready(id);
      });
    }
    return id;
  }

  /// Starts a team as the fake does, each of its agents ready a beat
  /// later, its terminal with it, as a new chat's is (A399).
  @override
  Future<ChatId> startTeam(String folder, TeamTemplate team) async {
    final lead = await super.startTeam(folder, team);
    if (_ended) return lead;
    for (final chat in chats) {
      if (chat.id != lead && chat.coordinator != lead) continue;
      final id = chat.id;
      _readies[id] = Timer(beat, () {
        _readies.remove(id);
        ready(id);
      });
    }
    return lead;
  }

  /// Takes your answer as the fake does, then its agent goes on: to the
  /// call you allowed and its reply, or to its reply saying it won't.
  @override
  Future<void> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  }) async {
    await super.answer(chat, approval, allow: allow);
    final turn = (allow ? DemoScript.allowed : DemoScript.denied)[approval.id];
    if (turn != null) _take(chat, () => _stepsOf(chat, turn));
  }

  /// Ends the turn its agent is at, as the fake's Esc does: what it ran
  /// comes back, its steps still to come never do, and what you queued goes
  /// in as its next turn.
  @override
  Future<void> interrupt(ChatId chat) async {
    _nextStep.remove(chat)?.cancel();
    if (_taking.remove(chat) || (_rowOf(chat)?.atWork ?? false)) {
      _endRunning(chat);
      _rest(chat);
    }
    await super.interrupt(chat);
    if (!_taking.contains(chat)) _next(chat);
  }

  /// Decision [id]'s agent takes [entry], yours, as its line reaches it:
  /// your answer it settles on, your note it replies to.
  void _tookOn(DecisionId id, DecisionEntry entry) {
    final decision = decisions.where((each) => each.id == id).firstOrNull;
    if (decision == null) return;
    _take(
      decision.chat,
      () => entry.kind == DecisionEntryKind.answer
          ? _settleOf(decision, entry.options)
          : [
              () => replyToDecision(
                id,
                DemoScript.decisionReplies[id] ?? DemoScript.noted,
              ),
            ],
    );
  }

  /// [chat]'s row as the chats list it now; none once it's deleted.
  Chat? _rowOf(ChatId chat) =>
      chats.where((each) => each.id == chat).firstOrNull;

  /// [chat] as the chats list it now, one whose agent takes a turn.
  Chat _chatOf(ChatId chat) => chats.firstWhere((each) => each.id == chat);

  /// Starts [turn] as [chat]'s agent's turn, its chat at work from now on,
  /// each step a beat after the one before, its steps made from the chat as
  /// it starts; behind the turn it is at, if it is at one. A chat whose
  /// agent went, its row deleted, archived or paused, takes none, and
  /// makes none of its steps.
  void _take(ChatId chat, _Turn turn) {
    if (_ended) return;
    final row = _rowOf(chat);
    if (row == null || _gone(row)) return;
    if (!_taking.add(chat)) {
      (_behind[chat] ??= []).add(turn);
      return;
    }
    final steps = turn();
    if (!row.atWork) {
      _changeChat(
        chat,
        (each) =>
            each.copyWith(state: AgentState.working, turnSince: _clock.now()),
      );
    }
    _stepOn(chat, steps);
  }

  /// Takes the first of [steps] a beat from now, then the rest, and once
  /// none is left, [chat]'s chat goes idle and takes what waits for it.
  void _stepOn(ChatId chat, List<_Step> steps) {
    _nextStep[chat] = Timer(beat, () {
      _nextStep.remove(chat);
      steps.first();
      // Its turn ended with that step, as its agent went.
      if (!_taking.contains(chat)) return;
      if (steps.length > 1) return _stepOn(chat, steps.sublist(1));
      _taking.remove(chat);
      _rest(chat);
      _next(chat);
    });
  }

  /// [chat]'s chat at rest: idle, its turn over, running nothing.
  void _rest(ChatId chat) => _changeChat(
    chat,
    (each) =>
        each.copyWith(state: AgentState.idle, running: false, turnSince: null),
  );

  /// Gives [chat]'s agent what waits for it once a turn ended: the turn
  /// behind it, else what you queued, which goes in as its next.
  void _next(ChatId chat) {
    if (_behind[chat] case [final turn, ...]) {
      _behind[chat]!.removeAt(0);
      return _take(chat, turn);
    }
    takeQueue(chat);
  }

  /// The calls [chat]'s agent runs still, come back, as an end of its turn
  /// brings them.
  void _endRunning(ChatId chat) {
    final running = [
      for (final item in turnOf(chat).items)
        if (item case ToolCall(running: true)) item.ended,
    ];
    if (running.isNotEmpty) super.write(chat, running);
  }

  /// [chat]'s agent's turn for a message of yours: its script's own for the
  /// first, a started chat's for its task, else the one for every message
  /// after.
  List<_Step> _answerOf(ChatId chat) {
    final kind = _chatOf(chat).kind;
    if (_answered.add(chat)) {
      if (DemoScript.sends[chat] case final own?) return _stepsOf(chat, own);
      if (_tasks.containsKey(chat)) {
        return _stepsOf(chat, DemoScript.starts(kind), names: true);
      }
    }
    return _stepsOf(chat, DemoScript.again(kind));
  }

  /// The turn for every message after the one its script answers.
  DemoTurn _again(ChatId chat) => DemoScript.again(_chatOf(chat).kind);

  /// [decision]'s agent's turn on your answer, [options]: its settle's
  /// call, Claude's with its thinking and Codex's alone, the settle in the
  /// decision's thread and its row settled as that call runs, a beat after
  /// your answer; then the call's end, and its reply in the chat.
  List<_Step> _settleOf(Decision decision, List<String> options) {
    final settle = DemoScript.settles[decision.id];
    final named = '${decision.topic}/${decision.code}';
    final on = options.join(', ');
    final codex = _chatOf(decision.chat).kind == AgentKind.codex;
    return _stepsOf(
      decision.chat,
      DemoTurn(
        thinking: codex ? null : settle?.thinking,
        calls: [
          codex
              ? DemoCall.command(
                  'ruddr decision settle $named $on',
                  printed: '$named · settled on $on',
                )
              : DemoCall.claude(
                  'Bash',
                  ToolKind.run,
                  'Settle $named on $on',
                  runs: 'ruddr decision settle $named $on',
                  printed: '$named · settled on $on',
                ),
        ],
        reply: settle?.replies[on] ?? 'Settled on $on.',
      ),
      once: () => _settle(decision.id, options),
    );
  }

  /// Settles decision [id] on [options], as `ruddr decision settle` does:
  /// its thread, as its watch gives it now, gains the settle, its captures
  /// keep those of the options it settles on alone, and its row is settled
  /// on them, waiting on no one (decisions.md). Its watch gives it at once
  /// and is let go then, never waited on: its end comes on no clock the
  /// demo keeps.
  void _settle(DecisionId id, List<String> options) {
    StreamSubscription<DecisionView>? watch;
    var taken = false;
    watch = watchDecision(id).listen((view) {
      if (taken) return;
      taken = true;
      unawaited(watch?.cancel());
      if (_ended) return;
      final now = _clock.now();
      final chosen = {for (final option in options) option.toLowerCase()};
      tellView(
        id,
        view
            .gained(
              DecisionEntry(
                kind: DecisionEntryKind.settle,
                at: now,
                options: List.unmodifiable(options),
              ),
            )
            .copyWith(
              captures: [
                for (final name in view.captures)
                  if (chosen.contains(Capture.of(name)?.option)) name,
              ],
            ),
      );
      final titles = {
        for (final option in view.options) option.id: option.title ?? '',
      };
      decisions = [
        for (final each in decisions)
          each.id == id
              ? each.copyWith(
                  state: DecisionState.settled,
                  chosen: [
                    for (final option in options)
                      TitledOption(option, titles[option] ?? ''),
                  ],
                  settledAt: now,
                  waitsOn: () => null,
                  waitsSince: () => null,
                  answered: () => null,
                )
              : each,
      ];
    });
  }

  /// [turn] as [chat]'s thread gets it, a step a beat apart, as its agent's
  /// transcript writes it (SPEC §9.7): Claude's thinking and its first call
  /// together, the blocks of one message, then each call's result, and
  /// each call after it on its own; Codex's thinking, then each call, done,
  /// an item at a time; then the reply, which the chat's row reads, and
  /// with [names], the chat's title from your task's first words, which a
  /// name of yours stands over, as over its agent's ([titleByAgent]). [once]
  /// comes as the first call
  /// runs: with Claude's call, as it's written running, and with Codex's
  /// item.
  List<_Step> _stepsOf(
    ChatId chat,
    DemoTurn turn, {
    bool names = false,
    _Step? once,
  }) {
    final codex = _chatOf(chat).kind == AgentKind.codex;
    final folder = _chatOf(chat).folder ?? '';
    String id() => 'demo:${_made++}';
    final calls = [for (final call in turn.calls) (id: id(), call: call)];
    ToolCall made(int index, {bool running = false}) => calls[index].call.made(
      calls[index].id,
      _clock.now(),
      folder: folder,
      running: running,
    );
    Thinking? thinking() => switch (turn.thinking) {
      final words? => Thinking(id: id(), at: _clock.now(), text: words),
      null => null,
    };
    void called(int index) {
      super.write(chat, [made(index)]);
      // What it ran shows in its agent's terminal as it ends (A399).
      if (calls[index].call.ran case final ran?) agentRan(chat, ran);
      if (codex && index == 0) once?.call();
    }

    return [
      if (codex) ...[
        if (turn.thinking != null) () => super.write(chat, [thinking()!]),
        for (final (index, _) in calls.indexed) () => called(index),
      ] else ...[
        for (final (index, _) in calls.indexed) ...[
          () {
            super.write(chat, [
              if (index == 0) ?thinking(),
              made(index, running: true),
            ]);
            if (index == 0) once?.call();
          },
          () => called(index),
        ],
        if (calls.isEmpty && turn.thinking != null)
          () => super.write(chat, [thinking()!]),
      ],
      () {
        final now = _clock.now();
        super.write(chat, [AgentMessage(id: id(), at: now, text: turn.reply)]);
        _changeChat(
          chat,
          (each) =>
              each.copyWith(latest: turn.reply, latestAt: now, newsAt: now),
        );
        if ((names ? _tasks[chat] : null) case final task?) {
          if (_nameOf(task) case final title?) titleByAgent(chat, title);
        }
      },
    ];
  }

  /// Changes [chat]'s row as [change] makes it, as the server tells it.
  void _changeChat(ChatId chat, Chat Function(Chat chat) change) =>
      chats = [for (final each in chats) each.id == chat ? change(each) : each];

  /// The name a chat takes from [task], your words that started it, as its
  /// agent's title names it: their first line's first six words, without
  /// the stops they end on; none for no words.
  static String? _nameOf(String task) {
    final words = task.trim().split('\n').first.trim().split(RegExp(r'\s+'));
    final name = words
        .take(6)
        .join(' ')
        .replaceFirst(RegExp(r'[.,;:!?]+$'), '');
    return name.isEmpty ? null : name;
  }
}
