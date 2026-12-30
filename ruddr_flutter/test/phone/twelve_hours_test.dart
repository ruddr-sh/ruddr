import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/state_panel.dart' show StatePanel;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/app.dart';
import '../support/decisions_view.dart' show clickRow, rowOf;
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/hours.dart';
import '../support/large_text.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/project_terminals.dart';
import '../support/quiet_fixtures.dart';
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../shell/limit_wait_test.dart' show at, heldBy, rowSays;
import 'sentences_whole_test.dart' show narrowWithLargestText;

// The hours of a phone set to 12 hours, on the narrowest one, 320 wide, with
// its largest text (A676): each whole on its line, none cut or wrapped. A
// terminal's are held at 100 %: at its largest text, its lines have no room
// there for an hour of 24 either.

void main() {
  readsSemantics();

  setUp(() => setHours(Hours.twelve));

  testWidgets('Given Home on a phone set to 12 hours, its chats of today, '
      'when the phone is 320 wide with its largest text, '
      "then Search's row says 2:29 PM, and each row's hour stands whole.", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
    await settle(tester);

    await narrowWithLargestText(tester);

    final hours = hoursIn(tester, find.byType(ChatRow));
    expect(hours.say, contains('2:29\u00A0PM'));
    expect(hours.cut, isEmpty);
  });

  group(
    "Given Home on a phone set to 12 hours, Design pages held by Claude's usage limit until Monday at 12:55,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [
            heldBy(
              ChatState.designPages,
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: at(14, 20),
                nextTryAt: DateTime(2026, 11, 9, 12, 55),
                window: UsageWindowKind.week,
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Second',
              ),
              word: 'error',
            ),
          ],
        );
      });

      testWidgets('when the phone is as wide as most, '
          'then its row says it resumes Mon 12:55 PM.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await settle(tester);

        expect(rowSays('resumes Mon 12:55\u00A0PM'), findsOneWidget);
      });

      testWidgets(
        'when the phone is 320 wide with its largest text, '
        'then its row says Mon 12:55 PM alone, whole, with room for its name.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await settle(tester);

          await narrowWithLargestText(tester);

          expect(hoursIn(tester, find.byType(ChatRow)).say, [
            'Mon 12:55\u00A0PM',
          ]);
          expect(unreadable(tester, within: find.byType(ChatRow)), isEmpty);
        },
      );

      testWidgets('when the phone is 320 wide with its largest text, '
          'then a screen reader still hears that it resumes Mon 12:55 PM.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await settle(tester);

        await narrowWithLargestText(tester);

        expect(
          screenReaderLabels().join('\n'),
          contains('resumes Mon 12:55\u00A0PM'),
        );
      });
    },
  );

  testWidgets('Given Search open on a phone set to 12 hours, '
      'when the phone is 320 wide with its largest text, '
      "then its agent's message says 2:29 PM, and each hour stands whole.", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [ChatState.search],
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await showChat(tester, ChatState.search.id);

    await narrowWithLargestText(tester);

    final hours = hoursIn(tester, find.byType(ThreadView));
    expect(hours.say, contains('2:29\u00A0PM'));
    expect(hours.cut, isEmpty);
  });

  testWidgets("Given Round 2's state open on a phone set to 12 hours, "
      'when the phone is 320 wide with its largest text, '
      "then its items' hours stand whole.", (tester) async {
    await showRound2OnPhone(tester, QuietPage.backend());
    await openState(tester);

    await narrowWithLargestText(tester);

    final hours = hoursIn(tester, find.byType(StatePanel));
    expect(hours.say, isNotEmpty);
    expect(hours.cut, isEmpty);
  });

  testWidgets("Given Sync v2's day open on a phone set to 12 hours, at 100 %, "
      'when the phone is 320 wide, '
      'then the time over Next stands whole, inside the phone.', (
    tester,
  ) async {
    await showStatePageOnPhone(
      tester,
      StatePage.backend(state: StatePage.today),
      StatePage.syncV2.id,
    );
    await openState(tester);

    setWindowSize(tester, const Size(320, 780));
    await tester.pump();
    await letMotionEnd(tester);

    final now = inToday(find.textContaining(RegExp(r'^now \d')));
    final hours = hoursIn(tester, find.byType(StatePanel));
    expect(hours.cut, isEmpty);
    expect(tester.getRect(now).right, lessThanOrEqualTo(320));
  });

  testWidgets(
    "Given kestrel's Decisions on a phone set to 12 hours, the Review page's seven settled at 02:20, its topic open, "
    'when the phone is 320 wide with its largest text, '
    "then P6's row says 2:20 AM, whole.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: DecisionsView.backend(decisions: DecisionsView.reviewPage),
        clock: drawingClock(DecisionsView.drawnAt),
      );
      await readDecisions(tester);
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );
      await clickRow(tester, 'Review page');

      await narrowWithLargestText(tester);

      final hours = hoursIn(tester, rowOf('P6. Notes on the phone'));
      expect(hours.say, ['2:20\u00A0AM']);
      expect(hours.cut, isEmpty);
    },
  );

  testWidgets(
    "Given field_notebook's terminals on a phone set to 12 hours, at 100 %, bash quiet since 14:02, "
    'when the phone is 320 wide, '
    'then since when it has been quiet and has run each stand whole.',
    (tester) async {
      await startPhoneOnFieldNotebook(
        tester,
        FieldNotebookTerminals.backend([
          FieldNotebookTerminals.flutterRun,
          FieldNotebookTerminals.bash,
        ]),
      );
      await tester.tap(projectViewNamed('Terminals'));
      await settle(tester);

      setWindowSize(tester, const Size(320, 780));
      await waitOutMotion(tester);

      final hours = hoursIn(tester, terminalRowOf('bash'));
      expect(hours.say, [
        'Quiet since 2:02\u00A0PM',
        'running · since 2:02\u00A0PM',
      ]);
      expect(hours.cut, isEmpty);
    },
  );

  testWidgets(
    'Given a routine at 08:00, 11:00, 14:00 and 17:00 of weekdays, open on a phone set to 12 hours, '
    'when the phone is 320 wide with its largest text, '
    'then each hour of its Runs line stands whole, its line wrapping between two.',
    (tester) async {
      await startPhoneOnRoutines(
        tester,
        FakeBackend(
          chats: [RoutinesPage.marketing],
          routines: [
            Routine(
              id: const RoutineId(3),
              chat: RoutinesPage.marketing.id,
              name: 'The relays',
              instructions: 'Read what failed on the relays.',
              runs: 'Weekdays at 08:00, 11:00, 14:00 and 17:00',
              times: const RoutineTimes('Weekdays', [480, 660, 840, 1020]),
              nextAt: DateTime(2026, 12, 28, 8),
            ),
          ],
        ),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );
      await openRoutines(tester);

      await narrowWithLargestText(tester);

      final hours = hoursIn(tester, routineOpened);
      expect(
        hours.say,
        contains(
          'Weekdays at 8:00\u00A0AM, 11:00\u00A0AM, 2:00\u00A0PM and 5:00\u00A0PM',
        ),
      );
      expect(hours.cut, isEmpty);
    },
  );
}
