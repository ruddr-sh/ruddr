import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver;

/// The headline Round 2's row carries.
const headline = 'Landing round 2: S24 and A24 in their last review';

/// S24 as the server sends it: its title, its member, two lines, the newest
/// first, [line] naming the unit [unit] whose step it tells, and your
/// question with its answer.
wire.StateBlockView s24({
  String line = 'Review round 3 · server-reviewer',
  String? unit,
}) => wire.StateBlockView(
  block: 's24',
  title: 'S24 · Pause one agent',
  members: [wire.StateMember(name: 'server-reviewer', chatId: 83)],
  lines: [
    wire.StateLine(
      version: 2,
      text: line,
      at: DateTime.utc(2026, 11, 6, 20, 2),
      unit: unit,
    ),
    wire.StateLine(
      version: 1,
      text: 'Through the gate, in review',
      at: DateTime.utc(2026, 11, 6, 18, 20),
    ),
  ],
  changedAt: DateTime.utc(2026, 11, 6, 20, 2),
  thread: [
    wire.StateEntry(
      id: 'q1',
      kind: wire.StateEntryKind.question,
      text: 'Why round 3?',
      at: DateTime.utc(2026, 11, 6, 20, 5),
    ),
    wire.StateEntry(
      id: 'q2',
      kind: wire.StateEntryKind.answer,
      question: 'q1',
      text: 'One blocker left.',
      at: DateTime.utc(2026, 11, 6, 20, 6),
    ),
  ],
);

/// The headline's block, as the server sends it.
wire.StateBlockView now() => wire.StateBlockView(
  block: 'now',
  members: [],
  lines: [
    wire.StateLine(
      version: 1,
      text: headline,
      at: DateTime.utc(2026, 11, 6, 19, 57),
    ),
  ],
  changedAt: DateTime.utc(2026, 11, 6, 19, 57),
  thread: [],
);

/// Round 2's state's snapshot: the headline and S24, seen up to 19:50,
/// [units], what it left out of them, [earlier], its land queue [lands], and
/// its panel last closed at [closedAt].
wire.StateEvent snapshot({
  List<wire.StateUnit>? units,
  wire.EarlierUnits? earlier,
  List<wire.StateLand>? lands,
  DateTime? closedAt,
}) => wire.StateEvent(
  kind: wire.StateEventKind.snapshot,
  blocks: [now(), s24()],
  seenAt: DateTime.utc(2026, 11, 6, 19, 50),
  units: units,
  earlierUnits: earlier,
  closedAt: closedAt,
  lands: lands,
);

/// The land of [unit], titled [title], as the server sends it (S367):
/// queued at 19:00, its check under way since [checking] when given, saying
/// nothing new since [quiet] when given.
wire.StateLand landOf(
  String unit,
  String title, {
  DateTime? checking,
  DateTime? quiet,
}) => wire.StateLand(
  key: unit,
  units: [
    wire.StateLandUnit(name: unit, title: title, kind: wire.StateItemKind.fix),
  ],
  checking: checking != null,
  checkingAt: checking,
  quietSince: quiet,
  queuedAt: DateTime.utc(2026, 11, 6, 19),
);

/// S24's unit as the server sends it, [status], with [steps].
wire.StateUnit s24Unit(
  wire.UnitStatus status, {
  List<wire.UnitStep> steps = const [],
}) => wire.StateUnit(
  name: 'S24',
  title: 'Pause one agent',
  kind: wire.StateItemKind.fix,
  member: 'server-implementer',
  reviewer: 'server-reviewer',
  status: status,
  place: 4,
  item: 's24',
  steps: steps,
);

void main() {
  test("Given Round 2's row whose headline came after its last bubble, "
      'when the app maps it, '
      "then the row's latest line is its headline.", () {
    final chat = chatOf(
      retryFixRow(latestMessageAt: DateTime.utc(2026, 11, 6, 19, 52)).copyWith(
        headline: headline,
        headlineAt: DateTime.utc(2026, 11, 6, 19, 57),
      ),
    );

    expect(chat.latest, headline);
  });

  test("Given Round 2's row whose last bubble came after its headline, "
      'when the app maps it, '
      "then the row's latest line is its last bubble.", () {
    final chat = chatOf(
      retryFixRow(latestMessageAt: DateTime.utc(2026, 11, 6, 19, 58)).copyWith(
        headline: headline,
        headlineAt: DateTime.utc(2026, 11, 6, 19, 57),
      ),
    );

    expect(
      chat.latest,
      'The push needs your OK, since it goes to a PR branch.',
    );
  });

  test("Given Round 2's row with a headline and no bubble yet, "
      'when the app maps it, '
      "then the row's latest line is its headline.", () {
    final chat = chatOf(
      retryFixRow().copyWith(
        latestMessage: null,
        headline: headline,
        headlineAt: DateTime.utc(2026, 11, 6, 19, 57),
      ),
    );

    expect(chat.latest, headline);
  });

  test(
    "Given Round 2's row whose headline came at 19:57, after its last bubble at 19:52, "
    'when the app maps it, '
    "then the row's latest line came at 19:57.",
    () {
      final chat = chatOf(
        retryFixRow(
          latestMessageAt: DateTime.utc(2026, 11, 6, 19, 52),
        ).copyWith(
          headline: headline,
          headlineAt: DateTime.utc(2026, 11, 6, 19, 57),
        ),
      );

      expect(chat.latestWrittenAt, DateTime.utc(2026, 11, 6, 19, 57));
    },
  );

  test(
    "Given Round 2's row whose last bubble came at 19:58, after its headline at 19:57, "
    'when the app maps it, '
    "then the row's latest line came at 19:58.",
    () {
      final chat = chatOf(
        retryFixRow(
          latestMessageAt: DateTime.utc(2026, 11, 6, 19, 58),
        ).copyWith(
          headline: headline,
          headlineAt: DateTime.utc(2026, 11, 6, 19, 57),
        ),
      );

      expect(chat.latestWrittenAt, DateTime.utc(2026, 11, 6, 19, 58));
    },
  );

  test("Given Round 2's row with a headline at 19:57 and no bubble yet, "
      'when the app maps it, '
      "then the row's latest line came at 19:57.", () {
    final chat = chatOf(
      retryFixRow().copyWith(
        latestMessage: null,
        headline: headline,
        headlineAt: DateTime.utc(2026, 11, 6, 19, 57),
      ),
    );

    expect(chat.latestWrittenAt, DateTime.utc(2026, 11, 6, 19, 57));
  });

  test('Given an Updated line of S24 in the run, '
      'when the app maps it, '
      'then it is an update of s24 with its line.', () {
    final item = itemOf(
      itemOfKind(
        wire.ChatItemKind.stateUpdated,
        text: 'Review round 3 · server-reviewer',
      ).copyWith(stateBlock: 's24'),
    );

    expect(
      switch (item) {
        StateChange(:final block, :final line, :final dropped) => (
          block,
          line,
          dropped,
        ),
        _ => null,
      },
      ('s24', 'Review round 3 · server-reviewer', false),
    );
  });

  test('Given a Dropped line of S24 in the run, '
      'when the app maps it, '
      'then it is a drop of s24 with its last line.', () {
    final item = itemOf(
      itemOfKind(
        wire.ChatItemKind.stateDropped,
        text: 'Landed as 5d2c0db',
      ).copyWith(stateBlock: 's24'),
    );

    expect(
      switch (item) {
        StateChange(:final block, :final line, :final dropped) => (
          block,
          line,
          dropped,
        ),
        _ => null,
      },
      ('s24', 'Landed as 5d2c0db', true),
    );
  });

  test('Given an Updated line that names no block, '
      'when the app maps it, '
      'then it draws nothing.', () {
    final item = itemOf(itemOfKind(wire.ChatItemKind.stateUpdated));

    expect(item, isNull);
  });

  group("Given Round 2's model followed,", () {
    late FakeApi api;
    late Heard<StateView> states;

    // What its state's changes go in by, each told as the server tells it.
    late StreamController<wire.StateEvent> told;

    setUp(() async {
      api = FakeApi();
      states = Heard(
        backendOver(api).watchModels().expand(
          (change) => switch (change) {
            ChatModelWhole(:final model) => [?model.state],
            ChatStateChanged(:final state) => [state],
            _ => const [],
          },
        ),
      );
      told = StreamController(sync: true);
      addTearDown(told.close);
      told.stream.listen(
        (change) => api.modelStreams.last.add(
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.state,
            chatId: 80,
            stateChange: change,
          ),
        ),
      );
      await pumpEventQueue();
    });

    test(
      'when its snapshot comes, '
      'then the state has its headline, S24 with its title, its member, its lines and its thread, and the mark it was seen up to.',
      () async {
        told.add(snapshot());
        final state = await states.next;

        final block = state.blockOf('s24')!;
        expect(state.headline, headline);
        expect(block.title, 'S24 · Pause one agent');
        expect(block.members, const [
          Member(chat: ChatId(83), name: 'server-reviewer'),
        ]);
        expect(
          [for (final line in block.lines) line.text],
          ['Review round 3 · server-reviewer', 'Through the gate, in review'],
        );
        expect(
          [for (final entry in block.thread) (entry.kind, entry.text)],
          [
            (StateEntryKind.question, 'Why round 3?'),
            (StateEntryKind.answer, 'One blocker left.'),
          ],
        );
        expect(state.seenAt, DateTime.utc(2026, 11, 6, 19, 50));
      },
    );

    test('when S24 changes after its snapshot, '
        'then S24 has its new line, in its place.', () async {
      told.add(snapshot());
      await states.next;
      told.add(
        wire.StateEvent(
          kind: wire.StateEventKind.changed,
          block: s24(line: 'Approved · lands with A24'),
        ),
      );
      final state = await states.next;

      expect(
        [for (final block in state.blocks) (block.id, block.latest?.text)],
        [('now', headline), ('s24', 'Approved · lands with A24')],
      );
    });

    test(
      "when S24 changes after its snapshot, its new line its unit's step, "
      'then that line names S24, and the line before it, its own words, names none (S331).',
      () async {
        told.add(snapshot());
        await states.next;
        told.add(
          wire.StateEvent(
            kind: wire.StateEventKind.changed,
            block: s24(line: 'S24 · passed, round 3', unit: 'S24'),
          ),
        );
        final state = await states.next;

        expect(
          [for (final line in state.blockOf('s24')!.lines) line.unit],
          ['S24', null],
        );
      },
    );

    test(
      'when S25 comes after its snapshot, up next, waiting on decision 7, at version 2, new to you since version 1, '
      'then S25 carries where it stands, its wait, its version and its news.',
      () async {
        told.add(snapshot());
        await states.next;
        told.add(
          wire.StateEvent(
            kind: wire.StateEventKind.changed,
            block: wire.StateBlockView(
              block: 's25',
              title: 'S25 · Projects and notes',
              members: [],
              lines: [
                wire.StateLine(
                  version: 2,
                  text: 'Waits on your answer',
                  at: DateTime.utc(2026, 11, 6, 20, 10),
                ),
                wire.StateLine(
                  version: 1,
                  text: 'Through the gate, in review',
                  at: DateTime.utc(2026, 11, 6, 19, 40),
                ),
              ],
              changedAt: DateTime.utc(2026, 11, 6, 20, 10),
              thread: [],
              kind: wire.StateItemKind.feature,
              upNext: true,
              waits: wire.StateWait(
                decision: 'p1',
                decisionId: 7,
                question: 'Which first?',
              ),
              version: 2,
              news: wire.StateNews(
                readVersion: 1,
                finished: false,
                lines: [
                  wire.StateLine(
                    version: 2,
                    text: 'Waits on your answer',
                    at: DateTime.utc(2026, 11, 6, 20, 10),
                  ),
                ],
              ),
            ),
          ),
        );
        final state = await states.next;

        final block = state.blockOf('s25')!;
        expect(
          (
            stand: block.stand,
            waits: block.waits,
            version: block.version,
            news: block.news,
          ),
          (
            stand: Stand.next,
            waits: const StateWait(
              decision: DecisionId(7),
              question: 'Which first?',
            ),
            version: 2,
            news: StateNews(
              lines: [
                StateLine(
                  version: 2,
                  text: 'Waits on your answer',
                  at: DateTime.utc(2026, 11, 6, 20, 10),
                ),
              ],
            ),
          ),
        );
      },
    );

    test('when a new block comes after its snapshot, '
        'then it comes last.', () async {
      told.add(snapshot());
      await states.next;
      told.add(
        wire.StateEvent(
          kind: wire.StateEventKind.changed,
          block: wire.StateBlockView(
            block: 's25',
            title: 'S25 · Projects and notes',
            members: [],
            lines: [
              wire.StateLine(
                version: 1,
                text: 'Through the gate, in review',
                at: DateTime.utc(2026, 11, 6, 20, 10),
              ),
            ],
            changedAt: DateTime.utc(2026, 11, 6, 20, 10),
            thread: [],
          ),
        ),
      );
      final state = await states.next;

      expect(
        [for (final block in state.blocks) block.id],
        ['now', 's24', 's25'],
      );
    });

    test('when S24 is done and its CI flag dropped after its snapshot, '
        'then Done lists S24 alone.', () async {
      told.add(snapshot());
      await states.next;
      told
        ..add(
          wire.StateEvent(
            kind: wire.StateEventKind.changed,
            block: wire.StateBlockView(
              block: 's24',
              title: 'S24 · Pause one agent',
              members: [],
              lines: [
                wire.StateLine(
                  version: 3,
                  text: 'S24 landed',
                  at: DateTime.utc(2026, 11, 6, 20, 30),
                ),
              ],
              changedAt: DateTime.utc(2026, 11, 6, 20, 30),
              droppedAt: DateTime.utc(2026, 11, 6, 20, 30),
              thread: [],
              kind: wire.StateItemKind.fix,
            ),
          ),
        )
        ..add(
          wire.StateEvent(
            kind: wire.StateEventKind.changed,
            block: wire.StateBlockView(
              block: 'ci',
              title: 'Windows CI is twice as slow',
              members: [],
              lines: [
                wire.StateLine(
                  version: 1,
                  text: "Since Monday's runner image; nothing fails",
                  at: DateTime.utc(2026, 11, 6, 20, 20),
                ),
              ],
              changedAt: DateTime.utc(2026, 11, 6, 20, 40),
              droppedAt: DateTime.utc(2026, 11, 6, 20, 40),
              thread: [],
              kind: wire.StateItemKind.flag,
            ),
          ),
        );
      await states.next;
      final state = await states.next;

      expect([for (final block in state.done) block.id], ['s24']);
    });

    test('when S24 goes the morning after its drop, '
        'then the state has the headline alone.', () async {
      told.add(snapshot());
      await states.next;
      told.add(wire.StateEvent(kind: wire.StateEventKind.gone, gone: 's24'));
      final state = await states.next;

      expect([for (final block in state.blocks) block.id], ['now']);
    });

    test('when the mark moves after its snapshot, '
        'then the state is seen up to the new mark.', () async {
      told.add(snapshot());
      await states.next;
      told.add(
        wire.StateEvent(
          kind: wire.StateEventKind.seen,
          seenAt: DateTime.utc(2026, 11, 6, 20, 2),
        ),
      );
      final state = await states.next;

      expect(state.seenAt, DateTime.utc(2026, 11, 6, 20, 2));
    });

    test('when its snapshot says its panel was last closed at 19:40, '
        'then the state says its panel was last closed at 19:40.', () async {
      told.add(snapshot(closedAt: DateTime.utc(2026, 11, 6, 19, 40)));
      final state = await states.next;

      expect(state.closedAt, DateTime.utc(2026, 11, 6, 19, 40));
    });

    test(
      'when its panel is closed at 20:02 on the other device after its snapshot, '
      'then the state says its panel was last closed at 20:02.',
      () async {
        told.add(snapshot(closedAt: DateTime.utc(2026, 11, 6, 19, 40)));
        await states.next;
        told.add(
          wire.StateEvent(
            kind: wire.StateEventKind.closed,
            closedAt: DateTime.utc(2026, 11, 6, 20, 2),
          ),
        );
        final state = await states.next;

        expect(state.closedAt, DateTime.utc(2026, 11, 6, 20, 2));
      },
    );

    test(
      'when its snapshot comes with units left out since 3 November, under the item s2, and S24, the 31st unit its team added, moves on, '
      'then the state says so still, and S24 keeps its turn (S924).',
      () async {
        final since = DateTime.utc(2026, 11, 3, 9);
        told.add(
          snapshot(
            units: [s24Unit(wire.UnitStatus.queued).copyWith(turn: 30)],
            earlier: wire.EarlierUnits(
              mark: 'one',
              since: since,
              items: ['s2'],
            ),
          ),
        );
        await states.next;
        told.add(
          wire.StateEvent(
            kind: wire.StateEventKind.unit,
            unit: s24Unit(wire.UnitStatus.working).copyWith(turn: 30),
          ),
        );
        final state = await states.next;

        expect(
          (
            since: state.earlier?.since,
            items: state.earlier?.items.join(', '),
            status: state.units.single.status,
            turn: state.units.single.turn,
          ),
          (since: since, items: 's2', status: UnitStatus.working, turn: 30),
        );
      },
    );

    test(
      "when its snapshot comes with S24's unit fixing round 3's findings, "
      'then the state has S24 with its title, its kind, its member and reviewer, where it stands, its place, its item and its step.',
      () async {
        final at = DateTime.utc(2026, 11, 6, 20, 2);
        told.add(
          snapshot(
            units: [
              s24Unit(
                wire.UnitStatus.fixing,
                steps: [
                  wire.UnitStep(
                    unitId: 1,
                    at: at,
                    kind: wire.UnitStepKind.findings,
                    by: 'server-reviewer',
                    round: 3,
                  ),
                ],
              ),
            ],
          ),
        );
        final state = await states.next;

        expect(state.units, [
          StateUnit(
            name: 'S24',
            title: 'Pause one agent',
            kind: StateKind.fix,
            member: 'server-implementer',
            reviewer: 'server-reviewer',
            status: UnitStatus.fixing,
            place: 4,
            item: 's24',
            steps: [
              UnitStep(
                at: at,
                kind: UnitStepKind.findings,
                by: 'server-reviewer',
                round: 3,
              ),
            ],
          ),
        ]);
      },
    );

    test(
      "when its snapshot comes with S24's unit queued after S23's land and S25's held until S23 lands, "
      'then the state has S24 after S23\'s land and S25 held until S23 lands (S407).',
      () async {
        told.add(
          snapshot(
            units: [
              s24Unit(wire.UnitStatus.queued).copyWith(afterLand: 'S23'),
              s24Unit(wire.UnitStatus.held).copyWith(
                name: 'S25',
                title: 'Projects and notes',
                place: 5,
                heldUntil: 'S23',
              ),
            ],
          ),
        );
        final state = await states.next;

        expect(
          [
            for (final unit in state.units)
              (unit.name, unit.afterLand, unit.heldUntil),
          ],
          [('S24', 'S23', null), ('S25', null, 'S23')],
        );
      },
    );

    test(
      "when its snapshot comes with S24's unit held from a server before S407, its JSON naming no land, "
      'then the state has S24 held, after no land and held until none.',
      () async {
        final json = s24Unit(wire.UnitStatus.held).toJson()
          ..remove('afterLand')
          ..remove('heldUntil');
        told.add(snapshot(units: [wire.StateUnit.fromJson(json)]));
        final unit = (await states.next).units.single;

        expect(
          (unit.status, unit.afterLand, unit.heldUntil),
          (UnitStatus.held, null, null),
        );
      },
    );

    test(
      "when its snapshot comes with S24's unit passed to go in with the seventh part, and S25's passed from a server before S1031, which says nothing of it, "
      'then the state has S24 going in with the seventh part, and S25 with nothing.',
      () async {
        final before = s24Unit(
          wire.UnitStatus.passed,
        ).copyWith(name: 'S25').toJson()..remove('goesInWith');
        told.add(
          snapshot(
            units: [
              s24Unit(
                wire.UnitStatus.passed,
              ).copyWith(goesInWith: 'the seventh part'),
              wire.StateUnit.fromJson(before),
            ],
          ),
        );
        final state = await states.next;

        expect(
          [
            for (final unit in state.units)
              (unit.name, unit.status, unit.goesInWith),
          ],
          [
            ('S24', UnitStatus.passed, 'the seventh part'),
            ('S25', UnitStatus.passed, null),
          ],
        );
      },
    );

    test(
      "when its snapshot comes with S24's unit landed as a report, and S25's landed from a server before S794, which says nothing of it, "
      "then S24's result is a report, and S25's isn't.",
      () async {
        final before = s24Unit(
          wire.UnitStatus.landed,
        ).copyWith(name: 'S25').toJson()..remove('reports');
        told.add(
          snapshot(
            units: [
              s24Unit(wire.UnitStatus.landed).copyWith(reports: true),
              wire.StateUnit.fromJson(before),
            ],
          ),
        );
        final state = await states.next;

        expect(
          [
            for (final unit in state.units)
              (unit.name, unit.status, unit.reports),
          ],
          [('S24', UnitStatus.landed, true), ('S25', UnitStatus.landed, false)],
        );
      },
    );

    test("when S24's unit starts after a snapshot that had it queued, "
        'then the state has S24 under way, its start its step.', () async {
      told.add(snapshot(units: [s24Unit(wire.UnitStatus.queued)]));
      await states.next;
      told.add(
        wire.StateEvent(
          kind: wire.StateEventKind.unit,
          unit: s24Unit(
            wire.UnitStatus.working,
            steps: [
              wire.UnitStep(
                unitId: 1,
                at: DateTime.utc(2026, 11, 6, 20, 2),
                kind: wire.UnitStepKind.started,
                by: 'server-implementer',
                round: 0,
              ),
            ],
          ),
        ),
      );
      final unit = (await states.next).units.single;

      expect(
        (
          status: unit.status,
          steps: [for (final step in unit.steps) step.kind.name].join(', '),
        ),
        (status: UnitStatus.working, steps: 'started'),
      );
    });

    test("when a unit the snapshot hadn't comes after it, "
        "then it comes after S24's.", () async {
      told.add(snapshot(units: [s24Unit(wire.UnitStatus.queued)]));
      await states.next;
      told.add(
        wire.StateEvent(
          kind: wire.StateEventKind.unit,
          unit: s24Unit(
            wire.UnitStatus.queued,
          ).copyWith(name: 'S25', title: 'Projects and notes', place: 5),
        ),
      );
      final state = await states.next;

      expect([for (final unit in state.units) unit.name], ['S24', 'S25']);
    });

    test(
      "when the mark moves after S24's unit started, "
      'then the state has S24 under way still, seen up to the new mark.',
      () async {
        final at = DateTime.utc(2026, 11, 6, 20, 2);
        told
          ..add(snapshot(units: [s24Unit(wire.UnitStatus.queued)]))
          ..add(
            wire.StateEvent(
              kind: wire.StateEventKind.unit,
              unit: s24Unit(
                wire.UnitStatus.working,
                steps: [
                  wire.UnitStep(
                    unitId: 1,
                    at: at,
                    kind: wire.UnitStepKind.started,
                    by: 'server-implementer',
                    round: 0,
                  ),
                ],
              ),
            ),
          )
          ..add(wire.StateEvent(kind: wire.StateEventKind.seen, seenAt: at));
        await states.next;
        await states.next;
        final state = await states.next;

        expect(
          (status: state.units.single.status, seenAt: state.seenAt),
          (status: UnitStatus.working, seenAt: at),
        );
      },
    );

    test('when an event of a kind the app does not know comes before S24 goes, '
        'then the next state is the one S24 left.', () async {
      told
        ..add(snapshot())
        ..add(wire.StateEvent(kind: wire.StateEventKind.unknown))
        ..add(wire.StateEvent(kind: wire.StateEventKind.gone, gone: 's24'));
      await states.next;
      final state = await states.next;

      expect([for (final block in state.blocks) block.id], ['now']);
    });

    test(
      'when its snapshot comes with S24 landing, checked since 20:00, then S25 waiting its turn, '
      "then the state's land queue has S24's land, checked since 20:00, then S25's (S367).",
      () async {
        final at = DateTime.utc(2026, 11, 6, 20);
        told.add(
          snapshot(
            lands: [
              landOf('S24', 'Pause one agent', checking: at),
              landOf('S25', 'Projects and notes'),
            ],
          ),
        );
        final state = await states.next;

        expect(
          [
            for (final land in state.lands)
              (
                units: [for (final unit in land.units) unit.name].join(', '),
                checking: land.checking,
                checkingAt: land.checkingAt,
              ),
          ],
          [
            (units: 'S24', checking: true, checkingAt: at),
            (units: 'S25', checking: false, checkingAt: null),
          ],
        );
      },
    );

    test(
      'when its snapshot comes with S24 landing, its check saying nothing new since 20:05, '
      "then the state's land queue has S24's land saying so (S905).",
      () async {
        told.add(
          snapshot(
            lands: [
              landOf(
                'S24',
                'Pause one agent',
                checking: DateTime.utc(2026, 11, 6, 20),
                quiet: DateTime.utc(2026, 11, 6, 20, 5),
              ),
            ],
          ),
        );
        final state = await states.next;

        expect(state.lands.single.quietSince, DateTime.utc(2026, 11, 6, 20, 5));
      },
    );

    test(
      "when S24's land ends and S25's check starts after a snapshot with both, "
      "then the state's land queue has S25's land alone, checked (S367).",
      () async {
        final at = DateTime.utc(2026, 11, 6, 20);
        told
          ..add(
            snapshot(
              lands: [
                landOf('S24', 'Pause one agent', checking: at),
                landOf('S25', 'Projects and notes'),
              ],
            ),
          )
          ..add(
            wire.StateEvent(
              kind: wire.StateEventKind.lands,
              lands: [
                landOf(
                  'S25',
                  'Projects and notes',
                  checking: at.add(const Duration(minutes: 9)),
                ),
              ],
            ),
          );
        await states.next;
        final state = await states.next;

        expect(
          [
            for (final land in state.lands)
              (
                units: [for (final unit in land.units) unit.title].join(', '),
                checking: land.checking,
              ),
          ],
          [(units: 'Projects and notes', checking: true)],
        );
      },
    );

    test('when the connection drops after its snapshot, '
        'then its model, whole again, gives the state whole.', () async {
      told.add(snapshot());
      await states.next;
      await api.drop();
      await api.tellModel(
        wireModelOf(80, turn: wire.ChatTurn(items: [])).copyWith(
          state: wire.ChatState(
            blocks: [now()],
            units: [],
            seenAt: DateTime.utc(2026, 11, 6, 20, 2),
          ),
        ),
      );
      final state = states.said.last;

      expect([for (final block in state.blocks) block.id], ['now']);
    });
  });

  test("Given Round 2's state, which left S2 out, landed on 3 November, "
      'when the app reads its earlier units, '
      'then it has S2, with where it stood and its step (S924).', () async {
    final at = DateTime.utc(2026, 11, 3, 9);
    final api = FakeApi()
      ..earlierUnitsOf[80] = [
        s24Unit(
          wire.UnitStatus.landed,
          steps: [
            wire.UnitStep(
              unitId: 1,
              at: at,
              kind: wire.UnitStepKind.landed,
              by: 'ruddr',
              round: 1,
            ),
          ],
        ).copyWith(name: 'S2'),
      ];

    final [unit] = await backendOver(api).earlierUnits(const ChatId(80));

    expect(
      (unit.name, unit.status, unit.steps.single.at),
      ('S2', UnitStatus.landed, at),
    );
  });

  group(
    "Given Round 2's coordinator's model from the server, its chats' models followed,",
    () {
      late FakeApi api;
      late Heard<ChatModelChange> changes;

      setUp(() async {
        api = FakeApi();
        changes = Heard(backendOver(api).watchModels());
        await pumpEventQueue();
      });

      test(
        'when its model comes whole with S24 landing, checked since 20:00, then S25 waiting its turn, '
        "then the models' stream tells its state with S24's land, checked since 20:00, then S25's (S367).",
        () async {
          final at = DateTime.utc(2026, 11, 6, 20);
          api.modelStreams.last.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.model,
              chatId: 80,
              model: wireModelOf(80, turn: wire.ChatTurn(items: [])).copyWith(
                state: wire.ChatState(
                  blocks: [],
                  units: [],
                  lands: [
                    landOf('S24', 'Pause one agent', checking: at),
                    landOf('S25', 'Projects and notes'),
                  ],
                ),
              ),
            ),
          );
          await pumpEventQueue();

          expect(
            [
              for (final land
                  in changes.said
                      .whereType<ChatModelWhole>()
                      .single
                      .model
                      .state!
                      .lands)
                (
                  units: [for (final unit in land.units) unit.name].join(', '),
                  checkingAt: land.checkingAt,
                ),
            ],
            [(units: 'S24', checkingAt: at), (units: 'S25', checkingAt: null)],
          );
        },
      );

      test(
        "when S24's land ends and S25's check starts after its model came whole with both, "
        "then the models' stream tells its state with S25's land alone, checked (S367).",
        () async {
          final at = DateTime.utc(2026, 11, 6, 20);
          api.modelStreams.last
            ..add(
              wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.model,
                chatId: 80,
                model: wireModelOf(80, turn: wire.ChatTurn(items: [])).copyWith(
                  state: wire.ChatState(
                    blocks: [],
                    units: [],
                    lands: [
                      landOf('S24', 'Pause one agent', checking: at),
                      landOf('S25', 'Projects and notes'),
                    ],
                  ),
                ),
              ),
            )
            ..add(
              wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.state,
                chatId: 80,
                stateChange: wire.StateEvent(
                  kind: wire.StateEventKind.lands,
                  lands: [
                    landOf(
                      'S25',
                      'Projects and notes',
                      checking: at.add(const Duration(minutes: 9)),
                    ),
                  ],
                ),
              ),
            );
          await pumpEventQueue();

          expect(
            [
              for (final land
                  in changes.said
                      .whereType<ChatStateChanged>()
                      .single
                      .state
                      .lands)
                (
                  units: [for (final unit in land.units) unit.name].join(', '),
                  checking: land.checking,
                ),
            ],
            [(units: 'S25', checking: true)],
          );
        },
      );

      test(
        'when the connection drops after its model came whole with both lands, '
        "and its model comes whole again with S25's land alone, checked, "
        "then the models' stream tells its state with S25's land alone (S367).",
        () async {
          final at = DateTime.utc(2026, 11, 6, 20);
          api.modelStreams.last.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.model,
              chatId: 80,
              model: wireModelOf(80, turn: wire.ChatTurn(items: [])).copyWith(
                state: wire.ChatState(
                  blocks: [],
                  units: [],
                  lands: [
                    landOf('S24', 'Pause one agent', checking: at),
                    landOf('S25', 'Projects and notes'),
                  ],
                ),
              ),
            ),
          );
          await pumpEventQueue();
          await api.close();
          await pumpEventQueue();
          api.modelStreams.last.add(
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.model,
              chatId: 80,
              model: wireModelOf(80, turn: wire.ChatTurn(items: [])).copyWith(
                state: wire.ChatState(
                  blocks: [],
                  units: [],
                  lands: [
                    landOf(
                      'S25',
                      'Projects and notes',
                      checking: at.add(const Duration(minutes: 9)),
                    ),
                  ],
                ),
              ),
            ),
          );
          await pumpEventQueue();

          expect(
            [
              for (final land
                  in changes.said
                      .whereType<ChatModelWhole>()
                      .last
                      .model
                      .state!
                      .lands)
                [for (final unit in land.units) unit.name].join(', '),
            ],
            ['S25'],
          );
        },
      );
    },
  );

  test("Given Round 2's state shown up to 20:02, "
      'when the window marks it seen as it opens, '
      'then the server is told Round 2 up to 20:02, opened.', () async {
    final api = FakeApi();

    await backendOver(api).seeState(
      const ChatId(80),
      DateTime.utc(2026, 11, 6, 20, 2),
      opened: true,
    );

    expect(api.calls.single, [
      'seenState',
      80,
      DateTime.utc(2026, 11, 6, 20, 2),
      true,
    ]);
  });

  test("Given Round 2's state open, "
      'when the window marks its newer version of 20:10 seen while it stays open, '
      'then the server is told Round 2 up to 20:10, not opened.', () async {
    final api = FakeApi();

    await backendOver(api).seeState(
      const ChatId(80),
      DateTime.utc(2026, 11, 6, 20, 10),
      opened: false,
    );

    expect(api.calls.single, [
      'seenState',
      80,
      DateTime.utc(2026, 11, 6, 20, 10),
      false,
    ]);
  });

  test("Given Round 2's state, "
      'when its panel opens, '
      'then the server is told Round 2 opened, which reads nothing.', () async {
    final api = FakeApi();

    await backendOver(api).openState(const ChatId(80));

    expect(api.calls.single, ['openedState', 80]);
  });

  test("Given Round 2's S24 at version 2, "
      'when you read it, '
      'then the server is told S24 read up to version 2.', () async {
    final api = FakeApi();

    await backendOver(api).readState(const ChatId(80), 's24', 2);

    expect(api.calls.single, ['readState', 80, 's24', 2]);
  });

  test("Given Round 2's state, "
      'when you close its panel at 18:40, '
      "then the server is told Round 2's panel closed at 18:40.", () async {
    final api = FakeApi();

    await backendOver(
      api,
    ).closeState(const ChatId(80), DateTime.utc(2026, 11, 6, 18, 40));

    expect(api.calls.single, [
      'closedState',
      80,
      DateTime.utc(2026, 11, 6, 18, 40),
    ]);
  });

  group("Given Round 2's S24,", () {
    late FakeApi api;

    setUp(() {
      api = FakeApi();
    });

    test('when you ask Why round 3? about it, '
        'then the server is asked it on s24.', () async {
      await backendOver(api).askState(const ChatId(80), 's24', 'Why round 3?');

      expect(api.calls.single, ['askState', 80, 's24', 'Why round 3?']);
    });

    test('when you ask Why round 3? about it, '
        'then the question the server keeps comes back.', () async {
      final entry = await backendOver(
        api,
      ).askState(const ChatId(80), 's24', 'Why round 3?');

      expect(
        (entry.kind, entry.text),
        (StateEntryKind.question, 'Why round 3?'),
      );
    });
  });

  test('Given S24 dropped, '
      'when you ask about it, '
      "then the question is refused in the server's words.", () async {
    final api = FakeApi()
      ..askRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 's24 was dropped: it takes no new question',
      );

    final refusal = backendOver(
      api,
    ).askState(const ChatId(80), 's24', 'Why round 3?');

    await expectLater(
      refusal,
      throwsA(
        isA<Refused>().having(
          (it) => it.reason,
          'reason',
          's24 was dropped: it takes no new question.',
        ),
      ),
    );
  });
}
