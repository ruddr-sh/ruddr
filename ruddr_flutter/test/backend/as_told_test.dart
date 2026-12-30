import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/as_told.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';

import '../support/fake_api.dart';
import '../support/phone_copy.dart';
import 'pages_test.dart' show shellPageRow;
import 'project_kept_wire_test.dart' show p9Held, shellPageHeld;
import 'server_backend_test.dart' show backendOver;

// What the server last told of a chat, told again to a Ruddr that starts
// (A619): the window's one store, which takes both, holds the same of it
// either way.

/// Design pages, chat 3, as the store of a window holds it once its server
/// told it [events].
Future<ChatModel> _heldAfter(List<wire.ChatModelEvent> events) async {
  final api = FakeApi();
  final container = ProviderContainer(
    overrides: [backendProvider.overrideWithValue(backendOver(api))],
  );
  addTearDown(container.dispose);
  container.listen(chatModelsProvider, (_, _) {});
  await pumpEventQueue();
  for (final event in events) {
    await api.tellModels(event);
  }
  return container.read(chatModelsProvider)[const ChatId(3)]!;
}

/// Design pages as [events] left it, told again.
ChatAsTold _toldBy(List<wire.ChatModelEvent> events) {
  final told = AsTold();
  events.forEach(told.heard);
  return told.chats[3]!;
}

/// [events] of Design pages as a window's store holds them, then as the
/// store of one that starts does, which is told them again.
Future<({String live, String again})> _bothWays(
  List<wire.ChatModelEvent> events,
) async => (
  live: _drawn(await _heldAfter(toldModels(events))),
  again: _drawn(
    await _heldAfter(toldModels(_toldBy(toldModels(events)).events)),
  ),
);

/// All that a chat's views draw of [model].
String _drawn(ChatModel model) => [
  for (final item in model.turn.items)
    '${item.id} ${item is AgentMessage ? item.text : item.runtimeType}',
  for (final held in model.decisions.values)
    '${held.decision.name} ${held.decision.state.name}',
  for (final held in model.pages.values)
    '${held.page.topic} ${held.page.droppedAt}',
  'map ${[for (final each in model.map!.stretches) each.lines]}',
  'state ${[for (final block in model.state!.blocks) block.id]} '
      '${[for (final unit in model.state!.units) '${unit.name} ${unit.status.name}']} '
      'earlier since ${model.state!.earlier?.since}, under ${model.state!.earlier?.items}',
  'threads ${[for (final thread in model.threads) thread.topic]}',
  'goal ${model.goal?.objective}',
  'coming ${[for (final part in model.follows) part.name]}',
].join('\n');

/// Design pages' model, its agent having said [says], its [map]'s stretches
/// of so many lines each, and its state's [unit], with what it left out,
/// [earlier].
wire.ChatModelEvent _model(
  List<String> says, {
  String mark = 'three',
  List<int> map = const [],
  wire.StateUnit? unit,
  wire.EarlierUnits? earlier,
  List<wire.ChatDecision> decisions = const [],
  List<wire.ChatPageState> pages = const [],
  List<wire.ChatModelPart>? asHeld,
  List<wire.ChatModelPart>? follows,
}) {
  final event = modelSaying(3, says, mark: mark);
  return event.copyWith(
    asHeld: asHeld,
    model: event.model!.copyWith(
      map: _mapOf(map),
      state: wire.ChatState(blocks: [], units: [?unit], earlierUnits: earlier),
      decisions: decisions,
      pages: pages,
      follows: follows,
    ),
  );
}

wire.ChatMap _mapOf(List<int> lines, {int first = 0}) => wire.ChatMap(
  first: first,
  stretches: [
    for (final each in lines)
      wire.MapStretch(
        from: DateTime.utc(2026, 11, 6),
        to: DateTime.utc(2026, 11, 6),
        messages: 1,
        runs: 0,
        lines: each,
      ),
  ],
  days: [],
);

/// Unit A9 in [status].
wire.StateUnit _unit(wire.UnitStatus status) => wire.StateUnit(
  name: 'A9',
  title: 'The rail',
  kind: wire.StateItemKind.fix,
  member: 'builder',
  status: status,
  place: 0,
  steps: [],
);

/// The fix [block] of its state written at 14:[minute].
wire.ChatModelEvent _writes(String block, {required int minute}) => _event(
  wire.ChatModelEventKind.state,
  stateChange: wire.StateEvent(
    kind: wire.StateEventKind.changed,
    block: wire.StateBlockView(
      block: block,
      members: [],
      lines: [],
      changedAt: DateTime.utc(2026, 11, 6, 14, minute),
      thread: [],
    ),
  ),
);

wire.ChatModelEvent _event(
  wire.ChatModelEventKind kind, {
  List<wire.ChatItem>? items,
  List<String>? removedIds,
  wire.ChatTurn? turn,
  wire.ChatPageState? page,
  wire.ChatDecision? decision,
  wire.ChatMap? map,
  wire.StateEvent? stateChange,
  List<wire.ChatModelPart>? follows,
  wire.ChatDraft? draft,
  String? mark,
}) => wire.ChatModelEvent(
  kind: kind,
  chatId: 3,
  items: items,
  removedIds: removedIds,
  turn: turn,
  page: page,
  decision: decision,
  map: map,
  stateChange: stateChange,
  follows: follows,
  draft: draft,
  mark: mark,
);

void main() {
  test(
    'Given Design pages told whole, its map of two stretches and its unit A9 building, '
    'when its server tells it anew, its map and its state as the app holds them, '
    'then told again it holds what the window does.',
    () async {
      final (:live, :again) = await _bothWays([
        _model(['Drawn.'], map: [4, 7], unit: _unit(wire.UnitStatus.working)),
        _model(
          ['Drawn.', 'Captured.'],
          mark: 'three-b',
          asHeld: [wire.ChatModelPart.map, wire.ChatModelPart.state],
        ),
      ]);

      expect(live, contains('map [4, 7]'));
      expect(again, live);
    },
  );

  test(
    'Given Design pages told whole, its state leaving out units since 3 November under the item "rail", '
    'when it is told again, '
    'then it says so still (S924).',
    () async {
      final (:live, :again) = await _bothWays([
        _model(
          ['Drawn.'],
          unit: _unit(wire.UnitStatus.working),
          earlier: wire.EarlierUnits(
            mark: 'one',
            since: DateTime.utc(2026, 11, 3),
            items: ['rail'],
          ),
        ),
      ]);

      expect(
        live,
        contains('earlier since 2026-11-03 00:00:00.000Z, under {rail}'),
      );
      expect(again, live);
    },
  );

  test('Given Design pages told whole, '
      'when a message of its turn changes, one goes, one comes, and its map grows, '
      'then told again it holds what the window does.', () async {
    final (:live, :again) = await _bothWays([
      _model(['Drawn.', 'Captured.'], map: [4, 7]),
      _event(
        wire.ChatModelEventKind.items,
        items: [saidItem('3:0', 'Drawn again.', minute: 0)],
        removedIds: ['3:1'],
      ),
      _event(
        wire.ChatModelEventKind.items,
        items: [saidItem('3:2', 'Shot.', minute: 2)],
      ),
      _event(wire.ChatModelEventKind.map, map: _mapOf([9, 2], first: 1)),
    ]);

    expect(live, stringContainsInOrder(['Drawn again.', 'Shot.', '[4, 9, 2]']));
    expect(again, live);
  });

  test('Given Design pages told with P9 on its turn, '
      'when its turn moves on without it, '
      'then told again it holds what the window does.', () async {
    final asks = wire.ChatItem(
      id: '3:1',
      kind: wire.ChatItemKind.decisionCard,
      decisionId: 9,
      truncated: false,
      running: false,
      queued: false,
      at: DateTime.utc(2026, 11, 6, 15, 1),
    );
    final (:live, :again) = await _bothWays([
      _model(['Drawn.']),
      _event(wire.ChatModelEventKind.items, items: [asks]),
      _event(
        wire.ChatModelEventKind.decision,
        decision: p9Held(wire.DecisionState.waiting),
      ),
      _event(
        wire.ChatModelEventKind.turn,
        turn: wire.ChatTurn(items: [saidItem('3:4', 'Next.', minute: 4)]),
      ),
    ]);

    expect(live, isNot(contains('waiting')));
    expect(again, live);
  });

  test('Given Design pages told with its shell page, '
      'when its agent drops the page, '
      'then told again it holds what the window does.', () async {
    final (:live, :again) = await _bothWays([
      _model(['Drawn.'], pages: [shellPageHeld()]),
      _event(
        wire.ChatModelEventKind.page,
        page: shellPageHeld(droppedAt: DateTime.utc(2026, 11, 6, 16)),
      ),
    ]);

    expect(live, isNot(contains('shell')));
    expect(again, live);
  });

  test('Given Design pages told with its unit A9 building, '
      'when A9 goes on to its review and then lands, '
      'then told again it holds what the window does.', () async {
    wire.ChatModelEvent steps(wire.UnitStatus status) => _event(
      wire.ChatModelEventKind.state,
      stateChange: wire.StateEvent(
        kind: wire.StateEventKind.unit,
        unit: _unit(status),
      ),
    );
    final (:live, :again) = await _bothWays([
      _model(['Drawn.'], unit: _unit(wire.UnitStatus.working)),
      steps(wire.UnitStatus.review),
      steps(wire.UnitStatus.landed),
    ]);

    expect(live, contains('A9 landed'));
    expect(again, live);
  });

  group(
    'Given Design pages told with two fixes in its state, "row-order" and then "link-label",',
    () {
      late List<wire.ChatModelEvent> told;

      setUp(
        () => told = [
          _model(['Drawn.']),
          _writes('row-order', minute: 1),
          _writes('link-label', minute: 2),
        ],
      );

      test('when "row-order" is written again, '
          'then told again they stand in the order they had.', () async {
        final (:live, :again) = await _bothWays([
          ...told,
          _writes('row-order', minute: 3),
        ]);

        expect(live, contains('state [row-order, link-label]'));
        expect(again, live);
      });

      test('when "row-order" goes and is written anew, '
          'then told again it stands last, as in the window.', () async {
        final (:live, :again) = await _bothWays([
          ...told,
          _event(
            wire.ChatModelEventKind.state,
            stateChange: wire.StateEvent(
              kind: wire.StateEventKind.gone,
              gone: 'row-order',
            ),
          ),
          _writes('row-order', minute: 3),
        ]);

        expect(live, contains('state [link-label, row-order]'));
        expect(again, live);
      });
    },
  );

  test('Given Design pages told with its shell page and then its rail page, '
      'when its shell page is told anew, '
      'then told again they stand in the order they had.', () async {
    final rail = shellPageHeld().copyWith(
      page: shellPageRow().copyWith(id: 4, topic: 'rail'),
    );
    final (:live, :again) = await _bothWays([
      _model(['Drawn.'], pages: [shellPageHeld(), rail]),
      _event(wire.ChatModelEventKind.page, page: shellPageHeld()),
    ]);

    expect(live, stringContainsInOrder(['shell', 'rail']));
    expect(again, live);
  });

  test('Given Design pages told whole and kept on the phone, '
      'when its server says that it stands as the app holds it, '
      'then the phone has nothing of it to keep anew.', () {
    final event = _model(['Drawn.'], map: [4]);
    final chat = _toldBy(toldModels([event]));
    chat.written(chat.told);

    chat.heard(
      _event(
        wire.ChatModelEventKind.held,
        draft: event.model!.draft,
        mark: 'three',
      ),
    );

    expect(chat.moved, isFalse);
  });
}
