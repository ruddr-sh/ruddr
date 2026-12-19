import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/pause_all.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show inMachinePanel, onFoot, openMachineSheet;
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';

// Resume all opens Pause all's sheet as you pull it (return/p1 A; design
// page 95, `#desk-a` and `#desk-back`, rules 1 to 4; shell.md, *A
// handbrake, not a button*): each agent Coming back, then ✓ Back, the bar's
// line counting those back and opening the sheet, the sheet closing once
// all are back; on the desktop and from the phone's foot.

/// Starts the app in a desktop window on [chats], on [backend].
Future<FakeBackend> showOnDesktop(
  WidgetTester tester,
  List<Chat> chats, {
  required FakeBackend Function(List<Chat> chats, Clock clock) backend,
}) async {
  setDesktopDrawingSize(tester);
  return showPauseAll(tester, chats, backend: backend);
}

/// The text of Pause all's sheet that reads [words].
Finder onSheet(String words) =>
    find.descendant(of: pausingSheet, matching: find.text(words));

/// The row of Pause all's sheet for [chat].
Finder rowOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is PausingRow && widget.chat.id == chat,
);

/// The words of [chat]'s row that say it's back.
Finder backOn(ChatId chat) => find.descendant(
  of: rowOf(chat),
  matching: find.textContaining('Back', findRichText: true),
);

/// Every row of Pause all's sheet for the chats on design page 95, each
/// saying [search]'s step for Search and [others] for the rest.
List<String> pageRows({required String search, required String others}) => [
  'Search · Larch | $search | 2h 40m',
  'prototyper | $others | 1h 15m',
  'implementer | $others | 1h 50m',
  'reviewer | $others | 35m',
  'Home · Larch | $others | 1d 3h',
  'Observações · field_notebook | $others | 2h 10m',
  'Contagens · field_notebook | $others | 4h 20m',
  'implementer | $others | 3h 5m',
  'reviewer | $others | 25m',
  'Cadernos · field_notebook | $others | 5h 30m',
  'Design pages · kestrel | $others | 6h 15m',
  'Triage · Basalt upkeep | $others | 7h 40m',
  'triager | $others | 3h 20m',
  'Retry fix · pebble_sync | $others | 3h 30m',
  'tester | $others | 1h 10m',
  'implementer | $others | 2h 45m',
];

void main() {
  group(
    'Given every agent paused by Pause all, on a server that brings none back yet,',
    () {
      testWidgets('when Resume all is held its whole second, '
          'then its sheet opens at Resuming all, saying what it brings back.', (
        tester,
      ) async {
        await showOnDesktop(
          tester,
          PauseAllPage.paused,
          backend: LateResumeAll.new,
        );

        await pullHold(tester, holdButton('Resume all'));

        expect(
          (
            title: onSheet('Resuming all').evaluate().length,
            intro: onSheet(
              '16 agents in 8 chats, each coming back on its session.',
            ).evaluate().length,
          ),
          (title: 1, intro: 1),
        );
      });

      testWidgets(
        'when Resume all is held its whole second, '
        "then its sheet lists each chat with its members under it, in Pausing's rows and order, each Coming back with how long its session has run.",
        (tester) async {
          await showOnDesktop(
            tester,
            PauseAllPage.paused,
            backend: LateResumeAll.new,
          );

          await pullHold(tester, holdButton('Resume all'));

          expect(
            sheetRows(tester),
            pageRows(search: 'Coming back', others: 'Coming back'),
          );
        },
      );

      testWidgets("when Resume all is held and Search's terminal joins, "
          "then Search's row says ✓ Back, and every other row Coming back.", (
        tester,
      ) async {
        final backend = await showOnDesktop(
          tester,
          PauseAllPage.paused,
          backend: LateResumeAll.new,
        );
        await pullHold(tester, holdButton('Resume all'));

        backend.chats = returnedOf(
          PauseAllPage.paused,
          back: {ChatState.search.id},
        );
        await deliver(tester);
        await settle(tester);

        expect(
          sheetRows(tester),
          pageRows(search: '✓ Back', others: 'Coming back'),
        );
      });

      testWidgets(
        "when Resume all is held and Search's terminal joins and half a short motion passes, "
        "then Search's ✓ Back is fading in over its Coming back.",
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            PauseAllPage.paused,
            backend: LateResumeAll.new,
          );
          await pullHold(tester, holdButton('Resume all'));

          backend.chats = returnedOf(
            PauseAllPage.paused,
            back: {ChatState.search.id},
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final back = opacityOf(tester, backOn(ChatState.search.id));

          expect(
            (
              fading: back > 0 && back < 1,
              coming: find
                  .descendant(
                    of: rowOf(ChatState.search.id),
                    matching: find.textContaining(
                      'Coming back',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (fading: true, coming: 1),
          );
        },
      );

      testWidgets(
        "when Resume all is held and each agent is let go, Search's terminal alone joined, "
        'then the bar counts Search alone back: Resuming · 1 of 16 back.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            PauseAllPage.paused,
            backend: LateResumeAll.new,
          );
          await pullHold(tester, holdButton('Resume all'));

          backend.chats = returnedOf(
            PauseAllPage.paused,
            back: {ChatState.search.id},
          );
          await deliver(tester);

          expect(barSays('Resuming · 1 of 16 back'), findsOneWidget);
        },
      );

      testWidgets(
        "when Resume all is held, its sheet closed with Close, and the bar's Resuming clicked, "
        'then its sheet opens again at Resuming all.',
        (tester) async {
          await showOnDesktop(
            tester,
            PauseAllPage.paused,
            backend: LateResumeAll.new,
          );
          await pullHold(tester, holdButton('Resume all'));
          await tester.tap(onSheet('Close'));
          await settle(tester);

          await tester.tap(barSays('Resuming · 0 of 16 back'));
          await opens(tester);

          expect(onSheet('Resuming all'), findsOneWidget);
        },
      );

      testWidgets(
        'when Resume all is held and Escape pressed, '
        'then its sheet goes up, the bar still saying Resuming · 0 of 16 back.',
        (tester) async {
          await showOnDesktop(
            tester,
            PauseAllPage.paused,
            backend: LateResumeAll.new,
          );
          await pullHold(tester, holdButton('Resume all'));

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            (
              sheet: pausingSheet.evaluate().length,
              bar: barSays('Resuming · 0 of 16 back').evaluate().length,
            ),
            (sheet: 0, bar: 1),
          );
        },
      );

      testWidgets('when Resume all is held and every terminal joins, '
          'then its sheet goes up, and Pause all stands in the bar again.', (
        tester,
      ) async {
        final backend = await showOnDesktop(
          tester,
          PauseAllPage.paused,
          backend: LateResumeAll.new,
        );
        await pullHold(tester, holdButton('Resume all'));

        backend.chats = returnedOf(
          PauseAllPage.paused,
          back: {for (final chat in PauseAllPage.paused) chat.id},
        );
        await deliver(tester);
        await settle(tester);

        expect(
          (
            sheet: pausingSheet.evaluate().length,
            pauseAll: holdButton('Pause all').evaluate().length,
          ),
          (sheet: 0, pauseAll: 1),
        );
      });

      testWidgets(
        'when Resume all is held and half a short motion passes once its sheet shows, '
        'then its sheet is coming down, above where it rests.',
        (tester) async {
          await showOnDesktop(
            tester,
            PauseAllPage.paused,
            backend: LateResumeAll.new,
          );

          await holdUntilShows(tester, holdButton('Resume all'), pausingSheet);
          await tester.pump(midMotion);
          final coming = tester.getRect(pausingSheet).top;
          await settle(tester);
          final rest = tester.getRect(pausingSheet).top;

          expect(coming, lessThan(rest));
        },
      );
    },
  );

  testWidgets(
    'Given the phone, every agent paused by Pause all, on a server that brings none back yet, Resume all held at the machine\'s sheet\'s foot and its sheet closed with Close, '
    "when the foot's Resuming · 0 of 16 back is tapped, "
    'then its sheet opens again at Resuming all.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showPauseAll(
        tester,
        PauseAllPage.paused,
        backend: LateResumeAll.new,
      );
      await settle(tester);
      await openMachineSheet(tester);
      await pullHold(
        tester,
        inMachinePanel(holdButton('Hold to resume all')),
        kind: PointerDeviceKind.touch,
      );
      await settle(tester);
      await tester.tap(onSheet('Close'));
      await settle(tester);

      await tester.tap(onFoot(find.text('Resuming · 0 of 16 back')));
      await settle(tester);

      expect(onSheet('Resuming all'), findsOneWidget);
    },
  );
}
