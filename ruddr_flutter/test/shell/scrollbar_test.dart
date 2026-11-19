import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_map.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../widgets/quiet_scrollbar_test.dart'
    show aMouse, bandOf, thumbOf, thumbRect;
import 'thread_view_test.dart' show inThread;

// A chat's thread and its one scrollbar, its thumb alone (scroll.md;
// design page 18; A105, A107): it measures the whole chat from the chat's
// map from the first frame, a page that comes in above changes nothing you
// see, and an estimate that was off glides to its place. Before the map
// comes and after, the one thumb, and nothing beside it. Dragging it
// scrolls, the day and time you'd land on beside it, fading in as you take
// it and out as you let go. On the phone, while it shows, a touch within
// its reach of the edge, around it, takes it, the day alone beside it,
// clear of your finger; a touch further in, or at rest, scrolls the
// thread.

/// The drawing's day, which the thread's newest message is on.
final today = DateTime(2026, 11, 6);

/// [days] days of your messages, up to today's, [perDay] a day half an
/// hour apart from 9:00, the oldest first: `Nov 6 9:00` and so on.
List<ThreadItem> daysOfMessages(int days, {int perDay = 12}) => [
  for (var back = days - 1; back >= 0; back--)
    for (var n = 0; n < perDay; n++)
      YourMessage(
        id: 'd$back-$n',
        at: DateTime(
          today.year,
          today.month,
          today.day - back,
          9,
        ).add(Duration(minutes: 30 * n)),
        text: wordsOf(DateTime(today.year, today.month, today.day - back), n),
      ),
];

/// Words that take a bubble three lines, or so, after a message's own.
const longer =
    'The rest of it runs on past the first line, and past the second as '
    'well, so that the bubble that holds it is drawn three lines tall, or '
    'thereabouts, at the width the thread gives a bubble of yours.';

/// The words of the [n]th message of [day].
String wordsOf(DateTime day, int n) =>
    '${_months[day.month - 1]} ${day.day}, message ${n + 1}';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// [items]' map as the server cuts it (S119): a stretch a page of
/// [pageSize], cut from the newest, the oldest first, each its bubbles and
/// its page's cursor as the fake backend reads it, the newest none; and
/// where each day starts.
ChatMap mapOf(List<ThreadItem> items, {int pageSize = 50}) {
  final stretches = <MapStretch>[];
  final cuts = <int>[];
  for (var end = items.length; end > 0; end -= pageSize) {
    cuts.insert(0, end);
  }
  var start = 0;
  final starts = <int>[];
  for (final end in cuts) {
    final page = items.sublist(start, end);
    starts.add(start);
    stretches.add(
      MapStretch(
        cursor: end == items.length ? null : '$end',
        from: page.first.at,
        to: page.last.at,
        messages: page.length,
      ),
    );
    start = end;
  }
  final days = <MapDay>[];
  String dayOf(DateTime at) =>
      '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';
  for (final (index, item) in items.indexed) {
    final day = dayOf(item.at);
    if (days.isNotEmpty && days.last.day == day) continue;
    final stretch = starts.lastIndexWhere((from) => from <= index);
    days.add(MapDay(day: day, stretch: stretch, itemId: item.id, at: item.at));
  }
  return ChatMap(stretches: stretches, days: days);
}

/// A backend whose Search holds [days] days of messages, and its map.
FakeBackend searchOver(int days, {int perDay = 12, bool olderLonger = false}) {
  final items = [
    for (final item in daysOfMessages(days, perDay: perDay))
      switch (item) {
        YourMessage(:final id, :final at, :final text)
            when olderLonger && at.isBefore(DateTime(2026, 11, 2)) =>
          YourMessage(id: id, at: at, text: '$text. $longer'),
        _ => item,
      },
  ];
  return FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: items},
    clock: drawingClock(),
  )..chatMaps[ChatState.search.id] = mapOf(items);
}

/// Opens Search on the desktop's drawing on [backend].
Future<void> openSearch(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Opens Search on the phone's drawing, twelve days of messages.
Future<void> openOnThePhone(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: searchOver(12));
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Scrolls the open thread up [by], as your wheel or a drag does.
Future<void> scrollThreadUp(WidgetTester tester, [double by = 200]) async {
  await tester.drag(find.byType(ThreadView), Offset(0, by));
  await tester.pump();
}

/// The open thread's thumb, where it's drawn on the screen.
Rect threadThumb(WidgetTester tester) =>
    thumbRect(tester, find.byType(ThreadView));

/// What the open thread's bar measures, as its thumb is drawn.
ScrollPlace placeOf(WidgetTester tester) =>
    thumbOf(tester, find.byType(ThreadView)).place;

/// The label beside the thread's thumb as you drag it.
Finder get theLabel => find.byType(ThumbLabel);

/// What the label beside the thumb says, as it's drawn; nothing while
/// none shows.
String labelSays(WidgetTester tester) => switch (find
    .descendant(of: theLabel, matching: find.byType(RichText))
    .evaluate()
    .firstOrNull
    ?.widget) {
  final RichText text => text.text.toPlainText(),
  _ => '',
};

/// How far the label beside the thumb has faded in.
double labelShown(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.ancestor(of: theLabel, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

/// A mouse that took the open thread's thumb, reaching for it first, and
/// moved it a little so that it holds it.
Future<TestGesture> takeTheThumb(WidgetTester tester) async {
  final mouse = await aMouse(tester);
  await mouse.moveTo(threadThumb(tester).center);
  await tester.pump();
  await mouse.down(threadThumb(tester).center);
  await mouse.moveBy(const Offset(0, -2));
  await tester.pump();
  return mouse;
}

/// A touch that took the open thread's thumb on the phone, at its middle.
Future<TestGesture> holdTheThumb(WidgetTester tester) async {
  final touch = await tester.startGesture(threadThumb(tester).center);
  await tester.pump();
  return touch;
}

/// [rect], where the window draws it, in the open thread's own pixels,
/// which the app's zoom draws bigger.
Rect inThreadPixels(WidgetTester tester, Rect rect) {
  final thread = tester.renderObject<RenderBox>(find.byType(ThreadView));
  return Rect.fromPoints(
    thread.globalToLocal(rect.topLeft),
    thread.globalToLocal(rect.bottomRight),
  );
}

/// The open thread's thumb, in the thread's own pixels.
Rect thumbInThread(WidgetTester tester) =>
    inThreadPixels(tester, threadThumb(tester));

/// Scrolls the open thread up on the phone until its thumb stands in the
/// thread's upper half, clear of the buttons to the latest, then a little
/// more, so that the thumb shows.
Future<void> scrollUpOnThePhone(WidgetTester tester) async {
  final height = tester.getSize(find.byType(ThreadView)).height;
  for (
    var drag = 0;
    drag < 40 && thumbInThread(tester).center.dy > height / 2;
    drag++
  ) {
    await tester.drag(find.byType(ThreadView), const Offset(0, 1500));
    await settle(tester);
  }
  await tester.drag(find.byType(ThreadView), const Offset(0, 40));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// A touch [x] in from the open thread's right edge, level with [y] down
/// it, both in its own pixels, dragged up [by] on the phone, and lifted.
Future<void> dragUpFrom(
  WidgetTester tester, {
  required double x,
  required double y,
  double by = 120,
}) async {
  final thread = tester.renderObject<RenderBox>(find.byType(ThreadView));
  final touch = await tester.startGesture(
    thread.localToGlobal(Offset(thread.size.width - x, y)),
  );
  for (var step = 0; step < 6; step++) {
    await touch.moveBy(Offset(0, -by / 6));
    await tester.pump();
  }
  await touch.up();
  await tester.pump();
}

/// The thread's scroll position.
ScrollPosition threadScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

void main() {
  group(
    'Given Search open on the desktop, twelve days of messages, its newest page read,',
    () {
      testWidgets(
        'when you scroll up a little, '
        'then from the first frame its bar measures the whole chat, as many times what is read as the chat holds of it.',
        (tester) async {
          await openSearch(tester, searchOver(12));

          await scrollThreadUp(tester);

          // Its newest page of 50 read, of the 144 messages the map counts.
          expect(
            placeOf(tester).whole,
            moreOrLessEquals(
              ScrollPlace.of(threadScroll(tester)).whole * 144 / 50,
            ),
          );
        },
      );

      testWidgets('when you scroll up a little, '
          'then its one thumb shows at the edge, and nothing beside it.', (
        tester,
      ) async {
        await openSearch(tester, searchOver(12));

        await scrollThreadUp(tester);
        await settle(tester);

        expect(bandOf(find.byType(ThreadView)), findsOneWidget);
        expect(thumbOf(tester, find.byType(ThreadView)).shown, 1);
        expect(theLabel, findsNothing);
      });

      testWidgets('when you drag its thumb up, '
          'then the thread scrolls up with it.', (tester) async {
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final pixels = threadScroll(tester).pixels;

        final mouse = await takeTheThumb(tester);
        await mouse.moveBy(const Offset(0, -20));
        await tester.pump();
        final scrolled = threadScroll(tester).pixels;
        await mouse.up();

        expect(scrolled, greaterThan(pixels));
      });

      testWidgets(
        'when you drag its thumb up to the top of its track, '
        "then beside it the label says the chat's first day and time, Oct 26 09:00.",
        (tester) async {
          await openSearch(tester, searchOver(12));
          await scrollThreadUp(tester);
          await settle(tester);

          final mouse = await takeTheThumb(tester);
          await mouse.moveBy(const Offset(0, -2000));
          await tester.pump();
          await tester.pump(motionLimit);
          final says = labelSays(tester);
          await mouse.up();

          expect(says, 'Oct 26  09:00');
        },
      );

      testWidgets('when you drag its thumb up to the top of its track, '
          'then the label stands left of the thumb, level with its middle.', (
        tester,
      ) async {
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);

        final mouse = await takeTheThumb(tester);
        await mouse.moveBy(const Offset(0, -2000));
        await settle(tester);
        final label = tester.getRect(theLabel);
        final thumb = threadThumb(tester);
        await mouse.up();

        expect(label.center.dy, moreOrLessEquals(thumb.center.dy));
        expect(label.right, lessThan(thumb.left));
      });

      testWidgets('when you take its thumb, '
          'then midway the label is fading in.', (tester) async {
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);

        final mouse = await takeTheThumb(tester);
        await tester.pump(midMotion);
        final midway = labelShown(tester);
        await mouse.up();

        expect(midway, inExclusiveRange(0, 1));
      });

      testWidgets('when you take its thumb, '
          "then by motion.md's limit the label is whole.", (tester) async {
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);

        final mouse = await takeTheThumb(tester);
        await tester.pump(motionLimit);
        final shown = labelShown(tester);
        await mouse.up();

        expect(shown, 1);
      });

      testWidgets('when you take its thumb and let it go, '
          'then midway the label is fading out.', (tester) async {
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await takeTheThumb(tester);
        await tester.pump(motionLimit);

        await mouse.up();
        await tester.pump();
        await tester.pump(midMotion);

        expect(labelShown(tester), inExclusiveRange(0, 1));
      });

      testWidgets('when you take its thumb and let it go, '
          "then by motion.md's limit the label is gone.", (tester) async {
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await takeTheThumb(tester);
        await tester.pump(motionLimit);

        await mouse.up();
        await tester.pump();
        await tester.pump(motionLimit);

        expect(theLabel, findsNothing);
      });
    },
  );

  testWidgets(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, the system asking for no animations, '
    'when you take its thumb, '
    'then one frame after, the label beside it is whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openSearch(tester, searchOver(12));
      await scrollThreadUp(tester);
      await settle(tester);

      final mouse = await takeTheThumb(tester);
      await tester.pump();
      final shown = labelShown(tester);
      final still = !moving(tester);
      await mouse.up();

      expect((shown: shown, still: still), (shown: 1, still: true));
    },
  );

  group(
    "Given Search opening on the desktop, twelve days of messages, its map's read held,",
    () {
      testWidgets(
        'when you scroll up a little before its map comes, '
        'then its thread shows one thumb at the edge, and nothing beside it.',
        (tester) async {
          final backend = searchOver(12);
          final map = Completer<void>();
          backend.chatMapWaits[ChatState.search.id] = map.future;
          await openSearch(tester, backend);

          await scrollThreadUp(tester);
          await settle(tester);
          final bands = bandOf(find.byType(ThreadView)).evaluate().length;
          final shown = thumbOf(tester, find.byType(ThreadView)).shown;
          final labels = theLabel.evaluate().length;
          map.complete();
          await deliver(tester);

          expect(
            (bands: bands, shown: shown, labels: labels),
            (bands: 1, shown: 1.0, labels: 0),
          );
        },
      );

      testWidgets(
        'when you scroll up a little and drag its thumb to the top of its track before its map comes, '
        'then beside it the label names the oldest message read, Nov 2 14:00.',
        (tester) async {
          final backend = searchOver(12);
          final map = Completer<void>();
          backend.chatMapWaits[ChatState.search.id] = map.future;
          await openSearch(tester, backend);

          await scrollThreadUp(tester);
          await settle(tester);
          final mouse = await takeTheThumb(tester);
          await mouse.moveBy(const Offset(0, -2000));
          await tester.pump();
          await tester.pump(motionLimit);
          final says = labelSays(tester);
          await mouse.up();
          map.complete();
          await deliver(tester);

          expect(says, 'Nov 2  14:00');
        },
      );

      testWidgets(
        'when its map comes and you scroll up a little, '
        'then its thread shows the same one thumb, measuring the whole chat.',
        (tester) async {
          final backend = searchOver(12);
          final map = Completer<void>();
          backend.chatMapWaits[ChatState.search.id] = map.future;
          await openSearch(tester, backend);

          map.complete();
          await deliver(tester);
          await settle(tester);
          await scrollThreadUp(tester);
          await settle(tester);

          expect(bandOf(find.byType(ThreadView)), findsOneWidget);
          expect(thumbOf(tester, find.byType(ThreadView)).shown, 1);
          expect(theLabel, findsNothing);
          expect(
            placeOf(tester).whole,
            moreOrLessEquals(
              ScrollPlace.of(threadScroll(tester)).whole * 144 / 50,
            ),
          );
        },
      );
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, those before Nov 2 three lines tall, which its map counts as one, scrolled up to the top of its newest page, the page before on its way,',
    () {
      // Returns the page's hold, what you read, and where the thumb is
      // drawn.
      Future<(Completer<void>, Rect, double)> upToThePageBefore(
        WidgetTester tester,
      ) async {
        final backend = searchOver(12, olderLonger: true);
        await openSearch(tester, backend);
        final held = Completer<void>();
        backend.threadReadsWait[ChatState.search.id] = held.future;
        final position = threadScroll(tester);
        await tester.drag(
          find.byType(ThreadView),
          Offset(0, position.maxScrollExtent - position.pixels),
        );
        // The bar still shows as the page comes, as it does when a page
        // comes soon after you scroll up for it.
        await tester.pump();
        await tester.pump(motionLimit);
        return (
          held,
          tester.getRect(inThread('Nov 3, message 8')),
          threadThumb(tester).top,
        );
      }

      testWidgets('when the page comes, '
          'then what you read stays where it is.', (tester) async {
        final (held, read, _) = await upToThePageBefore(tester);

        held.complete();
        await deliver(tester);
        await tester.pump();

        expect(tester.getRect(inThread('Nov 3, message 8')), read);
      });

      testWidgets('when the page comes, '
          'then at first the thumb stands where it was drawn.', (tester) async {
        final (held, _, was) = await upToThePageBefore(tester);

        held.complete();
        await deliver(tester);
        await tester.pump();

        expect(threadThumb(tester).top, moreOrLessEquals(was, epsilon: .5));
      });

      testWidgets(
        'when the page comes, '
        'then midway the thumb is gliding from where it was to where it rests.',
        (tester) async {
          final (held, _, was) = await upToThePageBefore(tester);

          held.complete();
          await deliver(tester);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = threadThumb(tester).top;
          await tester.pump(motionLimit);
          final rests = threadThumb(tester).top;

          expect(rests, isNot(moreOrLessEquals(was, epsilon: 2)));
          expect(
            midway,
            inExclusiveRange(math.min(was, rests), math.max(was, rests)),
          );
        },
      );

      testWidgets(
        'when the page comes, '
        "then by motion.md's limit the thumb rests where the measure now puts it.",
        (tester) async {
          final (held, _, _) = await upToThePageBefore(tester);

          held.complete();
          await deliver(tester);
          await tester.pump();
          await tester.pump(motionLimit);
          final atTheLimit = threadThumb(tester).top;
          await tester.pump(midMotion);

          expect(threadThumb(tester).top, atTheLimit);
        },
      );
    },
  );

  group('Given Search open on the phone, twelve days of messages,', () {
    testWidgets('when you scroll it up, '
        "then the phone's thumb shows at the edge.", (tester) async {
      await openOnThePhone(tester);

      await tester.drag(find.byType(ThreadView), const Offset(0, 200));
      await settle(tester);

      expect(
        thumbOf(tester, find.byType(ThreadView)).thickness,
        ScrollThumbPainter.phoneThin,
      );
      expect(thumbOf(tester, find.byType(ThreadView)).shown, 1);
    });

    testWidgets(
      'when you scroll it up and touch it 40 px in from the edge, level with the thumb, and drag up, '
      'then the thumb takes the touch, the thread going up toward its oldest.',
      (tester) async {
        await openOnThePhone(tester);
        await scrollUpOnThePhone(tester);
        final pixels = threadScroll(tester).pixels;

        await dragUpFrom(tester, x: 40, y: thumbInThread(tester).center.dy);

        expect(threadScroll(tester).pixels, greaterThan(pixels));
      },
    );

    testWidgets(
      'when you scroll it up and touch it 60 px in from the edge, level with the thumb, and drag up, '
      'then the thread takes the touch, going down toward its latest with your finger.',
      (tester) async {
        await openOnThePhone(tester);
        await scrollUpOnThePhone(tester);
        final pixels = threadScroll(tester).pixels;

        await dragUpFrom(tester, x: 60, y: thumbInThread(tester).center.dy);

        expect(threadScroll(tester).pixels, lessThan(pixels));
      },
    );

    testWidgets(
      'when you scroll it up, let its thumb fade, and touch it 40 px in from the edge, where the thumb was, and drag up, '
      'then the thread takes the touch, going down toward its latest with your finger.',
      (tester) async {
        await openOnThePhone(tester);
        await scrollUpOnThePhone(tester);
        final y = thumbInThread(tester).center.dy;
        await tester.pump(QuietScrollbar.stays);
        await tester.pump(motionLimit);
        final pixels = threadScroll(tester).pixels;

        await dragUpFrom(tester, x: 40, y: y);

        expect(threadScroll(tester).pixels, lessThan(pixels));
      },
    );

    testWidgets(
      'when you scroll it up, hold its thumb and drag it to the top of its track, '
      "then beside it the label says the chat's first day alone, Oct 26.",
      (tester) async {
        await openOnThePhone(tester);
        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await settle(tester);

        final touch = await holdTheThumb(tester);
        await touch.moveBy(const Offset(0, -2000));
        await tester.pump();
        await tester.pump(motionLimit);
        final says = labelSays(tester);
        await touch.up();

        expect(says, 'Oct 26');
      },
    );

    testWidgets(
      'when you scroll it up, hold its thumb and drag it to the top of its track, '
      'then the label stands clear of your finger, its right edge as far in from the edge as the phone keeps it, level with the thumb.',
      (tester) async {
        await openOnThePhone(tester);
        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await settle(tester);

        final touch = await holdTheThumb(tester);
        await touch.moveBy(const Offset(0, -2000));
        await settle(tester);
        final label = inThreadPixels(tester, tester.getRect(theLabel));
        final thumb = thumbInThread(tester);
        final width = tester.getSize(find.byType(ThreadView)).width;
        await touch.up();

        expect(
          width - label.right,
          moreOrLessEquals(QuietScrollbar.phoneLabelIn),
        );
        expect(label.center.dy, moreOrLessEquals(thumb.center.dy));
      },
    );
  });

  group(
    'Given Search open on the phone, twenty days of thirty messages, its thumb at its shortest,',
    () {
      testWidgets(
        "when you scroll it up and touch it 40 px in from the edge, just within half the reach above the thumb's middle, and drag up, "
        'then the thumb takes the touch, the thread going up toward its oldest.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: searchOver(20, perDay: 30));
          await showChat(tester, ChatState.search.id);
          await settle(tester);
          await scrollUpOnThePhone(tester);
          final thumb = thumbInThread(tester);
          final pixels = threadScroll(tester).pixels;

          await dragUpFrom(
            tester,
            x: 40,
            y: thumb.center.dy - QuietScrollbar.phoneReach / 2 + 1,
          );

          expect(thumb.height, lessThan(QuietScrollbar.phoneReach));
          expect(threadScroll(tester).pixels, greaterThan(pixels));
        },
      );

      testWidgets(
        "when you scroll it up and touch it 40 px in from the edge, just within half the reach below the thumb's middle, and drag up, "
        'then the thumb takes the touch, the thread going up toward its oldest.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: searchOver(20, perDay: 30));
          await showChat(tester, ChatState.search.id);
          await settle(tester);
          await scrollUpOnThePhone(tester);
          final thumb = thumbInThread(tester);
          final pixels = threadScroll(tester).pixels;

          await dragUpFrom(
            tester,
            x: 40,
            y: thumb.center.dy + QuietScrollbar.phoneReach / 2 - 1,
          );

          expect(thumb.height, lessThan(QuietScrollbar.phoneReach));
          expect(threadScroll(tester).pixels, greaterThan(pixels));
        },
      );
    },
  );

  // Captures beside page 18's states (`design/scroll/index.html`): the
  // thumb, as every list draws it, a chat's thread with or without its map.
  group(
    'Given Search open on the desktop, twelve days of messages, at rest,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, searchOver(12));

        expect(await captureWindow(tester, 'a105/rest.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, searchOver(12));

        expect(await captureWindow(tester, 'a105/rest.dark'), desktopDrawing);
      });
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);

        expect(
          await captureWindow(tester, 'a105/scroll.light'),
          desktopDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);

        expect(await captureWindow(tester, 'a105/scroll.dark'), desktopDrawing);
      });
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, the pointer on its thumb,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(threadThumb(tester).center);
        await settle(tester);

        expect(await captureWindow(tester, 'a105/edge.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(threadThumb(tester).center);
        await settle(tester);

        expect(await captureWindow(tester, 'a105/edge.dark'), desktopDrawing);
      });
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, its thumb dragged up,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await takeTheThumb(tester);
        await mouse.moveBy(const Offset(0, -160));
        await settle(tester);

        expect(await captureWindow(tester, 'a107/drag.light'), desktopDrawing);
        await mouse.up();
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await takeTheThumb(tester);
        await mouse.moveBy(const Offset(0, -160));
        await settle(tester);

        expect(await captureWindow(tester, 'a107/drag.dark'), desktopDrawing);
        await mouse.up();
      });
    },
  );

  group(
    'Given Search open on the phone, twelve days of messages, scrolled up,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openOnThePhone(tester);
        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await settle(tester);

        expect(
          await captureWindow(tester, 'a105/phone.scroll.light'),
          phoneDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openOnThePhone(tester);
        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await settle(tester);

        expect(
          await captureWindow(tester, 'a105/phone.scroll.dark'),
          phoneDrawing,
        );
      });
    },
  );

  group(
    'Given Search open on the phone, twelve days of messages, scrolled up, its thumb held and dragged up,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openOnThePhone(tester);
        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await settle(tester);
        final touch = await holdTheThumb(tester);
        await touch.moveBy(const Offset(0, -240));
        await settle(tester);

        expect(
          await captureWindow(tester, 'a107/phone.drag.light'),
          phoneDrawing,
        );
        await touch.up();
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openOnThePhone(tester);
        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await settle(tester);
        final touch = await holdTheThumb(tester);
        await touch.moveBy(const Offset(0, -240));
        await settle(tester);

        expect(
          await captureWindow(tester, 'a107/phone.drag.dark'),
          phoneDrawing,
        );
        await touch.up();
      });
    },
  );
}
