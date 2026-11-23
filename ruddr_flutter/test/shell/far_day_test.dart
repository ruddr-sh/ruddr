import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/history_wait.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'scrollbar_test.dart';
import 'thread_view_test.dart' show inThread;
import 'to_the_latest_test.dart' show buttonShown, dotShown, toTheLatest;

// A day far up a long chat opens at once (A106, A107; design page 18,
// scroll/p1 A, scroll/p4 A): letting go of the thread's thumb above what
// it holds, where the label beside it names the day you'd land on, reads
// the stretch of the chat's map that holds it, by its cursor, and the
// stretches either side, and none between, the history's line standing
// while they come, and lands there. Held, the thumb reads no page; let go
// in what's drawn, the thread stays where it is. From there, scrolling
// down reads the pages after it, each by its stretch's cursor, up to the
// foot, and a page that comes in below moves nothing on screen. What
// arrives meanwhile waits below, and the button to the latest opens the
// foot.
//
// Search here holds twenty days of thirty messages each, from Oct 18 to
// today, Nov 6: twelve pages of fifty, its newest read as it opens, each
// page's cursor where it ends, as the fake backend reads them. Oct 29's
// messages are on the page that ends at 350, five pages up from the
// newest; Oct 31's tenth ends the page at 400.

/// Search on twenty days of thirty messages, and its map.
FakeBackend longSearch() => searchOver(20, perDay: 30);

/// What [backend] was asked for of Search's thread since the first
/// [since] reads: each read's cursor, null for the newest page.
List<String?> askedSince(FakeBackend backend, int since) => [
  ...?backend.pagesAsked[ChatState.search.id]?.skip(since),
];

/// How many reads of Search's thread [backend] was asked for.
int askedOf(FakeBackend backend) =>
    backend.pagesAsked[ChatState.search.id]?.length ?? 0;

/// Opens Search on [backend] on the desktop, scrolled up a little.
Future<void> openScrolledUp(WidgetTester tester, FakeBackend backend) async {
  await openSearch(tester, backend);
  await scrollThreadUp(tester);
  await settle(tester);
}

/// Opens Search on [backend] on the phone, scrolled up a little, its thumb
/// showing.
Future<void> openScrolledUpOnThePhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await tester.drag(find.byType(ThreadView), const Offset(0, 200));
  await settle(tester);
}

/// Moves [pointer], holding the open thread's thumb, up a little at a time
/// until the label beside it names [day], then a step further into it, and
/// holds it there.
Future<void> upUntilItNames(
  WidgetTester tester,
  TestGesture pointer,
  String day,
) async {
  bool names() {
    final says = labelSays(tester);
    return says == day || says.startsWith('$day ');
  }

  for (var step = 0; step < 300 && !names(); step++) {
    await pointer.moveBy(const Offset(0, -4));
    await tester.pump();
  }
  await pointer.moveBy(const Offset(0, -4));
  await tester.pump();
}

/// Takes the open thread's thumb with a mouse and drags it up until the
/// label beside it names [day], holding it there: the mouse that holds it.
Future<TestGesture> dragTheThumbTo(WidgetTester tester, String day) async {
  final mouse = await takeTheThumb(tester);
  await upUntilItNames(tester, mouse, day);
  return mouse;
}

/// Holds the open thread's thumb on the phone and drags it up until the
/// label beside it names [day], holding it there: the touch that holds it.
Future<TestGesture> holdTheThumbTo(WidgetTester tester, String day) async {
  final touch = await holdTheThumb(tester);
  await upUntilItNames(tester, touch, day);
  return touch;
}

/// Lets go of the thumb that [pointer] holds.
Future<void> letGo(WidgetTester tester, TestGesture pointer) async {
  await pointer.up();
  await tester.pump();
}

/// Search open on the desktop on [backend], opened at Oct 29 by letting go
/// of its thumb there, the thread resting there.
Future<void> openAtOct29(WidgetTester tester, FakeBackend backend) async {
  await openScrolledUp(tester, backend);
  final mouse = await dragTheThumbTo(tester, 'Oct 29');
  await letGo(tester, mouse);
  await deliver(tester);
  await settle(tester);
  await mouse.removePointer();
}

/// Whether the thread rests at its end, [text] the lowest of what it draws
/// and in view.
void expectEndedBy(WidgetTester tester, String text) {
  final position = threadScroll(tester);
  final thread = tester.getRect(find.byType(ThreadView));
  final last = tester.getRect(inThread(text));
  expect(position.pixels, moreOrLessEquals(position.minScrollExtent));
  expect(last.bottom, lessThan(thread.bottom));
  expect(
    tester.getRect(inThread('Nov 6, message 30')).bottom,
    lessThanOrEqualTo(last.bottom),
  );
}

/// The days of the messages under the thread's fade, by their words.
List<String> daysUnderTheFade(WidgetTester tester) {
  final thread = tester.getRect(find.byType(ThreadView));
  return [
    for (final message
        in find
            .descendant(
              of: find.byType(ThreadView),
              matching: find.textContaining(', message '),
            )
            .evaluate())
      if (tester.getRect(find.byWidget(message.widget)).top case final at
          when at >= thread.top && at <= thread.top + 3 * threadFade)
        switch (message.widget) {
          Text(:final data?) => data,
          Text(:final textSpan?) => textSpan.toPlainText(),
          _ => '',
        }.split(',').first,
  ];
}

/// Scrolls the thread down through what's read, as you drag it, until the
/// foot ends it and the button to the latest has gone, at most [times]
/// drags.
Future<void> scrollDownToTheEnd(WidgetTester tester, {int times = 30}) async {
  for (var drag = 0; drag < times; drag++) {
    await tester.drag(find.byType(ThreadView), const Offset(0, -1500));
    await settle(tester);
    if (buttonShown(tester) == 0) return;
  }
}

/// Scrolls the thread down to the foot of what's read away from the chat's
/// foot, as far down as it goes, dragging it a little at a time, and lets
/// it rest.
Future<void> scrollToItsFoot(WidgetTester tester) async {
  final drag = await tester.startGesture(
    tester.getCenter(find.byType(ThreadView)),
  );
  for (var step = 0; step < 40; step++) {
    final position = threadScroll(tester);
    if (position.pixels <= position.minScrollExtent) break;
    await drag.moveBy(const Offset(0, -500));
    await tester.pump();
  }
  await drag.up();
  await settle(tester);
}

/// The agent's word that comes as you read Oct 29.
final word = AgentMessage(
  id: 'word',
  at: DateTime(2026, 11, 6, 20),
  text: 'Done with the index, it is pushed.',
);

void main() {
  group(
    'Given Search open on the desktop, twenty days of thirty messages, its newest page read, scrolled up a little,',
    () {
      testWidgets(
        'when you drag its thumb up until it names Oct 29, five pages up, and let go, '
        'then the thread reads its page and the page either side of it, and none between.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);
          final before = askedOf(backend);

          final mouse = await dragTheThumbTo(tester, 'Oct 29');
          await letGo(tester, mouse);
          await deliver(tester);
          await settle(tester);

          expect(askedSince(backend, before), ['300', '350', '400']);
        },
      );

      testWidgets(
        'when you drag its thumb up until it names Oct 29 and let go, its pages taking their time, '
        "then the history's line stands above what's read while they come.",
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);
          final held = Completer<void>();
          backend.threadReadsWait[ChatState.search.id] = held.future;

          final mouse = await dragTheThumbTo(tester, 'Oct 29');
          await letGo(tester, mouse);
          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);
          final waits = find.byType(HistoryOnItsWay).evaluate().length;
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(waits, 1);
        },
      );

      testWidgets(
        'when you drag its thumb up until it names Oct 29 and let go, '
        'then the thread opens there, a message of Oct 29 under its fade.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);

          final mouse = await dragTheThumbTo(tester, 'Oct 29');
          await letGo(tester, mouse);
          await deliver(tester);
          await settle(tester);

          expect(daysUnderTheFade(tester), ['Oct 29']);
        },
      );

      testWidgets(
        'when you drag its thumb up until it names Oct 29 and let go, and its pages come, '
        'then midway the thread is gliding from near where it lands to it.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);

          final mouse = await dragTheThumbTo(tester, 'Oct 29');
          await letGo(tester, mouse);
          await deliver(tester);
          final near = threadScroll(tester).pixels;
          await tester.pump(midMotion);
          final midway = threadScroll(tester).pixels;
          await tester.pump(motionLimit);
          final landed = threadScroll(tester).pixels;

          expect((near - landed).abs(), greaterThan(threadFade));
          expect(
            midway,
            inExclusiveRange(math.min(near, landed), math.max(near, landed)),
          );
        },
      );

      testWidgets(
        'when you drag its thumb up until it names Oct 29 and let go, and its pages come, '
        "then by motion.md's limit the thread rests where it landed, a message of Oct 29 under its fade.",
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);

          final mouse = await dragTheThumbTo(tester, 'Oct 29');
          await letGo(tester, mouse);
          await deliver(tester);
          await tester.pump(motionLimit);
          final landed = threadScroll(tester).pixels;
          final under = daysUnderTheFade(tester);
          await tester.pump(midMotion);

          expect(threadScroll(tester).pixels, landed);
          expect(under, ['Oct 29']);
        },
      );

      testWidgets(
        'when you drag its thumb up until it names Oct 29 and hold it there a second, '
        'then the thread reads no page while you hold it.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);
          final before = askedOf(backend);

          final mouse = await dragTheThumbTo(tester, 'Oct 29');
          for (var frame = 0; frame < 10; frame++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final whileHeld = askedSince(backend, before);
          await letGo(tester, mouse);
          await settle(tester);

          expect(whileHeld, isEmpty);
        },
      );

      testWidgets(
        'when you drag its thumb up a little, within what is read, and let go, '
        'then the thread stays where you let it go, and reads no page.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);
          final before = askedOf(backend);

          final mouse = await takeTheThumb(tester);
          await mouse.moveBy(const Offset(0, -6));
          await tester.pump();
          final dragged = threadScroll(tester).pixels;
          await letGo(tester, mouse);
          await deliver(tester);
          await settle(tester);

          expect(threadScroll(tester).pixels, dragged);
          expect(askedSince(backend, before), isEmpty);
        },
      );

      testWidgets(
        'when you drag its thumb up until it names Oct 29 and let go, and before its pages come drag it down to its foot and let go, '
        'then the thread stays on Today as they come.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUp(tester, backend);
          final held = Completer<void>();
          backend.threadReadsWait[ChatState.search.id] = held.future;
          final far = await dragTheThumbTo(tester, 'Oct 29');
          await letGo(tester, far);
          await far.removePointer();

          final back = await takeTheThumb(tester);
          await back.moveBy(const Offset(0, 2000));
          await tester.pump();
          await letGo(tester, back);
          await settle(tester);
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(daysUnderTheFade(tester), ['Nov 6']);
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, twenty days of thirty messages, scrolled up a little, the system asking for no animations, '
    'when you drag its thumb up until it names Oct 29 and let go, and its pages come, '
    'then one frame after, a message of Oct 29 stands under the fade, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = longSearch();
      await openScrolledUp(tester, backend);

      final mouse = await dragTheThumbTo(tester, 'Oct 29');
      await letGo(tester, mouse);
      await deliver(tester);
      await tester.pump();

      expect(daysUnderTheFade(tester), ['Oct 29']);
      expect(moving(tester), isFalse);
    },
  );

  group(
    'Given Search open on the desktop, twenty days of thirty messages, opened at Oct 29 by letting go of its thumb there,',
    () {
      testWidgets(
        'when you scroll down through it to its end, '
        "then the thread reads each page after it in turn, by its cursor, up to the foot's.",
        (tester) async {
          final backend = longSearch();
          await openAtOct29(tester, backend);
          final before = askedOf(backend);

          await scrollDownToTheEnd(tester);

          expect(askedSince(backend, before), ['450', '500', '550']);
        },
      );

      testWidgets(
        'when you scroll down through it to its end and the agent writes, '
        'then its word opens in at the end of the thread.',
        (tester) async {
          final backend = longSearch();
          await openAtOct29(tester, backend);
          await scrollDownToTheEnd(tester);

          backend.write(ChatState.search.id, [word]);
          await deliver(tester);
          await settle(tester);

          expectEndedBy(tester, word.text);
        },
      );

      testWidgets('when the page after it comes in as you rest at its foot, '
          'then what you read stays where it is.', (tester) async {
        final backend = longSearch();
        await openAtOct29(tester, backend);
        final held = Completer<void>();
        backend.threadReadsWait[ChatState.search.id] = held.future;
        await scrollToItsFoot(tester);
        final read = tester.getRect(inThread('Oct 31, message 9'));

        held.complete();
        await deliver(tester);
        await tester.pump();

        expect(
          tester.getRect(inThread('Oct 31, message 9')),
          rectMoreOrLessEquals(read, epsilon: .5),
        );
      });

      testWidgets(
        'when the page after it comes in as you drag down to its foot, '
        'then what you read still goes with your drag.',
        (tester) async {
          final backend = longSearch();
          await openAtOct29(tester, backend);
          final held = Completer<void>();
          backend.threadReadsWait[ChatState.search.id] = held.future;
          final drag = await tester.startGesture(
            tester.getCenter(find.byType(ThreadView)),
          );
          while (threadScroll(tester).pixels > 400) {
            await drag.moveBy(const Offset(0, -300));
            await tester.pump();
          }
          held.complete();
          await deliver(tester);
          final read = tester.getRect(inThread('Oct 31, message 1'));

          await drag.moveBy(const Offset(0, 40));
          await tester.pump();
          final moved = tester.getRect(inThread('Oct 31, message 1'));
          await drag.up();
          await settle(tester);

          expect(moved.top - read.top, moreOrLessEquals(40, epsilon: .5));
        },
      );

      testWidgets('when the agent writes, '
          'then its word waits below, out of the thread.', (tester) async {
        final backend = longSearch();
        await openAtOct29(tester, backend);

        backend.write(ChatState.search.id, [word]);
        await deliver(tester);
        await settle(tester);

        expect(inThread(word.text), findsNothing);
      });

      testWidgets('when the agent writes, '
          'then the button to the latest shows its dot.', (tester) async {
        final backend = longSearch();
        await openAtOct29(tester, backend);

        backend.write(ChatState.search.id, [word]);
        await deliver(tester);
        await settle(tester);

        expect((buttonShown(tester), dotShown(tester)), (1, 1));
      });

      testWidgets('when the agent writes and you tap the button to the latest, '
          'then the foot opens, its word ending the thread.', (tester) async {
        final backend = longSearch();
        await openAtOct29(tester, backend);
        backend.write(ChatState.search.id, [word]);
        await deliver(tester);
        await settle(tester);

        await tester.tap(toTheLatest);
        await settle(tester);

        expectEndedBy(tester, word.text);
      });

      testWidgets('when you tap the button to the latest, '
          'then the foot opens without reading a page.', (tester) async {
        final backend = longSearch();
        await openAtOct29(tester, backend);
        final before = askedOf(backend);

        await tester.tap(toTheLatest);
        await settle(tester);

        expect(askedSince(backend, before), isEmpty);
        expectEndedBy(tester, 'Nov 6, message 30');
      });
    },
  );

  group(
    'Given Search open on the phone, twenty days of thirty messages, scrolled up a little,',
    () {
      testWidgets(
        'when you hold its thumb and drag it up until it names Nov 1, '
        'then the thread reads no page while you drag it.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUpOnThePhone(tester, backend);
          final before = askedOf(backend);

          final touch = await holdTheThumbTo(tester, 'Nov 1');
          final whileDragged = askedSince(backend, before);
          await letGo(tester, touch);
          await settle(tester);

          expect(whileDragged, isEmpty);
        },
      );

      testWidgets(
        'when you hold its thumb, drag it up until it names Nov 1 and let go, '
        'then the thread reads the page that holds it and the page either side of it, and none between.',
        (tester) async {
          final backend = longSearch();
          await openScrolledUpOnThePhone(tester, backend);
          final before = askedOf(backend);

          final touch = await holdTheThumbTo(tester, 'Nov 1');
          await letGo(tester, touch);
          await deliver(tester);
          await settle(tester);

          expect(askedSince(backend, before), ['400', '450', '500']);
        },
      );

      testWidgets(
        'when you hold its thumb, drag it up until it names Nov 1 and let go, '
        'then the thread opens there, a message of Nov 1 under its fade.',
        (tester) async {
          await openScrolledUpOnThePhone(tester, longSearch());

          final touch = await holdTheThumbTo(tester, 'Nov 1');
          await letGo(tester, touch);
          await deliver(tester);
          await settle(tester);

          expect(daysUnderTheFade(tester), ['Nov 1']);
        },
      );

      testWidgets(
        'when you hold its thumb, drag it up until it names Yesterday and let go, '
        'then the thread opens on Yesterday, a message of Nov 5 under its fade.',
        (tester) async {
          await openScrolledUpOnThePhone(tester, longSearch());

          final touch = await holdTheThumbTo(tester, 'Yesterday');
          await letGo(tester, touch);
          await deliver(tester);
          await settle(tester);

          expect(daysUnderTheFade(tester), ['Nov 5']);
        },
      );
    },
  );

  group(
    'Given Search open on the desktop, twenty days of thirty messages, opened at Oct 29 by letting go of its thumb there,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openAtOct29(tester, longSearch());

        expect(await captureWindow(tester, 'a107/far.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openAtOct29(tester, longSearch());

        expect(await captureWindow(tester, 'a107/far.dark'), desktopDrawing);
      });
    },
  );
}
