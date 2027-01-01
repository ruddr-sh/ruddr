import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/phone/phone_page.dart' show PhonePage;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/turning.dart';
import 'package:ruddr_flutter/src/widgets/under_sheet.dart';

import '../support/avatars.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// A647: what a phone's sheet at rest covers whole, and that what it uncovers
// stands, in the first frame that shows it, where it would have by then: a
// sheet that goes from one of its rests to the other in one move, and a mark
// that turns.

/// What stands in sight on a screen, and what the sheet covers of it.
const inSight = ValueKey('in sight');
const underIt = ValueKey('under it');

/// A screen 800 by 600 with a mark in its upper half and one in its lower,
/// each turning as [turns] says, and [cover] over it.
Widget marks(
  SheetCover cover, {
  required ({bool inSight, bool underIt}) turns,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(size: Size(800, 600)),
    child: UnderSheets(
      cover: cover,
      child: Stack(
        children: [
          for (final (key, turning, top) in [
            (inSight, turns.inSight, 100.0),
            (underIt, turns.underIt, 400.0),
          ])
            Positioned(
              left: 20,
              top: top,
              child: Turning(
                turning: turning,
                child: SizedBox.square(key: key, dimension: 12),
              ),
            ),
        ],
      ),
    ),
  ),
);

/// A sheet at rest over the lower half of that screen.
const SheetRest overTheLower = (
  sheet: Rect.fromLTRB(0, 300, 800, 600),
  screen: Rect.fromLTRB(0, 0, 800, 600),
);

/// Two working faces of one seed on a phone's screen, one at its top and one
/// further down, and under them a control whose menu, longer than the screen,
/// rests under it and is pulled up over the second face.
Widget facesOverAMenu() => Navigator(
  onDidRemovePage: (_) {},
  pages: [
    PhonePage(
      key: const ValueKey('screen'),
      child: Ground(
        child: Stack(
          children: [
            for (final (key, top) in [(inSight, 8.0), (underIt, 180.0)])
              Positioned(
                left: 40,
                top: top,
                child: Avatar(
                  key: key,
                  seed: 'search',
                  colors: AvatarPalettes.larch,
                  working: true,
                ),
              ),
            Positioned(
              left: 40,
              top: 300,
              width: 120,
              height: 40,
              child: Popover(
                anchor: (context, toggle) => GestureDetector(
                  onTap: toggle,
                  child: const ColoredBox(color: Color(0xFFD9DADF)),
                ),
                panel: (context, close) => MenuPanel(
                  children: [
                    for (var row = 1; row <= 40; row++)
                      MenuItem(label: 'Row $row'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ],
);

/// Where the menu's sheet stands.
Rect sheetAt(WidgetTester tester) => tester.getRect(
  find
      .ancestor(of: find.byType(SheetGrab), matching: find.byType(DecoratedBox))
      .first,
);

/// Draws the frames of a sheet's move to its end. The faces step on for good,
/// so nothing here waits for the screen to come to rest.
Future<void> letItMove(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  group('Given a sheet at rest that ends above the keyboard,', () {
    late SheetCover cover;

    setUp(() {
      cover = SheetCover()
        ..tell((
          sheet: const Rect.fromLTRB(0, 300, 400, 500),
          screen: const Rect.fromLTRB(0, 0, 400, 800),
        ));
      addTearDown(cover.dispose);
    });

    test('when a face stands whole on it, '
        'then the sheet hides the face.', () {
      final hidden = cover.hides(const Rect.fromLTRB(20, 350, 60, 390));

      expect(hidden, isTrue);
    });

    test('when a face stands partly over its top, '
        'then the sheet hides none of the face.', () {
      final hidden = cover.hides(const Rect.fromLTRB(100, 280, 140, 320));

      expect(hidden, isFalse);
    });

    test('when a face stands partly past its foot, '
        "then the sheet doesn't hide the face.", () {
      final hidden = cover.hides(const Rect.fromLTRB(20, 480, 60, 520));

      expect(hidden, isFalse);
    });

    test('when a line as wide as the screen stands on it, '
        'then the sheet hides the line.', () {
      final hidden = cover.hides(const Rect.fromLTRB(0, 350, 400, 370));

      expect(hidden, isTrue);
    });
  });

  test("Given a sheet at rest at a screen's foot, "
      "when a row runs on under it past the screen's foot, "
      'then the sheet hides the row.', () {
    final cover = SheetCover()
      ..tell((
        sheet: const Rect.fromLTRB(0, 300, 400, 800),
        screen: const Rect.fromLTRB(0, 0, 400, 800),
      ));
    addTearDown(cover.dispose);

    final hidden = cover.hides(const Rect.fromLTRB(0, 770, 400, 840));

    expect(hidden, isTrue);
  });

  test('Given a sheet at rest narrower than its screen, '
      'when a face stands partly past its side, under its round top, '
      "then the sheet doesn't hide the face.", () {
    final cover = SheetCover()
      ..tell((
        sheet: const Rect.fromLTRB(100, 300, 700, 800),
        screen: const Rect.fromLTRB(0, 0, 800, 800),
      ));
    addTearDown(cover.dispose);

    final hidden = cover.hides(const Rect.fromLTRB(80, 500, 120, 540));

    expect(hidden, isFalse);
  });

  testWidgets(
    'Given two marks turning together, a sheet at rest over the lower one, '
    'when a third of their turn passes and the sheet starts to move, '
    'then in that frame the lower one stands where the other does.',
    (tester) async {
      final cover = SheetCover();
      addTearDown(cover.dispose);
      await tester.pumpWidget(
        marks(cover, turns: (inSight: true, underIt: true)),
      );
      cover.tell(overTheLower);
      await tester.pump();
      double turned(Key key) => turnOf(tester, find.byKey(key));

      await tester.pump(Motion.full.turn ~/ 3);
      final apart = turned(underIt) != turned(inSight);
      cover.tell(null);
      await tester.pump();

      expect(
        (apart: apart, behind: turned(inSight) - turned(underIt)),
        (apart: true, behind: 0.0),
      );
    },
  );

  testWidgets(
    'Given a mark at rest whole under a sheet, nothing else turning, '
    'when its work starts, a quarter of its turn passes and the sheet starts to move, '
    'then in that frame it stands a quarter of the way round.',
    (tester) async {
      final cover = SheetCover();
      addTearDown(cover.dispose);
      await tester.pumpWidget(
        marks(cover, turns: (inSight: false, underIt: false)),
      );
      cover.tell(overTheLower);
      await tester.pump();

      await tester.pumpWidget(
        marks(cover, turns: (inSight: false, underIt: true)),
      );
      await tester.pump(Motion.full.turn ~/ 4);
      cover.tell(null);
      await tester.pump();

      expect(
        turnOf(tester, find.byKey(underIt)),
        moreOrLessEquals(1 / 4, epsilon: 1e-9),
      );
    },
  );

  testWidgets(
    "Given a phone's menu pulled up over a working face, one of the same seed in sight above it, "
    'when a finger takes the menu to where it rested in one move, '
    'then in that frame the face it uncovers stands where the other does.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpFrame(tester, facesOverAMenu());
      await tester.tapAt(const Offset(100, 320));
      await letItMove(tester);
      final rested = sheetAt(tester).top;
      final up = await tester.startGesture(
        tester.getCenter(find.byType(SheetGrab)),
      );
      await up.moveBy(const Offset(0, -20));
      await up.moveBy(const Offset(0, -400));
      await up.up();
      await letItMove(tester);
      final pulled = sheetAt(tester).top;
      double rise(Key key) => riseOf(tester, find.byKey(key));
      await tester.pump(Motion.loopStep * 7);
      final apart = rise(underIt) != rise(inSight);

      final down = await tester.startGesture(
        tester.getCenter(find.byType(SheetGrab)),
      );
      // Past what a tap may move, up, where a sheet pulled up doesn't go.
      await down.moveBy(const Offset(0, -20));
      await tester.pump();
      await down.moveBy(Offset(0, rested - pulled));
      await tester.pump();
      final now = sheetAt(tester).top;
      final behind = rise(inSight) - rise(underIt);
      await down.up();

      expect(
        (pulledUp: pulled < rested, apart: apart, at: now, behind: behind),
        (pulledUp: true, apart: true, at: rested, behind: 0.0),
      );
    },
  );

  testWidgets(
    "Given a phone's menu up on the keyboard over a working face, one of the same seed in sight above it, "
    'when the keyboard goes, and the menu drops to its place, '
    'then in that frame the face it uncovers stands where the other does.',
    (tester) async {
      setPhoneDrawingSize(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await pumpFrame(tester, facesOverAMenu());
      await tester.tapAt(const Offset(100, 320));
      await letItMove(tester);
      double rise(Key key) => riseOf(tester, find.byKey(key));
      Rect face() => tester.getRect(find.byKey(underIt));
      await tester.pump(Motion.loopStep * 7);
      final covered = face().top > sheetAt(tester).top;
      final apart = rise(underIt) != rise(inSight);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();

      expect(
        (
          covered: covered,
          apart: apart,
          uncovered: face().bottom < sheetAt(tester).top,
          behind: rise(inSight) - rise(underIt),
        ),
        (covered: true, apart: true, uncovered: true, behind: 0.0),
      );
    },
  );
}
