import 'package:command_flutter/src/widgets/buttons.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/phone.dart';

void main() {
  testWidgets('Given a phone button at the top of a clipped scrolling region, '
      'when the region is tapped 4 px beside the button, '
      'then the button receives the tap.', (tester) async {
    setPhoneDrawingSize(tester);
    final pressed = <String>[];
    await pumpFrame(
      tester,
      Ground(
        child: Stack(
          children: [
            Positioned(
              left: 100,
              top: 100,
              width: 100,
              height: 100,
              child: ListView(
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: IconButtonGhost(
                      glyph: Glyphs.plus,
                      label: 'Add',
                      onPressed: () => pressed.add('Add'),
                    ),
                  ),
                  const SizedBox(height: 300),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final button = tester.getRect(find.byType(IconButtonGhost));

    await tester.tapAt(button.centerRight + const Offset(4, 0));
    await tester.pump();

    expect(pressed, ['Add']);
  });
}
