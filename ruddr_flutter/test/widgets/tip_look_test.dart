import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show ControlDecoration;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';

import '../shell/icon_button_tips_test.dart' show alone, ghost;
import '../support/app.dart' show mouseIn;
import '../support/motion.dart';

// Every tip is the pages' ink tip (design page 20's `.qtip`; L358): a
// plain one, one that names its keys, the phone's long press and its tap
// tip alike, each on the ink with a control's corner for its height
// (look.md, *Corners*), all through the app's one Tip.

/// The ground under the tip that reads [words], as it's drawn: its colour,
/// and its corner over its height.
({Color? colour, double share}) tipGroundOf(WidgetTester tester, String words) {
  final ground = find
      .ancestor(of: find.text(words), matching: find.byType(DecoratedBox))
      .first;
  final size = tester.getSize(ground);
  final decoration =
      tester.widget<DecoratedBox>(ground).decoration as BoxDecoration;
  final drawn = decoration is ControlDecoration
      ? decoration.at(size)
      : decoration;
  return (
    colour: drawn.color,
    share:
        drawn.borderRadius!.resolve(TextDirection.ltr).topLeft.x / size.height,
  );
}

/// A tip's ground on the light theme's ink, with a control's corner for
/// its height: 3/14 of it (look.md, *Corners*).
final onTheInk = isA<({Color? colour, double share})>()
    .having((ground) => ground.colour, 'colour', Palette.light.ink)
    .having(
      (ground) => ground.share,
      'share',
      moreOrLessEquals(3 / 14, epsilon: 1e-9),
    );

void main() {
  testWidgets(
    'Given Measure now, an icon button, on the desktop, '
    'when the pointer rests on it, '
    'then its tip stands on the ink, with a control\'s corner for its height (L358).',
    (tester) async {
      await tester.pumpWidget(
        alone(
          FormFactor.desktop,
          IconButtonGhost(
            glyph: Glyphs.reload,
            label: 'Measure now',
            onPressed: () {},
          ),
        ),
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(ghost('Measure now')));
      await tester.pump();

      expect(tipGroundOf(tester, 'Measure now'), onTheInk);
    },
  );

  testWidgets(
    'Given New page, an icon button that Ctrl+Shift+P does, on the desktop, '
    'when the pointer rests on it, '
    "then its tip stands on the ink, with a control's corner for its height (L358).",
    (tester) async {
      await tester.pumpWidget(
        alone(
          FormFactor.desktop,
          IconButtonGhost(
            glyph: Glyphs.plus,
            label: 'New page',
            keys: const SingleActivator(
              LogicalKeyboardKey.keyP,
              control: true,
              shift: true,
            ),
            onPressed: () {},
          ),
        ),
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(ghost('New page')));
      await tester.pump();

      expect(tipGroundOf(tester, 'New page\u{FFFC}Ctrl+Shift+P'), onTheInk);
    },
  );

  testWidgets(
    'Given Measure now, an icon button, on the phone, '
    'when it is pressed long, '
    "then its tip stands on the ink, with a control's corner for its height (L358).",
    (tester) async {
      await tester.pumpWidget(
        alone(
          FormFactor.phone,
          IconButtonGhost(
            glyph: Glyphs.reload,
            label: 'Measure now',
            onPressed: () {},
          ),
        ),
      );

      await tester.longPress(ghost('Measure now'));
      await tester.pump();

      expect(tipGroundOf(tester, 'Measure now'), onTheInk);
    },
  );

  testWidgets(
    "Given a row on the phone whose tap tip says Resets Friday, "
    'when it is tapped, '
    "then its tip stands on the ink, with a control's corner for its height (L358).",
    (tester) async {
      await tester.pumpWidget(
        alone(
          FormFactor.phone,
          TapTip(
            tip: 'Resets Friday',
            builder: (context, shown) => const Text('Claude'),
          ),
        ),
      );

      await tester.tap(find.text('Claude'));
      await settle(tester);

      expect(tipGroundOf(tester, 'Resets Friday'), onTheInk);
    },
  );

  test("Given the app's code in lib, "
      'when it is read, '
      'then no file but tip.dart builds a Tooltip of its own (L358).', () {
    final building = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.path != 'lib/src/widgets/tip.dart' &&
            file.readAsStringSync().contains(RegExp(r'\bTooltip\(')))
          file.path,
    ];

    expect(building, isEmpty);
  });
}
