import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';

import '../shell/back_to_yours_test.dart'
    show answeredAtLength, backShown, belowTheTop;
import '../shell/copy_test.dart' show markOf;
import '../shell/scrollbar_test.dart' show holdTheThumb, threadScroll;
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
// one on what they draw is (A256), while the thumb shows beside them, which
// takes a touch in the 48 px along the edge, clear of them (A545;
// scroll.md, *The phone*). A chat's thread has two, and every other thread,
// a card's, a page's or a decision's, its To the latest (threads.md, *One
// core*).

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

/// The reply of a card's thread that is one wide line.
const wideReply = ValueKey('the wide reply');

/// Opens a card's thread on the phone, [replies] replies 40 px tall in
/// a card 320 px wide and 200 tall, the one numbered [wide], if any, a line
/// that rolls sideways, at its foot, and scrolls it up [by], its thumb showing
/// as you stop.
Future<void> openCardThreadScrolledUp(
  WidgetTester tester, {
  required int replies,
  required double by,
  int? wide,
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
                    if (reply == wide)
                      const GlideScrollView(
                        key: wideReply,
                        scrollDirection: Axis.horizontal,
                        scrollbar: true,
                        child: SizedBox(width: 2000, height: 40),
                      )
                    else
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

/// Takes the thumb of [scroll], the scroll or what holds it alone, and holds
/// it.
Future<TestGesture> takeTheThumbOf(WidgetTester tester, Finder scroll) async {
  final touch = await tester.startGesture(thumbRect(tester, scroll).center);
  await tester.pump();
  return touch;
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
        "when you tap 12 px left of the button to your previous message, past its room and the thumb's, "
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
          'then both buttons fade out.', (tester) async {
        await openScrolledUp(tester, backend, by: 300);

        await holdTheThumb(tester);
        await tester.pump(midMotion);
        final midway = bothShown(tester);
        await tester.pump(motionLimit);

        expect(midway, everyElement(inExclusiveRange(0, 1)));
        expect(bothShown(tester), [0, 0]);
      });

      testWidgets('when you take its thumb and let it go, '
          'then both buttons fade back in.', (tester) async {
        await openScrolledUp(tester, backend, by: 300);

        final touch = await holdTheThumb(tester);
        await tester.pump(motionLimit);
        await touch.up();
        await tester.pump();
        await tester.pump(midMotion);
        final midway = bothShown(tester);
        await tester.pump(motionLimit);

        expect(midway, everyElement(inExclusiveRange(0, 1)));
        expect(bothShown(tester), [1, 1]);
      });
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
        'when you touch 47 px in from its edge beside To the latest and drag up, '
        'then its thumb comes with your finger.',
        (tester) async {
          await openCardThreadScrolledUp(tester, replies: 40, by: 50);
          final before = thumbRect(tester, find.byType(FollowsFoot)).top;

          await tester.dragFrom(
            Offset(
              tester.getRect(find.byType(FollowsFoot)).right - 47,
              tester.getCenter(jumpButton('To the latest')).dy,
            ),
            const Offset(0, -60),
          );
          await tester.pump();

          expect(
            thumbRect(tester, find.byType(FollowsFoot)).top,
            lessThan(before),
          );
        },
      );

      testWidgets('when you take its thumb, '
          'then To the latest fades out.', (tester) async {
        await openCardThreadScrolledUp(tester, replies: 40, by: 50);

        await takeTheThumbOf(tester, find.byType(FollowsFoot));
        await tester.pump(midMotion);
        final midway = buttonShown(tester);
        await tester.pump(motionLimit);

        expect(midway, inExclusiveRange(0, 1));
        expect(buttonShown(tester), 0);
      });

      testWidgets('when you take its thumb and let it go, '
          'then To the latest is back.', (tester) async {
        await openCardThreadScrolledUp(tester, replies: 40, by: 50);

        final touch = await takeTheThumbOf(tester, find.byType(FollowsFoot));
        await tester.pump(motionLimit);
        await touch.up();
        await settle(tester);

        expect(buttonShown(tester), 1);
      });

      testWidgets(
        'when you roll its thirty-seventh reply, one wide line, sideways and take the thumb under that line, '
        'then To the latest stays.',
        (tester) async {
          await openCardThreadScrolledUp(tester, replies: 40, by: 50, wide: 37);

          await tester.drag(find.byKey(wideReply), const Offset(-60, 0));
          await tester.pump();
          await takeTheThumbOf(tester, find.byKey(wideReply));
          await tester.pump(motionLimit);

          expect(buttonShown(tester), 1);
        },
      );
    },
  );
}
