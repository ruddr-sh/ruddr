import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/descendant.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/wait_faces.dart' show faceRead;
import '../widgets/quiet_scrollbar_test.dart' show bandOf;
import 'scrollbar_test.dart';
import 'to_the_latest_test.dart' show buttonShown;

// Letting go of a chat's thumb opens the chat there at once (A545;
// scroll.md, *The thumb alone*): the place the label beside it says is the
// one that stands there, with no other place shown on the way, whether the
// thread had read it or reads it then. Until what it reads comes, nothing
// stands there, but its agent's face once the wait has held half a second,
// and the thumb stays where you left it, its day beside it.
//
// Search here holds 3,000 messages of yours, thirty a day half an hour
// apart from 9:00, from Jul 30 to today, Nov 6. The chat opens on its newest
// page: of a thousand messages, as the server cuts a session whose agent
// ended no turn, that's back to Oct 4; of fifty, back to yesterday.

/// Search on 3,000 messages, [aPage] of them a page, each page taking
/// [takes] to come.
FakeBackend threeThousand({required int aPage, required Duration takes}) =>
    searchOver(100, perDay: 30, pageSize: aPage)..historyTakes = takes;

/// Search on 3,000 messages of its working days alone, twenty-four a day half
/// an hour apart from 9:00, from May 18 to today, a Friday, and none at a
/// weekend, fifty of them a page, each page taking 100 ms to come.
FakeBackend workingDaysAlone() =>
    searchOver(175, perDay: 24, weekends: false)
      ..historyTakes = const Duration(milliseconds: 100);

/// Moves [hand], holding the open thread's thumb, as far down its way as its
/// middle would stand [share] down the thread, were that way as tall as the
/// thread, as it is on the desktop; in a few steps, as a hand does.
Future<void> dragTheThumb(
  WidgetTester tester,
  TestGesture hand, {
  required double share,
}) async {
  final thread = tester.getRect(find.byType(ThreadView));
  final way = tester.getRect(bandOf(find.byType(ThreadView)));
  final thumb = threadThumb(tester);
  final inset = way.top - thread.top;
  final through =
      (share * thread.height - inset - thumb.height / 2) /
      (thread.height - 2 * inset - thumb.height);
  final to = way.top + through * (way.height - thumb.height);
  for (var step = 0; step < 6; step++) {
    await hand.moveBy(Offset(0, (to - thumb.top) / 6));
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// The message that stands under the open thread's fade, by its words; none
/// while nothing stands there, as while the thread is out of sight.
String standing(WidgetTester tester) {
  final thread = tester.renderObject<RenderBox>(find.byType(ThreadView));
  final view = descendant(
    of: find.byType(ThreadView),
    matching: find.byType(CustomScrollView),
  );
  final hidden = tester
      .widgetList<FadeTransition>(
        find.ancestor(of: view, matching: find.byType(FadeTransition)),
      )
      .any((fade) => fade.opacity.value == 0);
  if (hidden) return '';
  final under = [
    for (final element in find.byType(BubbleView).evaluate())
      if (element.renderObject! case final RenderBox box)
        if (box.localToGlobal(Offset.zero, ancestor: thread).dy case final top
            when top + box.size.height > threadFade && top < thread.size.height)
          (top, element),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  if (under.isEmpty) return '';
  return wordsIn(
    tester,
    itself(under.first.$2),
  ).firstWhere((words) => words.contains(', message '), orElse: () => '?');
}

/// Lets go of the thumb that [hand] holds, and watches a second go by: what
/// the label beside the thumb says last as it fades, and each message that
/// stands under the thread's fade, in turn, '' for nothing.
Future<({String said, List<String> stood})> letGoAndWatch(
  WidgetTester tester,
  TestGesture hand,
) async {
  await hand.up();
  var said = '';
  final stood = <String>[];
  for (var frame = 0; frame < 60; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (labelSays(tester) case final says when says.isNotEmpty) said = says;
    final now = standing(tester);
    if (stood.isEmpty || stood.last != now) stood.add(now);
  }
  return (said: said, stood: stood);
}

/// Search open on the desktop on 3,000 messages, fifty a page, its thumb let
/// go near its thread's middle, where it says Sep 12, whose messages come
/// once [come] does.
Future<void> letGoAtSep12(
  WidgetTester tester, {
  required Future<void> come,
}) async {
  final backend = threeThousand(aPage: 50, takes: Duration.zero);
  await openSearch(tester, backend);
  final mouse = await takeTheThumb(tester);
  await dragTheThumb(tester, mouse, share: .45);
  backend.threadReadsWait[ChatState.search.id] = come;
  await mouse.up();
  await tester.pump();
  await mouse.removePointer();
}

/// Search open on the desktop on 3,000 messages, fifty a page, each page
/// taking 100 ms, opened at Sep 12 by letting go of its thumb there, the
/// thread resting there.
Future<void> openAtSep12(WidgetTester tester) async {
  await openSearch(
    tester,
    threeThousand(aPage: 50, takes: const Duration(milliseconds: 100)),
  );
  final mouse = await takeTheThumb(tester);
  await dragTheThumb(tester, mouse, share: .45);
  await letGoAndWatch(tester, mouse);
  await mouse.removePointer();
}

void main() {
  group(
    'Given Search open on the desktop at its foot, 3,000 messages read a thousand a page, each page taking 100 ms,',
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
        "then nothing stands there until the chat's first message, the day and time it said, does.",
        (tester) async {
          await openSearch(tester, backend);

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .02);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          expect(said, 'Jul 30  09:00');
          expect(stood, ['', 'Jul 30, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to its middle, past what is read, and let go, '
        'then nothing stands there until the message of the day and time it said does.',
        (tester) async {
          await openSearch(tester, backend);

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .45);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          // Its fourteenth came at 15:30, half an hour before the next.
          expect(said, 'Sep 12  15:38');
          expect(stood, ['', 'Sep 12, message 14']);
        },
      );

      testWidgets(
        'when you drag its thumb to near its foot, within what is read, and let go, '
        'then the message of the day and time it said stands there from the first frame on.',
        (tester) async {
          await openSearch(tester, backend);

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .95);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          expect(said, 'Yesterday  18:00');
          expect(stood, ['Nov 5, message 19']);
        },
      );

      testWidgets('when you take its thumb and drag it up a little, '
          'then To the latest stays.', (tester) async {
        await openSearch(tester, backend);

        final mouse = await takeTheThumb(tester);
        await dragTheThumb(tester, mouse, share: .8);
        await tester.pump(motionLimit);

        expect(buttonShown(tester), 1);
      });
    },
  );

  group(
    'Given Search open on the desktop, 3,000 messages read fifty a page, each page taking 100 ms, opened at Sep 12 by letting go of its thumb there,',
    () {
      testWidgets(
        'when you drag its thumb to near its top and let go, '
        "then nothing stands there until the chat's first message, the day and time it said, does.",
        (tester) async {
          await openAtSep12(tester);

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .02);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          expect(said, 'Jul 30  09:00');
          expect(stood, ['', 'Jul 30, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to a place further up and let go, '
        'then nothing stands there until the message of the day and time it said does.',
        (tester) async {
          await openAtSep12(tester);

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .3);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          // Where the thumb stands is that night, and the next came at 9:00.
          expect(said, 'Aug 27  09:00');
          expect(stood, ['', 'Aug 27, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to near its foot, which it read as it opened, and let go, '
        'then the message of the day and time it said stands there from the first frame on.',
        (tester) async {
          await openAtSep12(tester);

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .95);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          expect(said, 'Today  09:00');
          expect(stood, ['Nov 6, message 1']);
        },
      );
    },
  );

  group(
    'Given Search open on the desktop at its foot, 3,000 messages of its working days alone, none at a weekend, read fifty a page,',
    () {
      testWidgets(
        'when you drag its thumb to near its top and let go, at a weekend by the time between its messages, '
        'then nothing stands there until the message of the day and time it said does.',
        (tester) async {
          await openSearch(tester, workingDaysAlone());

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .1875);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          // The thumb stands at Jun 13, a day with none.
          expect(said, 'Jun 15  09:00');
          expect(stood, ['', 'Jun 15, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to its middle and let go, at a weekend by the time between its messages, '
        'then nothing stands there until the message of the day and time it said does.',
        (tester) async {
          await openSearch(tester, workingDaysAlone());

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .375);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          // The thumb stands at Jul 19, a day with none.
          expect(said, 'Jul 20  09:00');
          expect(stood, ['', 'Jul 20, message 1']);
        },
      );

      testWidgets(
        'when you drag its thumb to near its foot and let go, at a weekend by the time between its messages, '
        'then nothing stands there until the message of the day and time it said does.',
        (tester) async {
          await openSearch(tester, workingDaysAlone());

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .84375);
          final (:said, :stood) = await letGoAndWatch(tester, mouse);

          // The thumb stands at Oct 17, a day with none.
          expect(said, 'Oct 19  09:00');
          expect(stood, ['', 'Oct 19, message 1']);
        },
      );
    },
  );

  group(
    'Given Search open on the desktop at its foot, 3,000 messages read fifty a page, its thumb let go at Sep 12, whose messages are on their way,',
    () {
      testWidgets('when a tenth of a second passes, '
          'then nothing stands there, not even a face.', (tester) async {
        await letGoAtSep12(tester, come: Completer<void>().future);

        await tester.pump(const Duration(milliseconds: 100));

        expect(standing(tester), '');
        expect(find.byType(OnItsWayFace), findsNothing);
      });

      testWidgets('when a second and a half passes, '
          'then its thumb stands where you left it, Sep 12 still beside it.', (
        tester,
      ) async {
        await letGoAtSep12(tester, come: Completer<void>().future);
        final left = threadThumb(tester).center.dy;

        await tester.pump(const Duration(milliseconds: 1000));
        await tester.pump(const Duration(milliseconds: 500));

        expect(
          threadThumb(tester).center.dy,
          moreOrLessEquals(left, epsilon: .5),
        );
        expect(
          (says: labelSays(tester), shown: labelShown(tester)),
          (says: 'Sep 12  12:11', shown: 1),
        );
      });

      testWidgets('when half a second has passed, '
          "then its agent's face stands in its middle, Reading the history….", (
        tester,
      ) async {
        await letGoAtSep12(tester, come: Completer<void>().future);

        await tester.pump(onItsWayAfter);
        await tester.pump(motionLimit);

        final thread = tester.getRect(find.byType(ThreadView));
        final face = tester.getRect(find.byType(OnItsWayFace));
        expect(faceRead(tester, find.byType(ThreadView)), [
          'Reading the history\u2026',
        ]);
        expect(face.center.dx, moreOrLessEquals(thread.center.dx));
        expect(standing(tester), '');
      });

      testWidgets('when they come, '
          'then midway its day is fading out beside the thumb.', (
        tester,
      ) async {
        final come = Completer<void>();
        await letGoAtSep12(tester, come: come.future);
        await tester.pump(motionLimit);

        come.complete();
        await deliver(tester);
        await tester.pump();
        await tester.pump(midMotion);

        expect(labelShown(tester), inExclusiveRange(0, 1));
      });

      testWidgets(
        'when they come, '
        "then by motion.md's limit the message it said stands there, with no label and no face.",
        (tester) async {
          final come = Completer<void>();
          await letGoAtSep12(tester, come: come.future);

          come.complete();
          await deliver(tester);
          await settle(tester);

          expect(standing(tester), 'Sep 12, message 7');
          expect(theLabel, findsNothing);
          expect(find.byType(OnItsWayFace), findsNothing);
        },
      );

      testWidgets(
        'when you take the thumb again and drag it to near its foot, within what is read, '
        'then what is read shows as you hold it.',
        (tester) async {
          await letGoAtSep12(tester, come: Completer<void>().future);

          final mouse = await takeTheThumb(tester);
          await dragTheThumb(tester, mouse, share: .99);
          final held = standing(tester);
          await mouse.up();
          await settle(tester);

          expect(held, startsWith('Nov 6, message '));
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop at its foot, 3,000 messages read fifty a page, its thumb let go at Sep 12, whose messages are on their way, '
    'when their read fails, '
    'then what the thread had read stands there again, with no label.',
    (tester) async {
      final backend = threeThousand(aPage: 50, takes: Duration.zero);
      await openSearch(tester, backend);
      final mouse = await takeTheThumb(tester);
      await dragTheThumb(tester, mouse, share: .45);
      final held = standing(tester);
      final read = Completer<void>();
      backend.threadReadsWait[ChatState.search.id] = read.future;
      await mouse.up();
      await tester.pump();
      final onItsWay = standing(tester);

      read.completeError(StateError('The page is gone'));
      await deliver(tester);
      await settle(tester);

      expect(tester.takeException(), isStateError);
      expect((onItsWay, standing(tester)), ('', held));
      expect(theLabel, findsNothing);
    },
  );

  group(
    'Given Search open on the desktop at its foot, 3,000 messages read fifty a page, its thumb let go at Sep 12, whose messages are on their way,',
    () {
      testWidgets(
        'when it is captured a tenth of a second after in the light theme, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await letGoAtSep12(tester, come: Completer<void>().future);
          await tester.pump(const Duration(milliseconds: 100));

          expect(
            await captureWindow(tester, 'a545/going.light'),
            desktopDrawing,
          );
        },
      );

      testWidgets('when it is captured past half a second in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await letGoAtSep12(tester, come: Completer<void>().future);
        await tester.pump(onItsWayAfter);
        await tester.pump(motionLimit);

        expect(
          await captureWindow(tester, 'a545/reading.light'),
          desktopDrawing,
        );
      });

      testWidgets('when it is captured past half a second in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await letGoAtSep12(tester, come: Completer<void>().future);
        await tester.pump(onItsWayAfter);
        await tester.pump(motionLimit);

        expect(
          await captureWindow(tester, 'a545/reading.dark'),
          desktopDrawing,
        );
      });
    },
  );
}
