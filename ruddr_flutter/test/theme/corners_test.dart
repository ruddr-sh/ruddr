import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/corners.dart';
import '../widgets/ink_button_test.dart' show onPage;

// The corners (look.md, *Corners*; A221): what floats takes 12, a menu's
// rows its corner less how far in they stand, and no widget writes a
// corner as a number.

/// The corners of the ground of the one [type] drawn, as its first
/// [Container] under it has them.
BorderRadius groundCornersOf(WidgetTester tester, Type type) =>
    (tester
                .widget<Container>(
                  find
                      .descendant(
                        of: find.byType(type),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .decoration!
            as BoxDecoration)
        .borderRadius!
        .resolve(TextDirection.ltr);

void main() {
  test("Given a widget's code that draws its ground with corners of 8, "
      'when the guard reads it, '
      'then it names that line.', () {
    const source = '''
final ground = BoxDecoration(
  color: palette.well,
  borderRadius: BorderRadius.circular(8),
);
''';

    final found = cornersWrittenIn('lib/src/shell/well.dart', source);

    expect(found, [
      'lib/src/shell/well.dart:3: borderRadius: BorderRadius.circular(8),',
    ]);
  });

  test(
    "Given a widget's code that writes its corner of 8 on a line of its own, "
    'when the guard reads it, '
    'then it names the line the corner begins on.',
    () {
      const source = '''
final corners = BorderRadius.circular(
  8,
);
''';

      final found = cornersWrittenIn('lib/src/shell/well.dart', source);

      expect(found, [
        'lib/src/shell/well.dart:1: final corners = BorderRadius.circular(',
      ]);
    },
  );

  test("Given the app's code in lib, "
      'when the guard reads it, '
      'then no corner is written as a number outside the theme.', () {
    final found = cornersWrittenInLib();

    expect(found, isEmpty);
  });

  testWidgets('Given a notification, '
      'when it is drawn, '
      'then its corners are those of what floats.', (tester) async {
    await tester.pumpWidget(
      onPage(AppTheme.light, [const ToastFrame(child: Text('Triage replied'))]),
    );

    expect(
      groundCornersOf(tester, ToastFrame),
      BorderRadius.circular(Radii.float),
    );
  });

  testWidgets('Given a menu of Rename and Delete on the desktop, '
      'when it is drawn, '
      'then its corners are those of what floats.', (tester) async {
    await tester.pumpWidget(
      onPage(AppTheme.light, [
        MenuPanel(
          children: [
            MenuItem(label: 'Rename', onTap: () {}),
            MenuItem(label: 'Delete', onTap: () {}),
          ],
        ),
      ]),
    );

    expect(
      groundCornersOf(tester, MenuPanel),
      BorderRadius.circular(Radii.float),
    );
  });

  testWidgets(
    'Given a menu of Rename and Delete on the desktop, '
    'when it is drawn, '
    "then Rename's corners are the menu's less how far in from its edge Rename stands.",
    (tester) async {
      await tester.pumpWidget(
        onPage(AppTheme.light, [
          MenuPanel(
            children: [
              MenuItem(label: 'Rename', onTap: () {}),
              MenuItem(label: 'Delete', onTap: () {}),
            ],
          ),
        ]),
      );

      final menu = tester.getRect(find.byType(MenuPanel));
      final rename = tester.getRect(find.byType(MenuItem).first);
      expect(
        (
          corner: groundCornersOf(tester, MenuItem).topLeft.x,
          inTop: rename.top - menu.top,
        ),
        (
          corner: Radii.float - (rename.left - menu.left),
          inTop: rename.left - menu.left,
        ),
      );
    },
  );
}
