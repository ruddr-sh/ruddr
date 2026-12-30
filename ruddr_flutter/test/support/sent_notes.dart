import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show footNear;

import '../shell/one_card_test.dart' show latestDotShown, latestShown;
import '../shell/thread_foot_test.dart' show talkIn;
import 'app.dart' show deliver, mouseIn;
import 'decision_read.dart' show paragraphs;
import 'motion.dart';
import 'phone.dart' show lowerKeyboard, raiseKeyboard, setWindowSize;

// What you send in a thread (A579, A768), as many paragraphs long as a test
// says, from a view that held all of the thread, that opened at its top or that
// you had scrolled, on the desktop and on the phone: how it's written and sent,
// and where it stands in the view after. It's looked for in the view alone, as
// the box holds the same words until they go.

/// Your note, [long] paragraphs long, each numbered.
String mine(int long) => paragraphs('Mine', long);

/// The words [view], a thread's scroll, holds that start with [words], in
/// sight or not.
Finder saidIn(Finder view, String words) => find.descendant(
  of: view,
  matching: find.textContaining(words, findRichText: true, skipOffstage: false),
  skipOffstage: false,
);

/// The box in [thread], and its Send.
Finder boxIn(Finder thread) =>
    find.descendant(of: thread, matching: find.byType(EditableText));
Finder sendIn(Finder thread) =>
    find.descendant(of: thread, matching: find.byType(SendButton));

/// Where [view], a scroll, stands.
ScrollPosition standsAt(WidgetTester tester, Finder view) =>
    tester.state<ScrollableState>(view).position;

/// Whether your note, [long] paragraphs long, ends in sight in [view], over
/// what [over] finds where that covers the view's foot; and whether the view
/// stands at its thread's foot, with nothing left under it.
({bool endInSight, bool atFoot}) noteStands(
  WidgetTester tester,
  int long, {
  required Finder view,
  Finder? over,
}) {
  final position = standsAt(tester, view);
  final sight = tester.getRect(view);
  final foot = over == null ? sight.bottom : tester.getRect(over).top;
  final end = tester.getRect(saidIn(view, 'Mine, $long:')).bottom;
  final left = position.axisDirection == AxisDirection.up
      ? position.extentBefore
      : position.extentAfter;
  return (
    endInSight: end > sight.top && end <= foot + footNear,
    atFoot: left <= footNear,
  );
}

/// How far down its thread [view] stands, and whether your note is in the
/// thread, all of it under the view.
({double at, bool noteUnder}) readsAt(WidgetTester tester, Finder view) {
  final start = saidIn(view, 'Mine, 1:');
  return (
    at: standsAt(tester, view).pixels,
    noteUnder:
        start.evaluate().length == 1 &&
        tester.getRect(start).top >= tester.getRect(view).bottom - footNear,
  );
}

/// How far down it the view of a chat's or a file's [thread] stands, and
/// whether To the latest marks what waits under it: up from its foot, such a
/// thread draws nothing that came since, yours included, until you're back
/// there.
({double at, bool marked}) readsUp(WidgetTester tester, Finder thread) => (
  at: standsAt(tester, talkIn(thread)).pixels,
  marked: latestDotShown(tester, thread) == 1,
);

/// How far down it the view of [thread] stands, whether your note is in it, all
/// of it under the view, and whether To the latest shows.
({double at, bool noteUnder, bool latest}) readsOver(
  WidgetTester tester,
  Finder thread,
) {
  final (:at, :noteUnder) = readsAt(tester, talkIn(thread));
  return (
    at: at,
    noteUnder: noteUnder,
    latest: latestShown(tester, thread) == 1,
  );
}

/// Sees that [view] stands at the top of its thread, which is longer than it
/// holds.
void standsAtTop(WidgetTester tester, Finder view) {
  final position = standsAt(tester, view);
  if (position.pixels != 0 || position.extentAfter <= footNear) {
    throw StateError('The view stood elsewhere, or held it all: $position.');
  }
}

/// Where [view] stands, seen to be between its thread's top and its foot.
double standsBetween(WidgetTester tester, Finder view) {
  final position = standsAt(tester, view);
  if (position.pixels <= 0 || position.extentAfter <= footNear) {
    throw StateError('The view stood at an end of its thread: $position.');
  }
  return position.pixels;
}

/// Drags [view] up by a finger, which takes the sheet it's in up first, until
/// it has left its thread's top, and gives how far down it stands.
Future<double> dragFromTop(WidgetTester tester, Finder view) async {
  final finger = await tester.startGesture(
    tester.getRect(view).bottomCenter - const Offset(0, 24),
  );
  for (var move = 0; move < 40 && standsAt(tester, view).pixels < 80; move++) {
    await finger.moveBy(const Offset(0, -20));
    await tester.pump();
  }
  await finger.up();
  await settle(tester);
  return standsBetween(tester, view);
}

/// Sees that [view] holds all of its thread.
void holdsAll(WidgetTester tester, Finder view) {
  final under = standsAt(tester, view).maxScrollExtent;
  if (under > 0) throw StateError('The view held all but $under.');
}

/// Makes the window as short as still has [view] hold all of its thread, by
/// ever smaller steps.
Future<void> fitWindowTo(WidgetTester tester, Finder view) async {
  final width = tester.view.physicalSize.width;
  var height = 1200.0;
  Future<bool> holdsIt(double height) async {
    setWindowSize(tester, Size(width, height));
    await settle(tester);
    return standsAt(tester, view).maxScrollExtent == 0;
  }

  if (!await holdsIt(height)) {
    throw StateError('No window $height tall holds it whole.');
  }
  for (final step in const [128.0, 32.0, 8.0]) {
    while (await holdsIt(height - step)) {
      height -= step;
    }
  }
  await holdsIt(height);
}

/// Scrolls the talk in [thread] to its foot, then back up as a drag through it
/// does, and gives how far down it the view stands then.
Future<double> scrolledUp(WidgetTester tester, Finder thread) async {
  final position = standsAt(tester, talkIn(thread));
  // A list tells its foot better the nearer it's built to it.
  while (position.extentAfter > footNear) {
    position.jumpTo(position.maxScrollExtent);
    await settle(tester);
  }
  await tester.drag(talkIn(thread), const Offset(0, 120));
  await settle(tester);
  if (position.pixels <= 0 || position.extentAfter <= footNear) {
    throw StateError('The view stood at an end of its thread: $position.');
  }
  return position.pixels;
}

/// Drags [view] up, a finger's length at a time, until [past], in it, is all under
/// it, and gives how far down its thread it stands then: by its side, as a box as
/// tall as the view scrolls its own words under a finger.
Future<double> dragUpPast(WidgetTester tester, Finder view, Finder past) async {
  while (tester.getRect(past).top < tester.getRect(view).bottom) {
    final stood = standsAt(tester, view).pixels;
    await tester.dragFrom(
      tester.getRect(view).centerLeft + const Offset(4, 0),
      const Offset(0, 160),
    );
    await settle(tester);
    if (standsAt(tester, view).pixels >= stood) {
      throw StateError('The view went no further up than $stood.');
    }
  }
  return standsBetween(tester, view);
}

/// Rests the pointer on what [on] finds.
Future<void> restOn(WidgetTester tester, Finder on) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(on));
  await settle(tester);
}

/// Writes your note, [long] paragraphs long, in [box], which grows with it:
/// one longer than a paragraph takes that room from [view].
Future<void> writeMine(
  WidgetTester tester,
  int long, {
  required Finder box,
  required Finder view,
}) async {
  final room = standsAt(tester, view).viewportDimension;
  await tester.enterText(box, mine(long));
  await settle(tester);
  if (long > 1 && standsAt(tester, view).viewportDimension >= room) {
    throw StateError('The box took no room from the view.');
  }
}

/// Taps [send], and lets what it sends settle.
Future<void> tapSend(WidgetTester tester, Finder send) async {
  await tester.tap(send);
  await deliver(tester);
  await settle(tester);
}

/// How tall the phone's keyboard stands.
const keyboard = 300.0;

/// Writes your note, [long] paragraphs long, in the box in [thread] over the
/// keyboard, taps [send], and lets the keyboard go and what's sent settle. One
/// longer than a paragraph takes more room from its view than its sheet, where
/// it stands in one, rises to make up for; but in [carried], one of the boxes that
/// [thread]'s view scrolls with its words, as those of a thread's two cards.
Future<void> sendOverKeyboard(
  WidgetTester tester,
  int long, {
  required Finder thread,
  Finder? carried,
  required Finder send,
}) async {
  final view = talkIn(thread);
  final box = carried ?? boxIn(thread);
  final room = standsAt(tester, view).viewportDimension;
  await tester.showKeyboard(box);
  await raiseKeyboard(tester, keyboard);
  await settle(tester);
  await tester.enterText(box, mine(long));
  await settle(tester);
  if (carried == null &&
      long > 1 &&
      standsAt(tester, view).viewportDimension >= room) {
    throw StateError('The keyboard and the box took no room from the view.');
  }
  await tester.tap(send);
  await deliver(tester);
  await lowerKeyboard(tester, keyboard);
  await settle(tester);
}
