import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Scrollable, ScrollableState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_opened.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show StepWaits;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/reopen.dart'
    show reopenArgs, startViewOf;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/key_stops.dart' show pressOn, tabTo;
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/named_files.dart' show wordsAt;
import '../support/opened_runs.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/routines.dart' show headNamed, textsIn;
import '../support/side_lines.dart' show dragMouse, panelLineOf;

// A command that runs under an agent, unfolded in the list of what runs there, on
// the desktop (A810; chat.md, *What runs under its agent*, 4). The day is Friday 6
// November 2026, and it's 15:01.

/// The commands' line, the oldest one's row and its words, and the newest's.
const _commands = '8 commands running';
const _machines =
    'Tell me once the build machines take a run again, asking once an hour';
const _drive = 'Tell me if drive C: falls under 30 GB';
const _memory = 'Tell me if the PC runs short of memory';

/// The [n]th line of a command that printed thousands.
String _said(int n) => 'line $n of what the machines answered';

/// What a command printed in [lines] lines.
String _lines(int lines) =>
    [for (var n = 1; n <= lines; n++) 'line $n'].join('\n');

/// What a window from before A810 kept, on the oldest command's own page.
final _onItsPage = [
  ...reopenArgs(
    chat: OpenedRuns.desk,
    panel: const SidePanel(
      kind: PanelKind.background,
      background: BackgroundHeld(OpenedRuns.desk),
    ),
  ),
  '--background-command=machines',
];

/// Which of the commands [ids] stand unfolded in the list.
List<String> _unfolded(List<String> ids) => [
  for (final id in ids)
    if (find
        .descendant(of: commandRow(id), matching: commandOpened)
        .evaluate()
        .isNotEmpty)
      id,
];

/// Tells the window that [runs] is all Release desk's agent runs now.
Future<void> _runsNow(
  WidgetTester tester,
  FakeBackend backend,
  List<BackgroundCommand> runs,
) async {
  await changeChat(
    tester,
    backend,
    OpenedRuns.desk,
    (chat) => chat.copyWith(background: BackgroundRuns(runs)),
  );
  await letHeld(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Release desk open, its agent at rest with eight commands left running, the list of them open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = OpenedRuns.withCommand(OpenedRuns.machines()));

      testWidgets(
        "when you click a command's row, "
        'then it unfolds there: itself, and what it printed so far under it (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);

          await clickRun(tester, find.text(_machines));

          expect(headNamed('In the background'), findsOneWidget);
          expect(textsIn(tester, commandRow('machines')), [
            _machines,
            'Since yesterday 11:01',
            'python3 -I machines-watch.py',
            OpenedRuns.refused,
          ]);
        },
      );

      testWidgets(
        "when you click a command's row with others under it, "
        'then it stays where it is, and those under it stand clear of what it shows (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          final stood = tester.getTopLeft(find.text(_memory));

          await clickRun(tester, find.text(_memory));

          expect(tester.getTopLeft(find.text(_memory)), stood);
          expect(
            tester.getRect(commandRow('week')).top,
            greaterThanOrEqualTo(tester.getRect(commandOpened).bottom),
          );
        },
      );

      testWidgets(
        "when you click a command's row, "
        'then what it shows opens within the motion limit, the row still under the pointer (A810; motion.md, *Lists*).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          double under() => tester.getRect(commandRow('week')).top;
          final row = tester.getTopLeft(find.text(_memory));
          final folded = under();

          await tester.tap(find.text(_memory));
          // It unfolds from the frame that has what it printed.
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);
          final midway = (
            under: under(),
            row: tester.getTopLeft(find.text(_memory)),
          );
          await tester.pump(motionLimit);
          await tester.pump();

          expect(midway.row, row);
          expect(midway.under, greaterThan(folded));
          expect(midway.under, lessThan(under()));
        },
      );

      testWidgets(
        "when you click a command's row, and click it again, "
        'then it folds, and the rows under it stand where they stood (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          final stood = tester.getRect(commandRow('week'));

          await clickRun(tester, find.text(_memory));
          await clickRun(tester, find.text(_memory));

          expect(commandOpened, findsNothing);
          expect(tester.getRect(commandRow('week')), stood);
        },
      );

      testWidgets("when you click two commands' rows, "
          'then both stand unfolded (A810).', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);

        await clickRun(tester, find.text(_drive));
        await clickRun(tester, find.text(_memory));

        expect(
          [
            for (final id in ['drive', 'memory', 'week'])
              find
                  .descendant(of: commandRow(id), matching: commandOpened)
                  .evaluate()
                  .length,
          ],
          [1, 1, 0],
        );
      });

      testWidgets(
        'when thirteen more come, and you unfold the first row, scroll to the last, unfold it and fold it, '
        'then the last stays where it stood, the first unfolded out of sight (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await _runsNow(tester, backend, OpenedRuns.oldestAndTwenty);
          await dragUp(tester, heldPanel, 3000);
          await clickRun(tester, find.text('Watch the tide at berth 20'));
          await dragUp(tester, heldPanel, -3000);
          final last = find.text(_machines);
          await clickRun(tester, last);
          final stood = tester.getRect(last).top;

          await clickRun(tester, last);

          expect(tester.getRect(last).top, closeTo(stood, .5));
          expect(_unfolded(['newer-20', 'machines']), ['newer-20']);
        },
      );

      testWidgets('when you click the row of a command whose words are cut, '
          'then they stand whole (A810).', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        bool cut() => tester
            .renderObject<RenderParagraph>(find.text(_machines))
            .didExceedMaxLines;
        final before = cut();

        await clickRun(tester, find.text(_machines));

        expect((before, cut()), (true, false));
      });

      testWidgets(
        "when the keyboard is on a command's row and you press Enter twice, "
        'then it unfolds and folds, the row keeping the keys (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await tabTo(tester, commandRow('memory'));

          await pressOn(tester, LogicalKeyboardKey.enter);
          await letHeld(tester);
          final unfolded = commandOpened.evaluate().length;
          await pressOn(tester, LogicalKeyboardKey.enter);
          await letHeld(tester);

          expect((unfolded, commandOpened.evaluate().length), (1, 0));
        },
      );

      testWidgets(
        "when a screen reader comes on a command's row, folded and then unfolded, "
        'then it hears which it is (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          Tristate heard() => tester
              .getSemantics(find.text(_machines))
              .flagsCollection
              .isExpanded;
          final folded = heard();

          await clickRun(tester, find.text(_machines));

          expect((folded, heard()), (Tristate.isFalse, Tristate.isTrue));
        },
      );

      testWidgets(
        'when a screen reader reads a command unfolded, '
        'then it hears Its command and What it printed as the names of the two (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);

          await clickRun(tester, find.text(_machines));

          expect(
            [
              for (final name in ['Its command', 'What it printed'])
                find.bySemanticsLabel(RegExp('^$name')).evaluate().length,
            ],
            [1, 1],
          );
        },
      );

      testWidgets(
        "when you click a command's row and the server hasn't told it in half a second, "
        'then it unfolds, saying it reads it, until it comes (A810).',
        (tester) async {
          final told = Completer<void>();
          backend.commandRunWaits = told.future;
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);

          await clickRun(tester, find.text(_machines));
          await tester.pump(onItsWayAfter);
          await letHeld(tester);
          final waiting = textsIn(tester, commandOpened).join(' ');
          told.complete();
          await letHeld(tester);

          expect(waiting, contains('Reading the command'));
          expect(textsIn(tester, commandOpened).last, OpenedRuns.refused);
        },
      );

      testWidgets(
        "when you click a command's row and the server can't read it, "
        "then it unfolds, saying Couldn't read the command (A810).",
        (tester) async {
          backend.commandRunWaits = Future.error(
            const Refused('the file is locked'),
          )..ignore();
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);

          await clickRun(tester, find.text(_machines));

          expect(
            textsIn(tester, commandOpened).join(' '),
            contains("Couldn't read the command"),
          );
        },
      );

      testWidgets('when you unfold a command that printed nothing yet, '
          'then it says Nothing printed yet.', (tester) async {
        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(printed: ''),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);

        await clickRun(tester, find.text(_machines));

        expect(textsIn(tester, commandOpened).last, 'Nothing printed yet');
      });

      testWidgets(
        'when you unfold a command whose output its agent gives at its end, '
        'then it says Shown once it ends.',
        (tester) async {
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: '', record: RunRecord.atItsEnd),
          );
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);

          await clickRun(tester, find.text(_machines));

          expect(textsIn(tester, commandOpened).last, 'Shown once it ends');
        },
      );

      testWidgets('when a command unfolded ends at 15:01 with exit code 1, '
          'then its row says so in red, and what it printed stays (A810).', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));

        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(
            end: RunEnd(RunEnding.failed, at: HeldPage.drawnAt, exitCode: 1),
          ),
        );
        await _runsNow(tester, backend, [...HeldPage.eight.commands.skip(1)]);

        expect(textsIn(tester, commandRow('machines')), [
          _machines,
          'Failed, exit code 1',
          ' · at 15:01',
          'python3 -I machines-watch.py',
          OpenedRuns.refused,
        ]);
        expect(
          inkOf(tester, find.text('Failed, exit code 1')),
          Palette.light.negative,
        );
      });

      testWidgets(
        "when a command unfolded prints its end, and you fold it before the chat's list lets it go, "
        'then it stays at its place, saying how it ended (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));

          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(
              end: RunEnd(RunEnding.done, at: HeldPage.drawnAt),
            ),
          );
          await letHeld(tester);
          await clickRun(tester, find.text(_machines));
          await _runsNow(tester, backend, [...HeldPage.eight.commands.skip(1)]);

          expect(commandOpened, findsNothing);
          expect(textsIn(tester, commandRow('machines')), [
            _machines,
            'Done',
            ' · at 15:01',
          ]);
        },
      );

      testWidgets('when a command unfolded ended yesterday at 21:35, '
          'then its row says Done, yesterday 21:35 (A810).', (tester) async {
        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(
            end: RunEnd(RunEnding.done, at: HeldPage.dayBefore(21, 35)),
          ),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);

        await clickRun(tester, find.text(_machines));

        expect(textsIn(tester, commandRow('machines')).skip(1).take(2), [
          'Done',
          ' · yesterday 21:35',
        ]);
      });

      testWidgets(
        'when a command between two others ends unfolded, and you fold it, '
        'then it stays where it stood in the list (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_memory));

          await _runsNow(tester, backend, [
            for (final command in HeldPage.eight.commands)
              if (command.id != 'memory') command,
          ]);
          await clickRun(tester, find.text(_memory));

          expect(commandOpened, findsNothing);
          expect(
            textsIn(
              tester,
              heldPanel,
            ).where((text) => !text.startsWith('Since')).take(4),
            [
              'Commands',
              _drive,
              _memory,
              "Tell me once a week's limit reaches 70%",
            ],
          );
        },
      );

      testWidgets(
        'when a command ends unfolded, and you close the list and open it again, '
        'then it holds the seven that run (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await _runsNow(tester, backend, [...HeldPage.eight.commands.skip(1)]);

          await clickLine(tester, '7 commands running');
          await clickLine(tester, '7 commands running');

          expect(commandRow('disk'), findsOneWidget);
          expect(commandRow('machines'), findsNothing);
        },
      );

      testWidgets('when all of them end, one of them unfolded, '
          'then the list stays with that one until you close it (A810).', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));

        await _runsNow(tester, backend, const []);

        expect(textsIn(tester, heldPanel).take(2), ['Commands', _machines]);
        expect(commandRow('disk'), findsNothing);
      });

      testWidgets('when a command folded ends, '
          'then it leaves the list, one unfolded staying so (A810).', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));

        await _runsNow(tester, backend, [
          for (final command in HeldPage.eight.commands)
            if (command.id != 'memory') command,
        ]);

        expect(commandRow('memory'), findsNothing);
        expect(commandOpened, findsOneWidget);
      });

      testWidgets('when seven of them report back, none unfolded, '
          'then the one left stays folded (A810).', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);

        await _runsNow(tester, backend, [HeldPage.eight.commands.first]);

        expect(commandRow('machines'), findsOneWidget);
        expect(commandOpened, findsNothing);
      });
    },
  );

  testWidgets(
    'Given Release desk open with eight commands left running in a window too short for them all, their list scrolled to its foot, '
    'when you click the last row, '
    'then what it shows comes into sight, the row in sight over it (A810; motion.md, *A chat\'s Threads*).',
    (tester) async {
      final backend = OpenedRuns.withCommand(OpenedRuns.machines());
      await startOnHeld(tester, backend, chat: OpenedRuns.desk);
      tester.view.physicalSize = Size(
        tester.view.physicalSize.width,
        tester.view.physicalSize.height * .62,
      );
      await letHeld(tester);
      await clickLine(tester, _commands);
      await tester.ensureVisible(find.text(_machines));
      await letHeld(tester);

      await clickRun(tester, find.text(_machines));

      final panel = tester.getRect(heldPanel);
      final row = tester.getRect(find.text(_machines));
      final shown = tester.getRect(commandOpened);
      expect(row.top, greaterThanOrEqualTo(panel.top));
      expect(shown.bottom, lessThanOrEqualTo(panel.bottom));
    },
  );

  group(
    'Given Release desk open, its agent at work on a poll of one of the two commands it left running, its foot naming the other,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HeldPage.backend(
          HeldPage.deskAtWork(
            BackgroundRuns([
              HeldPage.eight.commands.first,
              HeldPage.driveWatch,
            ]),
          ).copyWith(
            step: StepWaits(_drive, code: false, run: HeldPage.driveWatch.id),
          ),
        )..tellCommandRun(OpenedRuns.desk, OpenedRuns.machines());
      });

      testWidgets('when you click the line of the other, '
          'then the list opens on both, that one alone unfolded (A810).', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);

        await clickLine(tester, _machines);

        expect(_unfolded(['drive', 'machines']), ['machines']);
      });

      testWidgets(
        'when you click the line of the other, fold it, show another door and click the line again, '
        'then it stands unfolded again (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _machines);
          await clickRun(
            tester,
            find.descendant(of: heldPanel, matching: find.text(_machines)),
          );
          containerOf(tester)
              .read(sidePanelProvider.notifier)
              .door(OpenedRuns.desk, PanelKind.threads);
          await letHeld(tester);

          await clickLine(tester, _machines);

          expect(_unfolded(['drive', 'machines']), ['machines']);
        },
      );
    },
  );

  testWidgets(
    'Given a window from before A810 closed on a command on its own page, twenty newer ones running, '
    'when a window opens anew with what it kept, '
    'then the list shows that command unfolded, its row and what it printed in sight (A810).',
    (tester) async {
      final backend = HeldPage.backend(
        HeldPage.desk(BackgroundRuns(OpenedRuns.oldestAndTwenty)),
      )..tellCommandRun(OpenedRuns.desk, OpenedRuns.machines());

      await startOnHeld(
        tester,
        backend,
        chat: OpenedRuns.desk,
        args: _onItsPage,
      );
      await letHeld(tester);

      final panel = tester.getRect(heldPanel);
      expect(commandOpened, findsOneWidget);
      expect(
        tester
            .getRect(
              find.descendant(of: heldPanel, matching: find.text(_machines)),
            )
            .top,
        greaterThanOrEqualTo(panel.top),
      );
      expect(
        tester.getRect(commandOpened).bottom,
        lessThanOrEqualTo(panel.bottom),
      );
    },
  );

  group(
    'Given Release desk open, its agent at rest with one command left running, which its foot names,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HeldPage.backend(
          HeldPage.desk(BackgroundRuns([HeldPage.eight.commands.first])),
        )..tellCommandRun(OpenedRuns.desk, OpenedRuns.machines());
      });

      testWidgets('when you click its line, '
          'then the list opens with it unfolded (A810).', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);

        await clickLine(tester, _machines);

        expect(textsIn(tester, heldPanel), [
          'Commands',
          _machines,
          'Since yesterday 11:01',
          'python3 -I machines-watch.py',
          OpenedRuns.refused,
        ]);
      });

      testWidgets(
        'when you click its line, and its agent leaves another running, '
        'then it stays unfolded, the other folded over it (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _machines);

          await _runsNow(tester, backend, [
            HeldPage.eight.commands.first,
            HeldPage.driveWatch,
          ]);

          expect(textsIn(tester, heldPanel).take(4), [
            'Commands',
            _drive,
            'Since 12:26',
            _machines,
          ]);
          expect(commandOpened, findsOneWidget);
        },
      );

      testWidgets(
        'when you click its line, twenty newer ones come over it, and you scroll up to one, unfold it and fold it, '
        'then that one stays where it stood (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _machines);
          await _runsNow(tester, backend, OpenedRuns.oldestAndTwenty);
          await dragUp(tester, heldPanel, 3000);
          final newer = find.text('Watch the tide at berth 16');
          await clickRun(tester, newer);
          final stood = tester.getRect(newer).top;

          await clickRun(tester, newer);

          expect(tester.getRect(newer).top, closeTo(stood, .5));
        },
      );

      testWidgets(
        'when you click its line, fold it, and its agent leaves another running and ends that, '
        'then it stays folded (A810).',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _machines);
          await clickRun(
            tester,
            find.descendant(of: heldPanel, matching: find.text(_machines)),
          );

          await _runsNow(tester, backend, [
            HeldPage.eight.commands.first,
            HeldPage.driveWatch,
          ]);
          await _runsNow(tester, backend, [HeldPage.eight.commands.first]);

          expect(commandRow('machines'), findsOneWidget);
          expect(commandOpened, findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given a Grok's chat with a command unfolded whose output Ruddr can't read, "
    'when the list shows it, '
    'then it says so, naming its agent.',
    (tester) async {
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
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with a subagent and three commands beside it, the list of them open and a command unfolded, '
    "when you open the subagent's run and go back to the list, "
    'then the command stands unfolded as it did (A810).',
    (tester) async {
      final backend =
          HeldPage.backend(
            HeldPage.drawings(
              BackgroundRuns([HeldPage.map, ...HeldPage.three]),
            ),
            subagentsAt: HeldPage.twoAt,
          )..tellRun(
            OpenedRuns.drawings,
            OpenedRuns.running,
            items: OpenedRuns.itemsSoFar,
          );
      await startOnHeld(tester, backend, chat: OpenedRuns.drawings);
      await clickLine(tester, '3 commands running');
      final command = HeldPage.three.first;
      await clickRun(
        tester,
        find.descendant(
          of: commandRow(command.id),
          matching: find.text(command.words!),
        ),
      );
      await clickRun(
        tester,
        find.descendant(
          of: heldPanel,
          matching: find.text('Reading review_pane.dart'),
        ),
      );

      await clickRun(tester, backTo('In the background'));

      expect(
        find.descendant(of: commandRow(command.id), matching: commandOpened),
        findsOneWidget,
      );
    },
  );

  group('Given a command unfolded in the list,', () {
    /// How far what it printed scrolls in its box, once it printed [lines].
    Future<double> scrollsBy(WidgetTester tester, int lines) async {
      final backend = OpenedRuns.withCommand(
        OpenedRuns.machines(printed: _lines(lines)),
      );
      await startOnHeld(tester, backend, chat: OpenedRuns.desk);
      await clickLine(tester, _commands);
      await clickRun(tester, find.text(_machines));
      return tester
          .state<ScrollableState>(
            find.descendant(of: printedBox, matching: find.byType(Scrollable)),
          )
          .position
          .maxScrollExtent;
    }

    testWidgets('when it has printed twelve lines, '
        'then its box shows them all (A810).', (tester) async {
      final past = await scrollsBy(tester, 12);

      expect(past, closeTo(0, .5));
    });

    testWidgets('when it has printed thirteen lines, '
        'then its box scrolls (A810).', (tester) async {
      final past = await scrollsBy(tester, 13);

      expect(past, greaterThan(1));
    });
  });

  group(
    'Given a command unfolded in the list that printed 200 lines, more than its box shows,',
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

        expect(fromFoot(tester, printedBox), closeTo(0, 1));
      });

      testWidgets('when you scroll up and it prints a line more, '
          'then what you read stays where it stands.', (tester) async {
        final backend = OpenedRuns.withCommand(
          OpenedRuns.machines(printed: printed(200)),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));
        await dragUp(tester, printedBox, 120);
        final machines = find.descendant(
          of: commandOpened,
          matching: find.textContaining('line 185\n'),
        );
        final stood = tester.getRect(machines).top;

        backend.tellCommandRun(
          OpenedRuns.desk,
          OpenedRuns.machines(printed: printed(201)),
        );
        await letHeld(tester);

        expect(fromFoot(tester, printedBox), greaterThan(0));
        expect(tester.getRect(machines).top, closeTo(stood, 1));
      });

      testWidgets('when you scroll up, fold it and unfold it again, '
          'then the line you read stands at the top of its view.', (
        tester,
      ) async {
        final backend = OpenedRuns.withCommand(
          OpenedRuns.machines(printed: printed(200)),
        );
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));
        await dragUp(tester, printedBox, 120);
        final read = lineRead(tester);
        await clickRun(tester, find.text(_machines));

        await clickRun(tester, find.text(_machines));

        expect(lineRead(tester), read);
        expect(fromFoot(tester, printedBox), greaterThan(0));
      });

      testWidgets(
        'when you fold it at its foot, it prints 20 lines more, and you unfold it again, '
        'then it unfolds at its foot.',
        (tester) async {
          final backend = OpenedRuns.withCommand(
            OpenedRuns.machines(printed: printed(200)),
          );
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await clickRun(tester, find.text(_machines));
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(220)),
          );

          await clickRun(tester, find.text(_machines));

          expect(fromFoot(tester, printedBox), closeTo(0, 1));
        },
      );
    },
  );

  group(
    'Given a command unfolded in the list that printed 2,000 lines, more than the server gives of it,',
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
        expect(fromFoot(tester, printedBox), closeTo(0, 1));
        expect(oldest, isNot(oldestPrinted(tester)));
      });

      testWidgets('when you scroll up and it prints 300 lines more, '
          'then the words you read stand where they stood.', (tester) async {
        await startOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, _commands);
        await clickRun(tester, find.text(_machines));
        await dragUp(tester, printedBox, 120);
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
          await dragUp(tester, printedBox, 120);
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(2300)),
          );
          await letHeld(tester);

          await clickRun(tester, latestIn(commandOpened));
          await letHeld(tester);

          expect(textsIn(tester, commandOpened).last, endsWith(_said(2300)));
          expect(fromFoot(tester, printedBox), closeTo(0, 1));
        },
      );

      testWidgets(
        'when you scroll up, fold it, it prints 300 lines more and you unfold it again, '
        'then the line you read stands at the top of its view.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await dragUp(tester, printedBox, 120);
          final read = lineRead(tester);
          await clickRun(tester, find.text(_machines));
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(2300)),
          );

          await clickRun(tester, find.text(_machines));

          expect(lineRead(tester), read);
        },
      );

      testWidgets(
        'when you scroll up, fold it, it prints 3,000 lines more and you unfold it again, '
        'then its oldest line stands at the top of its view.',
        (tester) async {
          await startOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, _commands);
          await clickRun(tester, find.text(_machines));
          await dragUp(tester, printedBox, 120);
          await clickRun(tester, find.text(_machines));
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(printed: printed(5000)),
          );

          await clickRun(tester, find.text(_machines));

          expect(lineRead(tester), oldestPrinted(tester));
          expect(fromFoot(tester, printedBox), greaterThan(0));
        },
      );
    },
  );

  testWidgets(
    'Given a command unfolded in the list that printed 60 lines, each wrapping over many, and you a way into one of them, '
    'when you fold it, make the panel wider and unfold it again, '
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
      await dragUp(tester, printedBox, 120);
      final read = lineRead(tester);
      final wide = tester.getSize(commandOpened).width;

      await clickRun(tester, find.text(_machines));
      await dragMouse(tester, panelLineOf(tester), -80);
      await clickRun(tester, find.text(_machines));

      expect(tester.getSize(commandOpened).width, greaterThan(wide));
      expect(lineRead(tester), read);
    },
  );

  test(
    'Given a desktop window on Release desk, the list of its commands open with two unfolded, '
    'when the window that opens anew reads what it was started with, '
    'then its list has the same two unfolded (A810).',
    () {
      const panel = SidePanel(
        kind: PanelKind.background,
        background: BackgroundHeld(
          OpenedRuns.desk,
          unfolded: ['machines', 'drive'],
        ),
      );

      final reopened = startViewOf(
        reopenArgs(chat: OpenedRuns.desk, panel: panel),
      );

      final held = reopened.panels[OpenedRuns.desk as Object?]?.background;
      expect(held?.unfolded, ['machines', 'drive']);
      expect(held?.shown, isNull);
    },
  );

  test(
    'Given a desktop window from before A810 on Release desk, a command on its own page, '
    'when the window that opens anew reads what it was started with, '
    'then its list shows with that command unfolded (A810).',
    () {
      final reopened = startViewOf(_onItsPage);

      final panel = reopened.panels[OpenedRuns.desk as Object?];
      expect(panel?.backgroundShown, OpenedRuns.desk);
      expect(panel?.background?.unfolded, ['machines']);
    },
  );
}
