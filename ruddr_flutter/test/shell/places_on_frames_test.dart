import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/webview.dart';

// The page's places go on to the margin with the frame of the page that
// shows them, as WebView2 hands it over, not ahead of it (L177): beside a
// heavy drawing, WebView2 hands over every other frame of the page more
// often, and the cards, following each place the page told, ran ahead of
// what showed.

/// Where the page tells its one note's element stands, [y] down the page.
PagePlaces placesAt(double y) => PagePlaces(
  notes: {'n1': Rect.fromLTWH(40, 600 - y, 400, 24)},
  questions: const {},
  viewport: const Size(888, 640),
  y: y,
  height: 4000,
);

void main() {
  group(
    'Given the page scrolled to 100 and then 120, with no frame since,',
    () {
      late List<PagePlaces> told;
      late PlacesOnFrames placing;

      setUp(() {
        told = [];
        placing = PlacesOnFrames(told.add)
          ..place(placesAt(100))
          ..place(placesAt(120));
      });

      tearDown(() => placing.drop());

      test('when nothing more happens, '
          'then the margin is told nothing yet.', () {
        expect(told, isEmpty);
      });

      test('when a frame of the page lands, '
          'then the margin is told the page at 120 alone.', () {
        placing.frame();

        expect([for (final places in told) places.y], [120]);
      });

      test('when a frame lands and then another, '
          'then the margin is told the page at 120 once.', () {
        placing
          ..frame()
          ..frame();

        expect([for (final places in told) places.y], [120]);
      });
    },
  );

  group('Given the page scrolled to 100, with no frame since,', () {
    testWidgets('when 49 ms pass, '
        'then the margin is told nothing yet.', (tester) async {
      final told = <PagePlaces>[];
      final placing = PlacesOnFrames(told.add)..place(placesAt(100));

      await tester.pump(const Duration(milliseconds: 49));

      expect(told, isEmpty);
      placing.drop();
    });

    testWidgets('when 50 ms pass with no frame, '
        'then the margin is told the page at 100.', (tester) async {
      final told = <PagePlaces>[];
      final placing = PlacesOnFrames(told.add)..place(placesAt(100));
      addTearDown(placing.drop);

      await tester.pump(PlacesOnFrames.longest);

      expect([for (final places in told) places.y], [100]);
    });

    testWidgets('when a frame lands and 50 ms pass, '
        'then the margin was told the page at 100 once.', (tester) async {
      final told = <PagePlaces>[];
      final placing = PlacesOnFrames(told.add)..place(placesAt(100));
      addTearDown(placing.drop);

      placing.frame();
      await tester.pump(PlacesOnFrames.longest);

      expect([for (final places in told) places.y], [100]);
    });
  });

  test('Given no place told since the last frame, '
      'when a frame lands, '
      'then the margin is told nothing.', () {
    final told = <PagePlaces>[];
    final placing = PlacesOnFrames(told.add);

    placing.frame();

    expect(told, isEmpty);
    placing.drop();
  });

  testWidgets(
    "Given a page on WebView2 at rest, your note's card coming beside it, which has it laid out anew, "
    'when it tells where the note stands so, as one that shows already, and the frame that shows it lands after, '
    'then the app hears where with that frame, not before (A742).',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final told = <PageEvent>[];
      late final PageSurface surface;
      await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1.1,
        onSurface: (made) => surface = made as PageSurface,
        onPage: told.add,
      );
      List<Rect?> heard() => [
        for (final event in told)
          if (event case PagePlaces(:final notes)) notes['n1'],
      ];
      unawaited(
        surface.layer(
          const PageLayer(
            notes: [LayerNote(id: 'n1', path: '#rule', text: '')],
            follows: true,
          ),
        ),
      );

      await channels.pageCalls(tester, 'ruddrPlaces', {
        'notes': {
          'n1': [40, 320, 400, 48],
        },
        'questions': <String, Object?>{},
        'viewport': [420, 400],
        'y': 0,
        'height': 4000,
        // What once took a page at rest past its frame.
        'shown': true,
      });
      await tester.pump();
      final before = heard();
      channels.hostTells({'type': 'frame'});
      await tester.pump();

      expect(before, isEmpty);
      expect(heard(), [const Rect.fromLTWH(40, 320, 400, 48)]);
    },
  );
}
