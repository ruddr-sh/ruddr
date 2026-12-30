import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_strip.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/whole_or_none.dart'
    show RenderWholeOrNone;
import 'package:ruddr_flutter/src/theme/motion.dart';

import 'app.dart';
import 'captures.dart';
import 'descendant.dart';
import 'motion.dart';
import 'phone.dart';
import 'quiet_fixtures.dart';
import 'state_page_fixtures.dart';

/// A desktop window where Today and Next is as wide as design page 47's
/// `#next-a` draws it, 660 points.
const next660 = Size(1052, 800);

/// Starts the app on [backend] in a desktop window the size of the quiet
/// page's, or [window] when given, at one pixel a point, at [at], the time
/// its states at rest were drawn unless given, and opens Round 2, letting
/// it come in with its state.
Future<void> showRound2(
  WidgetTester tester,
  FakeBackend backend, {
  DateTime? at,
  Size window = desktopDrawing,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  tester.view.physicalSize = window;
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(at ?? QuietPage.restAt),
    overrides: overrides,
  );
  await readDecisions(tester);
  await showChat(tester, QuietPage.round2.id);
  // Its state comes a frame after it, and its strip opens in.
  await letMotionEnd(tester);
}

/// Starts the app on [backend] in a desktop window the size of a drawing,
/// or [window] when given, at one pixel a point, its frame [frame] when
/// given, as one that kept what an earlier start left, at the time design
/// page 8 was drawn, or [at] when given, and opens [chat], letting it come
/// in with its state.
Future<void> showStatePage(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat, {
  Size window = desktopDrawing,
  DateTime? at,
  WindowFrame? frame,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  tester.view.physicalSize = window;
  await pumpApp(
    tester,
    backend: backend,
    frame: frame ?? FakeFrame(),
    clock: drawingClock(at ?? StatePage.drawnAt),
    overrides: overrides,
  );
  await readDecisions(tester);
  await showChat(tester, chat);
  await letMotionEnd(tester);
}

/// Starts the app on [backend] at the phone drawing's size, or [window]
/// when given, as [phoneSideways], at the time design page 8 was drawn, and
/// pushes [chat] over Home, letting it slide in with its state.
Future<void> showStatePageOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat, {
  Size window = phoneDrawing,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, window);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(StatePage.drawnAt),
    overrides: overrides,
  );
  await readDecisions(tester);
  await showChat(tester, chat);
  await letMotionEnd(tester);
}

/// Pumps the frames that let a motion that started end: the one that
/// moves it past its time, and the one after.
Future<void> letMotionEnd(WidgetTester tester) async {
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Tells [backend]'s watches of Round 2's state [state], as the server tells
/// each change, and lets what it opens or folds end.
Future<void> tellRound2(
  WidgetTester tester,
  FakeBackend backend,
  StateView state,
) async {
  backend.tellState(QuietPage.round2.id, state);
  await deliver(tester);
  await letMotionEnd(tester);
}

/// Starts the app on [backend] at the phone drawing's size, at the time the
/// quiet page's phone was drawn, and lets Home read the decisions.
Future<void> showPhoneHome(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(QuietPage.phoneAt),
  );
  await readDecisions(tester);
}

/// Starts the app as [showPhoneHome] does, and pushes Round 2 over Home,
/// letting it slide in with its state.
Future<void> showRound2OnPhone(WidgetTester tester, FakeBackend backend) async {
  await showPhoneHome(tester, backend);
  await showChat(tester, QuietPage.round2.id);
  await letMotionEnd(tester);
}

/// The state's strip under the chat's header.
Finder get stateStrip => find.byType(StateStrip);

/// Finds what [finder] finds in the state's strip.
Finder onStrip(Finder finder) =>
    find.descendant(of: find.byType(StateStrip), matching: finder);

/// Finds what [finder] finds in the state open over the thread.
Finder inState(Finder finder) =>
    descendant(of: find.byType(StatePanel), matching: finder);

/// Finds what [finder] finds in the chat's thread, under the state.
Finder inThread(Finder finder) =>
    descendant(of: find.byType(ThreadView), matching: finder);

/// Taps [finder] and lets what it starts end, what it reads of the server
/// opening in too: an item's history and its thread, which come after it
/// opens on its newest line (S154).
Future<void> tapAndLetEnd(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await deliver(tester);
  await letMotionEnd(tester);
}

/// Opens the state from its strip, and lets it grow.
Future<void> openState(WidgetTester tester) => tapAndLetEnd(tester, stateStrip);

/// The words of the state's strip that show: one, or two as they
/// cross-fade.
Finder get stripWordsShown => find.descendant(
  of: onStrip(find.byType(AnimatedSwitcher)),
  matching: find.byType(RichText),
);

/// The words of the state's strip, as it draws them.
String stripWords(WidgetTester tester) =>
    tester.widget<RichText>(stripWordsShown).text.toPlainText();

/// What the state's strip's words say in bold.
String stripBold(WidgetTester tester) {
  final bold = StringBuffer();
  tester.widget<RichText>(stripWordsShown).text.visitChildren((span) {
    if (span is TextSpan && span.style?.fontWeight == FontWeight.w600) {
      bold.write(span.text ?? '');
    }
    return true;
  });
  return bold.toString();
}

/// The row of the item titled [title] in the state.
Finder blockRow(String title) => find.ancestor(
  of: inState(find.text(title)),
  matching: find.byType(StateRow),
);

/// The dot of the item titled [title], which marks it new to you.
Finder dotOf(String title) =>
    find.descendant(of: blockRow(title), matching: find.byType(NewDot));

/// ✓ on the row of the item titled [title], which reads it.
Finder ackOf(String title) => find.descendant(
  of: blockRow(title),
  matching: find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == 'Read',
  ),
);

/// Finds what [finder] finds in the history open in the state.
Finder inStateHistory(Finder finder) =>
    descendant(of: find.byType(StateHistory), matching: finder);

/// The state's place over the thread, under the strip, as tall as it shows
/// as it opens and closes.
Finder get statePlace => find
    .ancestor(
      of: find.byType(StatePanel),
      matching: find.byType(SizeTransition),
    )
    .first;

/// How tall the state shows over the thread, as it grows and folds.
double stateHeight(WidgetTester tester) => tester.getSize(statePlace).height;

/// How far what [finder] finds has opened in, from nothing to whole: as far
/// as each fold it sits in has. What it finds must be there, once: it
/// throws on nothing found, which no fold measures as open.
double openedOf(WidgetTester tester, Finder finder) {
  tester.element(finder);
  return tester
      .widgetList<SizeTransition>(
        find.ancestor(
          of: finder,
          matching: find.byWidgetPredicate(
            (widget) => widget is SizeTransition,
          ),
        ),
      )
      .fold(1.0, (opened, fold) => opened * fold.sizeFactor.value);
}

/// Finds what [finder] finds in Today and Next.
Finder inToday(Finder finder) =>
    descendant(of: find.byType(TodayAndNext), matching: finder);

/// What shows of the time over the plan, at Next's head, where it's [hour]
/// now: its words, or null where none of them do.
String? timeOverPlan(WidgetTester tester, String hour) {
  final words = inToday(
    find.byWidgetPredicate(
      (widget) => widget is Text && (widget.data ?? '').endsWith(hour),
    ),
  );
  final hides = tester.renderObject(words).parent;
  return hides is RenderWholeOrNone && hides.size.isEmpty
      ? null
      : tester.widget<Text>(words).data;
}

/// The bars of the unit titled [title] for [work], the earliest first.
Finder barOf(String title, TodayWork work) => find.byWidgetPredicate(
  (widget) =>
      widget is TodayBar &&
      widget.span.unit.title == title &&
      widget.span.work == work,
);

/// The block of the unit titled [title] in a member's Next.
Finder nextBlockOf(String title) => find.byWidgetPredicate(
  (widget) => widget is NextBlock && widget.unit.title == title,
);

/// The blocks of a member's Next on the lane headed [lane], in their order.
List<String> nextOn(WidgetTester tester, String lane) =>
    nextBeside(tester, inToday(find.text(lane)));

/// Whether what [finder] finds stands on the lane headed [lane].
bool onLane(WidgetTester tester, Finder finder, String lane) =>
    onLaneHeaded(tester, finder, inToday(find.text(lane)));

/// Whether what [finder] finds stands on the lane [head] heads, as its name
/// or its face.
bool onLaneHeaded(WidgetTester tester, Finder finder, Finder head) =>
    (tester.getCenter(finder).dy - tester.getCenter(head).dy).abs() <
    TodayAndNext.lane / 2;

/// The face heading the lane of [chat]'s agent in Today and Next.
Finder laneFaceOf(ChatId chat) => inToday(
  find.byWidgetPredicate(
    (widget) => widget is ChatAvatar && widget.chat.id == chat,
  ),
);

/// The blocks of a member's Next on the lane [head] heads, in their order.
List<String> nextBeside(WidgetTester tester, Finder head) {
  final blocks =
      tester
          .widgetList<NextBlock>(find.byType(NextBlock))
          .where((block) => onLaneHeaded(tester, find.byWidget(block), head))
          .toList()
        ..sort(
          (a, b) => tester
              .getCenter(find.byWidget(a))
              .dx
              .compareTo(tester.getCenter(find.byWidget(b)).dx),
        );
  return [for (final block in blocks) block.unit.title];
}

/// The row of the unit titled [title] in Next alone.
Finder nextRowOf(String title) => find.byWidgetPredicate(
  (widget) => widget is NextRow && widget.unit.title == title,
);

/// The titles of Next alone's rows, from its top.
List<String> nextRowsInOrder(WidgetTester tester) {
  final rows = tester.widgetList<NextRow>(find.byType(NextRow)).toList()
    ..sort(
      (a, b) => tester
          .getTopLeft(find.byWidget(a))
          .dy
          .compareTo(tester.getTopLeft(find.byWidget(b)).dy),
    );
  return [for (final row in rows) row.unit.title];
}

/// Next ›, over Today and Next's Next column, apart from Next on its
/// selector.
Finder get nextOverColumn => inToday(
  find.byElementPredicate((element) {
    if (element.widget case Text(data: 'Next')) {
      var onSelector = false;
      element.visitAncestorElements((above) {
        onSelector = above.widget is Tabs;
        return !onSelector;
      });
      return !onSelector;
    }
    return false;
  }),
);

/// The selector over Today and Next, its choices 1 h, 4 h, Today and Next.
Finder get zoomTabs =>
    inToday(find.byWidgetPredicate((widget) => widget is Tabs));

/// The selector's choice labelled [label] over Today and Next: 1 h, 4 h,
/// Today or Next.
Finder zoomTab(String label) =>
    find.descendant(of: zoomTabs, matching: find.text(label));

/// The words its axis names [hour] by, as `17:00`.
String _named(DateTime hour) =>
    '${hour.hour.toString().padLeft(2, '0')}:'
    '${hour.minute.toString().padLeft(2, '0')}';

/// Where [at] stands across the day, as its axis reads, from the hours
/// [early] and [late] it names, as `17:00` and `18:00`.
double xAt(WidgetTester tester, DateTime at, DateTime early, DateTime late) =>
    _across(
      at,
      (x: tester.getCenter(inToday(find.text(_named(early)))).dx, at: early),
      (x: tester.getCenter(inToday(find.text(_named(late)))).dx, at: late),
    );

/// Where [at] stands across the day, read against the hour [hour] its axis
/// names and the line at now, which stands at [now]: on the desktop's day
/// at 4 h, the axis names its hours two apart, and the one before 18:00
/// gives way to the dashed line's words (state-r3/p2 A).
double xAgainstNow(
  WidgetTester tester,
  DateTime at,
  DateTime hour,
  DateTime now,
) => _across(
  at,
  (x: tester.getCenter(inToday(find.text(_named(hour)))).dx, at: hour),
  (x: nowLineX(tester), at: now),
);

/// Where [at] stands across the window, between two places on the day and
/// the times they stand at.
double _across(
  DateTime at,
  ({double x, DateTime at}) from,
  ({double x, DateTime at}) to,
) =>
    from.x +
    (to.x - from.x) *
        at.difference(from.at).inSeconds /
        to.at.difference(from.at).inSeconds;

/// Where the line at now stands across the window: the left of Next's
/// head, whose line it is.
double nowLineX(WidgetTester tester) => tester
    .getRect(
      find
          .ancestor(
            of: inToday(
              find.byWidgetPredicate(
                (widget) =>
                    widget is Text && (widget.data ?? '').startsWith('now '),
              ),
            ),
            matching: find.byType(Container),
          )
          .first,
    )
    .left;

/// When each bar [finder] finds starts and ends on the day, to the minute,
/// the earliest first, as `17:30 to 17:45, 18:00 to 18:51`: its edges read
/// against the hours [early] and [late] its axis names, as [xAt] places
/// them.
String timesOf(
  WidgetTester tester,
  Finder finder,
  DateTime early,
  DateTime late,
) => _timesBetween(
  tester,
  finder,
  (x: xAt(tester, early, early, late), at: early),
  (x: xAt(tester, late, early, late), at: late),
);

/// When each bar [finder] finds starts and ends on the day, as [timesOf]
/// says, its edges read against the hour [hour] its axis names and the
/// line at now, which stands at [now], as [xAgainstNow] places them.
String timesAgainstNow(
  WidgetTester tester,
  Finder finder,
  DateTime hour,
  DateTime now,
) => _timesBetween(
  tester,
  finder,
  (x: tester.getCenter(inToday(find.text(_named(hour)))).dx, at: hour),
  (x: nowLineX(tester), at: now),
);

/// When each bar [finder] finds starts and ends, its edges read between
/// two places on the day and the times they stand at.
String _timesBetween(
  WidgetTester tester,
  Finder finder,
  ({double x, DateTime at}) from,
  ({double x, DateTime at}) to,
) {
  String at(double x) => _named(
    from.at.add(
      Duration(
        minutes:
            ((x - from.x) /
                    (to.x - from.x) *
                    to.at.difference(from.at).inMinutes)
                .round(),
      ),
    ),
  );

  final rects = [
    for (var each = 0; each < finder.evaluate().length; each++)
      tester.getRect(finder.at(each)),
  ]..sort((a, b) => a.left.compareTo(b.left));
  return [
    for (final rect in rects) '${at(rect.left)} to ${at(rect.right)}',
  ].join(', ');
}

/// Where the dashed line where you last read it stands across the day.
double readLineX(WidgetTester tester) =>
    tester.getCenter(find.byType(ReadLine)).dx;

/// Moves the mouse onto what [finder] finds, rests it there for a hover's
/// wait, and lets what that opens end; it stays there until the test ends.
Future<void> restMouseOn(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(finder));
  await tester.pump(Motion.hoverDelay);
  // The frame what it opens starts in, then its end.
  await tester.pump();
  await letMotionEnd(tester);
}

/// Moves the mouse onto what [finder] finds and rests it there, reading
/// [read] halfway through a hover's wait, and again once the wait has
/// passed and what it opens has ended; it stays there until the test ends.
Future<({T halfway, T rested})> restMouseReading<T>(
  WidgetTester tester,
  Finder finder,
  T Function() read,
) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(finder));
  // Halfway, in two frames, so that what would open at once has moved.
  final quarter = Motion.hoverDelay ~/ 4;
  await tester.pump(quarter);
  await tester.pump(quarter);
  final halfway = read();
  await tester.pump(Motion.hoverDelay - quarter * 2);
  // The frame what it opens starts in, then its end.
  await tester.pump();
  await letMotionEnd(tester);
  return (halfway: halfway, rested: read());
}

/// Moves the mouse onto what [finder] finds and clicks there at once,
/// reading [read] halfway through a hover's wait, before a rest would open
/// anything; then lets that wait pass. The mouse stays there until the
/// test ends.
Future<T> clickMouseReading<T>(
  WidgetTester tester,
  Finder finder,
  T Function() read,
) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(finder));
  await mouse.down(tester.getCenter(finder));
  await mouse.up();
  // Halfway, in two frames, so that what the click opens has moved.
  final quarter = Motion.hoverDelay ~/ 4;
  await tester.pump(quarter);
  await tester.pump(quarter);
  final clicked = read();
  await tester.pump(Motion.hoverDelay - quarter * 2);
  await tester.pump();
  await letMotionEnd(tester);
  return clicked;
}

/// The dot of the unit titled [title] in its member's row of the team's
/// strip.
Finder unitDotOf(String title) => find.byWidgetPredicate(
  (widget) => widget is UnitDot && widget.unit.title == title,
);

/// The titles of the units whose dots the team strip's row of the member
/// named [member] carries, in their order.
List<String> dotsOn(WidgetTester tester, String member) {
  final dots = find.descendant(
    of: find.widgetWithText(StripRow, member),
    matching: find.byType(UnitDot),
  );
  final shown = tester.widgetList<UnitDot>(dots).toList()
    ..sort(
      (a, b) => tester
          .getCenter(find.byWidget(a))
          .dx
          .compareTo(tester.getCenter(find.byWidget(b)).dx),
    );
  return [for (final dot in shown) dot.unit.title];
}

/// How the dot of the unit titled [title] is drawn: its fill, its ring and
/// its shape.
BoxDecoration dotLookOf(WidgetTester tester, String title) =>
    tester
            .widget<Container>(
              find.descendant(
                of: unitDotOf(title),
                matching: find.byType(Container),
              ),
            )
            .decoration!
        as BoxDecoration;

/// Opens the team's strip from its button in the header, and lets it slide
/// down.
Future<void> openTeamStrip(WidgetTester tester) =>
    tapAndLetEnd(tester, find.byType(TeamButton));

/// Finds what [finder] finds on a unit's card, as a rest shows it.
Finder onCard(Finder finder) =>
    find.descendant(of: find.byType(UnitCard), matching: finder);

/// The words of each step of the history a unit's card shows, the top
/// first, as drawn: its unit's own steps, or its item's whole history.
List<String> stepsOnCard(WidgetTester tester) {
  final steps = onCard(
    find.descendant(
      of: find.byType(StateHistory),
      matching: find.byType(MessageText),
    ),
  );
  return [
    for (var each = 0; each < steps.evaluate().length; each++)
      tester
          .widgetList<RichText>(
            find.descendant(
              of: steps.at(each),
              matching: find.byType(RichText),
            ),
          )
          .map((words) => words.text.toPlainText())
          .join(),
  ];
}

/// The row of a unit's card that opens its item's whole history, by the
/// item's [title].
Finder itemRowOnCard(String title) =>
    onCard(find.widgetWithText(Button, title));

/// The tops of [texts] in the state, in the order given.
List<double> topsInState(WidgetTester tester, List<String> texts) => [
  for (final text in texts) tester.getTopLeft(inState(find.text(text))).dy,
];
