import 'dart:async';

import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/webview.dart';

// A page's view on WebView2, built again as you come back to it (motion.md,
// *Opening a chat*; A812): on the platform view it had, whose texture stands
// with the page's last picture, so that its first frame draws it, and a click
// or the wheel goes to the page at once. That the texture stands while its page
// is hidden, and until it has painted again, is the plugin's Windows side, C++
// over WebView2, and isn't here.

/// Where the click and the wheel are, in the window: over the view, away from
/// where the pointer was over it last.
const _there = Offset(120, 80);
const _beside = Offset(420, 80);

/// Shows [surface]'s view, 600 by 400, in one frame.
Future<void> _build(WidgetTester tester, WebSurface surface) =>
    tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 600,
            height: 400,
            child: Builder(builder: surface.build),
          ),
        ),
      ),
    );

/// A window at a pixel a point, where 100 points are a notch of the wheel at
/// Windows' three lines, 120 of WebView2's units.
void _aPixelAPoint(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// The textures the window draws, and where.
List<(int, Rect)> _textures(WidgetTester tester) => [
  for (final element in find.byType(Texture).evaluate())
    (
      (element.widget as Texture).textureId,
      tester.getRect(find.byWidget(element.widget)),
    ),
];

void main() {
  group(
    "Given a page's view on WebView2, drawn, kept alive as its pane went,",
    () {
      late WebViewChannels channels;

      setUp(() => channels = WebViewChannels(wheelLines: 3));

      /// Opens the page, and has its pane go: its surface, and what its view drew.
      Future<({PageSurface page, List<(int, Rect)> drew})> leave(
        WidgetTester tester,
      ) async {
        channels.answer(tester);
        final web = WebPageWeb(FakeBackend());
        addTearDown(web.dispose);
        final page = web.surface();
        addTearDown(page.dispose);
        await _build(tester, page);
        await tester.pumpAndSettle();
        final drew = _textures(tester);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        channels.calls.clear();
        return (page: page, drew: drew);
      }

      testWidgets('when a pane shows it again, '
          'then its first frame draws the picture it had, where it had it, '
          'and no other view is made (A812).', (tester) async {
        final (:page, :drew) = await leave(tester);

        await _build(tester, page);
        final draws = _textures(tester);
        await tester.pumpAndSettle();

        expect(
          (draws: '$draws', made: channels.made.length),
          (draws: '$drew', made: 1),
        );
      });

      testWidgets(
        'when a pane shows it again and is clicked in its first frame, '
        'then the page has the click, where it was (A812).',
        (tester) async {
          final (:page, drew: _) = await leave(tester);

          await _build(tester, page);
          await tester.tapAt(_there, kind: PointerDeviceKind.mouse);
          await tester.pumpAndSettle();

          expect(
            [
              for (final call in channels.calls)
                if (call.method == 'setCursorPos' ||
                    call.method == 'setPointerButton')
                  '${call.method} ${call.arguments}',
            ],
            [
              'setCursorPos [120.0, 80.0]',
              'setPointerButton {button: 1, isDown: true}',
              'setPointerButton {button: 1, isDown: false}',
            ],
          );
        },
      );

      testWidgets(
        'when a pane shows it again and the wheel turns over its first frame, '
        'then the page has the turn, where it was (A812).',
        (tester) async {
          _aPixelAPoint(tester);
          final (:page, drew: _) = await leave(tester);

          await _build(tester, page);
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: _there,
              scrollDelta: const Offset(0, 100),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            [
              for (final call in channels.calls)
                if (call.method == 'setCursorPos' ||
                    call.method == 'setScrollDeltaAt')
                  '${call.method} ${call.arguments}',
            ],
            [
              'setCursorPos [120.0, 80.0]',
              'setScrollDeltaAt [0.0, -120.0, 120.0, 80.0]',
            ],
          );
        },
      );

      testWidgets('when the app lets it go, '
          'then its frames are heard no more (A812).', (tester) async {
        final (:page, drew: _) = await leave(tester);

        page.dispose();
        await tester.pumpAndSettle();

        expect(channels.hears, isFalse);
      });
    },
  );

  testWidgets(
    "Given a site's view on WebView2, drawn, kept alive as its pane went, "
    'when a pane shows it again, '
    'then its first frame draws the picture it had, where it had it, '
    'and no other view is made (A812).',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final web = WebPageWeb(FakeBackend());
      addTearDown(web.dispose);
      final site = web.site();
      addTearDown(site.dispose);
      await _build(tester, site);
      await tester.pumpAndSettle();
      final drew = _textures(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      await _build(tester, site);
      final draws = _textures(tester);
      await tester.pumpAndSettle();

      expect(
        (draws: '$draws', made: channels.made.length),
        (draws: '$drew', made: 1),
      );
    },
  );

  testWidgets(
    "Given a page's view on WebView2, whose wheel's lines Windows has yet to tell, "
    'when the wheel turns over one of its lists and the pointer goes on to the next, '
    'then the turn goes to the list it was over (A812).',
    (tester) async {
      _aPixelAPoint(tester);
      final lines = Completer<int>();
      final channels = WebViewChannels(wheelLines: lines.future)
        ..answer(tester);
      final web = WebPageWeb(FakeBackend());
      addTearDown(web.dispose);
      final page = web.surface();
      addTearDown(page.dispose);
      await _build(tester, page);
      await tester.pumpAndSettle();
      final mouse = TestPointer(1, PointerDeviceKind.mouse);

      await tester.sendEventToBinding(mouse.hover(_there));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
      await tester.sendEventToBinding(mouse.hover(_beside));
      lines.complete(3);
      await tester.pumpAndSettle();

      expect(channels.argumentsOf('setScrollDeltaAt'), [
        [0.0, -120.0, _there.dx, _there.dy],
      ]);
    },
  );

  testWidgets(
    "Given a page's view that WebView2 refused to make, its pane gone since, "
    'when a pane shows it again, '
    'then it is made, and drawn (A812).',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3, viewRefusals: 1)
        ..answer(tester);
      final web = WebPageWeb(FakeBackend());
      addTearDown(web.dispose);
      final page = web.surface();
      addTearDown(page.dispose);
      final refused = <Object>[];
      await runZonedGuarded(() async {
        await _build(tester, page);
        await tester.pumpAndSettle();
      }, (error, _) => refused.add(error));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      await _build(tester, page);
      await tester.pumpAndSettle();

      expect(
        (
          refused: refused.length,
          asked: channels.made.length,
          draws: _textures(tester).length,
        ),
        (refused: 1, asked: 2, draws: 1),
      );
    },
  );
}
