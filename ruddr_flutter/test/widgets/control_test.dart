import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/unselected.dart';
import 'package:ruddr_flutter/src/widgets/words_under.dart';

import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart' show mouseIn;
import '../support/buttons.dart' show paletteOf;
import '../support/keys.dart' show tipSays;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'touch_target_test.dart' show pumpOnGround;

// Each button stands on the one control piece (A322): its tap, secondary
// tap and long press, its hover's ground, its touch room, what it says to
// screen readers, and a mouse's drag that starts on it, which selects
// nothing.

/// [control] on the page with its top left corner at 100, 100.
Widget placed(Widget control) =>
    Stack(children: [Positioned(left: 100, top: 100, child: control)]);

/// [control] at the end of a row whose words, A row to read, join a
/// selection around them, between two lines, Before the row and After the
/// row, all in one selection, as what you read is in the app
/// ([WordsUnder]), which tells [selected] what it holds.
Widget inSelection(Widget control, ValueChanged<String?> selected) =>
    SelectionArea(
      onSelectionChanged: (content) => selected(content?.plainText),
      child: WordsUnder(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Before the row'),
            Row(
              children: [
                const Unselected(joins: true, child: Text('A row to read')),
                const SizedBox(width: 8),
                control,
              ],
            ),
            const Text('After the row'),
          ],
        ),
      ),
    );

/// [control] on a row that opens its menu on a right-click, which goes
/// into [presses] as "row's menu".
Widget onRowWithMenu(Widget control, List<String> presses) => GestureDetector(
  onSecondaryTap: () => presses.add("row's menu"),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [const Text('A row'), const SizedBox(width: 8), control],
  ),
);

/// Drags a mouse from [from] to [to], a step at a time, as a hand does.
Future<void> mouseDrag(WidgetTester tester, Offset from, Offset to) async {
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  for (var step = 1; step <= 5; step++) {
    await mouse.moveTo(Offset.lerp(from, to, step / 5)!);
    await tester.pump();
  }
  await mouse.up();
  await tester.pump();
}

/// Where [text]'s words start on the page, a point in.
Offset startOfText(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)) + const Offset(1, 6);

/// Where [text]'s words end on the page, a point in.
Offset endOfText(WidgetTester tester, String text) =>
    tester.getTopRight(find.text(text)) + const Offset(-1, 6);

/// How far the ground of [control], the colour of the first box drawn
/// under it, has come from [rest] to [whole], from 0 to 1.
double groundShareOf(
  WidgetTester tester,
  Finder control, {
  required Color rest,
  required Color whole,
}) {
  final drawn =
      tester
              .widgetList<DecoratedBox>(
                find.descendant(
                  of: control,
                  matching: find.byType(DecoratedBox),
                ),
              )
              .first
              .decoration
          as BoxDecoration;
  final colour = drawn.color!;
  final way = [
    whole.a - rest.a,
    whole.r - rest.r,
    whole.g - rest.g,
    whole.b - rest.b,
  ];
  final gone = [
    colour.a - rest.a,
    colour.r - rest.r,
    colour.g - rest.g,
    colour.b - rest.b,
  ];
  var along = 0.0;
  var length = 0.0;
  for (var at = 0; at < 4; at++) {
    along += gone[at] * way[at];
    length += way[at] * way[at];
  }
  return along / length;
}

/// What each [Glyph] built inside [control] draws, in order.
List<GlyphData> glyphsIn(WidgetTester tester, Finder control) => [
  for (final glyph in tester.widgetList<Glyph>(
    find.descendant(of: control, matching: find.byType(Glyph)),
  ))
    glyph.data,
];

/// The [Glyph] drawing [data] inside [control].
Finder glyphIn(Finder control, GlyphData data) => find.descendant(
  of: control,
  matching: find.byWidgetPredicate(
    (widget) => widget is Glyph && widget.data == data,
  ),
);

/// A code block's ground, which its Copy stands on.
const codeGround = Color(0xFF1E2024);

/// What [copy] draws of [ground] under it, out past its side.
Finder groundOf(Finder copy, Color ground) => find.descendant(
  of: copy,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        (widget.decoration as BoxDecoration).color == ground,
  ),
);

void main() {
  readsSemantics();

  group('Given an icon button, Pin, on the desktop,', () {
    final pin = find.byType(IconButtonGhost);

    testWidgets('when it is clicked, '
        'then it is pressed.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(
          IconButtonGhost(
            glyph: Glyphs.pin,
            label: 'Pin',
            onPressed: () => presses.add('Pin'),
          ),
        ),
      );

      await tester.tap(pin);
      await tester.pump();

      expect(presses, ['Pin']);
    });

    testWidgets('when it shows, '
        'then screen readers find a button labelled Pin that they can press.', (
      tester,
    ) async {
      setWindowSize(tester, const Size(1280, 800));
      final semantics = tester.ensureSemantics();
      await pumpOnGround(
        tester,
        placed(
          IconButtonGhost(glyph: Glyphs.pin, label: 'Pin', onPressed: () {}),
        ),
      );

      final node = tester.getSemantics(find.bySemanticsLabel('Pin'));
      semantics.dispose();

      expect(
        node,
        matchesSemantics(
          label: 'Pin',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets(
      'when its glyph turns from an eye to a crossed-out eye, '
      'then the crossed-out eye comes in a step at each frame, the eye going out under it, until it stands alone.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final glyph = ValueNotifier(Glyphs.eye);
        addTearDown(glyph.dispose);
        await pumpOnGround(
          tester,
          placed(
            ValueListenableBuilder(
              valueListenable: glyph,
              builder: (context, shown, _) => IconButtonGhost(
                glyph: shown,
                label: 'Hide',
                onPressed: () {},
              ),
            ),
          ),
        );

        glyph.value = Glyphs.eyeOff;
        final frames = await eachFrame(tester, motionLimit, () {
          final off = glyphIn(pin, Glyphs.eyeOff);
          final on = glyphIn(pin, Glyphs.eye);
          return (
            off: drawnOpacityOf(tester, off),
            on: on.evaluate().isEmpty ? 0.0 : drawnOpacityOf(tester, on),
          );
        });
        await tester.pumpAndSettle();

        expect([for (final frame in frames) frame.off], stepsEachFrameTo(1));
        expect([
          for (final frame in frames) frame.on + frame.off,
        ], everyElement(closeTo(1, 1e-9)));
        expect(glyphsIn(tester, pin), [Glyphs.eyeOff]);
      },
    );
  });

  testWidgets(
    'Given a head, Chats, over a box that holds the word harbor and an icon button, Clear, beside it, on the desktop, '
    'when they show, '
    'then a screen reader hears Clear by itself, apart from the head and the word (A595).',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));

      await pumpOnGround(
        tester,
        Semantics(
          container: true,
          child: Column(
            children: [
              const Text('Chats'),
              Row(
                children: [
                  Semantics(container: true, child: const Text('harbor')),
                  IconButtonGhost(
                    glyph: Glyphs.x,
                    label: 'Clear',
                    onPressed: () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      expect(
        screenReaderLabels(),
        unorderedEquals(['Chats', 'harbor', 'Clear']),
      );
    },
  );

  testWidgets(
    'Given an icon button, Pin, on the desktop, with the mouse on it, '
    'when the mouse leaves, '
    "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final pin = find.byType(IconButtonGhost);
      await pumpOnGround(
        tester,
        placed(
          IconButtonGhost(glyph: Glyphs.pin, label: 'Pin', onPressed: () {}),
        ),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(pin));
      await tester.pumpAndSettle();
      final palette = paletteOf(tester, pin);
      double ground() => groundShareOf(
        tester,
        pin,
        rest: palette.hoverRaised.withValues(alpha: 0),
        whole: palette.hoverRaised,
      );

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      final leaving = ground();
      final frames = await eachFrame(tester, motionLimit, ground);

      expect([leaving, ...frames], stepsEachFrameTo(0));
    },
  );

  testWidgets(
    "Given an icon button, Pin, on a row that opens its menu on a right-click, on the desktop, "
    'when the button is right-clicked, '
    "then the row's menu opens, the button unpressed.",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(
          onRowWithMenu(
            IconButtonGhost(
              glyph: Glyphs.pin,
              label: 'Pin',
              onPressed: () => presses.add('Pin'),
            ),
            presses,
          ),
        ),
      );

      await tester.tap(
        find.byType(IconButtonGhost),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      expect(presses, ["row's menu"]);
    },
  );

  testWidgets('Given an icon button, Pin, on the phone, '
      'when it is pressed long, '
      'then its tip says Pin, the button unpressed.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpOnGround(
      tester,
      placed(
        IconButtonGhost(
          glyph: Glyphs.pin,
          label: 'Pin',
          onPressed: () => presses.add('Pin'),
        ),
      ),
    );

    await tester.longPress(find.byType(IconButtonGhost));
    await tester.pump();

    expect(tipSays(find.byType(IconButtonGhost), 'Pin'), findsOneWidget);
    expect(presses, isEmpty);
  });

  group(
    'Given an icon button, Pin, at the end of a row whose words join a selection around it, on the desktop,',
    () {
      testWidgets(
        'when a mouse drags from the button to the end of the line after the row, '
        'then nothing is selected.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              IconButtonGhost(
                glyph: Glyphs.pin,
                label: 'Pin',
                onPressed: () {},
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            tester.getCenter(find.byType(IconButtonGhost)),
            endOfText(tester, 'After the row'),
          );

          expect(selected ?? '', isEmpty);
        },
      );

      testWidgets(
        'when a mouse drags from the line before the row to the end of the one after it, '
        "then the selection holds the three lines' words.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              IconButtonGhost(
                glyph: Glyphs.pin,
                label: 'Pin',
                onPressed: () {},
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            startOfText(tester, 'Before the row'),
            endOfText(tester, 'After the row'),
          );

          expect(selected, 'Before the rowA row to readAfter the row');
        },
      );
    },
  );

  group('Given a button, Save, on the desktop,', () {
    final save = find.byType(Button);

    testWidgets('when it is clicked, '
        'then it is pressed.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(Button(label: 'Save', onPressed: () => presses.add('Save'))),
      );

      await tester.tap(save);
      await tester.pump();

      expect(presses, ['Save']);
    });

    testWidgets(
      'when it shows, '
      'then screen readers find a button labelled Save that they can press.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final semantics = tester.ensureSemantics();
        await pumpOnGround(
          tester,
          placed(Button(label: 'Save', onPressed: () {})),
        );

        final node = tester.getSemantics(find.bySemanticsLabel('Save'));
        semantics.dispose();

        expect(
          node,
          matchesSemantics(
            label: 'Save',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            hasTapAction: true,
          ),
        );
      },
    );

    testWidgets(
      'when the mouse comes onto it, '
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placed(
            Button(label: 'Save', look: ButtonLook.ghost, onPressed: () {}),
          ),
        );
        final mouse = await mouseIn(tester);
        final palette = paletteOf(tester, save);
        double ground() => groundShareOf(
          tester,
          save,
          rest: palette.hoverRaised.withValues(alpha: 0),
          whole: palette.hoverRaised,
        );

        await mouse.moveTo(tester.getCenter(save));
        await tester.pump();
        final onto = ground();
        final frames = await eachFrame(tester, motionLimit, ground);

        expect([onto, ...frames], stepsEachFrameTo(1));
      },
    );

    testWidgets('when it is held and let go, '
        'then its press lands, then lifts.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <bool>[];
      await pumpOnGround(
        tester,
        placed(Button(label: 'Save', onPress: presses.add, onPressed: () {})),
      );

      final finger = await tester.startGesture(tester.getCenter(save));
      await tester.pump(kLongPressTimeout);
      await finger.up();
      await tester.pump();

      expect(presses, [true, false]);
    });
  });

  testWidgets(
    'Given a button, Save, on the desktop, with the mouse on it, '
    'when the mouse leaves, '
    "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final save = find.byType(Button);
      await pumpOnGround(
        tester,
        placed(Button(label: 'Save', look: ButtonLook.ghost, onPressed: () {})),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(save));
      await tester.pumpAndSettle();
      final palette = paletteOf(tester, save);
      double ground() => groundShareOf(
        tester,
        save,
        rest: palette.hoverRaised.withValues(alpha: 0),
        whole: palette.hoverRaised,
      );

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      final leaving = ground();
      final frames = await eachFrame(tester, motionLimit, ground);

      expect([leaving, ...frames], stepsEachFrameTo(0));
    },
  );

  testWidgets(
    "Given a button, Save, on a row that opens its menu on a right-click, on the desktop, "
    'when the button is right-clicked, '
    "then the row's menu opens, the button unpressed.",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(
          onRowWithMenu(
            Button(label: 'Save', onPressed: () => presses.add('Save')),
            presses,
          ),
        ),
      );

      await tester.tap(
        find.byType(Button),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      expect(presses, ["row's menu"]);
    },
  );

  testWidgets(
    'Given a button, Save, at the end of a row whose words join a selection around it, on the phone, '
    'when it is pressed long, '
    'then nothing is selected (L144).',
    (tester) async {
      setPhoneDrawingSize(tester);
      String? selected;
      await pumpOnGround(
        tester,
        inSelection(
          Button(label: 'Save', onPressed: () {}),
          (words) => selected = words,
        ),
      );

      await tester.longPress(find.byType(Button));
      await tester.pump();

      expect(selected ?? '', isEmpty);
    },
  );

  testWidgets('Given a line to read around a button, Save, on the phone, '
      'when its first word is pressed long, '
      'then the word is selected (L144).', (tester) async {
    setPhoneDrawingSize(tester);
    String? selected;
    await pumpOnGround(
      tester,
      inSelection(
        Button(label: 'Save', onPressed: () {}),
        (words) => selected = words,
      ),
    );

    await tester.longPressAt(
      tester.getTopLeft(find.text('Before the row')) + const Offset(8, 8),
    );
    await tester.pump();

    expect(selected, 'Before');
  });

  testWidgets('Given a button, Save, on the phone, '
      'when you tap 20 px below its centre, '
      'then it is pressed.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpOnGround(
      tester,
      placed(Button(label: 'Save', onPressed: () => presses.add('Save'))),
    );

    await tester.tapAt(
      tester.getCenter(find.byType(Button)) + const Offset(0, 20),
    );
    await tester.pump();

    expect(presses, ['Save']);
  });

  group(
    'Given a button, Save, at the end of a row whose words join a selection around it, on the desktop,',
    () {
      testWidgets(
        'when a mouse drags from the button to the end of the line after the row, '
        'then nothing is selected.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              Button(label: 'Save', onPressed: () {}),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            tester.getCenter(find.byType(Button)),
            endOfText(tester, 'After the row'),
          );

          expect(selected ?? '', isEmpty);
        },
      );

      testWidgets(
        'when a mouse drags from the line before the row to the end of the one after it, '
        "then the selection holds the three lines' words, and none of the button's.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              Button(label: 'Save', onPressed: () {}),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            startOfText(tester, 'Before the row'),
            endOfText(tester, 'After the row'),
          );

          expect(selected, 'Before the rowA row to readAfter the row');
        },
      );
    },
  );

  group('Given Copy, for npm run build, on the desktop,', () {
    final copy = find.byType(CopyButton);

    testWidgets('when it is clicked, '
        'then the clipboard holds npm run build.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final copied = clipboardOf(tester);
      await pumpOnGround(
        tester,
        placed(const CopyButton(text: 'npm run build', label: 'Copy')),
      );

      await tester.tap(copy);
      await tester.pump();

      expect(copied, ['npm run build']);
    });

    testWidgets(
      'when it shows, '
      'then screen readers find a button labelled Copy that they can press.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final semantics = tester.ensureSemantics();
        await pumpOnGround(
          tester,
          placed(const CopyButton(text: 'npm run build', label: 'Copy')),
        );

        final node = tester.getSemantics(find.bySemanticsLabel('Copy'));
        semantics.dispose();

        expect(
          node,
          matchesSemantics(label: 'Copy', isButton: true, hasTapAction: true),
        );
      },
    );

    testWidgets(
      'when the mouse comes onto it, '
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placed(const CopyButton(text: 'npm run build', label: 'Copy')),
        );
        final mouse = await mouseIn(tester);
        final palette = paletteOf(tester, copy);
        double ground() => groundShareOf(
          tester,
          copy,
          rest: palette.hoverRaised.withValues(alpha: 0),
          whole: palette.hoverRaised,
        );

        await mouse.moveTo(tester.getCenter(copy));
        await tester.pump();
        final onto = ground();
        final frames = await eachFrame(tester, motionLimit, ground);

        expect([onto, ...frames], stepsEachFrameTo(1));
      },
    );

    testWidgets(
      'when it is clicked, '
      'then its check comes in a step at each frame, its copy glyph going out under it, until the check stands alone.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        clipboardOf(tester);
        await pumpOnGround(
          tester,
          placed(const CopyButton(text: 'npm run build', label: 'Copy')),
        );

        await tester.tap(copy);
        final frames = await eachFrame(tester, motionLimit, () {
          final check = glyphIn(copy, Glyphs.check);
          final glyph = glyphIn(copy, Glyphs.copy);
          return (
            check: drawnOpacityOf(tester, check),
            copy: glyph.evaluate().isEmpty
                ? 0.0
                : drawnOpacityOf(tester, glyph),
          );
        });
        await tester.pump(motionLimit);

        expect([for (final frame in frames) frame.check], stepsEachFrameTo(1));
        expect([
          for (final frame in frames) frame.check + frame.copy,
        ], everyElement(closeTo(1, 1e-9)));
        expect(glyphsIn(tester, copy), [Glyphs.check]);
      },
    );
  });

  testWidgets(
    'Given Copy, for npm run build, on the desktop, with the mouse on it, '
    'when the mouse leaves, '
    "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final copy = find.byType(CopyButton);
      await pumpOnGround(
        tester,
        placed(const CopyButton(text: 'npm run build', label: 'Copy')),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(copy));
      await tester.pumpAndSettle();
      final palette = paletteOf(tester, copy);
      double ground() => groundShareOf(
        tester,
        copy,
        rest: palette.hoverRaised.withValues(alpha: 0),
        whole: palette.hoverRaised,
      );

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      final leaving = ground();
      final frames = await eachFrame(tester, motionLimit, ground);

      expect([leaving, ...frames], stepsEachFrameTo(0));
    },
  );

  testWidgets(
    "Given Copy, for npm run build, on a row that opens its menu on a right-click, on the desktop, "
    'when Copy is right-clicked, '
    "then the row's menu opens, nothing copied.",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final copied = clipboardOf(tester);
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(
          onRowWithMenu(
            const CopyButton(text: 'npm run build', label: 'Copy'),
            presses,
          ),
        ),
      );

      await tester.tap(
        find.byType(CopyButton),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      expect(presses, ["row's menu"]);
      expect(copied, isEmpty);
    },
  );

  group('Given Copy, for npm run build, hidden, on the desktop,', () {
    final copy = find.byType(CopyButton);

    testWidgets('when a screen reader reads the page, '
        'then it finds a button labelled Copy that it can press.', (
      tester,
    ) async {
      setWindowSize(tester, const Size(1280, 800));
      final semantics = tester.ensureSemantics();
      await pumpOnGround(
        tester,
        placed(
          const CopyButton(text: 'npm run build', label: 'Copy', shown: false),
        ),
      );

      final node = tester.getSemantics(find.bySemanticsLabel('Copy'));
      semantics.dispose();

      expect(
        node,
        matchesSemantics(label: 'Copy', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('when a screen reader presses it, '
        'then the clipboard holds npm run build.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final semantics = tester.ensureSemantics();
      final copied = clipboardOf(tester);
      await pumpOnGround(
        tester,
        placed(
          const CopyButton(text: 'npm run build', label: 'Copy', shown: false),
        ),
      );

      tester.semantics.tap(find.semantics.byLabel('Copy'));
      await tester.pump();
      semantics.dispose();

      expect(copied, ['npm run build']);
    });

    testWidgets(
      'when it shows, '
      'then from the next frame it fades in a step at each frame until it stands whole.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final shown = ValueNotifier(false);
        addTearDown(shown.dispose);
        await pumpOnGround(
          tester,
          placed(
            ValueListenableBuilder(
              valueListenable: shown,
              builder: (context, shows, _) => CopyButton(
                text: 'npm run build',
                label: 'Copy',
                shown: shows,
              ),
            ),
          ),
        );
        double drawn() => drawnOpacityOf(tester, glyphIn(copy, Glyphs.copy));

        shown.value = true;
        await tester.pump();
        final showing = drawn();
        final frames = await eachFrame(tester, motionLimit, drawn);

        expect([showing, ...frames], stepsEachFrameTo(1));
      },
    );

    testWidgets(
      'when it shows, '
      'then its glyph is built as it starts to show, and not again as it fades in.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final shown = ValueNotifier(false);
        addTearDown(shown.dispose);
        await pumpOnGround(
          tester,
          placed(
            ValueListenableBuilder(
              valueListenable: shown,
              builder: (context, shows, _) => CopyButton(
                text: 'npm run build',
                label: 'Copy',
                shown: shows,
              ),
            ),
          ),
        );
        Widget glyph() => tester.widget(glyphIn(copy, Glyphs.copy));

        shown.value = true;
        await tester.pump();
        final built = glyph();
        final frames = await eachFrame(tester, motionLimit, glyph);

        expect(frames, everyElement(same(built)));
      },
    );
  });

  group(
    "Given a code block's Copy, for npm run build, its ground reaching 3 px past its side, on the desktop,",
    () {
      final copy = find.byType(CopyButton);

      testWidgets('when it shows, '
          'then one gesture detector takes its pointer.', (tester) async {
        setWindowSize(tester, const Size(1280, 800));

        await pumpOnGround(
          tester,
          placed(
            const CopyButton(
              text: 'npm run build',
              label: 'Copy',
              ground: codeGround,
              groundPast: 3,
            ),
          ),
        );

        expect(
          find.descendant(of: copy, matching: find.byType(RawGestureDetector)),
          findsOneWidget,
        );
      });

      testWidgets('when its ground past its side is clicked, '
          'then the clipboard holds npm run build.', (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final copied = clipboardOf(tester);
        await pumpOnGround(
          tester,
          placed(
            const CopyButton(
              text: 'npm run build',
              label: 'Copy',
              ground: codeGround,
              groundPast: 3,
            ),
          ),
        );

        await tester.tapAt(
          tester.getRect(groundOf(copy, codeGround)).centerRight -
              const Offset(1.5, 0),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();

        expect(copied, ['npm run build']);
      });
    },
  );

  testWidgets(
    "Given a code block's Copy, for npm run build, its ground reaching 3 px past its side, at the end of a row whose words join a selection around it, on the desktop, "
    'when a mouse drags from its ground past its side to the end of the line after the row, '
    'then nothing is selected.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      String? selected;
      await pumpOnGround(
        tester,
        inSelection(
          const CopyButton(
            text: 'npm run build',
            label: 'Copy',
            ground: codeGround,
            groundPast: 3,
          ),
          (words) => selected = words,
        ),
      );
      final ground = groundOf(find.byType(CopyButton), codeGround);

      await mouseDrag(
        tester,
        tester.getRect(ground).centerRight - const Offset(1.5, 0),
        endOfText(tester, 'After the row'),
      );

      expect(selected ?? '', isEmpty);
    },
  );

  group('Given Copy, for npm run build, on the phone,', () {
    final copy = find.byType(CopyButton);

    testWidgets('when it is pressed long, '
        'then its tip says Copy, nothing copied.', (tester) async {
      setPhoneDrawingSize(tester);
      final copied = clipboardOf(tester);
      await pumpOnGround(
        tester,
        placed(const CopyButton(text: 'npm run build', label: 'Copy')),
      );

      await tester.longPress(copy);
      await tester.pump();

      expect(tipSays(copy, 'Copy'), findsOneWidget);
      expect(copied, isEmpty);
    });

    testWidgets('when you tap 20 px right of its centre, '
        'then the clipboard holds npm run build.', (tester) async {
      setPhoneDrawingSize(tester);
      final copied = clipboardOf(tester);
      await pumpOnGround(
        tester,
        placed(const CopyButton(text: 'npm run build', label: 'Copy')),
      );

      await tester.tapAt(tester.getCenter(copy) + const Offset(20, 0));
      await tester.pump();

      expect(copied, ['npm run build']);
    });
  });

  group(
    "Given the phone's Copy chip, for npm run build, at the end of a row whose words join a selection around it, on the desktop,",
    () {
      testWidgets(
        'when a mouse drags from the chip to the end of the line after the row, '
        'then nothing is selected.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              const CopyButton(
                text: 'npm run build',
                label: 'Copy',
                chip: true,
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            tester.getCenter(find.byType(CopyButton)),
            endOfText(tester, 'After the row'),
          );

          expect(selected ?? '', isEmpty);
        },
      );

      testWidgets(
        'when a mouse drags from the line before the row to the end of the one after it, '
        "then the selection holds the three lines' words, and none of the chip's.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              const CopyButton(
                text: 'npm run build',
                label: 'Copy',
                chip: true,
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            startOfText(tester, 'Before the row'),
            endOfText(tester, 'After the row'),
          );

          expect(selected, 'Before the rowA row to readAfter the row');
        },
      );
    },
  );

  group('Given Send, an ink icon button, on the desktop,', () {
    final send = find.byType(InkIconButton);

    testWidgets('when it is clicked, '
        'then it sends.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(
          InkIconButton(
            glyph: Glyphs.send,
            label: 'Send',
            onPressed: () => presses.add('send'),
            onSecondaryTap: () => presses.add('menu'),
            onLongPress: () => presses.add('long'),
          ),
        ),
      );

      await tester.tap(send);
      await tester.pump();

      expect(presses, ['send']);
    });

    testWidgets("when it is right-clicked, "
        "then its secondary tap's menu opens, nothing sent.", (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(
          InkIconButton(
            glyph: Glyphs.send,
            label: 'Send',
            onPressed: () => presses.add('send'),
            onSecondaryTap: () => presses.add('menu'),
            onLongPress: () => presses.add('long'),
          ),
        ),
      );

      await tester.tap(
        send,
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();

      expect(presses, ['menu']);
    });

    testWidgets('when it is pressed long, '
        'then its long press does its part, nothing sent.', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final presses = <String>[];
      await pumpOnGround(
        tester,
        placed(
          InkIconButton(
            glyph: Glyphs.send,
            label: 'Send',
            onPressed: () => presses.add('send'),
            onSecondaryTap: () => presses.add('menu'),
            onLongPress: () => presses.add('long'),
          ),
        ),
      );

      await tester.longPress(send);
      await tester.pump();

      expect(presses, ['long']);
    });

    testWidgets(
      'when it shows, '
      'then screen readers find a button labelled Send that they can press, and press long.',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        final semantics = tester.ensureSemantics();
        await pumpOnGround(
          tester,
          placed(
            InkIconButton(
              glyph: Glyphs.send,
              label: 'Send',
              onPressed: () {},
              onLongPress: () {},
            ),
          ),
        );

        final node = tester.getSemantics(find.bySemanticsLabel('Send'));
        semantics.dispose();

        expect(
          node,
          matchesSemantics(
            label: 'Send',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            hasTapAction: true,
            hasLongPressAction: true,
          ),
        );
      },
    );

    testWidgets(
      'when the mouse comes onto it, '
      "then from the next frame its hover's ground comes in a step at each frame until it stands whole.",
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await pumpOnGround(
          tester,
          placed(
            InkIconButton(glyph: Glyphs.send, label: 'Send', onPressed: () {}),
          ),
        );
        final mouse = await mouseIn(tester);
        final palette = paletteOf(tester, send);
        double ground() => groundShareOf(
          tester,
          send,
          rest: palette.ink,
          whole: Color.lerp(palette.ink, palette.page, .14)!,
        );

        await mouse.moveTo(tester.getCenter(send));
        await tester.pump();
        final onto = ground();
        final frames = await eachFrame(tester, motionLimit, ground);

        expect([onto, ...frames], stepsEachFrameTo(1));
      },
    );
  });

  testWidgets(
    'Given Send, an ink icon button, on the desktop, with the mouse on it, '
    'when the mouse leaves, '
    "then from the next frame its hover's ground goes out a step at each frame until none of it stands.",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final send = find.byType(InkIconButton);
      await pumpOnGround(
        tester,
        placed(
          InkIconButton(glyph: Glyphs.send, label: 'Send', onPressed: () {}),
        ),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(send));
      await tester.pumpAndSettle();
      final palette = paletteOf(tester, send);
      double ground() => groundShareOf(
        tester,
        send,
        rest: palette.ink,
        whole: Color.lerp(palette.ink, palette.page, .14)!,
      );

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      final leaving = ground();
      final frames = await eachFrame(tester, motionLimit, ground);

      expect([leaving, ...frames], stepsEachFrameTo(0));
    },
  );

  testWidgets('Given Send, an ink icon button, on the phone, '
      'when you tap 20 px right of its centre, '
      'then it sends.', (tester) async {
    setPhoneDrawingSize(tester);
    final presses = <String>[];
    await pumpOnGround(
      tester,
      placed(
        InkIconButton(
          glyph: Glyphs.send,
          label: 'Send',
          onPressed: () => presses.add('send'),
        ),
      ),
    );

    await tester.tapAt(
      tester.getCenter(find.byType(InkIconButton)) + const Offset(20, 0),
    );
    await tester.pump();

    expect(presses, ['send']);
  });

  group(
    'Given Send, an ink icon button, at the end of a row whose words join a selection around it, on the desktop,',
    () {
      testWidgets(
        'when a mouse drags from Send to the end of the line after the row, '
        'then nothing is selected.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              InkIconButton(
                glyph: Glyphs.send,
                label: 'Send',
                onPressed: () {},
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            tester.getCenter(find.byType(InkIconButton)),
            endOfText(tester, 'After the row'),
          );

          expect(selected ?? '', isEmpty);
        },
      );

      testWidgets(
        'when a mouse drags from the line before the row to the end of the one after it, '
        "then the selection holds the three lines' words.",
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          String? selected;
          await pumpOnGround(
            tester,
            inSelection(
              InkIconButton(
                glyph: Glyphs.send,
                label: 'Send',
                onPressed: () {},
              ),
              (words) => selected = words,
            ),
          );

          await mouseDrag(
            tester,
            startOfText(tester, 'Before the row'),
            endOfText(tester, 'After the row'),
          );

          expect(selected, 'Before the rowA row to readAfter the row');
        },
      );
    },
  );
}
