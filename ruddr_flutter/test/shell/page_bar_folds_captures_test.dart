import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_edit.dart' show PageMode;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/page_head.dart';
import '../support/pages.dart';
import '../support/system.dart' show setSystemBrightness;
import 'head_beside_page_test.dart' show headButton;
import 'page_edit_test.dart' show changeFirstItem;

// Captures of a Markdown page's bar as it folds (A767), for the coordinator: its panel
// 400, 472, 503 and 560 points wide on Windows, whose own buttons stand over its end, as
// it opens and with one change; and with its ⋯ open, at 400 and at 503.

/// A window that holds a desktop drawing's 1280 by 800 at the app's zoom.
const _window = Size(1408, 880);

/// The page opened in a panel [panel] wide in [brightness], then captured, as
/// `page-bar.<panel>.none.<theme>`; its first item changed in Edit, and captured again,
/// as `page-bar.<panel>.one.<theme>`. The captures' sizes.
Future<List<Size>> _opensAndChanges(
  WidgetTester tester, {
  required double panel,
  required Brightness brightness,
}) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    MarkdownPage.backend(),
    FakePageWeb(),
    size: _window,
    frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
  );
  await openPageIn(tester);
  final name = 'page-bar.${panel.round()}';
  final none = await captureWindow(tester, '$name.none.${brightness.name}');
  await chooseMode(tester, PageMode.edit);
  await changeFirstItem(tester);
  final one = await captureWindow(tester, '$name.one.${brightness.name}');
  return [none, one];
}

/// The head's ⋯ opened, and the window captured, as `page-bar.<panel>.more.<theme>`.
Future<Size> _opensMore(
  WidgetTester tester, {
  required double panel,
  required Brightness brightness,
}) async {
  await tester.tap(headButton('More'));
  await letPageSettle(tester);
  return captureWindow(
    tester,
    'page-bar.${panel.round()}.more.${brightness.name}',
  );
}

void main() {
  testWidgets(
    "Given Design pages' Markdown page in the panel 400 points wide, on Windows, in the light theme, "
    'when it opens, its first item is changed and ⋯ is opened, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = [
        ...await _opensAndChanges(
          tester,
          panel: 400,
          brightness: Brightness.light,
        ),
        await _opensMore(tester, panel: 400, brightness: Brightness.light),
      ];

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel 400 points wide, on Windows, in the dark theme, "
    'when it opens, its first item is changed and ⋯ is opened, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = [
        ...await _opensAndChanges(
          tester,
          panel: 400,
          brightness: Brightness.dark,
        ),
        await _opensMore(tester, panel: 400, brightness: Brightness.dark),
      ];

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel 472 points wide, on Windows, in the light theme, "
    'when it opens and its first item is changed, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = await _opensAndChanges(
        tester,
        panel: 472,
        brightness: Brightness.light,
      );

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel 472 points wide, on Windows, in the dark theme, "
    'when it opens and its first item is changed, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = await _opensAndChanges(
        tester,
        panel: 472,
        brightness: Brightness.dark,
      );

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel 503 points wide, on Windows, in the light theme, "
    'when it opens, its first item is changed and ⋯ is opened, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = [
        ...await _opensAndChanges(
          tester,
          panel: 503,
          brightness: Brightness.light,
        ),
        await _opensMore(tester, panel: 503, brightness: Brightness.light),
      ];

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel 503 points wide, on Windows, in the dark theme, "
    'when it opens, its first item is changed and ⋯ is opened, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = [
        ...await _opensAndChanges(
          tester,
          panel: 503,
          brightness: Brightness.dark,
        ),
        await _opensMore(tester, panel: 503, brightness: Brightness.dark),
      ];

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel 560 points wide, on Windows, in the light theme, "
    'when it opens and its first item is changed, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = await _opensAndChanges(
        tester,
        panel: 560,
        brightness: Brightness.light,
      );

      expect(sizes, everyElement(_window));
    },
  );

  testWidgets(
    "Given Design pages' Markdown page in the panel 560 points wide, on Windows, in the dark theme, "
    'when it opens and its first item is changed, each captured, '
    "then each capture is the window's size.",
    (tester) async {
      final sizes = await _opensAndChanges(
        tester,
        panel: 560,
        brightness: Brightness.dark,
      );

      expect(sizes, everyElement(_window));
    },
  );
}
