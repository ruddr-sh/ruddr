import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;

import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/opened_runs.dart';
import '../support/phone.dart' show phoneStack;
import '../support/phone_issues.dart' show goBack;
import '../support/routines.dart' show textsIn;

// What a tap on something that runs under an agent opens on the phone (A766;
// design page 150, `#phone-sub`): the desktop's views, each on a screen of its own.

/// The line of `map`'s by what it was started for, and the oldest command's row.
const _map = 'Map the review pane as built';
const _machines =
    'Tell me once the build machines take a run again, asking once an hour';

void main() {
  group(
    'Given Review drawings open on the phone, its agent at work with two subagents and three commands beside it,',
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

      testWidgets(
        "when you tap a subagent's line, "
        'then its run takes the screen, under what it was started for, its kind and its model.',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: OpenedRuns.drawings);

          await clickLine(tester, _map);

          expect(phoneStack(tester).last, 'RunScreen');
          expect(
            find.text('Explore · Haiku 5.5').hitTestable(),
            findsOneWidget,
          );
          expect(inRun(OpenedRuns.soFar), findsOneWidget);
        },
      );

      testWidgets("when you tap a subagent's line, "
          'then its screen has no box to write in.', (tester) async {
        await startPhoneOnHeld(tester, backend, chat: OpenedRuns.drawings);

        await clickLine(tester, _map);

        expect(find.byType(Composer).hitTestable(), findsNothing);
      });

      testWidgets("when you tap a subagent's line and go Back, "
          'then the chat shows again.', (tester) async {
        await startPhoneOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, _map);

        await goBack(tester);
        await letHeld(tester);

        expect(phoneStack(tester).last, 'ChatScreen');
        expect(runOpened, findsNothing);
      });

      testWidgets("when you tap a subagent's row in the sheet of them all, "
          'then the sheet goes, and its run takes the screen.', (tester) async {
        await startPhoneOnHeld(tester, backend, chat: OpenedRuns.drawings);
        await clickLine(tester, '3 commands running');

        await clickRun(
          tester,
          find.descendant(
            of: heldSheet,
            matching: find.text('Reading review_pane.dart'),
          ),
        );

        expect(heldSheet, findsNothing);
        expect(phoneStack(tester).last, 'RunScreen');
      });
    },
  );

  group(
    'Given Release desk open on the phone, its agent at rest with eight commands left running, the sheet of them up,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = OpenedRuns.withCommand(OpenedRuns.machines());
      });

      testWidgets(
        "when you tap a command's row, "
        'then it takes the screen, with what it printed so far, as on the desktop.',
        (tester) async {
          await startPhoneOnHeld(tester, backend, chat: OpenedRuns.desk);
          await clickLine(tester, '8 commands running');
          final row = find.descendant(
            of: heldSheet,
            matching: find.text(_machines),
          );
          await tester.ensureVisible(row);
          await tester.pump();

          await clickRun(tester, row);

          expect(phoneStack(tester).last, 'RunScreen');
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
    },
  );
}
