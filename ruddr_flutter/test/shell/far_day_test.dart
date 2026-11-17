import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/day_line.dart';
import 'package:ruddr_flutter/src/shell/history_wait.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../widgets/quiet_scrollbar_test.dart' show aMouse;
import 'scrollbar_test.dart';
import 'thread_view_test.dart' show inThread;
import 'to_the_latest_test.dart' show buttonShown, dotShown, toTheLatest;

// A day far up a long chat opens at once (A106; design page 18, scroll/p1
// A): a click on a day the thread doesn't hold, or letting go of the line
// above what it holds, reads the stretch of the chat's map that holds it,
// by its cursor, and the stretches either side, and none between, the
// history's line standing while they come, and lands on the day's first
// message. From there, scrolling down reads the pages after it, each by
// its stretch's cursor, up to the foot, and a page that comes in below
// moves nothing on screen. What arrives meanwhile waits below, and the
// button to the latest opens the foot.
//
// Search here holds twenty days of thirty messages each, from Oct 18 to
// today, Nov 6: twelve pages of fifty, its newest read as it opens, each
// page's cursor where it ends, as the fake backend reads them. Oct 29's
// first message is on the page that ends at 350, five pages up from the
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

/// Opens Search on [backend], scrolled up a little, its line of days
/// showing, the pointer resting on it.
Future<TestGesture> openOnTheLine(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openSearch(tester, backend);
  await scrollThreadUp(tester);
  await settle(tester);
  final mouse = await aMouse(tester);
  await mouse.moveTo(tester.getCenter(dayName('Oct 29')));
  await tester.pump();
  return mouse;
}

/// Clicks the day [name] on the line, with [mouse] resting on it.
Future<void> clickDay(
  WidgetTester tester,
  TestGesture mouse,
  String name,
) async {
  await mouse.moveTo(tester.getCenter(dayName(name)));
  await tester.pump();
  await mouse.down(tester.getCenter(dayName(name)));
  await mouse.up();
  await tester.pump();
}

/// Drags the stretch on screen with [mouse] up the line to the middle of
/// Oct 30, and holds it there.
Future<void> dragToOct30(WidgetTester tester, TestGesture mouse) async {
  final here = tester.getCenter(stretchOnTheLine);
  final top = tester.getTopLeft(stretchOnTheLine).dy + 6;
  final to =
      (tester.getCenter(dayName('Oct 30')).dy +
          tester.getCenter(dayName('Oct 31')).dy) /
      2;
  await mouse.moveTo(here);
  await tester.pump();
  await mouse.down(here);
  await mouse.moveBy(Offset(0, to - top));
  await tester.pump();
}

/// Drags the stretch on screen with [mouse] up the line to the middle of
/// Oct 30, and lets go.
Future<void> letGoAtOct30(WidgetTester tester, TestGesture mouse) async {
  await dragToOct30(tester, mouse);
  await mouse.up();
  await tester.pump();
}

/// Search open on the phone on [backend], flung up so that its handle
/// shows.
Future<void> flungOnThePhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
  await tester.fling(find.byType(ThreadView), const Offset(0, 300), 3000);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Drags the phone's handle up the line to the middle of Nov 1, the
/// eighth of the days the phone's line lines up, and holds it there.
Future<TestGesture> dragHandleToNov1(WidgetTester tester) =>
    _dragHandleTo(tester, 7);

/// Drags the phone's handle up the line to the middle of Yesterday, Nov 5,
/// the twelfth of the days the phone's line lines up, whose first message
/// is above what's read, and holds it there.
Future<TestGesture> dragHandleToYesterday(WidgetTester tester) =>
    _dragHandleTo(tester, 11);

/// Drags the phone's handle up the line to the middle of its [unit]th
/// day, from the oldest, and holds it there.
Future<TestGesture> _dragHandleTo(WidgetTester tester, int unit) async {
  final handle = await tester.startGesture(tester.getCenter(stretchOnTheLine));
  await handle.moveBy(const Offset(0, -30));
  await tester.pump();
  await handle.moveBy(const Offset(0, -30));
  await tester.pump();
  final line = lineDrawn(tester)!;
  await handle.moveBy(
    Offset(0, (line.tops[unit] + line.tops[unit + 1]) / 2 - line.here!.$1),
  );
  await tester.pump();
  return handle;
}

/// What the line of days names, as the phone's handle is dragged.
List<String> namedOnTheLine(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(DayLine), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Search open on the desktop on [backend], opened at Oct 29 from its
/// line, the thread resting there.
Future<void> openAtOct29(WidgetTester tester, FakeBackend backend) async {
  final mouse = await openOnTheLine(tester, backend);
  await clickDay(tester, mouse, 'Oct 29');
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

/// How far below the thread's top the text [text] in it starts.
double belowTheTop(WidgetTester tester, String text) =>
    tester.getRect(inThread(text)).top -
    tester.getRect(find.byType(ThreadView)).top;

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
        'when you click Oct 29, five pages up, '
        'then the thread reads its page and the page either side of it, and none between.',
        (tester) async {
          final backend = longSearch();
          final mouse = await openOnTheLine(tester, backend);
          final before = askedOf(backend);

          await clickDay(tester, mouse, 'Oct 29');
          await deliver(tester);
          await settle(tester);

          expect(askedSince(backend, before), ['300', '350', '400']);
        },
      );

      testWidgets('when you click Oct 29 and its pages take their time, '
          "then the history's line stands above what's read while they come.", (
        tester,
      ) async {
        final backend = longSearch();
        final mouse = await openOnTheLine(tester, backend);
        final held = Completer<void>();
        backend.threadReadsWait[ChatState.search.id] = held.future;

        await clickDay(tester, mouse, 'Oct 29');
        await tester.pump(onItsWayAfter);
        await tester.pump(motionLimit);
        final waits = find.byType(HistoryOnItsWay).evaluate().length;
        held.complete();
        await deliver(tester);
        await settle(tester);

        expect(waits, 1);
      });

      testWidgets('when you click Oct 29, '
          'then the thread lands on its first message, under its fade.', (
        tester,
      ) async {
        final backend = longSearch();
        final mouse = await openOnTheLine(tester, backend);

        await clickDay(tester, mouse, 'Oct 29');
        await deliver(tester);
        await settle(tester);

        expect(
          belowTheTop(tester, 'Oct 29, message 1'),
          inInclusiveRange(0, 3 * threadFade),
        );
      });

      testWidgets(
        'when you click Oct 29 and its pages come, '
        'then midway the thread is gliding from near its first message to it.',
        (tester) async {
          final backend = longSearch();
          final mouse = await openOnTheLine(tester, backend);

          await clickDay(tester, mouse, 'Oct 29');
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

      testWidgets('when you click Oct 29 and its pages come, '
          "then by motion.md's limit the thread rests on its first message.", (
        tester,
      ) async {
        final backend = longSearch();
        final mouse = await openOnTheLine(tester, backend);

        await clickDay(tester, mouse, 'Oct 29');
        await deliver(tester);
        await tester.pump(motionLimit);
        final landed = belowTheTop(tester, 'Oct 29, message 1');
        await tester.pump(midMotion);

        expect(belowTheTop(tester, 'Oct 29, message 1'), landed);
        expect(landed, inInclusiveRange(0, 3 * threadFade));
      });

      testWidgets(
        'when you drag the stretch on screen up the line to the middle of Oct 30 and let go, '
        'then the thread reads the page that holds it and the page either side of it, and none between.',
        (tester) async {
          final backend = longSearch();
          final mouse = await openOnTheLine(tester, backend);
          final before = askedOf(backend);

          await letGoAtOct30(tester, mouse);
          await deliver(tester);
          await settle(tester);

          expect(askedSince(backend, before), ['350', '400', '450']);
        },
      );

      testWidgets(
        'when you drag the stretch on screen up the line to the middle of Oct 30 and hold it there a second, '
        'then the thread reads no page while you hold it.',
        (tester) async {
          final backend = longSearch();
          final mouse = await openOnTheLine(tester, backend);
          final before = askedOf(backend);

          await dragToOct30(tester, mouse);
          for (var frame = 0; frame < 10; frame++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final whileHeld = askedSince(backend, before);
          await mouse.up();
          await settle(tester);

          expect(whileHeld, isEmpty);
        },
      );

      testWidgets('when you click Oct 29, and Today before its pages come, '
          'then the thread stays on Today as they come.', (tester) async {
        final backend = longSearch();
        final mouse = await openOnTheLine(tester, backend);
        final held = Completer<void>();
        backend.threadReadsWait[ChatState.search.id] = held.future;
        await clickDay(tester, mouse, 'Oct 29');

        await clickDay(tester, mouse, 'Today');
        await settle(tester);
        held.complete();
        await deliver(tester);
        await settle(tester);

        expect(daysUnderTheFade(tester), ['Nov 6']);
      });

      testWidgets(
        'when you drag the stretch on screen up the line to the middle of Oct 30 and let go, '
        'then the thread opens there, a message of Oct 30 under its fade.',
        (tester) async {
          final backend = longSearch();
          final mouse = await openOnTheLine(tester, backend);

          await letGoAtOct30(tester, mouse);
          await deliver(tester);
          await settle(tester);

          expect(daysUnderTheFade(tester), ['Oct 30']);
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, twenty days of thirty messages, scrolled up a little, the system asking for no animations, '
    'when you click Oct 29 and its pages come, '
    'then one frame after, its first message stands under the fade, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = longSearch();
      final mouse = await openOnTheLine(tester, backend);

      await clickDay(tester, mouse, 'Oct 29');
      await deliver(tester);
      await tester.pump();

      expect(
        belowTheTop(tester, 'Oct 29, message 1'),
        inInclusiveRange(0, 3 * threadFade),
      );
      expect(moving(tester), isFalse);
    },
  );

  group(
    'Given Search open on the desktop, twenty days of thirty messages, opened at Oct 29 from its line,',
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
    'Given Search open on the phone, twenty days of thirty messages, its handle brought by a fling,',
    () {
      testWidgets('when you drag the handle up the line to Nov 1, '
          'then the day beside it is Nov 1.', (tester) async {
        await flungOnThePhone(tester, longSearch());

        final handle = await dragHandleToNov1(tester);
        final named = namedOnTheLine(tester);
        await handle.up();
        await settle(tester);

        expect(named, ['Nov 1']);
      });

      testWidgets('when you drag the handle up the line to Nov 1, '
          'then the thread reads no page while you drag it.', (tester) async {
        final backend = longSearch();
        await flungOnThePhone(tester, backend);
        final before = askedOf(backend);

        final handle = await dragHandleToNov1(tester);
        final whileDragged = askedSince(backend, before);
        await handle.up();
        await settle(tester);

        expect(whileDragged, isEmpty);
      });

      testWidgets(
        'when you drag the handle up the line to Nov 1 and let go, '
        'then the thread reads the page that holds it and the page either side of it, and none between.',
        (tester) async {
          final backend = longSearch();
          await flungOnThePhone(tester, backend);
          final before = askedOf(backend);

          final handle = await dragHandleToNov1(tester);
          await handle.up();
          await deliver(tester);
          await settle(tester);

          expect(askedSince(backend, before), ['400', '450', '500']);
        },
      );

      testWidgets(
        'when you drag the handle up the line to Yesterday and hold it there, '
        'then the day beside it is Yesterday.',
        (tester) async {
          await flungOnThePhone(tester, longSearch());

          final handle = await dragHandleToYesterday(tester);
          await settle(tester);
          final named = namedOnTheLine(tester);
          await handle.up();
          await settle(tester);

          expect(named, ['Yesterday']);
        },
      );

      testWidgets(
        'when you drag the handle up the line to Yesterday, hold it there and let go, '
        'then the thread opens on Yesterday, a message of Nov 5 under its fade.',
        (tester) async {
          await flungOnThePhone(tester, longSearch());

          final handle = await dragHandleToYesterday(tester);
          await settle(tester);
          await handle.up();
          await deliver(tester);
          await settle(tester);

          expect(daysUnderTheFade(tester), ['Nov 5']);
        },
      );

      testWidgets('when you drag the handle up the line to Nov 1 and let go, '
          'then the thread opens there, a message of Nov 1 under its fade.', (
        tester,
      ) async {
        await flungOnThePhone(tester, longSearch());

        final handle = await dragHandleToNov1(tester);
        await handle.up();
        await deliver(tester);
        await settle(tester);

        expect(daysUnderTheFade(tester), ['Nov 1']);
      });
    },
  );

  group(
    'Given Search open on the desktop, twenty days of thirty messages, opened at Oct 29 from its line, the pointer resting on the line,',
    () {
      Future<void> onOct29(WidgetTester tester) async {
        final backend = longSearch();
        final mouse = await openOnTheLine(tester, backend);
        await clickDay(tester, mouse, 'Oct 29');
        await deliver(tester);
        await settle(tester);
      }

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await onOct29(tester);

        expect(await captureWindow(tester, 'a106/tl.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await onOct29(tester);

        expect(await captureWindow(tester, 'a106/tl.dark'), desktopDrawing);
      });
    },
  );

  group(
    'Given Search open on the desktop, twenty days of thirty messages, opened at Oct 30 by letting go of the line there, the pointer resting on the line,',
    () {
      Future<void> onOct30(WidgetTester tester) async {
        final backend = longSearch();
        final mouse = await openOnTheLine(tester, backend);
        await letGoAtOct30(tester, mouse);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await onOct30(tester);

        expect(await captureWindow(tester, 'a106/drag.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await onOct30(tester);

        expect(await captureWindow(tester, 'a106/drag.dark'), desktopDrawing);
      });
    },
  );
}
