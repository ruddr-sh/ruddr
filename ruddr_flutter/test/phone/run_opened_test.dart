import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;

import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/opened_runs.dart';
import '../support/phone.dart' show phoneStack;
import '../support/phone_issues.dart' show goBack;

// What a tap on a subagent that runs under an agent opens on the phone (A766;
// design page 150, `#phone-sub`): the desktop's view, on a screen of its own.

/// The line of `map`'s by what it was started for.
const _map = 'Map the review pane as built';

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
}
