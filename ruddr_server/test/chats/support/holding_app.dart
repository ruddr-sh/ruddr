import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart' as waits;
import 'model_world.dart';

/// An app at the wire (S643): what it holds of each chat, made of its
/// streams' events as [ChatModelEvent] says and kept while it's away, and,
/// unless it's one from before, each chat's mark as it was last given, which
/// it gives back as it opens again. It decides nothing of what it holds.
final class HoldingApp {
  /// An app whose device's largest view of a chat is [view], the paired app
  /// [app] when given, whose streams bring the records of the pages of
  /// history it reads; with no [marks], one from before S643, which names
  /// nothing it holds.
  HoldingApp({this.view, this.app, this.marks = true}) {
    addTearDown(leaves);
  }

  final ChatView? view;
  final int? app;
  final bool marks;

  /// Each chat as it holds it.
  final chats = <int, ChatModel>{};

  /// Each chat's mark as it was last given.
  final markOf = <int, String>{};

  /// What its latest stream told, in order.
  final told = <ChatModelEvent>[];

  /// The parts of each chat still on their way on its latest stream, once
  /// the chat's model or its `held` came.
  final _onWay = <int, Set<ChatModelPart>>{};
  Set<int>? _listed;
  final _errors = <Object>[];
  StreamSubscription<ChatModelEvent>? _stream;

  /// Opens its stream on [world], naming what it holds, or [naming] in its
  /// place, and takes what it tells until [leaves].
  void opens(ModelWorld world, {Map<int, String>? naming}) {
    told.clear();
    _onWay.clear();
    _listed = null;
    _stream = world.models
        .watch(
          view: view,
          app: app,
          cards: true,
          holds: marks
              ? [
                  for (final MapEntry(key: chatId, value: mark)
                      in (naming ?? markOf).entries)
                    if (mark.isNotEmpty) HeldChat(chatId: chatId, mark: mark),
                ]
              : null,
        )
        .listen(_take, onError: _errors.add);
  }

  /// Its connection goes, what it holds kept.
  Future<void> leaves() async {
    await _stream?.cancel();
    _stream = null;
  }

  /// Waits until every chat its latest stream listed is in, each part of it
  /// too.
  Future<void> caughtUp() async {
    await until(() {
      final listed = _listed;
      return listed != null &&
          listed.every((chatId) => _onWay[chatId]?.isEmpty ?? false);
    }, what: 'the app to catch up');
    expect(_errors, isEmpty);
  }

  /// The parts of chat [chatId] still on their way on its latest stream;
  /// null before its answer.
  Set<ChatModelPart>? onWayOf(int chatId) => _onWay[chatId];

  /// Waits until [condition] holds of what it holds and was told.
  Future<void> until(bool Function() condition, {required String what}) =>
      waits.until(condition, what: what);

  /// What its latest stream told of chat [chatId], by its kind, in order.
  List<ChatModelEventKind> kindsOf(int chatId) => [
    for (final event in told)
      if (event.chatId == chatId) event.kind,
  ];

  /// Its latest stream's first word on chat [chatId].
  ChatModelEvent answerFor(int chatId) =>
      told.firstWhere((event) => event.chatId == chatId);

  /// The parts of chat [chatId] its latest stream said it holds as they
  /// stand.
  Set<ChatModelPart> asHeldOf(int chatId) => {
    for (final event in told)
      if (event.chatId == chatId) ...?event.asHeld,
  };

  /// All it holds, to compare with another app's: each chat by its id, its
  /// decisions and pages by theirs, as they come in no order. The time of a
  /// draft nobody wrote is the time it was read at, so it's left out.
  Map<int, Map<String, Object?>> get everything => {
    for (final chatId in chats.keys.toList()..sort())
      chatId: {
        ...chats[chatId]!.toJsonForProtocol(),
        'draft': [
          chats[chatId]!.draft.text,
          chats[chatId]!.draft.version,
          for (final staged in chats[chatId]!.draft.staged ?? <StagedMessage>[])
            staged.toJsonForProtocol(),
        ],
        'decisions': {
          for (final held in chats[chatId]!.decisions)
            '${held.decision.id}': held.toJsonForProtocol(),
        },
        'pages': {
          for (final held in chats[chatId]!.pages)
            '${held.page.id}': held.toJsonForProtocol(),
        },
        'follows': null,
      },
  };

  /// What an app of [view] that opens on [world] for the first time holds
  /// ([everything]), read again until this one holds the same, as what the
  /// server still tells while either opens comes to both; what it held last,
  /// to compare the two, when this one never does.
  Future<Map<int, Map<String, Object?>>> heldAnew(ModelWorld world) async {
    var anew = const <int, Map<String, Object?>>{};
    try {
      await waits.until(
        () async {
          final app = HoldingApp(view: view)..opens(world);
          await app.caughtUp();
          await app.leaves();
          anew = app.everything;
          return '${everything.keys}' == '${anew.keys}' &&
              jsonEncode([...everything.values]) ==
                  jsonEncode([...anew.values]);
        },
        within: const Duration(seconds: 30),
        what: 'the app to hold what one that opens anew does',
      );
    } on TimeoutException {
      // The test compares them.
    }
    return anew;
  }

  void _take(ChatModelEvent event) {
    told.add(event);
    final chatId = event.chatId;
    if (chatId == null) {
      final listed = _listed = {...event.chatIds!};
      chats.removeWhere((chatId, _) => !listed.contains(chatId));
      markOf.removeWhere((chatId, _) => !listed.contains(chatId));
      return;
    }
    if (event.mark case final mark?) markOf[chatId] = mark;
    if (event.kind == ChatModelEventKind.gone) {
      _listed?.remove(chatId);
      chats.remove(chatId);
      markOf.remove(chatId);
      return;
    }
    if (event.kind == ChatModelEventKind.model) {
      _listed?.add(chatId);
      _onWay[chatId] = {...event.model!.follows!};
      chats[chatId] = _modelFrom(event, chats[chatId]);
      return;
    }
    final was = chats[chatId];
    if (was == null) throw StateError('told of chat $chatId before its model');
    if (event.kind == ChatModelEventKind.held) {
      _onWay[chatId] = {...event.follows!};
    }
    chats[chatId] = _after(was, event);
  }

  /// The model [event] brings, with what [was] held of each part the app
  /// holds as it stands, and of each on its way till it comes.
  ChatModel _modelFrom(ChatModelEvent event, ChatModel? was) {
    final model = event.model!;
    bool keeps(ChatModelPart part) =>
        (event.asHeld?.contains(part) ?? false) ||
        was != null && model.follows!.contains(part);
    return model.copyWith(
      map: keeps(ChatModelPart.map) ? was!.map : null,
      state: keeps(ChatModelPart.state) ? was!.state : null,
      threads: keeps(ChatModelPart.threads) ? was!.threads : null,
    );
  }

  ChatModel _after(ChatModel was, ChatModelEvent event) {
    switch (event.kind) {
      case ChatModelEventKind.held:
        return was.copyWith(
          draft: event.draft,
          answeredThreads: event.answeredThreads,
          goal: event.goal,
          loop: event.loop,
          screenText: event.screenText,
          historyExpiresAt: event.historyExpiresAt,
          caughtUp: event.caughtUp,
        );
      case ChatModelEventKind.follows:
        // A page of history's, apart from its model's.
        if (event.before == null && event.fillKey == null) {
          _onWay[was.chatId] = {...event.follows!};
        }
        return was;
      case ChatModelEventKind.items:
        return was.copyWith(turn: _withItems(was.turn, event));
      case ChatModelEventKind.turn:
        return _holding(was.copyWith(turn: event.turn));
      case ChatModelEventKind.decision:
        return was.copyWith(
          decisions: [
            for (final held in was.decisions)
              if (held.decision.id != event.decision!.decision.id) held,
            event.decision!,
          ],
        );
      case ChatModelEventKind.decisionMoved:
        final move = event.decisionMove!;
        return was.copyWith(
          decisions: [
            for (final held in was.decisions)
              held.decision.id == move.decisionId
                  ? ChatDecision(
                      decision: move.decision ?? held.decision,
                      version: move.version ?? held.version,
                      thread: [...held.thread, ...?move.entries],
                    )
                  : held,
          ],
        );
      case ChatModelEventKind.page:
        return _holding(
          was.copyWith(
            pages: [
              for (final held in was.pages)
                if (held.page.id != event.page!.page.id) held,
              event.page!,
            ],
          ),
        );
      case ChatModelEventKind.pageMoved:
        final move = event.pageMove!;
        return _holding(
          was.copyWith(
            pages: [
              for (final held in was.pages)
                held.page.id == move.pageId
                    ? held.copyWith(
                        page: move.page,
                        thread: [...held.thread, ...?move.entries],
                        questions: move.questions,
                        review: move.review ?? held.review,
                      )
                    : held,
            ],
          ),
        );
      case ChatModelEventKind.draft:
        return was.copyWith(draft: event.draft);
      case ChatModelEventKind.map:
        return was.copyWith(map: _grown(was.map, event.map!));
      case ChatModelEventKind.state:
        return was.copyWith(state: _changed(was.state, event.stateChange!));
      case ChatModelEventKind.threads:
        return was.copyWith(threads: event.threads);
      case ChatModelEventKind.answered:
        return was.copyWith(answeredThreads: event.answeredThreads);
      case ChatModelEventKind.screen:
        return was.copyWith(screenText: event.screenText);
      case ChatModelEventKind.historyExpiry:
        return was.copyWith(historyExpiresAt: event.historyExpiresAt);
      case ChatModelEventKind.caughtUp:
        return was.copyWith(caughtUp: event.caughtUp);
      case ChatModelEventKind.goal:
        return was.copyWith(goal: event.goal, loop: event.loop);
      default:
        throw StateError('no change the app knows: ${event.kind}');
    }
  }

  /// [turn] with the items [event] brings, each in place of the one with its
  /// id, or after the rest but the messages queued; those that went gone.
  static ChatTurn _withItems(ChatTurn turn, ChatModelEvent event) {
    final gone = {...?event.removedIds, ...?event.pulledIds};
    final items = [
      for (final item in turn.items)
        if (!gone.contains(item.id)) item,
    ];
    for (final item in event.items ?? const <ChatItem>[]) {
      // A thread's lines go to the thread, which the turn leaves out.
      if (item.threadId != null) continue;
      final at = items.indexWhere((held) => held.id == item.id);
      if (at >= 0) {
        items[at] = item;
      } else if (item.queued) {
        items.add(item);
      } else {
        final foot = items.lastIndexWhere((held) => !held.queued);
        items.insert(foot + 1, item);
      }
    }
    return turn.copyWith(items: items);
  }

  /// [map] with [change], from its first stretch that changed on.
  static ChatMap _grown(ChatMap map, ChatMap change) => ChatMap(
    first: 0,
    stretches: [...map.stretches.take(change.first), ...change.stretches],
    days: [
      for (final day in map.days)
        if (day.stretch < change.first) day,
      ...change.days,
    ],
  );

  /// [state] with [change], as state.watch tells it.
  static ChatState _changed(ChatState state, StateEvent change) =>
      switch (change.kind) {
        StateEventKind.snapshot => ChatState(
          blocks: change.blocks!,
          seenAt: change.seenAt,
          units: change.units!,
          earlierUnits: change.earlierUnits,
          lands: change.lands,
          closedAt: change.closedAt,
        ),
        StateEventKind.changed => state.copyWith(
          blocks: [
            for (final block in state.blocks)
              block.block == change.block!.block ? change.block! : block,
            if (!state.blocks.any(
              (block) => block.block == change.block!.block,
            ))
              change.block!,
          ],
        ),
        StateEventKind.gone => state.copyWith(
          blocks: [
            for (final block in state.blocks)
              if (block.block != change.gone) block,
          ],
        ),
        StateEventKind.unit => state.copyWith(
          units: [
            for (final unit in state.units)
              unit.name == change.unit!.name ? change.unit! : unit,
            if (!state.units.any((unit) => unit.name == change.unit!.name))
              change.unit!,
          ],
        ),
        StateEventKind.seen => state.copyWith(seenAt: change.seenAt),
        StateEventKind.closed => state.copyWith(closedAt: change.closedAt),
        StateEventKind.lands => state.copyWith(lands: change.lands),
        _ => throw StateError('no change the app knows: ${change.kind}'),
      };

  /// [model] with the decisions and pages it holds no longer let go: those
  /// of its turn stay, its chat's own pages not dropped, and their
  /// questions.
  static ChatModel _holding(ChatModel model) {
    final pages = {
      for (final item in model.turn.items) ?item.pageId,
      for (final held in model.pages)
        if (held.page.chatId == model.chatId && held.page.droppedAt == null)
          held.page.id!,
    };
    final kept = [
      for (final held in model.pages)
        if (pages.contains(held.page.id)) held,
    ];
    final decisions = {
      for (final item in model.turn.items) ?item.decisionId,
      for (final held in kept) ...held.questions,
    };
    return model.copyWith(
      pages: kept,
      decisions: [
        for (final held in model.decisions)
          if (decisions.contains(held.decision.id)) held,
      ],
    );
  }
}
