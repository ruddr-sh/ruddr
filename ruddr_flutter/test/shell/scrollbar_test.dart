import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_map.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/day_line.dart';
import 'package:ruddr_flutter/src/shell/history_wait.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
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

// A chat's thread and its one scrollbar (scroll.md; design page 18; A105):
// it measures the whole chat from the chat's map from the first frame, a
// page that comes in above changes nothing you see, and an estimate that
// was off glides to its place. As you scroll, the chat's days line up at
// the edge in place of the thumb, on a log scale, the day you're in darker
// and the stretch on screen thicker. Resting on the line keeps it, a day
// underlines, and a click goes to the day's first message, reading the
// pages back to it. Dragging the thicker part scrolls, the day and time
// beside it, and letting go opens the thread there. On the phone, a thin
// thumb that never takes a touch, and in a long chat, a fling brings a
// handle, the line along the edge as you drag it.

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

/// The open thread's line of days.
DayLine lineOf(WidgetTester tester) =>
    tester.widget<DayLine>(find.byType(DayLine));

/// What the open thread's bar measures, as it draws it.
ScrollPlace placeOf(WidgetTester tester) => lineOf(tester).edge.place;

/// What drags the line: the stretch on screen on the desktop, the
/// handle on the phone.
Finder get stretchOnTheLine => find.descendant(
  of: find.byType(DayLine),
  matching: find.byWidgetPredicate(
    (widget) => widget is GestureDetector && widget.onVerticalDragStart != null,
  ),
);

/// What the line draws along the edge, its dots and the stretch on screen;
/// null while it draws none, as the phone's at rest.
DayLinePainter? lineDrawn(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(
    find.descendant(
      of: find.byType(DayLine),
      matching: find.byType(CustomPaint),
    ),
  ))
    if (paint.painter case final DayLinePainter painter) painter,
].firstOrNull;

/// How dark the day [name] is named, from 0 as the line's other days to 1
/// as the ink.
double darknessOf(WidgetTester tester, String name) {
  final palette = Palette.of(tester.element(find.byType(DayLine)));
  final color = tester.widget<Text>(dayName(name)).style!.color!;
  return (color.r - palette.ink3.r) / (palette.ink.r - palette.ink3.r);
}

/// Scrolls the open thread up from Today into Yesterday, as you do.
Future<void> scrollIntoYesterday(WidgetTester tester) async {
  await tester.drag(find.byType(ThreadView), const Offset(0, 700));
  await tester.pump();
}

/// The name of the day [name] on the line.
Finder dayName(String name) =>
    find.descendant(of: find.byType(DayLine), matching: find.text(name));

/// How opaque the line is drawn.
double lineShown(WidgetTester tester) => tester
    .widget<Opacity>(
      find.descendant(of: find.byType(DayLine), matching: find.byType(Opacity)),
    )
    .opacity;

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
            lineOf(tester).edge.target.whole,
            moreOrLessEquals(
              ScrollPlace.of(threadScroll(tester)).whole * 144 / 50,
            ),
          );
        },
      );

      testWidgets(
        'when you scroll up a little, '
        'then midway its line of days is fading in, at the edge in place of the thumb.',
        (tester) async {
          await openSearch(tester, searchOver(12));

          await scrollThreadUp(tester);
          await tester.pump(midMotion);

          expect(lineShown(tester), inExclusiveRange(0, 1));
          expect(bandOf(find.byType(ThreadView)), findsNothing);
        },
      );

      testWidgets(
        'when you scroll up a little, '
        'then the line names each of its twelve days, the oldest at its top.',
        (tester) async {
          await openSearch(tester, searchOver(12));

          await scrollThreadUp(tester);
          await settle(tester);

          final names = [
            for (final text in tester.widgetList<Text>(
              find.descendant(
                of: find.byType(DayLine),
                matching: find.byType(Text),
              ),
            ))
              (text.data!, tester.getTopLeft(find.byWidget(text)).dy),
          ]..sort((a, b) => a.$2.compareTo(b.$2));
          expect(
            [for (final (name, _) in names) name],
            [
              'Oct 26',
              'Oct 27',
              'Oct 28',
              'Oct 29',
              'Oct 30',
              'Oct 31',
              'Nov 1',
              'Nov 2',
              'Nov 3',
              'Nov 4',
              'Yesterday',
              'Today',
            ],
          );
        },
      );

      testWidgets(
        'when you scroll up a little, '
        'then on the log scale, today takes as much more room than yesterday as their ranks give.',
        (tester) async {
          await openSearch(tester, searchOver(12));

          await scrollThreadUp(tester);
          await settle(tester);

          final foot =
              tester.getRect(find.byType(DayLine)).bottom - DayLine.inset;
          final todayAt = tester.getCenter(dayName('Today')).dy;
          final yesterdayAt = tester.getCenter(dayName('Yesterday')).dy;
          expect(
            (foot - todayAt) / (todayAt - yesterdayAt),
            moreOrLessEquals((1 / 1.4) / (1 / 2.4), epsilon: .02),
          );
        },
      );

      testWidgets('when you scroll up a little, '
          'then the day you are in is named darker and bolder.', (
        tester,
      ) async {
        await openSearch(tester, searchOver(12));

        await scrollThreadUp(tester);
        await settle(tester);

        final todays = tester.widget<Text>(dayName('Today'));
        expect(
          (todays.style!.fontWeight, darknessOf(tester, 'Today')),
          (FontWeight.w600, 1),
        );
      });

      testWidgets(
        'when you scroll up a little and stop, '
        "then a second and motion.md's limit after, the line has faded out.",
        (tester) async {
          await openSearch(tester, searchOver(12));
          await scrollThreadUp(tester);
          await settle(tester);

          await tester.pump(QuietScrollbar.stays);
          await tester.pump(motionLimit);

          expect(lineShown(tester), 0);
        },
      );

      testWidgets(
        'when you scroll up a little and rest on Yesterday, '
        'then a second after, the line is still there, and Yesterday underlined.',
        (tester) async {
          await openSearch(tester, searchOver(12));
          await scrollThreadUp(tester);
          await settle(tester);
          final mouse = await aMouse(tester);

          await mouse.moveTo(tester.getCenter(dayName('Yesterday')));
          await tester.pump();
          await tester.pump(QuietScrollbar.stays);
          await tester.pump(motionLimit);

          expect(lineShown(tester), 1);
          expect(
            tester.widget<Text>(dayName('Yesterday')).style!.decoration,
            TextDecoration.underline,
          );
        },
      );

      testWidgets(
        'when you click Yesterday on the line, '
        "then Yesterday's first message lands just under the thread's fade.",
        (tester) async {
          await openSearch(tester, searchOver(12));
          await scrollThreadUp(tester);
          await settle(tester);
          final mouse = await aMouse(tester);
          await mouse.moveTo(tester.getCenter(dayName('Yesterday')));
          await tester.pump();

          await mouse.down(tester.getCenter(dayName('Yesterday')));
          await mouse.up();
          await settle(tester);

          expect(
            tester.getRect(inThread('Nov 5, message 1')).top,
            inInclusiveRange(
              tester.getRect(find.byType(ThreadView)).top,
              tester.getRect(find.byType(ThreadView)).top + 3 * threadFade,
            ),
          );
        },
      );

      testWidgets(
        'when you drag the stretch on screen up the line, '
        'then the thread scrolls up with it, the day and the time beside it.',
        (tester) async {
          await openSearch(tester, searchOver(12));
          await scrollThreadUp(tester);
          await settle(tester);
          final pixels = threadScroll(tester).pixels;
          final here = tester.getCenter(stretchOnTheLine);
          final mouse = await aMouse(tester);
          await mouse.moveTo(here);
          await tester.pump();

          await mouse.down(here);
          await mouse.moveBy(const Offset(0, -2));
          await tester.pump();
          await mouse.moveBy(const Offset(0, -20));
          await tester.pump();

          expect(threadScroll(tester).pixels, greaterThan(pixels));
          expect(
            find.descendant(
              of: find.byType(DayLine),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is RichText &&
                    RegExp(
                      r'^(Today|Yesterday|[A-Z][a-z]{2} \d+)  \d\d:\d\d$',
                    ).hasMatch(widget.text.toPlainText()),
              ),
            ),
            findsOneWidget,
          );
          await mouse.up();
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, '
    'when you click Oct 27, which no page read holds yet, '
    "then the thread reads back to it, the history's line above while it does, and lands on its first message.",
    (tester) async {
      final backend = searchOver(12);
      await openSearch(tester, backend);
      await scrollThreadUp(tester);
      await settle(tester);
      final held = Completer<void>();
      backend.threadReadsWait[ChatState.search.id] = held.future;
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(dayName('Oct 27')));
      await tester.pump();

      await mouse.down(tester.getCenter(dayName('Oct 27')));
      await mouse.up();
      await tester.pump();
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);
      final waits = find.byType(HistoryOnItsWay).evaluate().isNotEmpty;
      held.complete();
      for (var page = 0; page < 6; page++) {
        await deliver(tester);
        await settle(tester);
      }

      expect(waits, isTrue);
      expect(
        tester.getRect(inThread('Oct 27, message 1')).top,
        inInclusiveRange(
          tester.getRect(find.byType(ThreadView)).top,
          tester.getRect(find.byType(ThreadView)).top + 3 * threadFade,
        ),
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, '
    'when you drag the stretch on screen up to the middle of Oct 28 on the line and let go, '
    'then the thread reads back to Oct 28, and opens there, a message of Oct 28 under its fade.',
    (tester) async {
      await openSearch(tester, searchOver(12));
      await scrollThreadUp(tester);
      await settle(tester);
      final here = tester.getCenter(stretchOnTheLine);
      final top = tester.getTopLeft(stretchOnTheLine).dy + 6;
      final to =
          (tester.getCenter(dayName('Oct 28')).dy +
              tester.getCenter(dayName('Oct 29')).dy) /
          2;
      final mouse = await aMouse(tester);
      await mouse.moveTo(here);
      await tester.pump();

      await mouse.down(here);
      await mouse.moveBy(Offset(0, to - top));
      await tester.pump();
      await mouse.up();
      for (var page = 0; page < 6; page++) {
        await deliver(tester);
        await settle(tester);
      }

      final thread = tester.getRect(find.byType(ThreadView));
      expect(
        [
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
        ],
        ['Oct 28'],
      );
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, those before Nov 2 three lines tall, which its map counts as one, scrolled up to the top of its newest page, the page before on its way,',
    () {
      // Returns the page's hold, what you read, and where the stretch on
      // screen is drawn on the line.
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
          tester.getTopLeft(stretchOnTheLine).dy,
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

      testWidgets(
        'when the page comes, '
        'then at first the stretch on screen stands on the line where it was drawn.',
        (tester) async {
          final (held, _, was) = await upToThePageBefore(tester);

          held.complete();
          await deliver(tester);
          await tester.pump();

          expect(
            tester.getTopLeft(stretchOnTheLine).dy,
            moreOrLessEquals(was, epsilon: .5),
          );
        },
      );

      testWidgets(
        'when the page comes, '
        'then midway the stretch on screen is gliding along the line from where it was to where it rests.',
        (tester) async {
          final (held, _, was) = await upToThePageBefore(tester);

          held.complete();
          await deliver(tester);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(stretchOnTheLine).dy;
          await tester.pump(motionLimit);
          final rests = tester.getTopLeft(stretchOnTheLine).dy;

          expect(rests, isNot(moreOrLessEquals(was, epsilon: 2)));
          expect(
            midway,
            inExclusiveRange(math.min(was, rests), math.max(was, rests)),
          );
        },
      );

      testWidgets(
        'when the page comes, '
        "then by motion.md's limit the stretch on screen rests where the measure now puts it.",
        (tester) async {
          final (held, _, _) = await upToThePageBefore(tester);

          held.complete();
          await deliver(tester);
          await tester.pump();
          await tester.pump(motionLimit);
          final atTheLimit = tester.getTopLeft(stretchOnTheLine).dy;
          await tester.pump(midMotion);

          expect(lineOf(tester).edge.correction, 1);
          expect(tester.getTopLeft(stretchOnTheLine).dy, atTheLimit);
        },
      );
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, its line naming Today the day you are in,',
    () {
      Future<void> onToday(WidgetTester tester) async {
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
      }

      testWidgets('when you scroll up into Yesterday, '
          'then midway Yesterday is named bolder, and darkening.', (
        tester,
      ) async {
        await onToday(tester);

        await scrollIntoYesterday(tester);
        await tester.pump(midMotion);

        expect(
          tester.widget<Text>(dayName('Yesterday')).style!.fontWeight,
          FontWeight.w600,
        );
        expect(darknessOf(tester, 'Yesterday'), inExclusiveRange(0, 1));
      });

      testWidgets(
        'when you scroll up into Yesterday, '
        "then by motion.md's limit Yesterday is named as dark as the ink, and Today as the other days.",
        (tester) async {
          await onToday(tester);

          await scrollIntoYesterday(tester);
          await tester.pump(motionLimit);

          expect(
            (darknessOf(tester, 'Yesterday'), darknessOf(tester, 'Today')),
            (1, 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, the system asking for no animations, '
    'when you scroll up into Yesterday, '
    'then one frame after, Yesterday is named as dark as the ink.',
    (tester) async {
      setReducedMotion(tester);
      await openSearch(tester, searchOver(12));
      await scrollThreadUp(tester);
      await settle(tester);

      await scrollIntoYesterday(tester);

      expect(darknessOf(tester, 'Yesterday'), 1);
    },
  );

  testWidgets(
    'Given Search open on the desktop, twelve days of messages, the system asking for no animations, '
    'when you scroll up a little, '
    'then one frame after, the line of days is whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openSearch(tester, searchOver(12));

      await scrollThreadUp(tester);
      await tester.pump();

      expect(lineShown(tester), 1);
      expect(moving(tester), isFalse);
    },
  );

  testWidgets(
    'Given Search open on the desktop, sixty days of two messages each, '
    'when you scroll up a little, '
    'then the older days fold up into the top by week, no two names nearer than a day needs.',
    (tester) async {
      await openSearch(tester, searchOver(60, perDay: 2));

      await scrollThreadUp(tester);
      await settle(tester);

      final tops = [
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: find.byType(DayLine),
            matching: find.byType(Text),
          ),
        ))
          tester.getCenter(find.byWidget(text)).dy,
      ]..sort();
      expect(tops.length, lessThan(60));
      for (var at = 1; at < tops.length; at++) {
        expect(
          tops[at] - tops[at - 1],
          greaterThanOrEqualTo(DayLine.minRoom - .5),
        );
      }
      expect(dayName('Today'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search open on the desktop, its server keeping no map of it, '
    'when you scroll up a little, '
    'then its thread shows the thumb, measuring what is read.',
    (tester) async {
      final backend = searchOver(12)..chatMaps.remove(ChatState.search.id);
      await openSearch(tester, backend);

      await scrollThreadUp(tester);
      await settle(tester);

      expect(find.byType(DayLine), findsNothing);
      expect(thumbOf(tester, find.byType(ThreadView)).shown, 1);
    },
  );

  testWidgets(
    'Given Search open on the desktop, a new chat with nothing in it yet, its map empty, '
    'when its first twenty messages come, and its map with them, and you scroll up a little, '
    'then its line of days names Today.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: []},
        clock: drawingClock(),
      );
      await openSearch(tester, backend);

      final items = daysOfMessages(1, perDay: 20);
      backend.write(ChatState.search.id, items);
      backend.mapGrows(ChatState.search.id, 0, mapOf(items));
      await deliver(tester);
      await settle(tester);
      await scrollThreadUp(tester);
      await settle(tester);

      expect(dayName('Today'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search opening on the desktop, twelve days of messages, its map's read answering with the map as it was before today, "
    'when its stream tells of today before that answer comes, and you scroll up a little, '
    'then its line of days still names Today.',
    (tester) async {
      final items = daysOfMessages(12);
      final held = Completer<void>();
      final backend =
          FakeBackend(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: items},
              clock: drawingClock(),
            )
            ..chatMaps[ChatState.search.id] = mapOf(items.take(132).toList())
            ..chatMapWaits[ChatState.search.id] = held.future;
      await openSearch(tester, backend);

      backend.mapGrows(ChatState.search.id, 0, mapOf(items));
      await deliver(tester);
      held.complete();
      await deliver(tester);
      await scrollThreadUp(tester);
      await settle(tester);

      expect(dayName('Today'), findsOneWidget);
    },
  );

  group('Given Search open on the phone, twelve days of messages,', () {
    testWidgets('when you scroll it up, '
        "then the phone's thin thumb shows at the edge.", (tester) async {
      await openOnThePhone(tester);

      await tester.drag(find.byType(ThreadView), const Offset(0, 200));
      await settle(tester);

      expect(
        thumbRect(tester, find.byType(ThreadView)).width,
        ScrollThumbPainter.phoneThin,
      );
      expect(thumbOf(tester, find.byType(ThreadView)).shown, 1);
    });

    testWidgets('when you fling it up, '
        "then the long chat's handle comes in the thumb's place.", (
      tester,
    ) async {
      await openOnThePhone(tester);

      await tester.fling(find.byType(ThreadView), const Offset(0, 300), 3000);
      await tester.pump();

      expect(find.byType(DayLine), findsOneWidget);
    });

    testWidgets(
      "when you fling it up and drag the handle, "
      "then the line draws its days' dots and the stretch on screen along the edge, and names only the day beside the handle.",
      (tester) async {
        await openOnThePhone(tester);
        await tester.fling(find.byType(ThreadView), const Offset(0, 300), 3000);
        await tester.pump();
        await tester.pump(motionLimit);

        final handle = await tester.startGesture(
          tester.getCenter(stretchOnTheLine),
        );
        await handle.moveBy(const Offset(0, -30));
        await tester.pump();
        await handle.moveBy(const Offset(0, -30));
        await tester.pump();

        final line = lineDrawn(tester)!;
        final named = [
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: find.byType(DayLine),
              matching: find.byType(Text),
            ),
          ))
            text.data ?? text.textSpan!.toPlainText(),
        ];
        await handle.up();

        expect((line.tops.length, line.here != null), (12, true));
        expect(named, hasLength(1));
      },
    );
  });

  // Captures beside page 18's states (`design/scroll/index.html`): its
  // thumb's on a thread without a map, as every other list draws it.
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
    'Given Search open on the desktop, its server keeping no map of it, scrolled up a little,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(
          tester,
          searchOver(12)..chatMaps.remove(ChatState.search.id),
        );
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
        await openSearch(
          tester,
          searchOver(12)..chatMaps.remove(ChatState.search.id),
        );
        await scrollThreadUp(tester);
        await settle(tester);

        expect(await captureWindow(tester, 'a105/scroll.dark'), desktopDrawing);
      });
    },
  );

  group(
    'Given Search open on the desktop, its server keeping no map of it, scrolled up a little, the pointer on its thumb,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(
          tester,
          searchOver(12)..chatMaps.remove(ChatState.search.id),
        );
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(thumbRect(tester, find.byType(ThreadView)).center);
        await settle(tester);

        expect(await captureWindow(tester, 'a105/edge.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(
          tester,
          searchOver(12)..chatMaps.remove(ChatState.search.id),
        );
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(thumbRect(tester, find.byType(ThreadView)).center);
        await settle(tester);

        expect(await captureWindow(tester, 'a105/edge.dark'), desktopDrawing);
      });
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, its stretch on screen dragged up the line,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stretchOnTheLine));
        await mouse.down(tester.getCenter(stretchOnTheLine));
        await mouse.moveBy(const Offset(0, -2));
        await tester.pump();
        await mouse.moveBy(const Offset(0, -60));
        await settle(tester);

        expect(await captureWindow(tester, 'a105/drag.light'), desktopDrawing);
        await mouse.up();
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stretchOnTheLine));
        await mouse.down(tester.getCenter(stretchOnTheLine));
        await mouse.moveBy(const Offset(0, -2));
        await tester.pump();
        await mouse.moveBy(const Offset(0, -60));
        await settle(tester);

        expect(await captureWindow(tester, 'a105/drag.dark'), desktopDrawing);
        await mouse.up();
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

        expect(await captureWindow(tester, 'a105/tl.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);

        expect(await captureWindow(tester, 'a105/tl.dark'), desktopDrawing);
      });
    },
  );

  group(
    'Given Search open on the desktop, twelve days of messages, scrolled up a little, the pointer resting on Yesterday,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(dayName('Yesterday')));
        await settle(tester);

        expect(await captureWindow(tester, 'a105/tltip.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, searchOver(12));
        await scrollThreadUp(tester);
        await settle(tester);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(dayName('Yesterday')));
        await settle(tester);

        expect(await captureWindow(tester, 'a105/tltip.dark'), desktopDrawing);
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
    'Given Search open on the phone, twelve days of messages, flung up, its handle shown,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openOnThePhone(tester);
        await tester.fling(find.byType(ThreadView), const Offset(0, 300), 3000);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          await captureWindow(tester, 'a105/phone.handle.light'),
          phoneDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openOnThePhone(tester);
        await tester.fling(find.byType(ThreadView), const Offset(0, 300), 3000);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          await captureWindow(tester, 'a105/phone.handle.dark'),
          phoneDrawing,
        );
      });
    },
  );

  group(
    'Given Search open on the phone, twelve days of messages, flung up, its handle dragged,',
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openOnThePhone(tester);
        await tester.fling(find.byType(ThreadView), const Offset(0, 300), 3000);
        await tester.pump();
        await tester.pump(motionLimit);
        final handle = await tester.startGesture(
          tester.getCenter(stretchOnTheLine),
        );
        await handle.moveBy(const Offset(0, -30));
        await tester.pump();
        await handle.moveBy(const Offset(0, -30));
        await settle(tester);

        expect(
          await captureWindow(tester, 'a105/phone.drag.light'),
          phoneDrawing,
        );
        await handle.up();
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openOnThePhone(tester);
        await tester.fling(find.byType(ThreadView), const Offset(0, 300), 3000);
        await tester.pump();
        await tester.pump(motionLimit);
        final handle = await tester.startGesture(
          tester.getCenter(stretchOnTheLine),
        );
        await handle.moveBy(const Offset(0, -30));
        await tester.pump();
        await handle.moveBy(const Offset(0, -30));
        await settle(tester);

        expect(
          await captureWindow(tester, 'a105/phone.drag.dark'),
          phoneDrawing,
        );
        await handle.up();
      });
    },
  );
}
