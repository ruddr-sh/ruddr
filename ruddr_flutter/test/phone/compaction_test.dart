import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/context_donut.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';

import '../shell/compaction_in_run_test.dart' show clickLine, standing;
import '../shell/thread_view_test.dart' show bash;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Starts the app on the phone on [backend] with its clock at [now], and
/// opens the chat whose row reads [row] from Home.
Future<void> openOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  required DateTime now,
  required String row,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(now));
  await tester.tap(find.text(row));
  await settle(tester);
}

/// What reads [text] in the open sheet.
Finder inSheet(String text) =>
    find.descendant(of: find.byType(PopPanel), matching: find.text(text));

/// Compact now, at the sheet's foot.
final compactNow = find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'Compact now',
);

void main() {
  group(
    "Given Search compacted by the idle rule from 212k to 31k of Claude's 600k window at 15:20, its cache warm for the hour after, its idle rule on, and the clock at 15:21 on the phone,",
    () {
      final search = CompactionState.searchAtRest(
        tokens: 31200,
        window: 600000,
        ended: DateTime(2026, 11, 6, 15, 20),
        warmUntil: DateTime(2026, 11, 6, 16, 20),
        autoCompact: true,
      );
      final thread = CompactionState.threadEndingIn(
        Compaction(
          id: 'compaction-1',
          at: DateTime(2026, 11, 6, 15, 20),
          cause: CompactionCause.idle,
          before: 212000,
          after: 31200,
        ),
      );
      final now = DateTime(2026, 11, 6, 15, 21);

      testWidgets('when its chat is open, '
          'then the donut beside Send reads 31k.', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(
            chats: CompactionState.withChat(search),
            threads: {search.id: thread},
          ),
          now: now,
          row: 'Search · Larch',
        );

        final donut = tester.getRect(find.byType(ContextDonut));
        final send = tester.getRect(find.byType(SendButton));
        expect(
          find.descendant(
            of: find.byType(ContextDonut),
            matching: find.text('31k'),
          ),
          findsOneWidget,
        );
        expect(donut.right, lessThan(send.left));
        expect(donut.center.dy, moreOrLessEquals(send.center.dy));
      });

      testWidgets('when its donut is tapped, '
          'then its context rises as a sheet across the screen.', (
        tester,
      ) async {
        await openOnPhone(
          tester,
          FakeBackend(
            chats: CompactionState.withChat(search),
            threads: {search.id: thread},
          ),
          now: now,
          row: 'Search · Larch',
        );

        await tester.tap(find.byType(ContextDonut));
        await settle(tester);

        expect(Popover.inSheet(tester.element(find.byType(PopPanel))), isTrue);
        expect(
          tester.getRect(find.byType(PopPanel)).width,
          moreOrLessEquals(phoneDrawing.width),
        );
      });

      testWidgets(
        'when its donut is tapped, '
        'then its sheet gives its context, its cache and Compact when idle.',
        (tester) async {
          await openOnPhone(
            tester,
            FakeBackend(
              chats: CompactionState.withChat(search),
              threads: {search.id: thread},
            ),
            now: now,
            row: 'Search · Larch',
          );

          await tester.tap(find.byType(ContextDonut));
          await settle(tester);

          expect(inSheet('31k of 600k'), findsOneWidget);
          expect(inSheet('warm, 59 min left'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(PopPanel),
              matching: find.byType(ToggleSwitch),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Compact when idle is long-pressed, '
          'then its tip gives the idle rule, not due.', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(
            chats: CompactionState.withChat(search),
            threads: {search.id: thread},
          ),
          now: now,
          row: 'Search · Larch',
        );
        await tester.tap(find.byType(ContextDonut));
        await settle(tester);

        await tester.longPress(find.byType(ToggleSwitch));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          find.text(
            'Compacts after 50 minutes idle, once the context is over 150k tokens.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Compact now is tapped, '
          "then Search's agent is asked to compact.", (tester) async {
        final backend = FakeBackend(
          chats: CompactionState.withChat(search),
          threads: {search.id: thread},
        );
        await openOnPhone(tester, backend, now: now, row: 'Search · Larch');
        await tester.tap(find.byType(ContextDonut));
        await settle(tester);

        await tester.tap(compactNow);
        await tester.pump();

        expect(backend.compacted, [search.id]);
      });

      testWidgets('when Compact now is tapped, '
          'then its sheet goes back down.', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(
            chats: CompactionState.withChat(search),
            threads: {search.id: thread},
          ),
          now: now,
          row: 'Search · Larch',
        );
        await tester.tap(find.byType(ContextDonut));
        await settle(tester);

        await tester.tap(compactNow);
        await settle(tester);

        expect(find.byType(PopPanel), findsNothing);
      });
    },
  );

  group(
    "Given Search at 212k, on a model Claude's settings give no window, and the clock at 15:21 on the phone,",
    () {
      final search = CompactionState.searchAtRest(
        tokens: 212000,
        window: null,
        ended: DateTime(2026, 11, 6, 15, 20),
        warmUntil: DateTime(2026, 11, 6, 16, 20),
        autoCompact: true,
      );
      final now = DateTime(2026, 11, 6, 15, 21);

      testWidgets('when its chat is open, '
          'then 212k sits beside Send, with no ring.', (tester) async {
        await openOnPhone(
          tester,
          FakeBackend(
            chats: CompactionState.withChat(search),
            threads: {search.id: TeamState.searchThread},
          ),
          now: now,
          row: 'Search · Larch',
        );

        final count = find.descendant(
          of: find.byType(ContextDonut),
          matching: find.text('212k'),
        );
        expect(count, findsOneWidget);
        expect(
          tester.getRect(count).right,
          lessThan(tester.getRect(find.byType(SendButton)).left),
        );
        expect(find.byType(Donut), findsNothing);
      });

      testWidgets(
        'when its count is tapped, '
        "then its sheet reads 212k, and that Claude's settings set no window for this model, with no meter.",
        (tester) async {
          await openOnPhone(
            tester,
            FakeBackend(
              chats: CompactionState.withChat(search),
              threads: {search.id: TeamState.searchThread},
            ),
            now: now,
            row: 'Search · Larch',
          );

          await tester.tap(find.byType(ContextDonut));
          await settle(tester);

          expect(inSheet('212k'), findsOneWidget);
          expect(
            inSheet("Claude's settings set no window for this model."),
            findsOneWidget,
          );
          expect(find.byType(ContextMeter), findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given Search at rest on the phone after a run of four calls, compacted as the window filled between the second and the third, '
    "when its run's line is tapped, "
    'then the compaction stands among its last four steps, at its time (A797).',
    (tester) async {
      await openOnPhone(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              bash('ls', 'cmdr agent ls'),
              bash('start', 'cmdr agent start prototyper'),
              Compaction(
                id: 'compact',
                at: DateTime(2026, 11, 6, 14, 13),
                cause: CompactionCause.fullWindow,
                before: 567000,
                after: 117000,
              ),
              bash('send', 'cmdr agent send prototyper'),
              bash('status', 'cmdr agent status prototyper'),
            ],
          },
        ),
        now: ChatState.drawnAt,
        row: 'Search · Larch',
      );

      await clickLine(tester, 'cmdr agent status prototyper');

      expect(
        standing(tester, [
          'cmdr agent ls',
          'cmdr agent start prototyper',
          '14:13 · Compacted as the window filled · 567k → 117k',
          'cmdr agent send prototyper',
          'cmdr agent status prototyper',
        ]),
        [
          'cmdr agent start prototyper',
          '14:13 · Compacted as the window filled · 567k → 117k',
          'cmdr agent send prototyper',
          'cmdr agent status prototyper',
        ],
      );
    },
  );
}
