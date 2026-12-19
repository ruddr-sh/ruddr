import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show Composer;
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show Popover, SheetFade;

import '../shell/page_margin_test.dart' show webWith;
import '../support/app.dart';
import '../support/builds.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone, openAtQuestion;
import 'page_sheet_test.dart' show sheetGrab;

// A178: a sheet on the phone drags and scrolls, and the keyboard rises, with
// no more work than each frame's move asks for (the owner, 2026-11-28:
// "Scrolling or dragging bottom sheets with decisions (threads on pages) on
// mobile is feeling laggish"; "The keyboard opening sometimes is also
// feeling the same").

/// The decisions page on the phone with its threads long ([LongSheets]),
/// opened from its card at P9, whole in the sheet.
Future<void> openLongAtQuestion(WidgetTester tester) => openAtQuestion(
  tester,
  webWith(n4: n4OnPhone, n1: n1OnPhone),
  backend: LongSheets.backend(),
);

/// The decisions page on the phone with its gesture bar, [bar] px tall,
/// opened from its card with its threads long ([LongSheets]), and n4's
/// thread of twenty entries more open in its sheet.
Future<void> openLongN4(WidgetTester tester, {required double bar}) async {
  setPhoneDrawingSize(tester);
  gestureBar(tester, bar);
  await openLongAtQuestion(tester);
  await backToTheList(tester);
  await tester.tap(
    inPage(find.textContaining(PagesPage.n4.words!, findRichText: true)).first,
  );
  await letPageSettle(tester);
}

/// What scrolls in the page's sheet.
Finder get sheetScroll =>
    find.descendant(of: theSheet, matching: find.byType(Scrollable)).first;

/// The fade over the foot of what scrolls in the page's sheet: the one box
/// drawn in a gradient beside it, not in it.
Finder get sheetFoot => find.descendant(
  of: find.descendant(of: theSheet, matching: find.byType(SheetFade)),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).gradient != null &&
        find
            .ancestor(
              of: find.byWidget(widget),
              matching: find.byType(Scrollable),
            )
            .evaluate()
            .isEmpty,
  ),
);

/// The box in the page's sheet.
Finder get sheetBox =>
    find.descendant(of: theSheet, matching: find.byType(EditableText)).last;

/// Swipes the sheet's grab down 96 px and back, then up 240 px, which pulls
/// up a sheet that holds more than its half, and back, a frame a step.
Future<void> swipeGrabDownAndUp(WidgetTester tester) async {
  final swipe = await tester.startGesture(tester.getCenter(sheetGrab));
  for (final (by, steps) in [(16.0, 6), (-16.0, 6), (-24.0, 10), (24.0, 10)]) {
    for (var step = 0; step < steps; step++) {
      await swipe.moveBy(Offset(0, by));
      await tester.pump();
    }
  }
  await swipe.up();
  await tester.pump();
}

/// Drags what scrolls in the sheet up by [by], a frame each 8 px.
Future<void> scrollSheetUp(WidgetTester tester, double by) async {
  final drag = await tester.startGesture(tester.getCenter(sheetScroll));
  // Past the slop first, which moves nothing.
  await drag.moveBy(const Offset(0, -20));
  await tester.pump();
  for (var moved = 0.0; moved < by; moved += 8) {
    await drag.moveBy(const Offset(0, -8));
    await tester.pump();
  }
  await drag.up();
  await tester.pump();
}

/// The rows' words mounted now, on the screen or past it.
Set<Element> rowsMounted() => {
  ...find.byType(MessageLine, skipOffstage: false).evaluate(),
};

void main() {
  readsSemantics();

  group('Given the decisions page on the phone from its card, '
      'and P9 whole in its sheet with a thread of thirty,', () {
    testWidgets('when you swipe its grab down and back, '
        'and up past where it rests, pulling it up, and back, '
        'then none of its messages builds.', (tester) async {
      await openLongAtQuestion(tester);

      final built = await buildsOf<MessageText>(
        () => swipeGrabDownAndUp(tester),
      );

      expect(built, 0);
    });

    testWidgets('when it is pulled up by its grab and then scrolled up, '
        'then none of its words is painted again as it scrolls.', (
      tester,
    ) async {
      await openLongAtQuestion(tester);
      await tester.drag(sheetGrab, const Offset(0, -600));
      await letPageSettle(tester);

      final painted = await paintsOf<RenderParagraph>(
        () => scrollSheetUp(tester, 160),
      );

      expect(painted, 0);
    });

    testWidgets('when its box takes the focus, '
        'and the keyboard rises past the gesture bar, '
        'then none of its messages builds, nor any menu on the screen.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      gestureBar(tester, 15);
      await openLongAtQuestion(tester);
      await tester.tap(sheetBox);
      await tester.pump();

      var menus = -1;
      final messages = await buildsOf<MessageText>(() async {
        menus = await buildsOf<Popover>(() => raiseKeyboard(tester, 300));
      });

      expect([messages, menus], [0, 0]);
    });
  });

  group('Given the decisions page on the phone from its card, '
      'and its forty threads in the sheet, pulled up by its grab,', () {
    /// Opens the page's forty threads in its sheet, and pulls the sheet up
    /// by its grab, so that a drag on the list scrolls it.
    Future<void> openPulledUpList(WidgetTester tester) async {
      await openLongAtQuestion(tester);
      await backToTheList(tester);
      await tester.drag(sheetGrab, const Offset(0, -600), warnIfMissed: false);
      await letPageSettle(tester);
    }

    testWidgets('when the list is scrolled up, '
        'then only the rows that come into view build, none again.', (
      tester,
    ) async {
      await openPulledUpList(tester);
      final before = rowsMounted();

      var rebuilt = -1;
      final built = await buildsOf<MessageLine>(() async {
        rebuilt = await rebuildsOf<MessageLine>(
          () => scrollSheetUp(tester, 160),
        );
      });
      final came = rowsMounted().difference(before);

      expect(came, isNotEmpty);
      expect([rebuilt, built], [0, came.length]);
    });

    testWidgets('when the list is scrolled up, '
        "then its foot's fade, whole before and after, builds no more.", (
      tester,
    ) async {
      await openPulledUpList(tester);
      final list = tester.state<ScrollableState>(sheetScroll).position;
      final from = list.pixels;

      final fades = await buildsOf<SheetFade>(() => scrollSheetUp(tester, 160));

      expect(list.pixels, greaterThan(from));
      expect(fades, 0);
    });

    testWidgets('when it shows, more of it below than it holds, '
        "then its foot fades over it into the sheet's ground, "
        'and is drawn on no layer of its own.', (tester) async {
      await openPulledUpList(tester);

      final list = tester.getRect(sheetScroll);
      final foot = tester.getRect(sheetFoot);
      final fade =
          (tester.widget<DecoratedBox>(sheetFoot).decoration as BoxDecoration)
                  .gradient!
              as LinearGradient;
      final ground = Palette.of(tester.element(theSheet)).surface;

      expect(
        (
          foot.bottom,
          foot.left,
          foot.right,
          foot.height > 0,
          fade.begin,
          fade.colors.first,
          fade.colors.last.a,
        ),
        (
          list.bottom,
          list.left,
          list.right,
          true,
          Alignment.bottomCenter,
          ground,
          0,
        ),
      );
      expect(tester.layers.whereType<ShaderMaskLayer>(), isEmpty);
    });
  });

  testWidgets('Given the decisions page on the phone from its card, '
      "and n4's thread of twenty entries more open in its sheet, "
      'when its box takes the focus, '
      'and the keyboard rises past the gesture bar, '
      'then none of its messages builds, nor any menu on the screen.', (
    tester,
  ) async {
    await openLongN4(tester, bar: 15);
    await tester.tap(sheetBox);
    await tester.pump();

    var menus = -1;
    final messages = await buildsOf<MessageText>(() async {
      menus = await buildsOf<Popover>(() => raiseKeyboard(tester, 300));
    });

    expect([messages, menus], [0, 0]);
  });

  group('Given the decisions page on the phone from its card, '
      "and n4's thread of twenty entries more open in its sheet, "
      'and its box with the focus over the keyboard,', () {
    /// Gives n4's box the focus, and raises the keyboard 300 px over the
    /// gesture bar, 15 px tall, as the owner's phone has it.
    Future<void> openWithKeyboardUp(WidgetTester tester) async {
      await openLongN4(tester, bar: 15);
      await tester.tap(sheetBox);
      await tester.pump();
      await raiseKeyboard(tester, 300);
      await letPageSettle(tester);
    }

    testWidgets('when its box lets the focus go, '
        'and the keyboard goes down past the gesture bar a step a frame, '
        "then the sheet stands on the keyboard's top on each frame.", (
      tester,
    ) async {
      await openWithKeyboardUp(tester);

      final sheet = <double>[];
      final keyboardTop = <double>[];
      FocusManager.instance.primaryFocus?.unfocus();
      await lowerKeyboard(
        tester,
        300,
        each: (keyboard) {
          sheet.add(tester.getRect(theSheet).bottom);
          keyboardTop.add(phoneDrawing.height - keyboard);
        },
      );

      expect(sheet, keyboardTop);
    });

    testWidgets(
      'when its box lets the focus go, '
      'and the keyboard goes down past the gesture bar a step a frame, '
      "then on each frame what the keyboard covers under the sheet is the sheet's ground.",
      (tester) async {
        await openWithKeyboardUp(tester);

        final grounds = <List<Color>>[];
        FocusManager.instance.primaryFocus?.unfocus();
        await lowerKeyboard(
          tester,
          300,
          each: (keyboard) async {
            if (keyboard == 0) return;
            final painted = await paintWindow(tester);
            final sheet = tester.getRect(theSheet);
            grounds.add([
              for (final y in [
                sheet.bottom + 1,
                (sheet.bottom + phoneDrawing.height) / 2,
                phoneDrawing.height - 1,
              ])
                painted.at(Offset(sheet.center.dx, y)),
            ]);
          },
        );

        final ground = Palette.of(tester.element(theSheet)).surface;
        expect(grounds, List.filled(4, [ground, ground, ground]));
      },
    );

    testWidgets('when its box lets the focus go, '
        'and the keyboard goes down past the gesture bar a step a frame, '
        'then none of its messages builds again, nor any menu.', (
      tester,
    ) async {
      await openWithKeyboardUp(tester);

      var menus = -1;
      final messages = await rebuildsOf<MessageText>(() async {
        menus = await rebuildsOf<Popover>(() async {
          FocusManager.instance.primaryFocus?.unfocus();
          await lowerKeyboard(tester, 300);
        });
      });

      expect([messages, menus], [0, 0]);
    });
  });

  testWidgets('Given the decisions page on the phone from its card, '
      'and its forty threads up in the sheet over the keyboard, '
      'when you swipe its grab down, '
      'then the sheet follows your finger.', (tester) async {
    setPhoneDrawingSize(tester);
    gestureBar(tester, 15);
    await openLongAtQuestion(tester);
    await backToTheList(tester);
    await raiseKeyboard(tester, 300);
    await letPageSettle(tester);

    final swipe = await tester.startGesture(tester.getCenter(sheetGrab));
    // Past the slop, from where the swipe takes the sheet.
    await swipe.moveBy(const Offset(0, 20));
    await tester.pump();
    final before = tester.getRect(theSheet).top;
    await swipe.moveBy(const Offset(0, 16));
    await tester.pump();
    final after = tester.getRect(theSheet).top;
    await swipe.up();

    expect(after - before, 16);
  });

  testWidgets(
    'Given Design pages on the phone with thirty turns in its thread, '
    'when its box takes the focus, '
    'and the keyboard rises past the gesture bar, '
    'then none of its messages builds, nor any menu on the screen.',
    (tester) async {
      setPhoneDrawingSize(tester);
      gestureBar(tester, 15);
      await startPhoneWithPage(
        tester,
        LongSheets.backend(),
        webWith(n4: n4OnPhone, n1: n1OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(
        find
            .descendant(
              of: find.byType(Composer),
              matching: find.byType(EditableText),
            )
            .first,
      );
      await tester.pump();

      var menus = -1;
      final messages = await buildsOf<MessageText>(() async {
        menus = await buildsOf<Popover>(() => raiseKeyboard(tester, 300));
      });

      expect([messages, menus], [0, 0]);
    },
  );
}
