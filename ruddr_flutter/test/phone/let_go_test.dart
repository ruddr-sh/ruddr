import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart' show minTouch;

import '../shell/let_go_test.dart';
import '../shell/scrollbar_test.dart'
    show
        holdTheThumb,
        labelSays,
        labelShown,
        theLabel,
        threadScroll,
        threadThumb;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/wait_faces.dart' show faceRead;
import 'icon_tips_test.dart' show jumpButton;
import 'jump_room_test.dart' show bothShown;

// Letting go of a chat's thumb on the phone opens the chat there at once, as
// on the desktop (A545; shell/let_go_test.dart), the day alone beside it;
// and the thumb is always yours to take while it shows (scroll.md, *The
// phone*): its way, along which it takes a touch within 48 px of the edge, ends
// over the buttons at the thread's foot, whether they show or not (A699).
//
// Search holds the 3,000 messages of the desktop's tests.

/// Opens Search on a phone, [size] big, on [backend], and scrolls it up 300
/// px from its foot, so that its thumb shows there.
Future<void> openNearItsFoot(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = phoneDrawing,
}) async {
  setWindowSize(tester, size);
  await pumpApp(tester, backend: backend, onPhone: true);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await showTheThumb(tester, by: 300);
}

/// Scrolls the open thread up [by], as your finger does, its thumb showing
/// as you stop.
Future<void> showTheThumb(WidgetTester tester, {required double by}) async {
  await tester.drag(find.byType(ThreadView), Offset(0, by));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Search open on the phone on 3,000 messages, fifty a page, its thumb let
/// go near its thread's middle, where it says Sep 12, whose messages come
/// once [come] does.
Future<void> letGoAtSep12OnThePhone(
  WidgetTester tester, {
  required Future<void> come,
}) async {
  final backend = threeThousand(aPage: 50, takes: Duration.zero);
  await openNearItsFoot(tester, backend);
  final touch = await holdTheThumb(tester);
  await dragTheThumb(tester, touch, share: .45);
  backend.threadReadsWait[ChatState.search.id] = come;
  await touch.up();
  await tester.pump();
}

/// Search open on the phone on 3,000 messages, fifty a page, each page
/// taking 100 ms, opened at Sep 12 by letting go of its thumb there, the
/// thread resting there, its thumb showing.
Future<void> openAtSep12OnThePhone(WidgetTester tester) async {
  await openNearItsFoot(
    tester,
    threeThousand(aPage: 50, takes: const Duration(milliseconds: 100)),
  );
  final touch = await holdTheThumb(tester);
  await dragTheThumb(tester, touch, share: .45);
  await letGoAndWatch(tester, touch);
}

/// A touch [x] in from the open thread's edge, [level] with it, dragged up 120
/// px, and held there.
Future<TestGesture> dragUpFrom(
  WidgetTester tester, {
  required double x,
  required double level,
}) async {
  final touch = await tester.startGesture(
    Offset(tester.getRect(find.byType(ThreadView)).right - x, level),
  );
  for (var step = 0; step < 6; step++) {
    await touch.moveBy(const Offset(0, -20));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump();
  return touch;
}

void main() {
  group(
    'Given Search open on the phone near its foot, 3,000 messages read a thousand a page, each page taking 100 ms,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = threeThousand(
          aPage: 1000,
          takes: const Duration(milliseconds: 100),
        ),
      );

      testWidgets(
        'when you drag its thumb to near its top, past what is read, and let go, '
        "then nothing stands there until the first message of the day it said, the chat's first, does.",
        (tester) async {
          await openNearItsFoot(tester, backend);

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .02);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          expect(said, 'Jul 30');
          expect(stood, ['', 'Jul 30, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to its middle, past what is read, and let go, '
        'then nothing stands there until a message of the day it said does.',
        (tester) async {
          await openNearItsFoot(tester, backend);

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .45);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          expect(said, 'Sep 12');
          expect(stood, ['', 'Sep 12, message 18']);
        },
      );

      testWidgets(
        'when you drag its thumb up a little, within what is read, and let go, '
        'then a message of the day it said stands there from the first frame on.',
        (tester) async {
          await openNearItsFoot(tester, backend);

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .95);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          expect(said, 'Nov 4');
          expect(stood, ['Nov 4, message 8']);
        },
      );
    },
  );

  group(
    'Given Search open on the phone, 3,000 messages read fifty a page, each page taking 100 ms, opened at Sep 12 by letting go of its thumb there,',
    () {
      testWidgets(
        'when you drag its thumb to near its top and let go, '
        "then nothing stands there until the first message of the day it said, the chat's first, does.",
        (tester) async {
          await openAtSep12OnThePhone(tester);

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .02);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          expect(said, 'Jul 30');
          expect(stood, ['', 'Jul 30, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to a place further up and let go, '
        'then nothing stands there until a message of the day it said does.',
        (tester) async {
          await openAtSep12OnThePhone(tester);

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .3);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          expect(said, 'Aug 27');
          expect(stood, ['', 'Aug 27, message 17']);
        },
      );

      testWidgets(
        'when you drag its thumb to near its foot and let go, '
        'then nothing stands there until a message of the day it said does.',
        (tester) async {
          await openAtSep12OnThePhone(tester);

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .95);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          expect(said, 'Yesterday');
          expect(stood, ['', 'Nov 5, message 1']);
        },
      );
    },
  );

  group(
    'Given Search open on the phone near its foot, 3,000 messages of its working days alone, none at a weekend, read fifty a page,',
    () {
      testWidgets(
        'when you drag its thumb to near its top and let go, at a weekend by the time between its messages, '
        'then nothing stands there until the first message of the day it said does.',
        (tester) async {
          await openNearItsFoot(tester, workingDaysAlone());

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .07);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          // The thumb stands at May 23, a day with none.
          expect(said, 'May 25');
          expect(stood, ['', 'May 25, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to its middle and let go, at a weekend by the time between its messages, '
        'then nothing stands there until the first message of the day it said does.',
        (tester) async {
          await openNearItsFoot(tester, workingDaysAlone());

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .445);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          // The thumb stands at Aug 2, a day with none.
          expect(said, 'Aug 3');
          expect(stood, ['', 'Aug 3, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to near its foot and let go, at a weekend by the time between its messages, '
        'then nothing stands there until the first message of the day it said does.',
        (tester) async {
          await openNearItsFoot(tester, workingDaysAlone());

          final touch = await holdTheThumb(tester);
          await dragTheThumb(tester, touch, share: .82);
          final (:said, :stood) = await letGoAndWatch(tester, touch);

          // The thumb stands at Oct 11, a day with none.
          expect(said, 'Oct 12');
          expect(stood, ['', 'Oct 12, message 1']);
        },
      );
    },
  );

  group(
    'Given Search open on the phone, 3,000 messages read fifty a page, its thumb let go at Sep 12, whose messages are on their way,',
    () {
      testWidgets('when a second passes, '
          'then its thumb stands where you left it, Sep 12 still beside it.', (
        tester,
      ) async {
        await letGoAtSep12OnThePhone(tester, come: Completer<void>().future);
        final left = threadThumb(tester).center.dy;

        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(
          threadThumb(tester).center.dy,
          moreOrLessEquals(left, epsilon: .5),
        );
        expect(
          (says: labelSays(tester), shown: labelShown(tester)),
          (says: 'Sep 12', shown: 1),
        );
      });

      testWidgets(
        'when half a second has passed, '
        "then its agent's face stands where its messages will, Reading the history….",
        (tester) async {
          await letGoAtSep12OnThePhone(tester, come: Completer<void>().future);

          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);

          expect(faceRead(tester, find.byType(ThreadView)), [
            'Reading the history\u2026',
          ]);
          expect(standing(tester), '');
        },
      );

      testWidgets(
        'when a second passes, '
        'then the day is still beside the thumb, and of the round buttons To the latest alone stands, none of your messages known above it yet.',
        (tester) async {
          await letGoAtSep12OnThePhone(tester, come: Completer<void>().future);

          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 500));

          expect(labelShown(tester), 1);
          expect(bothShown(tester), [0, 1]);
        },
      );

      testWidgets('when they come, '
          'then midway the day is fading out.', (tester) async {
        final come = Completer<void>();
        await letGoAtSep12OnThePhone(tester, come: come.future);
        await tester.pump(motionLimit);

        come.complete();
        await deliver(tester);
        await tester.pump();
        await tester.pump(midMotion);

        expect(labelShown(tester), inExclusiveRange(0, 1));
      });

      testWidgets('when they come, '
          "then by motion.md's limit no day stands beside the thumb.", (
        tester,
      ) async {
        final come = Completer<void>();
        await letGoAtSep12OnThePhone(tester, come: come.future);
        await tester.pump(motionLimit);

        come.complete();
        await deliver(tester);
        await settle(tester);

        expect(theLabel, findsNothing);
      });

      testWidgets('when it is captured past half a second in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await letGoAtSep12OnThePhone(tester, come: Completer<void>().future);
        await tester.pump(onItsWayAfter);
        await tester.pump(motionLimit);

        expect(
          await captureWindow(tester, 'a545/phone-reading.light'),
          phoneDrawing,
        );
      });
    },
  );

  group(
    'Given Search open on the phone near its foot, 3,000 messages, both round buttons there and its thumb at its lowest, over them,',
    () {
      late FakeBackend backend;

      setUp(() => backend = threeThousand(aPage: 1000, takes: Duration.zero));

      testWidgets(
        'when you touch 3 px in from the edge beside the thumb and drag up, '
        'then you hold the thumb, and the thread goes up with it.',
        (tester) async {
          await openNearItsFoot(tester, backend);
          final there = bothShown(tester);
          final before = threadScroll(tester).pixels;

          final touch = await dragUpFrom(
            tester,
            x: 3,
            level: threadThumb(tester).center.dy,
          );
          final held = labelShown(tester);
          final after = threadScroll(tester).pixels;
          await touch.up();
          await settle(tester);

          expect(there, [1, 1]);
          expect(held, greaterThan(0));
          expect(after, greaterThan(before));
        },
      );

      testWidgets(
        'when you touch 47 px in from the edge beside the thumb and drag up, '
        'then you hold the thumb, and the thread goes up with it.',
        (tester) async {
          await openNearItsFoot(tester, backend);
          final there = bothShown(tester);
          final before = threadScroll(tester).pixels;

          final touch = await dragUpFrom(
            tester,
            x: 47,
            level: threadThumb(tester).center.dy,
          );
          final held = labelShown(tester);
          final after = threadScroll(tester).pixels;
          await touch.up();
          await settle(tester);

          expect(there, [1, 1]);
          expect(held, greaterThan(0));
          expect(after, greaterThan(before));
        },
      );

      testWidgets(
        'when you touch 3 px in from the edge beside To the latest and drag up, '
        'then you scroll the thread down with your finger, and hold no thumb.',
        (tester) async {
          await openNearItsFoot(tester, backend);
          final before = threadScroll(tester).pixels;

          final touch = await dragUpFrom(
            tester,
            x: 3,
            level: tester.getCenter(jumpButton('To the latest')).dy,
          );
          final held = theLabel.evaluate().length;
          final after = threadScroll(tester).pixels;
          await touch.up();
          await settle(tester);

          expect(held, 0);
          expect(after, lessThan(before));
        },
      );

      testWidgets('when you tap To the latest, '
          'then the thread goes to its latest, and you held no thumb.', (
        tester,
      ) async {
        await openNearItsFoot(tester, backend);

        final touch = await tester.startGesture(
          tester.getCenter(jumpButton('To the latest')),
        );
        await tester.pump();
        final held = theLabel.evaluate().length;
        await touch.up();
        await settle(tester);

        final position = threadScroll(tester);
        expect(held, 0);
        expect(position.pixels, position.minScrollExtent);
      });

      testWidgets('when you tap Your previous message, '
          'then the thread goes up to it, and you held no thumb.', (
        tester,
      ) async {
        await openNearItsFoot(tester, backend);
        final before = threadScroll(tester).pixels;

        final touch = await tester.startGesture(
          tester.getCenter(jumpButton('Your previous message')),
        );
        await tester.pump();
        final held = theLabel.evaluate().length;
        await touch.up();
        await settle(tester);

        expect(held, 0);
        expect(threadScroll(tester).pixels, greaterThan(before));
      });

      testWidgets(
        'when you drag its thumb down past the end of its way, '
        "then the thread stands at its latest, the thumb's day says Today, and it ends just over Your previous message.",
        (tester) async {
          await openNearItsFoot(tester, backend);

          final touch = await holdTheThumb(tester);
          await touch.moveBy(const Offset(0, 2000));
          await settle(tester);
          final said = labelSays(tester);
          final position = threadScroll(tester);
          final over =
              tester.getRect(jumpButton('Your previous message')).top -
              threadThumb(tester).bottom;
          await touch.up();
          await settle(tester);

          expect(said, 'Today');
          expect(position.pixels, moreOrLessEquals(position.minScrollExtent));
          expect(over, inInclusiveRange(0, minTouch / 2));
        },
      );

      testWidgets(
        "when you drag its thumb up past the top of its way, "
        "then the thumb's day says Jul 30, and let go, the thread stands at the chat's first message.",
        (tester) async {
          await openNearItsFoot(tester, backend);

          final touch = await holdTheThumb(tester);
          await touch.moveBy(const Offset(0, -2000));
          await settle(tester);
          final said = labelSays(tester);
          await touch.up();
          await settle(tester);

          expect((said, standing(tester)), ('Jul 30', 'Jul 30, message 1'));
        },
      );

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openNearItsFoot(tester, backend);

        expect(
          await captureWindow(tester, 'a545/phone-foot.light'),
          phoneDrawing,
        );
      });

      testWidgets(
        'when you hold it there and it is captured in the light theme, '
        'then the capture is the size of a phone drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await openNearItsFoot(tester, backend);
          final touch = await holdTheThumb(tester);
          await touch.moveBy(const Offset(0, -4));
          await tester.pump();
          await tester.pump(motionLimit);

          final size = await captureWindow(tester, 'a545/phone-held.light');
          await touch.up();
          await settle(tester);

          expect(size, phoneDrawing);
        },
      );

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openNearItsFoot(tester, backend);

        expect(
          await captureWindow(tester, 'a545/phone-foot.dark'),
          phoneDrawing,
        );
      });
    },
  );

  testWidgets(
    'Given a phone 1,000 px wide on its side, its composer in the middle, far from the edge, '
    'when Search shows near its foot, '
    "then To the latest ends where the composer's box does, as on the desktop.",
    (tester) async {
      await openNearItsFoot(
        tester,
        threeThousand(aPage: 1000, takes: Duration.zero),
        size: const Size(1000, 440),
      );

      expect(
        tester.getRect(jumpButton('To the latest')).right,
        moreOrLessEquals(
          tester.getRect(find.byType(MessageBox)).right,
          epsilon: .5,
        ),
      );
    },
  );
}
