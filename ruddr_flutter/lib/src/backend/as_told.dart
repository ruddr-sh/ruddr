import 'package:ruddr_client/ruddr_client.dart' as wire;

// What the server last told this phone, as it sent it (A619; chat.md, *The
// phone keeps your chats as you last saw them*): each thing in the place of
// the one told before it, so that it tells again, to a Ruddr that starts,
// all that a stream did till it dropped. It holds the server's own words
// and nothing the app made of them, your acts on their way or a colour
// tried: a chat's mark says of exactly these that they're what was sent
// (SPEC §12.4), and the same code takes them in again.

/// What the server last told of one chat on the stream of its chats'
/// models: its turn, what came to it since, the records its cards point at,
/// and each of its other parts, in the events they'd come again by
/// ([events]). Each thing told again keeps the place it had, as it does in
/// the app's own models.
final class ChatAsTold {
  ChatAsTold(this.chat);

  /// What [ChatAsTold.events] were, read again.
  ChatAsTold.of(this.chat, Iterable<wire.ChatModelEvent> events, this._mark) {
    events.forEach(heard);
    _written = _told;
  }

  final int chat;

  wire.ChatModelEvent? _model;
  wire.ChatModelEvent? _turn;

  /// What came to its turn since that was told whole: each item, by its id,
  /// as last told, and those that went.
  final _items = <String, wire.ChatItem>{};
  final _removed = <String>{};
  final _pulled = <String>{};

  /// Each decision and page as last told, whole, then what moved of it.
  final _decisions = <int, List<wire.ChatModelEvent>>{};
  final _pages = <int, List<wire.ChatModelEvent>>{};

  /// Each other part, by the event that tells it and by what of it that
  /// tells, as one block of its state.
  final _parts = <_Part, Map<Object?, wire.ChatModelEvent>>{};

  /// Those that were on their way as it was last told.
  var _follows = const <wire.ChatModelPart>{};

  /// The mark the server gave it last (S643); none for one it marks no
  /// more.
  String? get mark => _mark;
  String? _mark;

  /// How often anything of it was told, and how often it had been as it was
  /// last [written].
  int get told => _told;
  var _told = 0;
  var _written = 0;

  /// Whether this phone doesn't have it as it stands now.
  bool get moved => _told != _written;

  /// This phone has it as it stood once it had been told [told] times.
  void written(int told) => _written = told;

  /// Takes [event] of this chat, in the place of what it tells anew.
  void heard(wire.ChatModelEvent event) {
    if (event.mark case final mark?) {
      final now = mark.isEmpty ? null : mark;
      if (now != _mark) _told++;
      _mark = now;
    }
    switch (event.kind) {
      case wire.ChatModelEventKind.model:
        final model = event.model;
        if (model == null) return;
        _model = event;
        _turn = null;
        _itemsAnew();
        _decisions.clear();
        _pages.clear();
        _follows = {...?model.follows};
        for (final decision in model.decisions) {
          _tellsDecision(decision);
        }
        for (final page in model.pages) {
          _tellsPage(page);
        }
        final stands = {..._follows, ...?event.asHeld};
        _tellsStanding(
          draft: model.draft,
          answered: model.answeredThreads,
          goal: model.goal,
          loop: model.loop,
        );
        // Each part that isn't in it stands as it was told before: it's as
        // the app holds it, or on its way (S643; S511).
        if (!stands.contains(wire.ChatModelPart.map)) {
          _parts[_Part.map] = {
            0: _event(wire.ChatModelEventKind.map, map: model.map),
          };
        }
        if (!stands.contains(wire.ChatModelPart.state)) {
          final state = model.state;
          _parts[_Part.state] = {
            null: _event(
              wire.ChatModelEventKind.state,
              stateChange: wire.StateEvent(
                kind: wire.StateEventKind.snapshot,
                blocks: state.blocks,
                seenAt: state.seenAt,
                units: state.units,
                earlierUnits: state.earlierUnits,
                lands: state.lands,
                closedAt: state.closedAt,
              ),
            ),
          };
        }
        if (!stands.contains(wire.ChatModelPart.threads)) {
          _parts[_Part.threads] = {
            null: _event(
              wire.ChatModelEventKind.threads,
              threads: model.threads,
            ),
          };
        }
        if (!stands.contains(wire.ChatModelPart.screen)) {
          _tellsScreen(model.screenText);
        }
        if (!stands.contains(wire.ChatModelPart.historyExpiry)) {
          _tellsExpiry(model.historyExpiresAt);
        }
      // It stands as it was told, with what always comes of it.
      case wire.ChatModelEventKind.held:
        final was = _standing;
        _follows = {...?event.follows};
        final stands = {..._follows, ...?event.asHeld};
        if (event.draft case final draft?) {
          _parts[_Part.draft] = {
            null: _event(wire.ChatModelEventKind.draft, draft: draft),
          };
        }
        _tellsAnswered(event.answeredThreads);
        _tellsGoal(event.goal, event.loop);
        if (!stands.contains(wire.ChatModelPart.screen)) {
          _tellsScreen(event.screenText);
        }
        if (!stands.contains(wire.ChatModelPart.historyExpiry)) {
          _tellsExpiry(event.historyExpiresAt);
        }
        // Most of a return's chats stand, whole: nothing of them is new.
        if (was == _standing) return;
      case wire.ChatModelEventKind.turn:
        if (event.turn == null) return;
        _turn = event;
        _itemsAnew();
        _followed(event);
      case wire.ChatModelEventKind.items:
        for (final id in [...?event.removedIds, ...?event.pulledIds]) {
          _items.remove(id);
        }
        _removed.addAll(event.removedIds ?? const []);
        _pulled.addAll(event.pulledIds ?? const []);
        for (final item in event.items ?? const <wire.ChatItem>[]) {
          _removed.remove(item.id);
          _pulled.remove(item.id);
          _items[item.id] = item;
        }
        _followed(event);
      case wire.ChatModelEventKind.decision:
        if (event.decision case final decision?) _tellsDecision(decision);
      case wire.ChatModelEventKind.page:
        if (event.page case final page?) _tellsPage(page);
        _followed(event);
      case wire.ChatModelEventKind.decisionMoved:
        _decisions[event.decisionMove?.decisionId]?.add(_unmarked(event));
      case wire.ChatModelEventKind.pageMoved:
        _pages[event.pageMove?.pageId]?.add(_unmarked(event));
        _followed(event);
      case wire.ChatModelEventKind.map:
        final map = event.map;
        if (map == null) return;
        // One from its first stretch is the map whole; another is what of it
        // moved, from that stretch on, whatever came of those before.
        final told = _parts[_Part.map] ??= {};
        told
          ..removeWhere((first, _) => (first! as int) >= map.first)
          ..[map.first] = _unmarked(event);
        _arrived(wire.ChatModelPart.map);
      case wire.ChatModelEventKind.state:
        final change = event.stateChange;
        if (change == null) return;
        final told = _parts[_Part.state] ??= {};
        if (change.kind == wire.StateEventKind.snapshot) told.clear();
        final of = switch (change.kind) {
          wire.StateEventKind.snapshot => null,
          wire.StateEventKind.changed => ('block', change.block?.block),
          wire.StateEventKind.gone => ('gone', change.gone),
          wire.StateEventKind.unit => ('unit', change.unit?.name),
          final other => (other.name, null),
        };
        // One told again keeps its place, as the app's own fold keeps it
        // (stateAfter); one that comes back after it went comes last.
        if (change.kind == wire.StateEventKind.gone) {
          told.remove(('block', change.gone));
        }
        told[of] = _unmarked(event);
        _arrived(wire.ChatModelPart.state);
      case wire.ChatModelEventKind.threads:
        _parts[_Part.threads] = {null: _unmarked(event)};
        _arrived(wire.ChatModelPart.threads);
      case wire.ChatModelEventKind.screen:
        _tellsScreen(event.screenText);
        _arrived(wire.ChatModelPart.screen);
      case wire.ChatModelEventKind.historyExpiry:
        _tellsExpiry(event.historyExpiresAt);
        _arrived(wire.ChatModelPart.historyExpiry);
      case wire.ChatModelEventKind.draft:
        _parts[_Part.draft] = {null: _unmarked(event)};
      case wire.ChatModelEventKind.answered:
        _tellsAnswered(event.answeredThreads);
      case wire.ChatModelEventKind.goal:
        _tellsGoal(event.goal, event.loop);
      // What's still on its way of its model; a page of its history's is
      // that page's, which isn't here.
      case wire.ChatModelEventKind.follows
          when event.before == null && event.fillKey == null:
        final now = {...?event.follows};
        if (_follows.every(now.contains)) return;
        _follows = _follows.intersection(now);
      // Whether the server is caught up with it is the server's to say
      // again, and the rest isn't the chat's.
      default:
        return;
    }
    _told++;
  }

  /// It, told again: its model, with each part of it that stands in, none
  /// caught up with, as after a drop; none for one whose model never came.
  List<wire.ChatModelEvent> get events {
    final model = _model?.model;
    if (model == null) return const [];
    final (:decisions, :pages) = _held(model);
    return [
      _event(
        wire.ChatModelEventKind.model,
        model: wire.ChatModel(
          chatId: chat,
          turn: _turn?.turn ?? model.turn,
          decisions: const [],
          pages: const [],
          draft: _parts[_Part.draft]?.values.last.draft ?? model.draft,
          map: wire.ChatMap(first: 0, stretches: const [], days: const []),
          state: wire.ChatState(blocks: const [], units: const []),
          threads: const [],
          caughtUp: false,
          follows: [
            for (final part in _follows)
              if (!_parts.containsKey(_partOf[part])) part,
          ],
        ),
      ),
      if (_items.isNotEmpty || _removed.isNotEmpty || _pulled.isNotEmpty)
        _event(
          wire.ChatModelEventKind.items,
          items: [..._items.values],
          removedIds: [..._removed],
          pulledIds: [..._pulled],
        ),
      for (final MapEntry(:key, :value) in _decisions.entries)
        if (decisions.contains(key)) ...value,
      for (final MapEntry(:key, :value) in _pages.entries)
        if (pages.contains(key)) ...value,
      for (final MapEntry(:key, :value) in _parts.entries)
        if (key != _Part.draft) ...value.values,
    ];
  }

  /// The records it holds, as the app's own model does (S166): its turn's,
  /// by a card or a line, then every page that's the chat's and not
  /// dropped, and what's asked on each.
  ({Set<int> decisions, Set<int> pages}) _held(wire.ChatModel model) {
    final decisions = <int>{};
    final pages = <int>{};
    for (final item in [
      ...(_turn?.turn ?? model.turn).items,
      ..._items.values,
    ]) {
      if (item.decisionId case final decision?) decisions.add(decision);
      if (item.pageId case final page?) pages.add(page);
    }
    for (final MapEntry(key: id, value: told) in _pages.entries) {
      final row = [
        for (final event in told) ?(event.page?.page ?? event.pageMove?.page),
      ].last;
      if (row.chatId == chat && row.droppedAt == null) pages.add(id);
      if (!pages.contains(id)) continue;
      final questions = [
        for (final event in told)
          ?(event.page?.questions ?? event.pageMove?.questions),
      ].last;
      decisions.addAll(questions);
    }
    return (decisions: decisions, pages: pages);
  }

  void _itemsAnew() {
    _items.clear();
    _removed.clear();
    _pulled.clear();
  }

  void _tellsDecision(wire.ChatDecision decision) {
    if (decision.decision.id case final id?) {
      _decisions[id] = [
        _event(wire.ChatModelEventKind.decision, decision: decision),
      ];
    }
  }

  void _tellsPage(wire.ChatPageState page) {
    if (page.page.id case final id?) {
      _pages[id] = [_event(wire.ChatModelEventKind.page, page: page)];
    }
  }

  void _tellsStanding({
    required wire.ChatDraft draft,
    required List<wire.AnsweredThread>? answered,
    required wire.ChatGoal? goal,
    required wire.ChatLoop? loop,
  }) {
    _parts[_Part.draft] = {
      null: _event(wire.ChatModelEventKind.draft, draft: draft),
    };
    _tellsAnswered(answered);
    _tellsGoal(goal, loop);
  }

  void _tellsAnswered(List<wire.AnsweredThread>? answered) =>
      _parts[_Part.answered] = {
        null: _event(
          wire.ChatModelEventKind.answered,
          answeredThreads: answered,
        ),
      };

  void _tellsGoal(wire.ChatGoal? goal, wire.ChatLoop? loop) =>
      _parts[_Part.goal] = {
        null: _event(wire.ChatModelEventKind.goal, goal: goal, loop: loop),
      };

  void _tellsScreen(String? text) => _parts[_Part.screen] = {
    null: _event(wire.ChatModelEventKind.screen, screenText: text),
  };

  void _tellsExpiry(DateTime? at) => _parts[_Part.expiry] = {
    null: _event(wire.ChatModelEventKind.historyExpiry, historyExpiresAt: at),
  };

  /// What `held` always tells of it, for a return that brings nothing new
  /// to say so.
  String get _standing => [
    for (final part in const [
      _Part.draft,
      _Part.answered,
      _Part.goal,
      _Part.screen,
      _Part.expiry,
    ])
      _parts[part]?.values.map((event) => event.toString()).join(),
    ..._follows,
  ].join('\n');

  /// What [event] names on its way after it: its new cards' records (S523).
  void _followed(wire.ChatModelEvent event) {
    if (event.follows?.contains(wire.ChatModelPart.records) ?? false) {
      _follows = {..._follows, wire.ChatModelPart.records};
    }
  }

  void _arrived(wire.ChatModelPart part) =>
      _follows = _follows.difference({part});

  static const _partOf = {
    wire.ChatModelPart.map: _Part.map,
    wire.ChatModelPart.state: _Part.state,
    wire.ChatModelPart.threads: _Part.threads,
    wire.ChatModelPart.screen: _Part.screen,
    wire.ChatModelPart.historyExpiry: _Part.expiry,
  };

  /// [event] with its own words alone, its mark and what follows it told by
  /// the chat's own: the same objects, never copies of them.
  wire.ChatModelEvent _unmarked(wire.ChatModelEvent event) => _event(
    event.kind,
    decisionMove: event.decisionMove,
    pageMove: event.pageMove,
    draft: event.draft,
    map: event.map,
    stateChange: event.stateChange,
    threads: event.threads,
  );

  wire.ChatModelEvent _event(
    wire.ChatModelEventKind kind, {
    wire.ChatModel? model,
    List<wire.ChatItem>? items,
    List<String>? removedIds,
    List<String>? pulledIds,
    wire.ChatDecision? decision,
    wire.ChatPageState? page,
    wire.ChatDecisionMove? decisionMove,
    wire.ChatPageMove? pageMove,
    wire.ChatDraft? draft,
    wire.ChatMap? map,
    wire.StateEvent? stateChange,
    List<wire.ChatThread>? threads,
    List<wire.AnsweredThread>? answeredThreads,
    String? screenText,
    DateTime? historyExpiresAt,
    wire.ChatGoal? goal,
    wire.ChatLoop? loop,
  }) => wire.ChatModelEvent(
    kind: kind,
    chatId: chat,
    model: model,
    items: items,
    removedIds: removedIds,
    pulledIds: pulledIds,
    decision: decision,
    page: page,
    decisionMove: decisionMove,
    pageMove: pageMove,
    draft: draft,
    map: map,
    stateChange: stateChange,
    threads: threads,
    answeredThreads: answeredThreads,
    screenText: screenText,
    historyExpiresAt: historyExpiresAt,
    goal: goal,
    loop: loop,
  );
}

/// The parts of a chat but its turn and its records.
enum _Part { draft, map, state, threads, answered, goal, screen, expiry }

/// All that the server last told: the lists, the machine's last reading, each
/// chat ([ChatAsTold]), and each open decision whose own view you opened
/// here.
final class AsTold {
  AsTold({this.lists = const ListsAsTold()});

  /// The lists as last told.
  ListsAsTold lists;

  /// As a chat's ([ChatAsTold.told]).
  int get told => _told;
  var _told = 0;
  var _written = 0;
  bool get listsMoved => _told != _written;
  void written(int told) => _written = told;

  final chats = <int, ChatAsTold>{};

  /// Takes [now], the lists with what the server just told in them.
  void tells(ListsAsTold now) {
    lists = now;
    _told++;
  }

  /// Takes [event] of the chats' models' stream.
  void heard(wire.ChatModelEvent event) {
    if (event.kind == wire.ChatModelEventKind.listed) {
      final listed = event.chatIds ?? const <int>[];
      chats.removeWhere((chat, _) => !listed.contains(chat));
      tells(lists.copyWith(order: listed));
      return;
    }
    final chat = event.chatId ?? event.model?.chatId;
    if (chat == null) return;
    if (event.kind == wire.ChatModelEventKind.gone) {
      chats.remove(chat);
      tells(lists.copyWith(order: [...lists.order]..remove(chat)));
      return;
    }
    (chats[chat] ??= ChatAsTold(chat)).heard(event);
    if (!lists.order.contains(chat)) {
      tells(lists.copyWith(order: [chat, ...lists.order]));
    }
  }
}

/// The lists as the server last told them, each known by its rows' ids, and
/// what's told once with them: what a Ruddr that starts draws its first frame
/// from.
final class ListsAsTold {
  const ListsAsTold({
    this.order = const [],
    this.rows,
    this.projects,
    this.agents,
    this.decisions,
    this.openAlone = false,
    this.pages,
    this.machine,
    this.opened = const {},
  });

  /// The chats in the order their models' stream listed them.
  final List<int> order;

  /// Each list, null until it's told.
  final Map<int, wire.ChatListRow>? rows;
  final Map<int, wire.ProjectView>? projects;
  final List<wire.AgentDescriptor>? agents;
  final Map<int, wire.Decision>? decisions;
  final Map<int, wire.Page>? pages;

  /// Whether [decisions] are the open ones alone, as a start's first frame
  /// has them: the others are many, and come right after it.
  final bool openAlone;

  /// The machine's last reading.
  final wire.Machine? machine;

  /// Each open decision whose own view you opened on this phone, as that
  /// view's stream told it, its snapshot first.
  final Map<int, List<wire.DecisionViewEvent>> opened;

  ListsAsTold copyWith({
    List<int>? order,
    Map<int, wire.ChatListRow>? rows,
    Map<int, wire.ProjectView>? projects,
    List<wire.AgentDescriptor>? agents,
    Map<int, wire.Decision>? decisions,
    bool? openAlone,
    Map<int, wire.Page>? pages,
    wire.Machine? machine,
    Map<int, List<wire.DecisionViewEvent>>? opened,
  }) => ListsAsTold(
    order: order ?? this.order,
    rows: rows ?? this.rows,
    projects: projects ?? this.projects,
    agents: agents ?? this.agents,
    decisions: decisions ?? this.decisions,
    openAlone: openAlone ?? this.openAlone,
    pages: pages ?? this.pages,
    machine: machine ?? this.machine,
    opened: opened ?? this.opened,
  );

  /// They, as [toJson] wrote them, the open decisions alone.
  factory ListsAsTold.fromJson(Map<String, Object?> json) {
    List<T>? all<T>(String name, T Function(Map<String, dynamic> json) of) =>
        switch (json[name]) {
          final List<Object?> each => [
            for (final one in each) of(one! as Map<String, dynamic>),
          ],
          _ => null,
        };
    Map<int, T>? byId<T>(List<T>? all, int? Function(T one) idOf) =>
        all == null ? null : {for (final one in all) ?idOf(one): one};
    return ListsAsTold(
      order: [...json['order']! as List<Object?>].cast<int>(),
      rows: byId(all('rows', wire.ChatListRow.fromJson), (row) => row.chatId),
      projects: byId(
        all('projects', wire.ProjectView.fromJson),
        (project) => project.id,
      ),
      agents: all('agents', wire.AgentDescriptor.fromJson),
      decisions: byId(
        all('decisions', wire.Decision.fromJson),
        (decision) => decision.id,
      ),
      openAlone: true,
      pages: byId(all('pages', wire.Page.fromJson), (page) => page.id),
      machine: switch (json['machine']) {
        final Map<String, dynamic> machine => wire.Machine.fromJson(machine),
        _ => null,
      },
      opened: {
        for (final MapEntry(:key, :value)
            in ((json['opened'] ?? const <String, Object?>{})
                    as Map<String, Object?>)
                .entries)
          int.parse(key): [
            for (final event in value! as List<Object?>)
              wire.DecisionViewEvent.fromJson(event! as Map<String, dynamic>),
          ],
      },
    );
  }

  /// What a start draws its first frame from: all but the decisions that
  /// aren't open.
  Map<String, Object?> toJson() => {
    'order': order,
    'rows': ?rows?.values.map((row) => row.toJson()).toList(),
    'projects': ?projects?.values.map((project) => project.toJson()).toList(),
    'agents': ?agents?.map((agent) => agent.toJson()).toList(),
    'decisions': ?decisions?.values
        .where(isOpen)
        .map((decision) => decision.toJson())
        .toList(),
    'pages': ?pages?.values.map((page) => page.toJson()).toList(),
    'machine': ?machine?.toJson(),
    'opened': {
      for (final MapEntry(:key, :value) in opened.entries)
        '$key': [for (final event in value) event.toJson()],
    },
  };
}

/// Whether [decision] waits on you or on its agent, as `Decision.open`.
bool isOpen(wire.Decision decision) =>
    decision.state == wire.DecisionState.waiting ||
    decision.state == wire.DecisionState.notBlocking;
