import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

/// How a button is drawn: its ground, its words' ink, and whether its ends
/// are round, its corners half its height.
typedef ButtonFace = ({Color? ground, Color? words, bool round});

/// The corner of the one [Button] at [button], or inside it, over the
/// height it's drawn at.
double cornerShareOf(WidgetTester tester, Finder button) {
  final face = find.descendant(
    of: find.descendant(
      of: button,
      matching: find.byType(Button),
      matchRoot: true,
    ),
    matching: find.byType(DecoratedBox),
  );
  final decoration =
      tester.widget<DecoratedBox>(face.first).decoration as BoxDecoration;
  final corner = (decoration.borderRadius! as BorderRadius).topLeft.x;
  return corner / tester.getSize(face.first).height;
}

/// How the one [Button] at [button], or inside it, is drawn.
ButtonFace faceOf(WidgetTester tester, Finder button) {
  final at = find.descendant(
    of: button,
    matching: find.byType(Button),
    matchRoot: true,
  );
  final label = tester.widget<Button>(at).label;
  final face = find.descendant(of: at, matching: find.byType(DecoratedBox));
  final decoration =
      tester.widget<DecoratedBox>(face.first).decoration as BoxDecoration;
  final corner = (decoration.borderRadius as BorderRadius?)?.topLeft.x ?? 0;
  final words = tester.widget<Text>(
    find.descendant(of: at, matching: find.text(label)),
  );
  return (
    ground: decoration.color,
    words: words.style?.color,
    round: corner >= tester.getSize(face.first).height / 2,
  );
}

/// How the page bar's button at [button] is drawn, as it rests: its
/// ground, its icon's ink, as its words', and whether its ends are round.
ButtonFace barButtonFaceOf(WidgetTester tester, Finder button) {
  final ground = find
      .descendant(of: button, matching: find.byType(Container), matchRoot: true)
      .evaluate()
      .firstWhere(
        (each) => (each.widget as Container).decoration is BoxDecoration,
      );
  final decoration = (ground.widget as Container).decoration! as BoxDecoration;
  final corner = (decoration.borderRadius as BorderRadius?)?.topLeft.x ?? 0;
  final icon = tester.widget<Glyph>(
    find.descendant(of: button, matching: find.byType(Glyph)).first,
  );
  return (
    ground: decoration.color,
    words: icon.color,
    round: corner >= ground.size!.height / 2,
  );
}

/// The ground [finder]'s one widget is drawn on: the colour of the nearest
/// box over it that has one.
Color? groundUnder(WidgetTester tester, Finder finder) => tester
    .widgetList<DecoratedBox>(
      find.ancestor(of: finder, matching: find.byType(DecoratedBox)),
    )
    .map((box) => box.decoration)
    .whereType<BoxDecoration>()
    .firstWhere((decoration) => decoration.color != null)
    .color;

/// The ground of the one [Button] at [button], or inside it, as its hold
/// fills it: where the fill stands, at its start, and the rest, at its end.
({Color filled, Color rest}) holdGroundOf(WidgetTester tester, Finder button) {
  final at = find.descendant(
    of: button,
    matching: find.byType(Button),
    matchRoot: true,
  );
  final face = find.descendant(of: at, matching: find.byType(DecoratedBox));
  final decoration =
      tester.widget<DecoratedBox>(face.first).decoration as BoxDecoration;
  final colors = (decoration.gradient! as LinearGradient).colors;
  return (filled: colors.first, rest: colors.last);
}

/// How far the hover's ground of the [IconButtonGhost] at [button], its
/// own widget or one within it as its label's [Semantics], has come in,
/// from none to the raised hover's whole.
double ghostGroundOf(WidgetTester tester, Finder button) {
  final raised = Palette.of(tester.element(button)).hoverRaised;
  return ghostGroundColourOf(tester, button).a / raised.a;
}

/// The colour the ground of the [IconButtonGhost] at [button], or within
/// it, is drawn in.
Color ghostGroundColourOf(WidgetTester tester, Finder button) {
  final ground = tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: button,
          matching: find.byType(DecoratedBox),
          matchRoot: true,
        ),
      )
      .firstWhere((each) => each.decoration is BoxDecoration);
  return (ground.decoration as BoxDecoration).color!;
}

/// How an icon toggle is drawn at rest: its ground and its icon's ink.
typedef ToggleFace = ({Color ground, Color? ink});

/// How the [IconButtonGhost] at [button], or within it, is drawn at rest.
ToggleFace toggleFaceOf(WidgetTester tester, Finder button) => (
  ground: ghostGroundColourOf(tester, button),
  ink: tester
      .widget<Glyph>(find.descendant(of: button, matching: find.byType(Glyph)))
      .color,
);

/// How [palette] draws a toggle pressed, as Whole file and Wrap are
/// (page 93, rule 24): on the raised ground, its icon in ink, never the
/// accent's, which is for what needs you.
ToggleFace pressedFace(Palette palette) =>
    (ground: palette.hoverRaised, ink: palette.ink);

/// The palette [finder]'s one widget is drawn in.
Palette paletteOf(WidgetTester tester, Finder finder) =>
    Palette.of(tester.element(finder));

/// How [palette] draws what you do on your own time: on the ink, its words
/// in the page's ground, as Send (shell.md, *What you do on your own time
/// is ink*), its corners a control's, as every look's (look.md,
/// *Buttons*).
ButtonFace inkFace(Palette palette) =>
    (ground: palette.ink, words: palette.page, round: false);

/// How [palette] draws what answers what waits on you: on the accent, its
/// words in the ink drawn on it, its corners a control's.
ButtonFace goldFace(Palette palette) =>
    (ground: palette.accent, words: palette.onAccent, round: false);

/// How [words] read on [ground], as WCAG 2's contrast ratio: from 1, the
/// same, to 21, black on white.
double contrastOf(Color words, Color ground) {
  final (a, b) = (words.computeLuminance(), ground.computeLuminance());
  return (max(a, b) + .05) / (min(a, b) + .05);
}
