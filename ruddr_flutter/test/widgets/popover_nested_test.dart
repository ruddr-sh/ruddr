import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;

// A popover in another's panel, as a role's menu in New team's sheet over
// the window (A90): what it floats is in the sheet too, so that a tap on it
// closes the menu alone, as a tap on the sheet beside it does, and a tap
// outside both closes both.

/// A desktop window.
const window = Size(1280, 800);

/// Draws New team's control and the sheet it opens over the window, which
/// holds Sheet's words and a role's chip, its menu offering reviewer, whose
/// choice [onChosen] hears.
Future<void> pumpSheet(
  WidgetTester tester, {
  required ValueChanged<String> onChosen,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Align(
      alignment: Alignment.topLeft,
      child: Popover(
        sheetWidth: 400,
        anchor: (context, toggle) => GestureDetector(
          onTap: toggle,
          child: const SizedBox(width: 80, height: 24, child: Text('Open')),
        ),
        panel: (context, close) => SheetPanel(
          width: 400,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sheet'),
              const SizedBox(height: 40),
              Popover(
                anchor: (context, toggle) => GestureDetector(
                  onTap: toggle,
                  child: const SizedBox(
                    width: 80,
                    height: 24,
                    child: Text('Role'),
                  ),
                ),
                panel: (context, closeMenu) => MenuPanel(
                  width: 216,
                  children: [
                    MenuItem(
                      label: 'reviewer',
                      onTap: () {
                        closeMenu();
                        onChosen('reviewer');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 200),
            ],
          ),
        ),
      ),
    ),
  ),
);

/// Opens the sheet, then its role's menu, each to its end.
Future<void> openMenu(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(find.text('Role'));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Taps at [where], then lets what closes close.
Future<void> tapAt(WidgetTester tester, Offset where) async {
  await tester.tapAt(where);
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets("Given a sheet over a desktop window with its role's menu open, "
      'when you choose reviewer in the menu, '
      'then reviewer is chosen, the menu closes and the sheet stays open.', (
    tester,
  ) async {
    setWindowSize(tester, window);
    String? chosen;
    await pumpSheet(tester, onChosen: (role) => chosen = role);
    await openMenu(tester);

    await tapAt(tester, tester.getCenter(find.text('reviewer')));

    expect(
      (
        chosen: chosen,
        menus: find.byType(MenuPanel).evaluate().length,
        sheets: find.text('Sheet').evaluate().length,
      ),
      (chosen: 'reviewer', menus: 0, sheets: 1),
    );
  });

  testWidgets("Given a sheet over a desktop window with its role's menu open, "
      'when you tap the sheet beside the menu, '
      'then the menu closes and the sheet stays open.', (tester) async {
    setWindowSize(tester, window);
    await pumpSheet(tester, onChosen: (_) {});
    await openMenu(tester);

    await tapAt(tester, tester.getCenter(find.text('Sheet')));

    expect(
      (
        menus: find.byType(MenuPanel).evaluate().length,
        sheets: find.text('Sheet').evaluate().length,
      ),
      (menus: 0, sheets: 1),
    );
  });

  testWidgets("Given a sheet over a desktop window with its role's menu open, "
      'when you tap the window outside both, '
      'then both close.', (tester) async {
    setWindowSize(tester, window);
    await pumpSheet(tester, onChosen: (_) {});
    await openMenu(tester);

    await tapAt(tester, const Offset(20, 780));

    expect(
      (
        menus: find.byType(MenuPanel).evaluate().length,
        sheets: find.text('Sheet').evaluate().length,
      ),
      (menus: 0, sheets: 0),
    );
  });
}
