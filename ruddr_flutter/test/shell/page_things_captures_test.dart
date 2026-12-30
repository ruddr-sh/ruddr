import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_field.dart' show PageField;

import '../support/captures.dart';
import '../support/diagrams.dart' show drawnDiagrams;
import '../support/pages.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/read_page.dart';
import '../support/readme_page.dart';
import '../support/system.dart' show setSystemBrightness;
import 'markdown_page_changes_test.dart' show markdownPage;

// Captures of a picture and a Mermaid drawing in a Markdown page you type in (docs.md,
// *You type into the page*; A760), for the coordinator: each selected whole, the app's
// ring round it and Edit in its corner, and with its lines open.

/// Opens the gauge's README given the window, in Edit, in the theme of [brightness].
Future<void> _editReadme(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = markdownPage(v1: readme);
  putBesidePage(backend);
  await startWithPage(tester, backend, FakePageWeb());
  await openPageExpanded(tester);
  await decodePictures(tester);
  await tester.tap(inLiveHead(find.text('Edit')));
  await letPageSettle(tester);
}

Offset _drawing(WidgetTester tester) => tester.getCenter(drawnDiagrams);
Offset _dial(WidgetTester tester) =>
    picturesOfRead(tester, dialed).single.center;

/// Clicks at [place] with the mouse.
Future<void> _click(WidgetTester tester, Offset place) async {
  await tester.tapAt(place, kind: PointerDeviceKind.mouse);
  await letPageSettle(tester);
}

/// Clicks Edit in the corner of what's selected.
Future<void> _openLines(WidgetTester tester) => _click(
  tester,
  tester.getCenter(
    find.descendant(of: drawnPage, matching: find.text('Edit')).hitTestable(),
  ),
);

void main() {
  testWidgets("Given a gauge's README in Edit, in the light theme, "
      'when its Mermaid drawing is clicked and the window captured, '
      "then the capture, a desktop drawing's size, shows the ring round it.", (
    tester,
  ) async {
    await _editReadme(tester, Brightness.light);

    await _click(tester, _drawing(tester));
    final size = await captureWindow(tester, 'a760/drawing-taken.light');

    expect(size, desktopDrawing);
    expect(find.byKey(PageField.ring), findsOneWidget);
  });

  testWidgets("Given a gauge's README in Edit, in the dark theme, "
      'when its Mermaid drawing is clicked and the window captured, '
      "then the capture, a desktop drawing's size, shows the ring round it.", (
    tester,
  ) async {
    await _editReadme(tester, Brightness.dark);

    await _click(tester, _drawing(tester));
    final size = await captureWindow(tester, 'a760/drawing-taken.dark');

    expect(size, desktopDrawing);
    expect(find.byKey(PageField.ring), findsOneWidget);
  });

  testWidgets("Given a gauge's README in Edit, in the light theme, "
      "when its Mermaid drawing's lines are opened and the window captured, "
      "then the capture, a desktop drawing's size, shows no drawing.", (
    tester,
  ) async {
    await _editReadme(tester, Brightness.light);

    await _click(tester, _drawing(tester));
    await _openLines(tester);
    final size = await captureWindow(tester, 'a760/drawing-lines.light');

    expect(size, desktopDrawing);
    expect(drawnDiagrams, findsNothing);
  });

  testWidgets("Given a gauge's README in Edit, in the dark theme, "
      "when its Mermaid drawing's lines are opened and the window captured, "
      "then the capture, a desktop drawing's size, shows no drawing.", (
    tester,
  ) async {
    await _editReadme(tester, Brightness.dark);

    await _click(tester, _drawing(tester));
    await _openLines(tester);
    final size = await captureWindow(tester, 'a760/drawing-lines.dark');

    expect(size, desktopDrawing);
    expect(drawnDiagrams, findsNothing);
  });

  testWidgets("Given a gauge's README in Edit, in the light theme, "
      'when the dial among its words is clicked and the window captured, '
      "then the capture, a desktop drawing's size, shows the ring round it.", (
    tester,
  ) async {
    await _editReadme(tester, Brightness.light);

    await _click(tester, _dial(tester));
    final size = await captureWindow(tester, 'a760/picture-taken.light');

    expect(size, desktopDrawing);
    expect(find.byKey(PageField.ring), findsOneWidget);
  });

  testWidgets("Given a gauge's README in Edit, in the dark theme, "
      'when the dial among its words is clicked and the window captured, '
      "then the capture, a desktop drawing's size, shows the ring round it.", (
    tester,
  ) async {
    await _editReadme(tester, Brightness.dark);

    await _click(tester, _dial(tester));
    final size = await captureWindow(tester, 'a760/picture-taken.dark');

    expect(size, desktopDrawing);
    expect(find.byKey(PageField.ring), findsOneWidget);
  });

  testWidgets(
    "Given a gauge's README in Edit, in the light theme, "
    "when the lines of the dial among its words are opened and the window captured, "
    "then the capture, a desktop drawing's size, shows its paragraph as the file has it.",
    (tester) async {
      await _editReadme(tester, Brightness.light);

      await _click(tester, _dial(tester));
      await _openLines(tester);
      final size = await captureWindow(tester, 'a760/picture-lines.light');

      expect(size, desktopDrawing);
      expect(
        find.textContaining('![dial](dial.png)', findRichText: true),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given a gauge's README in Edit, in the dark theme, "
    "when the lines of the dial among its words are opened and the window captured, "
    "then the capture, a desktop drawing's size, shows its paragraph as the file has it.",
    (tester) async {
      await _editReadme(tester, Brightness.dark);

      await _click(tester, _dial(tester));
      await _openLines(tester);
      final size = await captureWindow(tester, 'a760/picture-lines.dark');

      expect(size, desktopDrawing);
      expect(
        find.textContaining('![dial](dial.png)', findRichText: true),
        findsOneWidget,
      );
    },
  );
}
