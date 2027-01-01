import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/read_selection.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';

import '../support/app.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/selection.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

final mobile = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

Future<void> showWords(
  WidgetTester tester, {
  required Size screen,
  required double zoom,
  required Widget words,
}) async {
  setWindowSize(tester, screen);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [onPhoneProvider.overrideWithValue(true)],
      child: MaterialApp(
        theme: AppTheme.light.copyWith(platform: defaultTargetPlatform),
        home: Zoom(
          factor: zoom,
          child: Material(
            child: ReadSelection(
              child: Padding(padding: const EdgeInsets.all(12), child: words),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> holdWord(WidgetTester tester, String text, String word) async {
  final at = wordsRectIn(tester, find.text(text), word).center;
  final touch = await longPressAt(tester, at);
  await touch.up();
  await settle(tester);
}

void expectVisibleMenu(WidgetTester tester) {
  final screen =
      Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  final labels = toolbarLabels(tester);
  expect(labels, contains('Copy'));
  for (final label in labels) {
    final button = inMenu(label);
    final rect = tester.getRect(button);
    expect(
      screen.contains(rect.topLeft) && screen.contains(rect.bottomRight),
      isTrue,
      reason: '$label must fit in $screen, drew at $rect',
    );
    expect(button.hitTestable(), findsOneWidget);
  }
}

Future<TestGesture> startEndHandleDrag(WidgetTester tester) async {
  final handles = find.byWidgetPredicate(
    (widget) =>
        widget is RawGestureDetector &&
        widget.gestures.containsKey(PanGestureRecognizer),
  );
  final centers = [
    for (var i = 0; i < handles.evaluate().length; i++)
      tester.getCenter(handles.at(i)),
  ]..sort((a, b) => a.dx.compareTo(b.dx));
  final touch = await tester.startGesture(centers.last);
  await touch.moveBy(const Offset(-24, 0));
  await tester.pump();
  await touch.moveBy(const Offset(-4, 0));
  return touch;
}

final lens = find.byType(RawMagnifier);

Future<({Rect body, Offset sample})> dragEndHandle(WidgetTester tester) async {
  final touch = await startEndHandleDrag(tester);
  await settle(tester);

  final rect = tester.getRect(lens);
  final sample =
      rect.center + tester.widget<RawMagnifier>(lens).focalPointOffset;

  await touch.up();
  await settle(tester);
  return (body: rect, sample: sample);
}

void main() {
  testWidgets('Given zoomed words at the upper left of a portrait phone, '
      'when the first word is held, '
      'then the menu fits below the word and its buttons can be tapped.', (
    tester,
  ) async {
    await showWords(
      tester,
      screen: phoneDrawing,
      zoom: 1.3,
      words: const Align(
        alignment: Alignment.topLeft,
        child: Text('Port side'),
      ),
    );

    await holdWord(tester, 'Port side', 'Port');

    expectVisibleMenu(tester);
    expect(
      tester.getRect(inMenu('Copy')).top,
      greaterThan(wordsRectIn(tester, find.text('Port side'), 'Port').bottom),
    );
  }, variant: mobile);

  testWidgets(
    'Given zoomed words at the upper right of a phone on its side at the largest text size, '
    'when the last word is held, '
    'then the menu fits below the word and its buttons can be tapped.',
    (tester) async {
      setTextScale(tester, largestText);
      await showWords(
        tester,
        screen: phoneSideways,
        zoom: 1.3,
        words: const Align(
          alignment: Alignment.topRight,
          child: Text('Starboard side'),
        ),
      );

      await holdWord(tester, 'Starboard side', 'side');

      expectVisibleMenu(tester);
      expect(
        tester.getRect(inMenu('Copy')).top,
        greaterThan(
          wordsRectIn(tester, find.text('Starboard side'), 'side').bottom,
        ),
      );
    },
    variant: mobile,
  );

  testWidgets('Given zoomed words at the lower left of a portrait phone, '
      'when the first word is held, '
      'then the menu fits above the word and its buttons can be tapped.', (
    tester,
  ) async {
    await showWords(
      tester,
      screen: phoneDrawing,
      zoom: 1.3,
      words: const Align(
        alignment: Alignment.bottomLeft,
        child: Text('Port side'),
      ),
    );

    await holdWord(tester, 'Port side', 'Port');

    expectVisibleMenu(tester);
    expect(
      tester.getRect(inMenu('Copy')).bottom,
      lessThan(wordsRectIn(tester, find.text('Port side'), 'Port').top),
    );
  }, variant: mobile);

  testWidgets('Given zoomed words at the lower right of a portrait phone, '
      'when the last word is held, '
      'then the menu fits above the word and its buttons can be tapped.', (
    tester,
  ) async {
    await showWords(
      tester,
      screen: phoneDrawing,
      zoom: 1.3,
      words: const Align(
        alignment: Alignment.bottomRight,
        child: Text('Starboard side'),
      ),
    );

    await holdWord(tester, 'Starboard side', 'side');

    expectVisibleMenu(tester);
    expect(
      tester.getRect(inMenu('Copy')).bottom,
      lessThan(wordsRectIn(tester, find.text('Starboard side'), 'side').top),
    );
  }, variant: mobile);

  testWidgets(
    'Given words along all four edges of a portrait phone at reduced zoom, '
    'when each edge word is held in turn, '
    'then Copy is on the screen and in reach every time.',
    (tester) async {
      const edges = [
        (alignment: Alignment.topCenter, text: 'North tide'),
        (alignment: Alignment.centerRight, text: 'East tide'),
        (alignment: Alignment.bottomCenter, text: 'South tide'),
        (alignment: Alignment.centerLeft, text: 'West tide'),
      ];
      await showWords(
        tester,
        screen: phoneDrawing,
        zoom: .9,
        words: Stack(
          fit: StackFit.expand,
          children: [
            for (final edge in edges)
              Align(alignment: edge.alignment, child: Text(edge.text)),
          ],
        ),
      );

      final copies = <({Rect rect, int hits})>[];
      final copy = inMenu('Copy');
      for (final edge in edges) {
        await holdWord(tester, edge.text, edge.text.split(' ').first);
        copies.add((
          rect: tester.getRect(copy),
          hits: copy.hitTestable().evaluate().length,
        ));
      }

      final screen = Offset.zero & phoneDrawing;
      for (final copy in copies) {
        expect(screen.contains(copy.rect.topLeft), isTrue);
        expect(screen.contains(copy.rect.bottomRight), isTrue);
        expect(copy.hits, 1);
      }
    },
    variant: mobile,
  );

  testWidgets('Given two zoomed lines of words near the foot of a phone, '
      'when the selection handle on the second line is dragged along it, '
      'then the lens samples the second line.', (tester) async {
    const text = 'Above the horizon\nBeneath the horizon';
    await showWords(
      tester,
      screen: phoneDrawing,
      zoom: 1.3,
      words: const Align(alignment: Alignment.bottomRight, child: Text(text)),
    );
    await holdWord(tester, text, 'Beneath');
    final secondLine = wordsRectIn(tester, find.text(text), 'Beneath');

    final result = await dragEndHandle(tester);

    expect(
      result.sample.dy,
      inInclusiveRange(secondLine.top, secondLine.bottom),
    );
  }, variant: mobile);

  testWidgets('Given zoomed words at the top of a phone, '
      'when the selection handle on the top line is dragged along it, '
      'then the lens fits inside the screen and samples the top line.', (
    tester,
  ) async {
    const text = 'Above the horizon';
    await showWords(
      tester,
      screen: phoneDrawing,
      zoom: 1.3,
      words: const Align(alignment: Alignment.topRight, child: Text(text)),
    );
    await holdWord(tester, text, 'Above');
    final topLine = wordsRectIn(tester, find.text(text), 'Above');
    final screen = Offset.zero & phoneDrawing;

    final result = await dragEndHandle(tester);

    expect(
      screen.contains(result.body.topLeft) &&
          screen.contains(result.body.bottomRight),
      isTrue,
      reason: '${result.body} must fit in $screen',
    );
    expect(result.sample.dy, inInclusiveRange(topLine.top, topLine.bottom));
  }, variant: mobile);

  testWidgets('Given zoomed words with a selection on an iPhone, '
      'when its selection handle is dragged and released, '
      'then the lens fades in with the drag and fades out on release.', (
    tester,
  ) async {
    const text = 'Beneath the horizon';
    await showWords(
      tester,
      screen: phoneDrawing,
      zoom: 1.3,
      words: const Align(alignment: Alignment.bottomRight, child: Text(text)),
    );
    await holdWord(tester, text, 'Beneath');

    final touch = await startEndHandleDrag(tester);
    await tester.pump(midMotion);
    final appearing = tester.widget<RawMagnifier>(lens).decoration.opacity;
    await settle(tester);
    final shown = tester.widget<RawMagnifier>(lens).decoration.opacity;
    await touch.up();
    await tester.pump();
    await tester.pump(midMotion);
    final leaving = tester.widget<RawMagnifier>(lens).decoration.opacity;
    await settle(tester);

    expect(appearing, inExclusiveRange(0, shown));
    expect(leaving, inExclusiveRange(0, shown));
    expect(lens, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Given an empty composer and text on the clipboard, '
      'when the empty field is held, '
      'then Paste is in reach.', (tester) async {
    fakeClipboard(tester).text = 'Harbor';
    await startThreadedPhone(tester, Threaded.backend());

    final touch = await longPressAt(tester, tester.getCenter(composerField));
    await touch.up();
    await settle(tester);

    expect(toolbarLabels(tester), ['Paste']);
    expect(inMenu('Paste').hitTestable(), findsOneWidget);
  }, variant: mobile);

  testWidgets(
    'Given a focused iPhone composer with words and text on the clipboard, '
    'when a long press places the caret, '
    'then Paste and Select All are in reach.',
    (tester) async {
      fakeClipboard(tester).text = 'Harbor';
      await startThreadedPhone(tester, Threaded.backend());
      await writeInComposer(tester, 'Atlas tide');

      await longPressWordIn(tester, composerField, 'tide');

      expect(toolbarLabels(tester).map((label) => label.toLowerCase()), [
        'paste',
        'select all',
      ]);
      for (final label in toolbarLabels(tester)) {
        expect(inMenu(label).hitTestable(), findsOneWidget);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Given a composer with words and text on the clipboard, '
    'when a word in the composer is double-tapped, '
    "then the menu fits and still offers the platform's editing actions and Search.",
    (tester) async {
      fakeClipboard(tester).text = 'Harbor';
      await startThreadedPhone(tester, Threaded.backend());
      await writeInComposer(tester, 'Atlas tide');

      final at = wordIn(tester, composerField, 'tide');
      await tester.tapAt(at);
      await tester.pump(kDoubleTapMinTime);
      await tester.tapAt(at);
      await settle(tester);

      expectVisibleMenu(tester);
      expect(toolbarItems(tester).all.map((label) => label.toLowerCase()), [
        'cut',
        'copy',
        'paste',
        if (defaultTargetPlatform == TargetPlatform.android) 'select all',
        'search',
      ]);
    },
    variant: mobile,
  );
}
