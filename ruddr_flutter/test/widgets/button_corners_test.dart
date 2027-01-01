import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;
import 'ink_button_test.dart' show onPage;

// Every button's corner is 3/14 of its height, whatever its look and size
// (look.md, *Buttons* and *Corners*; buttons/p1 A and p2 A; A221); an icon
// in a circle stays round.

/// A button of each look, each saying its look's name, as [sized] makes
/// them, each in a place 200 wide.
Widget everyLook(Button Function(ButtonLook look) sized) =>
    onPage(AppTheme.light, [
      Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          for (final look in ButtonLook.values)
            SizedBox(width: 200, child: Center(child: sized(look))),
        ],
      ),
    ]);

/// Each look's corner over the height it's drawn at, by its name.
Map<String, double> sharesOf(WidgetTester tester) => {
  for (final look in ButtonLook.values)
    look.name: cornerShareOf(tester, buttonSaying(look.name)),
};

/// The owner's share, 3/14 of a control's height (look.md, *Corners*;
/// buttons/p2 A), for each look, by its name.
Map<String, Matcher> get theShare => {
  for (final look in ButtonLook.values) look.name: closeTo(3 / 14, 1e-9),
};

void main() {
  testWidgets('Given a small button of each look, '
      'when they are drawn, '
      "then each one's corner is 3/14 of its height.", (tester) async {
    await tester.pumpWidget(
      everyLook(
        (look) =>
            Button(label: look.name, look: look, small: true, onPressed: () {}),
      ),
    );

    expect(sharesOf(tester), theShare);
  });

  testWidgets('Given a button of each look, '
      'when they are drawn, '
      "then each one's corner is 3/14 of its height.", (tester) async {
    await tester.pumpWidget(
      everyLook(
        (look) => Button(label: look.name, look: look, onPressed: () {}),
      ),
    );

    expect(sharesOf(tester), theShare);
  });

  testWidgets("Given a button of each look at a phone sheet's foot, "
      'when they are drawn, '
      "then each one's corner is 3/14 of its height.", (tester) async {
    await tester.pumpWidget(
      everyLook(
        (look) =>
            Button(label: look.name, look: look, tall: true, onPressed: () {}),
      ),
    );

    expect(sharesOf(tester), theShare);
  });

  testWidgets(
    "Given a button of each look as wide as its place, as the phone's decision's Choose, "
    'when they are drawn, '
    "then each one's corner is 3/14 of its height.",
    (tester) async {
      await tester.pumpWidget(
        everyLook(
          (look) => Button(
            label: look.name,
            look: look,
            wide: true,
            onPressed: () {},
          ),
        ),
      );

      expect(sharesOf(tester), theShare);
    },
  );

  testWidgets(
    "Given a button of each look as a phone sheet's hold, as the machine's Pause all, "
    'when they are drawn, '
    "then each one's corner is 3/14 of its height.",
    (tester) async {
      await tester.pumpWidget(
        everyLook(
          (look) => Button(
            label: look.name,
            look: look,
            large: true,
            onPressed: () {},
          ),
        ),
      );

      expect(sharesOf(tester), theShare);
    },
  );

  testWidgets('Given Send, an icon in ink, '
      'when it is drawn, '
      'then it stands in a circle.', (tester) async {
    await tester.pumpWidget(
      onPage(AppTheme.light, [
        InkIconButton(glyph: Glyphs.send, label: 'Send', onPressed: () {}),
      ]),
    );

    final ground = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(InkIconButton),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((ground.decoration as BoxDecoration).shape, BoxShape.circle);
  });
}
