import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';

import '../shell/agent_card_test.dart' show pick, rowsOf;
import '../shell/attention_test.dart' show threadButton;
import '../shell/decisions_rail_test.dart' show rowsUnder;
import '../shell/not_in_plan_test.dart' show stoppedOn;
import '../shell/pause_held_test.dart' show heldLineSaying;
import '../support/app.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/picker_fixtures.dart';
import 'interrupted_test.dart' show footSays, rowLine;

// A model its plan leaves out, on the phone (S506, A348): its row, Needs
// you and Interrupted say so as the desktop does, "GPT-6 Luna isn't in
// Grok's plan · pick another model", and its stop's Pick another model
// raises its agent's card as a sheet, where a tap on another model has
// Ruddr resume it there.

/// Starts the app on the phone at the picker page's time on [backend], and
/// lets what the server told come in.
Future<void> showPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(PickerPage.now));
  await deliver(tester);
}

/// Taps the open chat's stop's Pick another model, and waits for the
/// agent's card it asks for to have risen as a sheet.
Future<void> pickAnotherModel(WidgetTester tester) async {
  await tester.tap(threadButton('Pick another model'));
  await opens(tester);
}

void main() {
  group(
    "Given Design pages on Grok running GPT-6 Luna · high, stopped at 16:10 as GPT-6 Luna isn't in Grok's plan, on the phone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = stoppedOn('GPT-6 Luna'));

      testWidgets(
        'when Home shows, '
        "then its row reads that it stopped, GPT-6 Luna isn't in Grok's plan, pick another model.",
        (tester) async {
          await showPhone(tester, backend);

          expect(
            rowLine(
              "Stopped · GPT-6 Luna isn't in Grok's plan · pick another model",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Focus lists Needs you, '
        "then Design pages stands under it, its line saying it stopped, GPT-6 Luna isn't in Grok's plan, pick another model.",
        (tester) async {
          await showPhone(tester, backend);

          await lookThrough(tester, 'Focus');

          expect(rowsUnder(tester, 'NEEDS YOU'), [
            "Design pages | 3 min | Stopped · GPT-6 Luna isn't in Grok's plan · pick another model | gold 1",
          ]);
        },
      );

      testWidgets(
        "when the foot's count is tapped, "
        "then Pause all's Interrupted heads its row GPT-6 Luna isn't in Grok's plan.",
        (tester) async {
          await showPhone(tester, backend);
          // What the foot says opens in as its line comes.
          await tester.pump(motionLimit);

          await tester.tap(footSays('1 interrupted'));
          await opens(tester);

          expect(
            find.descendant(
              of: pausingSheet,
              matching: find.text("GPT-6 Luna isn't in Grok's plan"),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the foot's count is tapped, "
        "then Interrupted's row says pick another model where a next try goes.",
        (tester) async {
          await showPhone(tester, backend);
          // What the foot says opens in as its line comes.
          await tester.pump(motionLimit);

          await tester.tap(footSays('1 interrupted'));
          await opens(tester);

          expect(sheetRows(tester), [
            'Design pages · kestrel | pick another model',
          ]);
        },
      );

      testWidgets('when its chat opens, '
          "then its stop's card offers Pick another model in Resume's place.", (
        tester,
      ) async {
        await showPhone(tester, backend);

        await showChat(tester, PickerPage.designPages.id);

        expect(
          (
            pick: threadButton('Pick another model').evaluate().length,
            resume: threadButton('Resume').evaluate().length,
          ),
          (pick: 1, resume: 0),
        );
      });

      testWidgets(
        'when its chat opens, '
        "and its stop's Pick another model is tapped, "
        "then its agent's card rises as a sheet, its Model row marking GPT-6 Luna after Grok's tabs.",
        (tester) async {
          await showPhone(tester, backend);
          await showChat(tester, PickerPage.designPages.id);

          await pickAnotherModel(tester);

          final models = rowsOf(tester).first;
          expect(
            [models.values, models.chosen],
            [
              ['Composer', 'Grok 4.6', 'Grok 4.7', 'GPT-6 Luna'],
              'GPT-6 Luna',
            ],
          );
        },
      );

      testWidgets('when its chat opens, '
          "and its stop's Pick another model is tapped, "
          'and Grok 4.7 is tapped in its sheet, '
          'then its working line reads as the resumed chat, at work.', (
        tester,
      ) async {
        await showPhone(tester, backend);
        await showChat(tester, PickerPage.designPages.id);
        await pickAnotherModel(tester);

        await pick(tester, 'Grok 4.7');

        expect(
          find.descendant(
            of: find.byType(LiveLine),
            matching: find.text('Working…'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when its chat opens, '
          'and a message is sent from its composer, '
          'then the message waits to go in, as nothing tries Grok again.', (
        tester,
      ) async {
        await showPhone(tester, backend);
        await showChat(tester, PickerPage.designPages.id);

        await sendFromComposer(tester, 'Keep checking the picker.');
        await opens(tester);

        expect(heldLineSaying('Waiting to be sent · '), findsOneWidget);
      });
    },
  );
}
