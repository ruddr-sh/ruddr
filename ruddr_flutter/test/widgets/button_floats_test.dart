import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show Radii;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/captures.dart' show PaintedWindow, paintWindow, pixelsApart;

// A button that floats over a list on the phone, as a review's Post review,
// stands on a ground of its own: nothing under it shows through, faded or not
// (review.md, *Post review*; L773).

const _white = Color(0xFFFFFFFF);
const _dark = Color(0xFF101010);

/// [button], as wide as its place, over a row of [row]'s colour.
Widget _over(Color row, Button button) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: ColoredBox(
        color: row,
        child: Center(child: SizedBox(width: 300, child: button)),
      ),
    ),
  ),
);

/// The one button's pixels in [window], inside its round corners.
List<Color> _buttonIn(WidgetTester tester, PaintedWindow window) {
  final face = tester.getRect(find.byType(Button));
  return window.within(face.deflate(Radii.control(face.height)));
}

void main() {
  testWidgets('Given a floating button with nothing to do, faded, '
      'when it stands over a white row, and then over a dark one, '
      'then its pixels are the same over both.', (tester) async {
    const button = Button(
      label: 'Post review',
      look: ButtonLook.ink,
      wide: true,
      floats: true,
      onPressed: null,
    );

    await tester.pumpWidget(_over(_white, button));
    final overWhite = _buttonIn(tester, await paintWindow(tester));
    await tester.pumpWidget(_over(_dark, button));
    final overDark = _buttonIn(tester, await paintWindow(tester));

    expect(pixelsApart(overWhite, overDark), 0);
  });

  testWidgets('Given a floating button that can be pressed, '
      'when it stands over a white row, and then over a dark one, '
      'then its pixels are the same over both.', (tester) async {
    final button = Button(
      label: 'Post review',
      look: ButtonLook.ink,
      wide: true,
      floats: true,
      onPressed: () {},
    );

    await tester.pumpWidget(_over(_white, button));
    final overWhite = _buttonIn(tester, await paintWindow(tester));
    await tester.pumpWidget(_over(_dark, button));
    final overDark = _buttonIn(tester, await paintWindow(tester));

    expect(pixelsApart(overWhite, overDark), 0);
  });
}
