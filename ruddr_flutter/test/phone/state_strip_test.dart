import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';

void main() {
  group('Given Round 2 on the phone, S24 and A24 changed as it showed,', () {
    late FakeBackend backend;

    setUp(
      () => backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      ),
    );

    testWidgets('when it shows, '
        'then its strip lies under the app bar, over its thread.', (
      tester,
    ) async {
      await showRound2OnPhone(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      final strip = tester.getRect(stateStrip);
      expect(
        strip.top,
        greaterThanOrEqualTo(tester.getRect(find.byType(PhoneAppBar)).bottom),
      );
      expect(
        strip.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(ThreadView)).top),
      );
    });

    testWidgets(
      'when you tap its strip, '
      'then its state shows from the strip down over the thread, which stays where it was.',
      (tester) async {
        await showRound2OnPhone(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);
        final thread = tester.getRect(find.byType(ThreadView));

        await openState(tester);

        expect(
          tester.getTopLeft(find.byType(StatePanel)).dy,
          moreOrLessEquals(tester.getRect(stateStrip).bottom, epsilon: 1),
        );
        expect(tester.getRect(find.byType(ThreadView)), thread);
      },
    );

    testWidgets(
      'when you tap its strip, '
      'then S25 counts 2 earlier · 1 question, its thread folded with its lines.',
      (tester) async {
        await showRound2OnPhone(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);

        await openState(tester);

        expect(
          find.descendant(
            of: blockRow('S25 · Projects and notes'),
            matching: find.text('2 earlier · 1 question'),
          ),
          findsOneWidget,
        );
        expect(
          inState(find.text('Why does S25 wait for S24?', findRichText: true)),
          findsNothing,
        );
      },
    );

    testWidgets(
      'when you tap S25 in its state, '
      'then its question and its answer show under its lines, and the field to ask about S25 under them.',
      (tester) async {
        await showRound2OnPhone(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);
        await openState(tester);

        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        final tops = [
          tester
              .getTopLeft(inState(find.text('Through the gate, in review')))
              .dy,
          tester
              .getTopLeft(
                inState(
                  find.text('Why does S25 wait for S24?', findRichText: true),
                ),
              )
              .dy,
          tester
              .getTopLeft(
                inState(
                  find.textContaining(
                    "Its migration rebuilds chat with S24's new columns",
                    findRichText: true,
                  ),
                ),
              )
              .dy,
          tester.getTopLeft(inState(find.text('Ask about S25…'))).dy,
        ];
        expect(tops, [...tops]..sort());
      },
    );
  });

  group("Given Round 2's state open on the phone,", () {
    late FakeBackend backend;

    setUp(
      () => backend = QuietPage.backend(
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      ),
    );

    testWidgets("when you press Android's Back, "
        'then the state closes over Round 2, which stays.', (tester) async {
      await showRound2OnPhone(tester, backend);
      await openState(tester);

      // Back reaches the phone's navigator a few microtasks after the
      // platform's pop is handled; a pump that elapses time lets it in.
      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await letMotionEnd(tester);

      expect(find.byType(StatePanel), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    });

    testWidgets("when you press Android's Back twice, "
        'then Home shows.', (tester) async {
      await showRound2OnPhone(tester, backend);
      await openState(tester);

      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await letMotionEnd(tester);
      await tester.binding.handlePopRoute();
      await tester.pump(Duration.zero);
      await letMotionEnd(tester);

      expect(find.byType(ChatScreen), findsNothing);
      expect(find.byType(Home), findsOneWidget);
    });

    testWidgets(
      "when you open the server-reviewer's chat from S24, S25 changes, and Back brings you back to Round 2, "
      "then its strip reads Since you looked: and S25's new line.",
      (tester) async {
        await showRound2OnPhone(tester, backend);
        await openState(tester);

        await tapAndLetEnd(
          tester,
          find.descendant(
            of: blockRow('S24 · Pause one agent'),
            matching: find.byType(MemberAvatar),
          ),
        );
        // Seen up to 17:02 as it opened, and S25 changed at 17:10 since.
        await tellRound2(
          tester,
          backend,
          QuietPage.atRestWith(
            QuietPage.s25Moved,
          ).copyWith(seenAt: QuietPage.at(17, 2)),
        );
        await tester.binding.handlePopRoute();
        await tester.pump(Duration.zero);
        await letMotionEnd(tester);

        expect(
          stripWords(tester),
          'Since you looked: Rebased on S24, through the gate',
        );
      },
    );

    testWidgets("when you tap Done's Clear all, "
        "then the server is asked to clear Round 2's Done.", (tester) async {
      await showRound2OnPhone(tester, backend);
      await openState(tester);

      await tester.ensureVisible(inState(find.text('Clear all')));
      await tapAndLetEnd(tester, inState(find.text('Clear all')));

      expect(backend.donesCleared, [QuietPage.round2.id]);
    });

    testWidgets("when you tap Done's Clear all, "
        'then Done goes from the state as the server answers, S23 with it.', (
      tester,
    ) async {
      await showRound2OnPhone(tester, backend);
      await openState(tester);

      await tester.ensureVisible(inState(find.text('Clear all')));
      await tapAndLetEnd(tester, inState(find.text('Clear all')));

      expect(inState(find.text('Done')), findsNothing);
      expect(
        inState(find.text('S23 and A23 · landed as a7e19eb')),
        findsNothing,
      );
    });

    testWidgets('when you tap ←, '
        'then the state closes over Round 2, which stays.', (tester) async {
      await showRound2OnPhone(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, findGlyph(Glyphs.back));

      expect(find.byType(StatePanel), findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    });
  });

  testWidgets('Given Round 2 on the phone with no state, '
      'when it shows, '
      "then the thread's top border stands alone under the app bar.", (
    tester,
  ) async {
    await showRound2OnPhone(
      tester,
      QuietPage.backend(
        state: const StateView(),
        chats: QuietPage.phoneChats,
        decisions: QuietPage.phoneDecisions,
        thread: QuietPage.phoneThread,
      ),
    );

    final line = Palette.of(tester.element(stateStrip)).line;
    expect(stripWordsShown, findsNothing);
    expect(
      find.descendant(
        of: stateStrip,
        matching: find.byWidgetPredicate(
          (widget) => widget is Container && widget.color == line,
        ),
      ),
      findsOneWidget,
    );
  });
}
