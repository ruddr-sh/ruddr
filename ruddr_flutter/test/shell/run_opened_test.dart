import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_opened.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart'
    show reopenArgs, startViewOf;
import 'package:ruddr_flutter/src/shell/run_now_line.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/trail.dart' show PlaceKind;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/chat_find.dart' show lookInChat, openChatFind;
import '../support/fixtures.dart' show ChatState;
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/keys.dart' show findTip, pressKey;
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/opened_runs.dart';
import '../support/routines.dart' show headNamed, panelButton, textsIn;
import '../support/side_lines.dart' show dragMouse, panelLineOf;

// What a click on a subagent that runs under an agent opens, on the desktop (A766;
// design page 150, `#open-sub` and `#open-done`). The page's day is
// Friday 6 November 2026, and it's 15:01.

/// The line of `map`'s, and its row, by what it was started for.
const _map = 'Map the review pane as built';

void main() {
  group(
    'Given Review drawings open, its agent at work with a subagent that has mapped part of the review pane for 15 seconds,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = OpenedRuns.atWork();
      });

      testWidgets(
        "when you click the subagent's line, "
        'then its run opens under what it was started for and its kind, with no room for its model.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

          await clickLine(tester, _map);

          expect(runHeadReads(tester), [_map, 'Explore']);
        },
      );

      testWidgets("when you click the subagent's line and Expand, "
          'then the head has its kind and its model whole.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);

        await clickRun(tester, panelButton('Expand'));

        expect(runHeadReads(tester), [_map, 'Explore · Haiku 5.5']);
      });

      testWidgets(
        "when you click the subagent's line and drag the panel narrower by less than its kind takes, "
        'then the head has what it was started for whole, and no piece of its kind.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);

          await dragMouse(tester, panelLineOf(tester), 30);
          await letHeld(tester);

          expect(runHeadReads(tester), [_map]);
        },
      );

      testWidgets(
        "when you click the subagent's line and drag the panel to its least, "
        'then the head has what it was started for alone, cut at its end.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);

          await dragMouse(tester, panelLineOf(tester), 200);
          await letHeld(tester);

          expect(runHeadReads(tester), ['$_map…']);
        },
      );

      testWidgets("when you click the subagent's line, "
          'then its run says what its agent asked of it, and what it wrote.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

        await clickLine(tester, _map);

        expect(inRun('From Review drawings'), findsOneWidget);
        expect(inRun('Map what the review'), findsOneWidget);
        expect(inRun(OpenedRuns.soFar), findsOneWidget);
      });

      testWidgets("when you click the subagent's line, "
          "then its run ends in what it's at now, its tokens and its time.", (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

        await clickLine(tester, _map);

        expect(runLineReads(tester), [
          'Reading review_pane.dart',
          '36.6k · 15 s',
        ]);
      });

      testWidgets("when you click the subagent's line, "
          'then its run has no box to write in, and no Stop.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

        await clickLine(tester, _map);

        expect(
          find.descendant(of: runOpened, matching: find.byType(Composer)),
          findsNothing,
        );
        expect(
          find.descendant(of: runOpened, matching: findTip('Stop')),
          findsNothing,
        );
      });

      testWidgets('when its run is open and it writes on, '
          'then what it wrote comes at the foot of its run.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);

        backend.sayInRun(OpenedRuns.drawings, 'map', [
          OpenedRuns.says('map-heads', 'Each head has a size of its own.'),
        ]);
        await letHeld(tester);

        expect(
          runStandsAt(tester, 'Each head has a size of its own.'),
          greaterThan(runStandsAt(tester, OpenedRuns.soFar)),
        );
      });

      testWidgets(
        'when its run is open and it ends at 15:01, '
        'then the last line says Done at 15:01, with its tokens and how long it took.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);

          backend.tellRun(
            OpenedRuns.drawings,
            OpenedRuns.ended(RunEnding.done),
          );
          await letHeld(tester);

          expect(runLineReads(tester), ['Done at 15:01', '58.2k · 2:10']);
        },
      );

      testWidgets(
        'when its run is open and it ends, and its agent writes to it again, '
        'then the last line says what it does now.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);
          backend.tellRun(
            OpenedRuns.drawings,
            OpenedRuns.ended(RunEnding.done),
          );
          await letHeld(tester);

          backend.tellRun(
            OpenedRuns.drawings,
            SubagentRun(
              HeldPage.map,
              at: (
                step: const StepWords('Reading review_rows.dart'),
                tokens: 58900,
              ),
            ),
          );
          await letHeld(tester);

          expect(runLineReads(tester).first, 'Reading review_rows.dart');
        },
      );

      testWidgets(
        'when its run is open and the server comes back after a drop, '
        'then what it wrote meanwhile stands in its run once.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);

          backend.reopenRun(
            OpenedRuns.drawings,
            'map',
            missed: [
              OpenedRuns.says('map-heads', 'Each head has a size of its own.'),
            ],
          );
          await letHeld(tester);

          expect(inRun('Each head has a size of its own.'), findsOneWidget);
          expect(inRun(OpenedRuns.soFar), findsOneWidget);
        },
      );

      testWidgets("when you click the subagent's line and then ‹, "
          'then the panel closes, back to the chat.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);

        await clickRun(tester, backTo('Review drawings'));

        expect(find.byType(SidePanelView), findsNothing);
      });

      testWidgets("when you click the subagent's line and press Escape, "
          'then the panel closes, back to the chat.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);

        await pressKey(tester, LogicalKeyboardKey.escape);
        await letHeld(tester);

        expect(find.byType(SidePanelView), findsNothing);
      });

      testWidgets('when its run is open and you close it, '
          'then the app watches it no longer.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);
        final watched =
            backend.watchingRuns[(chat: OpenedRuns.drawings, id: 'map')];

        await clickRun(tester, backTo('Review drawings'));

        expect(
          [
            watched,
            backend.watchingRuns[(chat: OpenedRuns.drawings, id: 'map')],
          ],
          [1, 0],
        );
      });
    },
  );

  group(
    'Given Review drawings open, its agent at work with two subagents and three commands beside it, and the list of them open,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            HeldPage.backend(
              HeldPage.drawings(
                BackgroundRuns([
                  HeldPage.map,
                  HeldPage.styles,
                  ...HeldPage.three,
                ]),
              ),
              subagentsAt: HeldPage.twoAt,
            )..tellRun(
              OpenedRuns.drawings,
              OpenedRuns.running,
              items: OpenedRuns.itemsSoFar,
            );
      });

      testWidgets("when you click a subagent's row and then ‹, "
          'then the run gives way to the list.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, '3 commands running');

        await clickRun(
          tester,
          find.descendant(
            of: heldPanel,
            matching: find.text('Reading review_pane.dart'),
          ),
        );
        final opened = runOpened.evaluate().length;
        await clickRun(tester, backTo('In the background'));

        expect(
          [opened, runOpened.evaluate().length, heldPanel.evaluate().length],
          [1, 0, 1],
        );
      });

      testWidgets(
        "when you click a subagent's row, "
        'then its run fades in as the list fades out, within the motion limit.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, '3 commands running');

          await tester.tap(
            find.descendant(
              of: heldPanel,
              matching: find.text('Reading review_pane.dart'),
            ),
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = [
            runOpened.evaluate().length,
            heldPanel.evaluate().length,
          ];
          await tester.pump(motionLimit);
          await tester.pump();

          expect(midway, [1, 1]);
          expect(
            [runOpened.evaluate().length, heldPanel.evaluate().length],
            [1, 0],
          );
        },
      );

      testWidgets(
        "when you click a subagent's row and all that runs beside the chat's turn ends, "
        'then the run stays open.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, '3 commands running');
          await clickRun(
            tester,
            find.descendant(
              of: heldPanel,
              matching: find.text('Reading review_pane.dart'),
            ),
          );

          await changeChat(
            tester,
            backend,
            OpenedRuns.drawings,
            (chat) => chat.copyWith(background: BackgroundRuns.none),
          );
          await letHeld(tester);

          expect(runOpened, findsOneWidget);
          expect(backTo('Review drawings'), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given a subagent's run open in which it started one of its own, Read the pane's rows,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            OpenedRuns.atWork(
              items: [
                OpenedRuns.asked,
                ToolCall(
                  id: 'map-starts',
                  at: HeldPage.at(15, 0),
                  name: 'Agent',
                  kind: ToolKind.agent,
                  summary: "Read the pane's rows",
                  starts: const CallRun('rows', type: 'Explore'),
                ),
                OpenedRuns.says('map-says', OpenedRuns.soFar),
              ],
            )..tellRun(
              OpenedRuns.drawings,
              SubagentRun(
                HeldPage.subagent('rows', "Read the pane's rows", seconds: 5),
              ),
              items: [OpenedRuns.says('rows-says', 'It has two rows.')],
            );
      });

      testWidgets('when you click that call, '
          'then the run of the one it started opens in its place.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);

        await clickRun(tester, inRun("Read the pane's rows"));

        expect(headNamed("Read the pane's rows"), findsOneWidget);
        expect(inRun('It has two rows.'), findsOneWidget);
      });

      testWidgets('when you click that call and then ‹, '
          'then the run it was started in shows again.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);
        await clickRun(tester, inRun("Read the pane's rows"));

        await clickRun(tester, backTo(_map));

        expect(headNamed(_map), findsOneWidget);
        expect(inRun(OpenedRuns.soFar), findsOneWidget);
      });
    },
  );

  group(
    'Given Review drawings open, its agent at work with a subagent that has written 80 messages,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = OpenedRuns.atWork(items: OpenedRuns.long(80));
      });

      testWidgets('when you go back to the chat and open the run again, '
          'then it opens where you were reading.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);
        await dragUp(tester, runOpened, 900);
        final reads = partInView(tester);
        final stood = runStandsAt(tester, reads);
        await clickRun(tester, backTo('Review drawings'));

        await clickLine(tester, _map);

        expect(inRun('Part 80 of the pane').hitTestable(), findsNothing);
        expect(runStandsAt(tester, reads), closeTo(stood, 1));
      });

      testWidgets('when you scroll up in its run and it writes on, '
          'then what you read stays where it stands.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);
        await dragUp(tester, runOpened, 900);
        final reads = textsIn(
          tester,
          runOpened,
        ).firstWhere((text) => text.startsWith('Part '));
        final stood = runStandsAt(tester, reads);

        backend.sayInRun(OpenedRuns.drawings, 'map', [
          OpenedRuns.says('part-81', 'Part 81 of the pane is read.'),
        ]);
        await letHeld(tester);

        expect(runStandsAt(tester, reads), closeTo(stood, 1));
      });
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with a subagent that failed at 15:01 as the model took no more words, '
    "when you click the subagent's line, "
    'then the last line of its run says so in red, with why.',
    (tester) async {
      final backend = OpenedRuns.atWork(
        run: OpenedRuns.ended(
          RunEnding.failed,
          why: 'the model took no more words',
        ),
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

      await clickLine(tester, _map);

      const said = 'Failed at 15:01 · the model took no more words';
      expect(runLineReads(tester), [said, '58.2k · 2:10']);
      expect(
        inkOf(
          tester,
          find.descendant(
            of: find.byType(RunNowLine),
            matching: find.text(said),
          ),
        ),
        Palette.light.negative,
      );
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with a subagent that it stopped at 15:01, '
    "when you click the subagent's line, "
    'then the last line of its run says Stopped at 15:01.',
    (tester) async {
      final backend = OpenedRuns.atWork(
        run: OpenedRuns.ended(RunEnding.stopped),
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

      await clickLine(tester, _map);

      expect(runLineReads(tester).first, 'Stopped at 15:01');
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with a subagent that a restart cut at 15:01, '
    "when you click the subagent's line, "
    'then the last line of its run says Cut by a restart at 15:01.',
    (tester) async {
      final backend = OpenedRuns.atWork(
        run: OpenedRuns.ended(RunEnding.restart),
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

      await clickLine(tester, _map);

      expect(runLineReads(tester).first, 'Cut by a restart at 15:01');
    },
  );

  testWidgets(
    "Given Review drawings open, its agent at work with a subagent that is done, when isn't told, "
    "when you click the subagent's line, "
    'then the last line of its run says Done alone, with its tokens.',
    (tester) async {
      final backend = OpenedRuns.atWork(
        run: SubagentRun(
          HeldPage.map,
          at: (step: null, tokens: 58200),
          end: const RunEnd(RunEnding.done),
        ),
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

      await clickLine(tester, _map);

      expect(runLineReads(tester), ['Done', '58.2k']);
    },
  );

  group("Given a subagent whose agent doesn't tell all of its run,", () {
    testWidgets(
      "when a Codex's is opened, "
      'then its run says that Codex encrypts what it asks, over what it wrote.',
      (tester) async {
        final backend =
            HeldPage.backend(
              HeldPage.drawings(
                BackgroundRuns([HeldPage.map]),
              ).copyWith(kind: AgentKind.codex),
            )..tellRun(
              OpenedRuns.drawings,
              OpenedRuns.running,
              items: [
                FromAgent(
                  id: 'map-asked',
                  at: HeldPage.at(15, 0),
                  text: '',
                  terminal: 't42',
                  name: 'Review drawings',
                  chat: OpenedRuns.drawings,
                  encrypted: true,
                ),
                OpenedRuns.says('map-says', OpenedRuns.soFar),
              ],
            );
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

        await clickLine(tester, _map);

        expect(inRun('Codex encrypts what it asks a subagent'), findsOneWidget);
        expect(inRun(OpenedRuns.soFar), findsOneWidget);
      },
    );

    testWidgets(
      "when a Grok's is opened, "
      "then its run says that Ruddr can't read it yet, under what it was asked.",
      (tester) async {
        final backend =
            OpenedRuns.withGrok(
              HeldPage.drawings(BackgroundRuns([HeldPage.map])),
            )..tellRun(
              OpenedRuns.drawings,
              SubagentRun(HeldPage.map, record: RunRecord.unread),
              items: [OpenedRuns.asked],
            );
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

        await clickLine(tester, _map);

        const said = "Ruddr can't read a Grok subagent's run yet";
        expect(
          runStandsAt(tester, said),
          greaterThan(runStandsAt(tester, 'From Review drawings')),
        );
      },
    );

    testWidgets("when one whose file is gone is opened, "
        "then its run says that it isn't kept any more, and reads nothing.", (
      tester,
    ) async {
      final backend = OpenedRuns.atWork(
        run: SubagentRun(
          HeldPage.map,
          end: const RunEnd(RunEnding.done),
          record: RunRecord.gone,
        ),
        items: const [],
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

      await clickLine(tester, _map);

      expect(inRun("Its run isn't kept any more"), findsOneWidget);
      expect(find.text('Reading the history'), findsNothing);
    });
  });

  group(
    "Given Review drawings open, its agent's run with the call of a subagent that ended after 2 minutes 10,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            HeldPage.backend(
              HeldPage.drawings(BackgroundRuns.none),
              items: OpenedRuns.thread([OpenedRuns.started.first]),
            )..tellRun(
              OpenedRuns.drawings,
              OpenedRuns.ended(RunEnding.done),
              items: OpenedRuns.itemsAtLast,
            );
      });

      testWidgets(
        'when its thread shows, '
        "then the call's line has its kind, its task, its tokens and its time.",
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

          expect(find.text('Explore'), findsOneWidget);
          expect(find.text(_map), findsOneWidget);
          expect(find.text('58.2k · 2:10'), findsOneWidget);
        },
      );

      testWidgets("when you click the call's line, "
          'then its run opens, whole, ending in Done at 15:01.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

        await clickRun(tester, find.text(_map));

        expect(inRun(OpenedRuns.atLast), findsOneWidget);
        expect(runLineReads(tester).first, 'Done at 15:01');
      });
    },
  );

  group(
    'Given Review drawings open, its agent past the call of a subagent that it went on without,',
    () {
      const ended = {
        'c-1': CallRun(
          'map',
          end: RunEnd(RunEnding.done),
          tokens: 58200,
          took: Duration(minutes: 2, seconds: 10),
        ),
      };
      final used = find.text('58.2k · 2:10');

      late FakeBackend backend;

      setUp(() {
        backend = HeldPage.backend(
          HeldPage.drawings(BackgroundRuns.none),
          items: OpenedRuns.thread([OpenedRuns.wentOnWithout(callId: 'c-1')]),
        );
      });

      testWidgets('when that subagent ends, '
          "then the call's line has its tokens and its time.", (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        final before = used.evaluate().length;

        backend.tellSubagents(OpenedRuns.drawings, const {}, ended: ended);
        await letHeld(tester);

        expect(before, 0);
        expect(used, findsOneWidget);
      });

      testWidgets(
        'when that subagent ends, and what the server tells next has it no more, '
        "then the call's line keeps its tokens and its time.",
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          backend.tellSubagents(OpenedRuns.drawings, const {}, ended: ended);
          await letHeld(tester);

          backend.tellSubagents(OpenedRuns.drawings, const {});
          await letHeld(tester);

          expect(used, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given Review drawings open, its agent's run with the call of a subagent that failed as its account ran out, "
    'when its thread shows, '
    "then the call's line says so in red, with its tokens and its time.",
    (tester) async {
      final backend = HeldPage.backend(
        HeldPage.drawings(BackgroundRuns.none),
        items: OpenedRuns.thread([OpenedRuns.failed('its account ran out')]),
      );

      await startOnHeld(tester, backend, chat: OpenedRuns.drawings);

      final why = find.text('Failed · its account ran out');
      expect(inkOf(tester, why), Palette.light.negative);
      expect(find.text('41.9k · 1:32'), findsOneWidget);
    },
  );

  group(
    'Given a run of 80 messages open in the panel, Part 5 of it further up than what the app holds,',
    () {
      late FakeBackend backend;
      late List<ThreadItem> items;

      setUp(() {
        items = OpenedRuns.long(80);
        backend = OpenedRuns.atWork(items: items);
      });

      /// What the run's Find finds of [parts], the newest first.
      ChatFound finds(List<int> parts) => ChatFound(
        done: true,
        items: [
          for (final part in parts)
            FoundItem(
              itemId: 'part-$part',
              kind: FoundKind.agent,
              at: items[part].at,
              text: 'Part $part of the pane is read.',
            ),
        ],
      );

      testWidgets(
        "when you click in it and press Ctrl+F, "
        "then the run's Find takes its name's place, and the chat's stays closed.",
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);

          await lookInRun(tester, 'Part 5');

          expect(runFindWords, findsOneWidget);
          expect(headNamed(_map), findsNothing);
          expect(backend.chatFinds.single.run, 'map');
        },
      );

      testWidgets('when its Find finds Part 5 alone, '
          'then the run reads back to it, lit, and the field says 1 of 1.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);
        final heldBefore = inRun('Part 5 of').evaluate().length;
        await lookInRun(tester, 'Part 5');

        backend.chatFinds.single.finds(finds([5]));
        await letHeld(tester);
        await letHeld(tester);

        expect(heldBefore, 0);
        expect(foundInRun(tester, 'Part 5 of'), isTrue);
        expect(headNamed('1 of 1'), findsOneWidget);
      });

      testWidgets(
        "when Search's Find takes its Find's place as that looks for Part 5, Review drawings is opened again, and Part 5 is found, "
        'then the run reads back to it, lit, and the field says 1 of 1.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);
          await lookInRun(tester, 'Part 5');
          final first = backend.chatFinds.single;
          await showChat(tester, ChatState.search.id);
          await openChatFind(tester);
          await lookInChat(tester, 'ranking');
          first.ends();
          await tester.pump();

          await showChat(tester, OpenedRuns.drawings);
          backend.chatFinds.last.finds(finds([5]));
          await letHeld(tester);
          await letHeld(tester);

          expect(foundInRun(tester, 'Part 5 of'), isTrue);
          expect(headNamed('1 of 1'), findsOneWidget);
        },
      );

      testWidgets(
        'when its Find finds Part 78 and Part 75 and you press Enter, '
        'then it goes from the newest to the next, the keys still in its field.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);
          await lookInRun(tester, 'Part 7');
          backend.chatFinds.single.finds(finds([78, 75]));
          await letHeld(tester);
          final newest = headNamed('1 of 2').evaluate().length;

          await pressKey(tester, LogicalKeyboardKey.enter);
          await letHeld(tester);

          expect(newest, 1);
          expect(headNamed('2 of 2'), findsOneWidget);
          expect(foundInRun(tester, 'Part 75 of'), isTrue);
          expect(runFindHasKeys(tester), isTrue);
        },
      );

      testWidgets(
        'when its Find is on Part 75, the second it found, and you press Shift+Enter, '
        'then it goes back to Part 78, the keys still in its field.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
          await clickLine(tester, _map);
          await lookInRun(tester, 'Part 7');
          backend.chatFinds.single.finds(finds([78, 75]));
          await letHeld(tester);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letHeld(tester);
          final second = headNamed('2 of 2').evaluate().length;

          await pressKey(tester, LogicalKeyboardKey.enter, shift: true);
          await letHeld(tester);

          expect(second, 1);
          expect(headNamed('1 of 2'), findsOneWidget);
          expect(foundInRun(tester, 'Part 78 of'), isTrue);
          expect(runFindHasKeys(tester), isTrue);
        },
      );

      testWidgets('when its Find took you up to Part 40 and you press Escape, '
          'then the Find closes over the open run, back at its foot.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);
        await lookInRun(tester, 'Part 40');
        backend.chatFinds.single.finds(finds([40]));
        await letHeld(tester);
        final went = fromFoot(tester, runOpened);

        await pressKey(tester, LogicalKeyboardKey.escape);
        await letHeld(tester);

        expect(went, greaterThan(0));
        expect(headNamed(_map), findsOneWidget);
        expect(fromFoot(tester, runOpened), closeTo(0, 1));
      });
    },
  );

  test("Given a desktop window on Review drawings, its subagent's run open, "
      'when the window that opens anew reads what it was started with, '
      'then its chat opens on that run again.', () {
    const panel = SidePanel(
      kind: PanelKind.background,
      background: BackgroundHeld(OpenedRuns.drawings, opened: ['map']),
    );

    final reopened = startViewOf(
      reopenArgs(chat: OpenedRuns.drawings, panel: panel),
    );

    expect(reopened.panels[OpenedRuns.drawings as Object?]?.runShown, (
      PlaceKind.subagent,
      (chat: OpenedRuns.drawings, id: 'map'),
    ));
  });
}
