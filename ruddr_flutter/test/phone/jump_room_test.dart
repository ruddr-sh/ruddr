import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';

import '../shell/back_to_yours_test.dart'
    show answeredAtLength, backShown, belowTheTop;
import '../shell/copy_test.dart' show markOf;
import '../shell/scrollbar_test.dart'
    show holdTheThumb, threadScroll, threadThumb;
import '../shell/to_the_latest_test.dart' show buttonShown, scrollUp;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart' show justAbove, tipSays;
import '../support/motion.dart';
import '../support/phone.dart';
import '../widgets/quiet_scrollbar_test.dart' show thumbRect;
import 'icon_tips_test.dart' show jumpButton, pressLongAt;

// The thread's round buttons take their whole touch room on the phone, as
// every control does (touch_target.dart), and a press in it is theirs, as
// one on what they draw is (A256), while the thumb shows, whose way ends over
// them (A699; scroll.md, *The phone*). A chat's thread has two, and every other
// thread, a card's, a page's or a decision's, its To the latest (threads.md,
// *One core*).

/// Opens Search on the phone, on [backend]'s thread, and scrolls it up [by]
/// from its end, its thumb showing as you stop.
Future<void> openScrolledUp(
  WidgetTester tester,
  FakeBackend backend, {
  required double by,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
  await scrollUp(tester, by);
}

/// Opens a card's thread on the phone, [replies] replies 40 px tall in a card
/// 320 px wide and 200 tall, at its foot, and scrolls it up [by], its thumb
/// showing as you stop.
Future<void> openCardThreadScrolledUp(
  WidgetTester tester, {
  required int replies,
  required double by,
}) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(
    tester,
    Ground(
      child: ScrollConfiguration(
        behavior: const AppScrollBehavior(),
        child: Center(
          child: SizedBox(
            width: 320,
            height: 200,
            child: FollowsFoot(
              entries: replies,
              opensAtFoot: true,
              child: Column(
                children: [
                  for (var reply = 1; reply <= replies; reply++)
                    SizedBox(height: 40, child: Text('Reply $reply')),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.drag(find.byType(FollowsFoot), Offset(0, by));
  await settle(tester);
}

/// How far the open chat's two buttons show, the one to your previous
/// message first.
List<double> bothShown(WidgetTester tester) => [
  backShown(tester),
  buttonShown(tester),
];

/// Whether the card's thread stands at its foot.
bool cardThreadAtFoot(WidgetTester tester) => atFoot(
  tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(FollowsFoot),
          matching: find.byType(Scrollable),
        ),
      )
      .position,
);

void main() {
  group(
    'Given Search open on the phone on three questions of yours answered at length, scrolled up 300 px from its end, its thumb showing,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: answeredAtLength},
        ),
      );

      testWidgets(
        "when you tap just above the button to your previous message, over the thread's text, "
        "then your last question lands under the thread's fade, in its upper half.",
        (tester) async {
          await openScrolledUp(tester, backend, by: 300);

          await tester.tapAt(
            justAbove(tester, jumpButton('Your previous message')),
          );
          await settle(tester);

          expect(
            belowTheTop(tester, 'Keep the last search when I come back.'),
            inInclusiveRange(
              threadFade,
              tester.getSize(find.byType(ThreadView)).height / 2,
            ),
          );
        },
      );

      testWidgets(
        "when you press long just above the button to your previous message, over the thread's text, "
        'then its tip says Your previous message.',
        (tester) async {
          await openScrolledUp(tester, backend, by: 300);

          await pressLongAt(
            tester,
            justAbove(tester, jumpButton('Your previous message')),
          );

          expect(
            tipSays(
              jumpButton('Your previous message'),
              'Your previous message',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you tap 12 px left of the button to your previous message, past its room, '
        'then the answer under your finger is marked.',
        (tester) async {
          await openScrolledUp(tester, backend, by: 300);

          await tester.tapAt(
            tester
                .getRect(jumpButton('Your previous message'))
                .centerLeft
                .translate(-12, 0),
          );
          await settle(tester);

          expect(markOf(tester, 'The last search, part 1 of the answer.'), 1);
        },
      );

      testWidgets(
        'when you drag up from just above the button to your previous message, '
        'then the thread goes down toward its latest with your finger.',
        (tester) async {
          await openScrolledUp(tester, backend, by: 300);
          final pixels = threadScroll(tester).pixels;

          await tester.dragFrom(
            justAbove(tester, jumpButton('Your previous message')),
            const Offset(0, -120),
          );
          await tester.pump();

          expect(threadScroll(tester).pixels, lessThan(pixels));
        },
      );

      testWidgets('when you take its thumb, '
          'then both buttons stay.', (tester) async {
        await openScrolledUp(tester, backend, by: 300);

        await holdTheThumb(tester);
        await tester.pump(midMotion);
        final midway = bothShown(tester);
        await tester.pump(motionLimit);

        expect(midway, [1, 1]);
        expect(bothShown(tester), [1, 1]);
      });
    },
  );

  testWidgets(
    'Given Search open on the phone at its foot, on three questions of yours answered at length, '
    'when you scroll it up 300 px, '
    'then its thumb stands as both buttons come in where it stands once they have.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: answeredAtLength},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await tester.drag(find.byType(ThreadView), const Offset(0, 300));
      await tester.pump();
      await tester.pump(midMotion);
      final coming = (bothShown(tester), threadThumb(tester));
      await tester.pump(motionLimit);

      expect(coming.$1, everyElement(inExclusiveRange(0, 1)));
      expect(bothShown(tester), [1, 1]);
      expect(threadThumb(tester).top, moreOrLessEquals(coming.$2.top));
    },
  );

  group(
    "Given a card's thread on the phone, forty replies in 200 px, scrolled up 50 px from its foot, its thumb showing,",
    () {
      testWidgets('when you tap just above To the latest, '
          'then the thread goes back to its foot.', (tester) async {
        await openCardThreadScrolledUp(tester, replies: 40, by: 50);

        await tester.tapAt(justAbove(tester, jumpButton('To the latest')));
        await settle(tester);

        expect(cardThreadAtFoot(tester), isTrue);
      });

      testWidgets(
        'when you touch 47 px in from its edge beside its thumb and drag up, '
        'then its thumb comes with your finger.',
        (tester) async {
          await openCardThreadScrolledUp(tester, replies: 40, by: 50);
          final before = thumbRect(tester, find.byType(FollowsFoot));

          await tester.dragFrom(
            Offset(
              tester.getRect(find.byType(FollowsFoot)).right - 47,
              before.center.dy,
            ),
            const Offset(0, -60),
          );
          await tester.pump();

          expect(
            thumbRect(tester, find.byType(FollowsFoot)).top,
            lessThan(before.top),
          );
        },
      );

      testWidgets(
        'when you drag its thumb down past the end of its way, '
        'then it stands at its foot, its thumb over where To the latest was.',
        (tester) async {
          await openCardThreadScrolledUp(tester, replies: 40, by: 50);
          final button = tester.getRect(jumpButton('To the latest'));

          await tester.dragFrom(
            thumbRect(tester, find.byType(FollowsFoot)).center,
            const Offset(0, 400),
          );
          await settle(tester);

          expect(cardThreadAtFoot(tester), isTrue);
          expect(
            thumbRect(tester, find.byType(FollowsFoot)).bottom,
            lessThan(button.top),
          );
        },
      );
    },
  );
}
