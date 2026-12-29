import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/resume_minute.dart';
import '../support/semantics.dart';

// When an agent that waits resumes (L619; agents.md, *Auto resume*): its row
// in Chats, its wait's line in its thread, Interrupted's sheet and the status
// bar say the one minute alike, Ruddr's try's; and once that minute is over
// and it isn't back, that it's resuming, never a time that's gone. The
// phone's are in test/phone/resume_minute_test.dart.

/// A time on Friday, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Opens Design pages at [now], and Interrupted's sheet from [bar], what the
/// status bar says.
Future<void> openAt(
  WidgetTester tester,
  FakeBackend backend,
  DateTime now, {
  required String bar,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(now));
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
  await tester.tap(barSays(bar), kind: PointerDeviceKind.mouse);
  await opens(tester);
}

/// The four places, as each says when Design pages resumes.
({String row, String line, String sheet, String bar}) places(
  WidgetTester tester,
) => (
  row: rowResumes(tester),
  line: waitLines(tester),
  sheet: sheetRows(tester).join(),
  bar: barInterrupted(tester),
);

/// Lets [time] pass with nothing new from the server.
Future<void> letPass(WidgetTester tester, Duration time) async {
  await tester.pump(time);
  await tester.pump(motionLimit);
}

/// The working line of the open thread, reading [words].
Finder workingLine(String words) =>
    find.descendant(of: find.byType(LiveLine), matching: find.text(words));

void main() {
  readsSemantics();

  group(
    "Given Design pages held for Second's 5 hours, which reset at 16:00, Ruddr's try at 16:01, open beside Interrupted's sheet at 15:59,",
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
                  waitsUntil: at(16, 0),
                ),
              ),
              projects: Projects.all,
            )..write(ChatState.designPages.id, [
              // Its wait the day before, over long since.
              SubscriptionChange(
                id: 'switch:1',
                at: DateTime(2026, 11, 5, 9),
                ranOut: false,
                subscription: 'Second',
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                goesOnAt: DateTime(2026, 11, 5, 11, 1),
              ),
              SubscriptionChange(
                id: 'switch:2',
                at: at(14, 20),
                ranOut: false,
                subscription: 'Second',
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                goesOnAt: at(16, 1),
              ),
            ]);
      });

      Future<void> open(WidgetTester tester) => openAt(
        tester,
        backend,
        at(15, 59),
        bar: '1 interrupted · next try 16:01',
      );

      testWidgets('when they show, '
          'then the four places say 16:01.', (tester) async {
        await open(tester);

        expect(places(tester), (
          row: 'resumes 16:01',
          line: '· resumes at 11:01 | · resumes at 16:01',
          sheet: 'Design pages · kestrel | resumes 16:01',
          bar: '1 interrupted · next try 16:01',
        ));
      });

      testWidgets('when 16:01 comes, '
          'then the four places say 16:01 still.', (tester) async {
        await open(tester);

        await letPass(tester, const Duration(minutes: 2, seconds: 5));

        expect(places(tester), (
          row: 'resumes 16:01',
          line: '· resumes at 11:01 | · resumes at 16:01',
          sheet: 'Design pages · kestrel | resumes 16:01',
          bar: '1 interrupted · next try 16:01',
        ));
      });

      testWidgets(
        'when 16:02 comes and it is not back, '
        "then the four places say it's resuming, yesterday's line its own time.",
        (tester) async {
          await open(tester);

          await letPass(tester, const Duration(minutes: 3, seconds: 1));

          expect(places(tester), (
            row: 'Resuming\u2026',
            line: '· resumes at 11:01 | · Resuming\u2026',
            sheet: 'Design pages · kestrel | Resuming\u2026',
            bar: '1 interrupted · Resuming\u2026',
          ));
        },
      );

      testWidgets(
        'when Main gets room and it moves there, '
        'then its row and its thread say it switches, and no row waits for 16:01.',
        (tester) async {
          await open(tester);

          backend.chats = designPagesHeldBy(
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: at(14, 20),
              resetsAt: at(16, 0),
              nextTryAt: at(15, 59),
              window: UsageWindowKind.fiveHours,
              switchingTo: 'Main',
            ),
          );
          await deliver(tester);
          await letPass(tester, const Duration(minutes: 3, seconds: 1));

          expect(
            (
              row: rowResumes(tester),
              switching: find
                  .descendant(
                    of: find.byType(LiveLine),
                    matching: find.textContaining(
                      'Switching session to',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (row: '', switching: 1),
          );
        },
      );
    },
  );

  group(
    "Given Design pages held for its 5 hours, which reset at 16:00, its limit's question answered, so that it resumes by itself then and Ruddr's try waits until 16:05,",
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
                  nextTryAt: at(16, 5),
                  answeredAt: at(14, 21),
                  window: UsageWindowKind.fiveHours,
                  waitsFor: LimitWait.itsReset,
                  waitsOn: 'Main',
                  waitsUntil: at(16, 0),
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
      });

      testWidgets('when they show at 15:59, '
          'then the four places say the reset, 16:00.', (tester) async {
        await openAt(
          tester,
          backend,
          at(15, 59),
          bar: '1 interrupted · next try 16:00',
        );

        expect(places(tester), (
          row: 'resumes 16:00',
          line: '· resumes at 16:00',
          sheet: 'Design pages · kestrel | resumes 16:00',
          bar: '1 interrupted · next try 16:00',
        ));
      });

      testWidgets('when 16:01 comes and it is not back, '
          "then the four places say it's resuming.", (tester) async {
        await openAt(
          tester,
          backend,
          at(15, 59),
          bar: '1 interrupted · next try 16:00',
        );

        await letPass(tester, const Duration(minutes: 2, seconds: 1));

        expect(places(tester), (
          row: 'Resuming\u2026',
          line: '· Resuming\u2026',
          sheet: 'Design pages · kestrel | Resuming\u2026',
          bar: '1 interrupted · Resuming\u2026',
        ));
      });
    },
  );

  testWidgets(
    'Given Design pages on a lost connection, its next try at 14:33, open at 14:31, '
    'when 14:34 comes and it is not back, '
    "then its working line and the bar say it's resuming.",
    (tester) async {
      final backend = FakeBackend(
        chats: designPagesHeldBy(
          Interruption(
            cause: InterruptionCause.connection,
            since: at(14, 28),
            attempt: 1,
            nextTryAt: at(14, 33),
          ),
        ),
        projects: Projects.all,
      );
      await openAt(
        tester,
        backend,
        at(14, 31),
        bar: '1 interrupted · next try 14:33',
      );

      await letPass(tester, const Duration(minutes: 3, seconds: 1));

      expect(
        (
          line: workingLine(
            'Lost connection · Resuming\u2026',
          ).evaluate().length,
          sheet: sheetRows(tester).join(),
          bar: barInterrupted(tester),
        ),
        (
          line: 1,
          sheet: 'Design pages · kestrel | Resuming\u2026',
          bar: '1 interrupted · Resuming\u2026',
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages to resume at 14:33, and Search, on a lost connection too, at 14:40, '
    'when 14:34 comes and neither is back, '
    "then the bar's next try is Search's, 14:40.",
    (tester) async {
      Interruption lost(DateTime next) => Interruption(
        cause: InterruptionCause.connection,
        since: at(14, 28),
        nextTryAt: next,
      );
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in designPagesHeldBy(lost(at(14, 33))))
              chat.id == ChatState.search.id
                  ? chat.copyWith(
                      agentId: 't4',
                      state: AgentState.idle,
                      interruption: lost(at(14, 40)),
                    )
                  : chat,
          ],
          projects: Projects.all,
        ),
        clock: drawingClock(at(14, 31)),
      );
      await deliver(tester);

      await letPass(tester, const Duration(minutes: 3, seconds: 1));

      expect(barInterrupted(tester), '2 interrupted · next try 14:40');
    },
  );
}
