import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart' show Material, TextField;
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

import '../support/captures.dart';
import '../support/phone.dart';

// A scroll stays with what it began on (A694; the owner, 2026-12-28:
// "scrolling won't continue to scroll the page. It will only scroll the page
// if the comment is already at the end/start position when the scroll
// starts"): with the wheel, a trackpad and a finger alike.

const page = Key('page');
const first = Key('first');
const second = Key('second');

/// [content] as a page 600 px high at the window's top left, 400 px wide.
Future<void> showPage(WidgetTester tester, Widget content) async {
  setDesktopDrawingSize(tester);
  await pumpFrame(
    tester,
    ScrollConfiguration(
      behavior: const AppScrollBehavior(),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(key: page, width: 400, height: 600, child: content),
      ),
    ),
  );
}

/// A card 200 px high, with 500 px of lines in it, of which it shows the
/// start, or with [atEnd], the end.
Widget card(Key key, {bool atEnd = false}) => SizedBox(
  key: key,
  height: 200,
  child: GlideScrollView(
    opensAtEnd: atEnd,
    child: const SizedBox(height: 500, width: 400),
  ),
);

/// The page with the first card at its top, the second 300 px further down,
/// and 2,000 px under them.
Future<void> showCards(WidgetTester tester, {bool atEnd = false}) => showPage(
  tester,
  GlideScrollView(
    child: Column(
      children: [
        card(first, atEnd: atEnd),
        const SizedBox(height: 100),
        card(second),
        const SizedBox(height: 2000),
      ],
    ),
  ),
);

/// How far down what [key] is stands, itself and none of the scrolls in it.
double standsAt(WidgetTester tester, Key key) => tester
    .state<ScrollableState>(
      find
          .descendant(of: find.byKey(key), matching: find.byType(Scrollable))
          .first,
    )
    .position
    .pixels;

/// How far down the page and its two cards stand.
({double page, double first, double second}) stand(WidgetTester tester) => (
  page: standsAt(tester, page),
  first: standsAt(tester, first),
  second: standsAt(tester, second),
);

/// Spins the wheel over [at], a notch of [by] each, 100 ms apart.
Future<void> spin(WidgetTester tester, Offset at, List<double> by) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  for (final notch in by) {
    await tester.sendEventToBinding(mouse.hover(at));
    await tester.sendEventToBinding(mouse.scroll(Offset(0, notch)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Moves two fingers on a trackpad with the pointer at [at], each of [by]
/// from where the last left them, and lifts them.
Future<void> pan(WidgetTester tester, Offset at, List<double> by) async {
  final fingers = await tester.createGesture(kind: PointerDeviceKind.trackpad);
  await fingers.panZoomStart(at);
  var moved = 0.0;
  for (final step in by) {
    moved += step;
    await fingers.panZoomUpdate(at, pan: Offset(0, moved));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await fingers.panZoomEnd();
}

/// Drags a finger from [at], each of [by] from where the last left it, and
/// lifts it.
Future<void> drag(WidgetTester tester, Offset at, List<double> by) async {
  final finger = await tester.startGesture(at);
  for (final step in by) {
    await finger.moveBy(Offset(0, step));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await finger.up();
}

/// The phone's page, zoomed as its screens are: 300 px, the first card at its
/// end, 100 px, the second at its start, and 2,000 px under them.
Future<void> showCardsOnPhone(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(
    tester,
    ScrollConfiguration(
      behavior: const AppScrollBehavior(),
      child: Zoom(
        factor: PhoneShell.zoom,
        child: GlideScrollView(
          key: page,
          child: Column(
            children: [
              const SizedBox(height: 300),
              card(first, atEnd: true),
              const SizedBox(height: 100),
              card(second),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Lets what glides come to rest, from the frame its glide begins on.
Future<void> rest(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  group(
    'Given a page with a card on it whose lines go 300 px past what it shows, at their start,',
    () {
      testWidgets('when the wheel spins 600 px down over the card, '
          'then the card stands at its end, and the page where it was.', (
        tester,
      ) async {
        await showCards(tester);

        await spin(tester, tester.getCenter(find.byKey(first)), [
          for (var notch = 0; notch < 6; notch++) 100,
        ]);
        await rest(tester);

        expect(stand(tester), (page: 0.0, first: 300.0, second: 0.0));
      });

      testWidgets(
        'when the wheel spins the card to its end, and turns 200 px more a second after, '
        'then the page takes those.',
        (tester) async {
          await showCards(tester);
          final at = tester.getCenter(find.byKey(first));

          await spin(tester, at, [100, 100, 100, 100]);
          await tester.pump(const Duration(seconds: 1));
          await spin(tester, at, [100, 100]);
          await rest(tester);

          expect(stand(tester), (page: 200.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when the wheel spins the card to its end, and goes on once the pointer is moved off it, '
        'then the page takes what comes after.',
        (tester) async {
          await showCards(tester);

          await spin(tester, tester.getCenter(find.byKey(first)), [
            100,
            100,
            100,
            100,
          ]);
          await spin(tester, const Offset(200, 250), [100]);
          await rest(tester);

          expect(stand(tester), (page: 100.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when the wheel spins the card to its end, and the pointer goes off it and back before the next notch, '
        'then the page takes that notch.',
        (tester) async {
          await showCards(tester);
          final at = tester.getCenter(find.byKey(first));
          final mouse = TestPointer(1, PointerDeviceKind.mouse);

          await spin(tester, at, [100, 100, 100, 100]);
          await tester.sendEventToBinding(mouse.hover(const Offset(200, 250)));
          await tester.sendEventToBinding(mouse.hover(at));
          await spin(tester, at, [100]);
          await rest(tester);

          expect(stand(tester), (page: 100.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when two fingers on a trackpad move 600 px up over the card, '
        'then the card stands at its end, and the page where it was.',
        (tester) async {
          await showCards(tester);

          await pan(tester, tester.getCenter(find.byKey(first)), [
            -200,
            -200,
            -200,
          ]);
          await rest(tester);

          expect(stand(tester), (page: 0.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets('when a finger drags 550 px up from the foot of the card, '
          'then the card stands at its end, and the page where it was.', (
        tester,
      ) async {
        await showCards(tester);

        await drag(tester, const Offset(200, 190), [-50, -250, -250]);
        await rest(tester);

        expect(stand(tester), (page: 0.0, first: 300.0, second: 0.0));
      });
    },
  );

  group(
    'Given a page with a card on it at its end, and a second card under it, at its start,',
    () {
      testWidgets(
        'when the wheel spins 500 px down over the first, which brings the second under the pointer, '
        'then the page takes all of it, and the second card stays at its start.',
        (tester) async {
          await showCards(tester, atEnd: true);

          await spin(tester, tester.getCenter(find.byKey(first)), [
            for (var notch = 0; notch < 5; notch++) 100,
          ]);
          await rest(tester);

          expect(stand(tester), (page: 500.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when the wheel turns 200 px down over the first and 100 px back, '
        'then the page turns back with it, and the first card stays at its end.',
        (tester) async {
          await showCards(tester, atEnd: true);

          await spin(tester, tester.getCenter(find.byKey(first)), [
            100,
            100,
            -100,
          ]);
          await rest(tester);

          expect(stand(tester), (page: 100.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when two fingers on a trackpad move 500 px up over the first, which brings the second under the pointer, '
        'then the page follows them all the way, and the second card stays at its start.',
        (tester) async {
          await showCards(tester, atEnd: true);

          await pan(tester, tester.getCenter(find.byKey(first)), [
            for (var step = 0; step < 5; step++) -100,
          ]);
          await rest(tester);

          expect(stand(tester), (page: 500.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when two fingers on a trackpad move 200 px up over the first and 100 px back, '
        'then the page turns back with them, and the first card stays at its end.',
        (tester) async {
          await showCards(tester, atEnd: true);

          await pan(tester, tester.getCenter(find.byKey(first)), [
            -100,
            -100,
            100,
          ]);
          await rest(tester);

          expect(stand(tester), (page: 100.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when a finger drags up from the first by 50 px, then 100 px more and 60 px back, '
        'then the page has followed it both ways, and the first card stays at its end.',
        (tester) async {
          await showCards(tester, atEnd: true);

          await drag(tester, tester.getCenter(find.byKey(first)), [
            -50,
            -100,
            60,
          ]);
          await rest(tester);

          expect(stand(tester), (page: 40.0, first: 300.0, second: 0.0));
        },
      );

      testWidgets(
        'when a finger flicks up from the first, '
        'then the page glides on after it, and the first card stays at its end.',
        (tester) async {
          await showCards(tester, atEnd: true);

          await tester.flingFrom(
            tester.getCenter(find.byKey(first)),
            const Offset(0, -80),
            1500,
          );
          final letGo = standsAt(tester, page);
          await rest(tester);

          expect(standsAt(tester, page), greaterThan(letGo));
          expect(standsAt(tester, first), 300);
        },
      );
    },
  );

  testWidgets(
    "Given the phone's page, zoomed as its screens are, with a card at its end and a second under it, at its start, "
    'when a finger that began on the first drags the page up until the second stands where the finger came down, '
    'then the page has stayed under the finger all the way, and neither card has moved in itself.',
    (tester) async {
      await showCardsOnPhone(tester);
      final came = tester.getCenter(find.byKey(first));
      final between = tester.getCenter(find.byKey(second)).dy - came.dy;

      await drag(tester, came, [-50, -between / 2, -between / 2]);
      await rest(tester);

      expect(
        tester.getCenter(find.byKey(second)).dy,
        moreOrLessEquals(came.dy),
      );
      expect(standsAt(tester, first), 300);
      expect(standsAt(tester, second), 0);
    },
  );

  testWidgets(
    'Given a page that builds only what shows, with a card at its end at its top, '
    'when two fingers on a trackpad move 1,500 px up over the card, which takes it out of the page, '
    'then the page follows them all the way.',
    (tester) async {
      await showPage(
        tester,
        GlideScrollView.slivers(
          slivers: [
            SliverList.builder(
              itemCount: 40,
              itemBuilder: (context, row) => row == 0
                  ? card(first, atEnd: true)
                  : const SizedBox(height: 100),
            ),
          ],
        ),
      );

      await pan(tester, tester.getCenter(find.byKey(first)), [
        for (var step = 0; step < 15; step++) -100,
      ]);
      await rest(tester);

      expect(find.byKey(first), findsNothing);
      expect(standsAt(tester, page), 1500);
    },
  );

  testWidgets(
    'Given a page with a box you write in on it, its lines past its foot, at their start, '
    'when the wheel spins 1,000 px down over the box, '
    'then its last line shows, and the page stands where it was.',
    (tester) async {
      final words = TextEditingController(
        text: [for (var line = 1; line <= 12; line++) 'Berth $line'].join('\n'),
      );
      addTearDown(words.dispose);
      await showPage(
        tester,
        GlideScrollView(
          child: Column(
            children: [
              Material(
                key: first,
                child: TextField(controller: words, minLines: 4, maxLines: 4),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );

      await spin(tester, tester.getCenter(find.byKey(first)), [
        for (var notch = 0; notch < 10; notch++) 100,
      ]);
      await rest(tester);

      final box = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(first),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(
        (boxLeft: box.extentAfter, page: standsAt(tester, page)),
        (boxLeft: 0.0, page: 0.0),
      );
    },
  );
}
