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
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/keys.dart' show findTip, pressKey;
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/named_files.dart' show wordsAt;
import '../support/opened_runs.dart';
import '../support/routines.dart' show headNamed, panelButton, textsIn;
import '../support/side_lines.dart' show dragMouse, panelLineOf;

// What a click on something that runs under an agent opens, on the desktop (A766;
// design page 150, `#open-sub`, `#open-cmd` and `#open-done`). The page's day is
// Friday 6 November 2026, and it's 15:01.

/// The line of `map`'s, and its row, by what it was started for.
const _map = 'Map the review pane as built';

/// The commands' line, and the oldest one's row.
const _commands = '8 commands running';
const _machines =
    'Tell me once the build machines take a run again, asking once an hour';

/// The [n]th line of a command that printed thousands.
String _said(int n) => 'line $n of what the machines answered';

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

  group(
    'Given Release desk open, its agent at rest with eight commands left running, the list of them open,',
    () {
      testWidgets(
        "when you click a command's row, "
        'then it shows since when it runs, its command, and what it printed so far.',
        (tester) async {
          final backend = OpenedRuns.withCommand(OpenedRuns.machines());
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);

          await clickRun(tester, find.text(_machines));

          expect(headNamed(_machines), findsOneWidget);
          expect(textsIn(tester, commandOpened), [
            'Running',
            'Since yesterday 11:01',
            'Its command',
            'python3 -I machines-watch.py',
            'What it printed',
            OpenedRuns.refused,
          ]);
        },
      );

      testWidgets('when you open a command that printed nothing yet, '
          'then it says Nothing printed yet.', (tester) async {
        final backend = OpenedRuns.withCommand(
          OpenedRuns.machines(printed: ''),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);

        await clickRun(tester, find.text(_machines));

        expect(textsIn(tester, commandOpened).last, 'Nothing printed yet');
      });

      testWidgets(
        'when you open a command whose output its agent gives at its end, '
        'then it says Shown once it ends.',
        (tester) async {
          final backend = OpenedRuns.withCommand(
            OpenedRuns.machines(printed: '', record: RunRecord.atItsEnd),
          );
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);

          await clickRun(tester, find.text(_machines));

          expect(textsIn(tester, commandOpened).last, 'Shown once it ends');
        },
      );

      testWidgets("when you open a command whose output Ruddr can't read, "
          'then it says so, naming its agent.', (tester) async {
        final backend = OpenedRuns.withGrok(HeldPage.desk(HeldPage.eight))
          ..tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: '', record: RunRecord.unread),
          );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);

        await clickRun(tester, find.text(_machines));

        expect(
          textsIn(tester, commandOpened).last,
          "Ruddr can't read what Grok's commands print yet",
        );
      });

      testWidgets('when a command opened ends at 15:01 with exit code 1, '
          'then it says so in red, and what it printed stays.', (tester) async {
        final backend = OpenedRuns.withCommand(OpenedRuns.machines());
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));

        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(
            end: RunEnd(RunEnding.failed, at: HeldPage.drawnAt, exitCode: 1),
          ),
        );
        await letHeld(tester);

        final texts = textsIn(tester, commandOpened);
        expect(texts.take(2), ['Failed, exit code 1', 'At 15:01']);
        expect(texts.last, OpenedRuns.refused);
        expect(
          inkOf(tester, find.text('Failed, exit code 1')),
          Palette.light.negative,
        );
      });

      testWidgets('when a command opened ended yesterday at 21:35, '
          'then it says Done, Yesterday 21:35.', (tester) async {
        final backend = OpenedRuns.withCommand(
          OpenedRuns.machines(
            end: RunEnd(RunEnding.done, at: HeldPage.dayBefore(21, 35)),
          ),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);

        await clickRun(tester, find.text(_machines));

        expect(textsIn(tester, commandOpened).take(2), [
          'Done',
          'Yesterday 21:35',
        ]);
      });
    },
  );

  group(
    'Given a command open that printed 200 lines, more than its view holds,',
    () {
      /// What it printed in [lines] lines.
      String printed(int lines) =>
          [for (var n = 1; n <= lines; n++) 'line $n'].join('\n');

      testWidgets('when it prints a line more, '
          "then its view stays at the output's foot.", (tester) async {
        final backend = OpenedRuns.withCommand(
          OpenedRuns.machines(printed: printed(200)),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));

        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(printed: printed(201)),
        );
        await letHeld(tester);

        expect(fromFoot(tester, commandOpened), closeTo(0, 1));
      });

      testWidgets('when you scroll up and it prints a line more, '
          'then what you read stays where it stands.', (tester) async {
        final backend = OpenedRuns.withCommand(
          OpenedRuns.machines(printed: printed(200)),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));
        await dragUp(tester, commandOpened, 300);
        final machines = find.descendant(
          of: commandOpened,
          matching: find.textContaining('line 160\n'),
        );
        final stood = tester.getRect(machines).top;

        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(printed: printed(201)),
        );
        await letHeld(tester);

        expect(fromFoot(tester, commandOpened), greaterThan(0));
        expect(tester.getRect(machines).top, closeTo(stood, 1));
      });

      testWidgets('when you scroll up, go back to the list and open it again, '
          'then the line you read stands at the top of its view.', (
        tester,
      ) async {
        final backend = OpenedRuns.withCommand(
          OpenedRuns.machines(printed: printed(200)),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));
        await dragUp(tester, commandOpened, 300);
        final read = lineRead(tester);
        await clickRun(tester, backTo('In the background'));

        await clickRun(tester, find.text(_machines));

        expect(lineRead(tester), read);
        expect(fromFoot(tester, commandOpened), greaterThan(0));
      });

      testWidgets(
        'when you leave it at its foot, it prints 20 lines more, and you open it again, '
        'then it opens at its foot.',
        (tester) async {
          final backend = OpenedRuns.withCommand(
            OpenedRuns.machines(printed: printed(200)),
          );
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await clickRun(tester, backTo('In the background'));
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(220)),
          );

          await clickRun(tester, find.text(_machines));

          expect(fromFoot(tester, commandOpened), closeTo(0, 1));
        },
      );
    },
  );

  group(
    'Given a command open that printed 2,000 lines, more than the server gives of it,',
    () {
      /// What it printed in [lines] lines, some 40 bytes each.
      String printed(int lines) =>
          [for (var n = 1; n <= lines; n++) _said(n)].join('\n');

      late FakeBackend backend;

      setUp(() {
        backend = OpenedRuns.withCommand(
          OpenedRuns.machines(printed: printed(2000)),
        );
      });

      testWidgets('when it prints 300 lines more, '
          'then its view shows the last of them, the oldest it had gone.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));
        final oldest = oldestPrinted(tester);

        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(printed: printed(2300)),
        );
        await letHeld(tester);

        expect(textsIn(tester, commandOpened).last, endsWith(_said(2300)));
        expect(fromFoot(tester, commandOpened), closeTo(0, 1));
        expect(oldest, isNot(oldestPrinted(tester)));
      });

      testWidgets('when you scroll up and it prints 300 lines more, '
          'then the words you read stand where they stood.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));
        await dragUp(tester, commandOpened, 300);
        final read = lineRead(tester);
        final stood = wordsAt(tester, read).top;

        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(printed: printed(2300)),
        );
        await letHeld(tester);

        expect(wordsAt(tester, read).top, closeTo(stood, 1));
        expect(textsIn(tester, commandOpened).last, endsWith(_said(2000)));
      });

      testWidgets(
        'when you scroll up, it prints 300 lines more and you press To the latest, '
        'then its view shows the last of them.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await dragUp(tester, commandOpened, 300);
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(2300)),
          );
          await letHeld(tester);

          await clickRun(tester, latestIn(commandOpened));
          await letHeld(tester);

          expect(textsIn(tester, commandOpened).last, endsWith(_said(2300)));
          expect(fromFoot(tester, commandOpened), closeTo(0, 1));
        },
      );

      testWidgets(
        'when you scroll up, go back to the list, it prints 300 lines more and you open it again, '
        'then the line you read stands at the top of its view.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await dragUp(tester, commandOpened, 300);
          final read = lineRead(tester);
          await clickRun(tester, backTo('In the background'));
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(2300)),
          );

          await clickRun(tester, find.text(_machines));

          expect(lineRead(tester), read);
        },
      );

      testWidgets(
        'when you scroll up, go back to the list, it prints 3,000 lines more and you open it again, '
        'then its oldest line stands at the top of its view.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await dragUp(tester, commandOpened, 300);
          await clickRun(tester, backTo('In the background'));
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(5000)),
          );

          await clickRun(tester, find.text(_machines));

          expect(lineRead(tester), oldestPrinted(tester));
          expect(fromFoot(tester, commandOpened), greaterThan(0));
        },
      );
    },
  );

  testWidgets(
    'Given a chat whose agent left a command running that nothing names, '
    'when you open it, '
    'then the head over it says so.',
    (tester) async {
      final backend = OpenedRuns.withCommand(
        CommandRun(BackgroundCommand(id: HeldPage.eight.commands.first.id)),
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.desk);
      await clickLine(tester, _commands);

      await clickRun(tester, find.text(_machines));

      expect(headNamed('A command with no name'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a command open that printed 60 lines, each wrapping over many, and you a way into one of them, '
    'when you go back to the list, make the panel wider and open the command again, '
    'then that line stands at the top of its view.',
    (tester) async {
      final backend = OpenedRuns.withCommand(
        OpenedRuns.machines(
          printed: [
            for (var n = 1; n <= 60; n++) 'line $n ${'answered ' * 60}',
          ].join('\n'),
        ),
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.desk);
      await clickLine(tester, _commands);
      await clickRun(tester, find.text(_machines));
      await dragUp(tester, commandOpened, 300);
      final read = lineRead(tester);
      final wide = tester.getSize(commandOpened).width;

      await clickRun(tester, backTo('In the background'));
      await dragMouse(tester, panelLineOf(tester), -80);
      await clickRun(tester, find.text(_machines));

      expect(tester.getSize(commandOpened).width, greaterThan(wide));
      expect(lineRead(tester), read);
    },
  );

  test("Given a desktop window on Review drawings, its subagent's run open, "
      'when the window that opens anew reads what it was started with, '
      'then its chat opens on that run again.', () {
    const panel = SidePanel(
      kind: PanelKind.background,
      background: BackgroundHeld(
        OpenedRuns.drawings,
        opened: [(id: 'map', command: false)],
      ),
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
