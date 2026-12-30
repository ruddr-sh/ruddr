import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/resume_minute.dart';

// On the phone, Home's row and foot, Interrupted's sheet and the thread say
// when an agent that waits resumes, as on the desktop (L619;
// test/shell/resume_minute_test.dart).

/// A time on Friday, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

void main() {
  group(
    "Given Design pages held for Second's 5 hours, which reset at 16:00, Ruddr's try at 16:01, on the phone at 15:59,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
              chats: designPagesHeldBy(
                Interruption(
                  cause: InterruptionCause.usageLimit,
                  since: at(14, 20),
                  resetsAt: at(16, 0),
                  nextTryAt: at(16, 1),
                  window: UsageWindowKind.fiveHours,
                  waitsFor: LimitWait.itsReset,
                  waitsOn: 'Second',
                ),
              ),
              projects: Projects.all,
            )..write(ChatState.designPages.id, [
              SubscriptionChange(
                id: 'switch:1',
                at: at(14, 20),
                ranOut: false,
                subscription: 'Second',
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                goesOnAt: at(16, 1),
              ),
            ]);
      });

      Future<void> showHome(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(at(15, 59)),
        );
        await deliver(tester);
        await tester.pump(motionLimit);
      }

      Future<void> letPass(WidgetTester tester, Duration time) async {
        await tester.pump(time);
        await tester.pump(motionLimit);
      }

      testWidgets('when Home shows, '
          'then its row and its foot say 16:01.', (tester) async {
        await showHome(tester);

        expect(
          (row: rowResumes(tester), foot: barInterrupted(tester)),
          (row: 'resumes 16:01', foot: '1 interrupted · next try 16:01'),
        );
      });

      testWidgets('when 16:02 comes on Home and it is not back, '
          "then its row and its foot say it's resuming.", (tester) async {
        await showHome(tester);

        await letPass(tester, const Duration(minutes: 3, seconds: 1));

        expect(
          (row: rowResumes(tester), foot: barInterrupted(tester)),
          (row: 'Resuming\u2026', foot: '1 interrupted · Resuming\u2026'),
        );
      });

      testWidgets("when 16:02 comes on Interrupted's sheet, "
          "then its row there says it's resuming.", (tester) async {
        await showHome(tester);
        await tester.tap(find.text('1 interrupted · next try 16:01'));
        await opens(tester);

        await letPass(tester, const Duration(minutes: 3, seconds: 1));

        expect(sheetRows(tester), ['Design pages · kestrel | Resuming\u2026']);
      });

      testWidgets('when 16:02 comes on its thread, '
          "then its wait's line says it's resuming.", (tester) async {
        await showHome(tester);
        await tester.tap(find.text('Design pages · kestrel'));
        await settle(tester);

        await letPass(tester, const Duration(minutes: 3, seconds: 1));

        expect(waitLines(tester), '· Resuming\u2026');
      });
    },
  );

  testWidgets(
    "Given Design pages held for its 5 hours, which reset at 16:00, its limit's question answered, so that the server says it resumes by itself then, Ruddr's try at 16:05, "
    'when it is opened on the phone at 15:59, '
    "then its row, Home's foot and its wait's line say 16:00.",
    (tester) async {
      final backend =
          FakeBackend(
            chats: designPagesHeldBy(
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: at(14, 20),
                resetsAt: at(16, 0),
                nextTryAt: at(16, 5),
                answeredAt: at(14, 21),
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Main',
                resumesAt: at(16, 0),
              ),
            ),
            projects: Projects.all,
          )..write(ChatState.designPages.id, [
            SubscriptionChange(
              id: 'switch:1',
              at: at(14, 20),
              ranOut: false,
              subscription: 'Main',
              window: UsageWindowKind.fiveHours,
              waitsFor: LimitWait.itsReset,
              goesOnAt: at(16, 0),
            ),
          ]);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend, clock: drawingClock(at(15, 59)));
      await deliver(tester);
      await tester.pump(motionLimit);
      final home = (row: rowResumes(tester), foot: barInterrupted(tester));

      await tester.tap(find.text('Design pages · kestrel'));
      await settle(tester);

      expect(
        (row: home.row, foot: home.foot, line: waitLines(tester)),
        (
          row: 'resumes 16:00',
          foot: '1 interrupted · next try 16:00',
          line: '· resumes at 16:00',
        ),
      );
    },
  );
}
