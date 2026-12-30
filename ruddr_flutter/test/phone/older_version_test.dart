import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';

// Agents on an older Claude Code or Codex on the phone (A128; agents.md,
// *Onto a new Claude Code or Codex*): the sheet Home's foot opens lists them
// after the interrupted, each with the version it runs and that it updates
// with its next message, with Update all now.

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// What Home's foot says, [words].
Finder footSays(String words) =>
    find.descendant(of: find.byType(MachineFoot), matching: find.text(words));

/// The button of the open sheet that reads [label].
Finder sheetButton(String label) => find.descendant(
  of: pausingSheet,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// Starts the app on the phone, at the drawing's size, on [backend], and
/// taps the foot's count of the interrupted, [count], opening the sheet.
Future<void> openAtInterrupted(
  WidgetTester tester,
  FakeBackend backend,
  String count,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await deliver(tester);
  // What the foot says opens in as its line comes.
  await tester.pump(motionLimit);
  await tester.tap(footSays(count));
  await opens(tester);
}

void main() {
  group('Given Design pages at capacity on the phone, its next try at 14:36, '
      'and Search on Claude Code 2.1.300 with 2.1.330 installed,', () {
    late FakeBackend backend;

    setUp(() {
      backend =
          FakeBackend(
            chats: [
              for (final chat in ChatState.atRest)
                if (chat.id == ChatState.search.id)
                  chat.copyWith(
                    agentVersion: const AgentVersion(
                      runs: '2.1.300',
                      newer: '2.1.330',
                    ),
                  )
                else
                  chat,
            ],
            projects: Projects.all,
          )..endsShort(
            ChatState.designPages.id,
            Interruption(
              cause: InterruptionCause.capacity,
              since: at(14, 30),
              nextTryAt: at(14, 36),
            ),
          );
    });

    testWidgets(
      "when the foot's count is tapped, "
      "then Pause all's sheet lists Search after Design pages with its version, updating with its next message.",
      (tester) async {
        await openAtInterrupted(
          tester,
          backend,
          '1 interrupted · next try 14:36',
        );

        expect(sheetRows(tester), [
          'Design pages · kestrel | trying again at 14:36',
          'Search · Larch | 2.1.300 · updates with its next message',
        ]);
      },
    );

    testWidgets("when the foot's count is tapped, "
        "and the sheet's Update all now, "
        'then Ruddr updates them all now.', (tester) async {
      await openAtInterrupted(
        tester,
        backend,
        '1 interrupted · next try 14:36',
      );

      await tester.ensureVisible(sheetButton('Update all now'));
      await tester.pump();
      await tester.tap(sheetButton('Update all now'));
      await deliver(tester);

      expect(backend.updateAlls, 1);
    });
  });
}
