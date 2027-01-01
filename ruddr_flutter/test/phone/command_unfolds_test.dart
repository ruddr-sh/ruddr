import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_opened.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';

import '../support/app.dart' show changeChat;
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/opened_runs.dart';
import '../support/phone.dart' show phoneStack;
import '../support/phone_issues.dart' show goBack;
import '../support/routines.dart' show textsIn;
import '../support/semantics.dart' show readsSemantics, screenReaderNodes;

// A command that runs under an agent, unfolded in the phone's sheet of what runs
// there, as in the desktop's list (A810; chat.md, *What runs under its agent*, 4).

/// The oldest command's words.
const _machines =
    'Tell me once the build machines take a run again, asking once an hour';

/// The oldest command ends at 15:01 with exit code 1, and [left] are all that run.
Future<void> _oldestEnds(
  WidgetTester tester,
  FakeBackend backend,
  Iterable<BackgroundCommand> left,
) async {
  backend.tellCommandRun(
    OpenedRuns.desk,
    OpenedRuns.machines(
      end: RunEnd(RunEnding.failed, at: HeldPage.drawnAt, exitCode: 1),
    ),
  );
  await changeChat(
    tester,
    backend,
    OpenedRuns.desk,
    (chat) => chat.copyWith(background: BackgroundRuns([...left])),
  );
  await letHeld(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Release desk open on the phone, its agent at rest with eight commands left running, the sheet of them up,',
    () {
      late FakeBackend backend;

      /// The oldest command's row, brought into the sheet's view.
      Future<Finder> oldestIn(WidgetTester tester) async {
        final row = find.descendant(
          of: heldSheet,
          matching: find.text(_machines),
        );
        await tester.ensureVisible(row);
        await tester.pump();
        return row;
      }

      setUp(() => backend = OpenedRuns.withCommand(OpenedRuns.machines()));

      testWidgets(
        "when you tap a command's row, "
        'then it unfolds there with what it printed so far, the sheet still up (A810).',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, '8 commands running');
          final row = await oldestIn(tester);

          await clickRun(tester, row);

          expect(phoneStack(tester).last, 'ChatScreen');
          expect(textsIn(tester, commandRow('machines')), [
            _machines,
            'Since yesterday 11:01',
            'python3 -I machines-watch.py',
            OpenedRuns.refused,
          ]);
        },
      );

      testWidgets("when you tap a command's row, and tap it again, "
          'then it folds, the sheet still up (A810).', (tester) async {
        await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, '8 commands running');
        final row = await oldestIn(tester);

        await clickRun(tester, row);
        await clickRun(tester, row);

        expect(heldSheet, findsOneWidget);
        expect(commandOpened, findsNothing);
      });

      testWidgets(
        'when a command unfolded ends with exit code 1 and leaves what runs, '
        'then its row stays in the sheet, saying so, with what it printed (A810).',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, '8 commands running');
          await clickRun(tester, await oldestIn(tester));

          await _oldestEnds(tester, backend, HeldPage.eight.commands.skip(1));

          expect(textsIn(tester, commandRow('machines')), [
            _machines,
            'Failed, exit code 1',
            ' · at 15:01',
            'python3 -I machines-watch.py',
            OpenedRuns.refused,
          ]);
        },
      );

      testWidgets('when a command unfolded ends, the last of them all, '
          'then the sheet stays up with it (A810).', (tester) async {
        await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
        await clickLine(tester, '8 commands running');
        await clickRun(tester, await oldestIn(tester));

        await _oldestEnds(tester, backend, const []);

        expect(
          find.descendant(of: heldSheet, matching: commandOpened),
          findsOneWidget,
        );
        expect(commandRow('disk'), findsNothing);
      });

      testWidgets(
        'when a command unfolded ends, and you put the sheet away and tap the line again, '
        'then the sheet holds the seven that run (A810).',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, '8 commands running');
          await clickRun(tester, await oldestIn(tester));
          await _oldestEnds(tester, backend, HeldPage.eight.commands.skip(1));
          await goBack(tester);
          await letHeld(tester);
          final gone = heldSheet.evaluate().isEmpty;

          await clickLine(tester, '7 commands running');

          expect(gone, isTrue);
          expect(commandRow('disk'), findsOneWidget);
          expect(commandRow('machines'), findsNothing);
        },
      );

      testWidgets(
        'when a screen reader reads a command unfolded in the sheet, '
        'then it hears Its command and What it printed as the names of the two, and its row as unfolded (A810).',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, '8 commands running');
          final row = await oldestIn(tester);

          await clickRun(tester, row);

          expect(
            (
              names: [
                for (final name in ['Its command', 'What it printed'])
                  find.bySemanticsLabel(RegExp('^$name')).evaluate().length,
              ].join(' '),
              row: screenReaderNodes()
                  .map((node) => node.getSemanticsData())
                  .singleWhere((heard) => heard.label.startsWith(_machines))
                  .flagsCollection
                  .isExpanded,
            ),
            (names: '1 1', row: Tristate.isTrue),
          );
        },
      );

      testWidgets(
        "when you tap a command's row that printed 200 lines, and drag them down, "
        'then they scroll in their box, the row where it stood (A810).',
        (tester) async {
          backend.tellCommandRun(
            OpenedRuns.desk,
            OpenedRuns.machines(
              printed: [for (var n = 1; n <= 200; n++) 'line $n'].join('\n'),
            ),
          );
          await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, '8 commands running');
          final row = await oldestIn(tester);
          await clickRun(tester, row);
          final stood = tester.getRect(row).top;
          final foot = fromFoot(tester, printedBox);

          await dragUp(tester, printedBox, 120);

          expect(foot, closeTo(0, 1));
          expect(fromFoot(tester, printedBox), greaterThan(0));
          expect(tester.getRect(row).top, closeTo(stood, 1));
        },
      );
    },
  );

  testWidgets(
    'Given Release desk open on the phone, its agent at rest with one command left running, '
    'when you tap its line, '
    'then the sheet comes up with it unfolded (A810).',
    (tester) async {
      final backend = HeldPage.backend(
        HeldPage.desk(BackgroundRuns([HeldPage.eight.commands.first])),
      )..tellCommandRun(OpenedRuns.desk, OpenedRuns.machines());
      await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);

      await clickLine(tester, _machines);

      expect(
        find.descendant(of: heldSheet, matching: commandOpened),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Release desk open on the phone, the sheet up on the one command its agent left running, twenty newer ones come over it since, '
    'when you scroll up to one, unfold it and fold it, '
    'then that one stays where it stood (A810).',
    (tester) async {
      final backend = HeldPage.backend(
        HeldPage.desk(BackgroundRuns([HeldPage.eight.commands.first])),
      )..tellCommandRun(OpenedRuns.desk, OpenedRuns.machines());
      await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
      await clickLine(tester, _machines);
      await changeChat(
        tester,
        backend,
        OpenedRuns.desk,
        (chat) => chat.copyWith(
          background: BackgroundRuns(OpenedRuns.oldestAndTwenty),
        ),
      );
      await letHeld(tester);
      final newer = find.text('Watch the tide at berth 16');
      await tester.ensureVisible(newer);
      await letHeld(tester);
      await clickRun(tester, newer);
      final stood = tester.getRect(newer).top;

      await clickRun(tester, newer);

      expect(tester.getRect(newer).top, closeTo(stood, .5));
    },
  );
}
