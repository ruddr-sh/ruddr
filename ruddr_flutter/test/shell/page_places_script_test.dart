import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import '../support/chromium.dart';
import 'page_ring_test.dart' show rectsNear;

// When a page tells the app where its notes stand (A742), as the app's script
// does in headless Chromium: only while something in the app follows them, all
// of them at once as that comes; else how far down it is, alone, once it comes
// to rest.

/// A page some eight windows tall, its rule in the second.
const tallPage = """
<!doctype html>
<html><head><meta charset="utf-8"><title>A rule</title>
<style>
body { margin: 0; font: 13px/1.45 sans-serif; }
.room { height: 900px; }
.end { height: 4000px; }
#rule { margin: 0; height: 20px; }
</style></head>
<body><div class="room"></div><p id="rule">A settled decision shrinks to its question.</p><div class="end"></div></body></html>
""";

/// Puts the app's layer on [page]: note n1 on its rule and question 9 on it
/// too, the ring around it with [ringed], what stands beside the page following
/// where they are, or nothing.
Future<void> putLayer(
  ChromiumPage page, {
  required bool follows,
  bool ringed = false,
}) => page.evaluate(
  '__ruddr.layer(${jsonEncode({
    'notes': [
      {'id': 'n1', 'path': '#rule', 'text': ''},
    ],
    'questions': [
      {'id': '9', 'on': '#rule'},
    ],
    if (ringed) 'ring': {'path': '#rule', 'text': ''},
    'follows': follows,
  })}), true',
);

/// Scrolls [page] 20 px down at each of [frames] of its frames, and then
/// [last] in the last of them, before it comes to rest.
Future<void> scrollFrames(ChromiumPage page, int frames, {String last = ''}) =>
    page.evaluate("""new Promise((done) => {
      let left = $frames;
      const step = () => {
        scrollBy(0, 20);
        if (--left > 0) return requestAnimationFrame(step);
        $last;
        done(true);
      };
      requestAnimationFrame(step);
    })""");

/// Has the page come to rest, with a few frames more.
Future<void> atRest(ChromiumPage page) async {
  await page.nextFrame();
  await page.nextFrame();
}

/// Forgets what [page] told the app so far.
Future<void> forgetTold(ChromiumPage page) =>
    page.evaluate('window.__sent.length = 0, true');

/// The rectangle [told] has for a note or a question.
Rect rectIn(Object? told, String kind, String id) {
  final [x, y, w, h] = [
    for (final value
        in ((told! as Map<String, Object?>)[kind]! as Map<String, Object?>)[id]!
            as List<Object?>)
      (value! as num).toDouble(),
  ];
  return Rect.fromLTWH(x, y, w, h);
}

void main() {
  late Chromium chromium;

  setUpAll(() async => chromium = await Chromium.start(pixelRatio: 1));

  group(
    "Given a page with your note and a question on its rule, nothing in the app that follows where they are,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(tallPage, bridged: true);
        await putLayer(page, follows: false, ringed: true);
        await atRest(page);
        await forgetTold(page);
      });

      tearDown(() => page.close());

      group('when it scrolls over thirty frames and comes to rest,', () {
        setUp(() async {
          await scrollFrames(page, 30);
          await atRest(page);
        });

        test('then it tells the app of no place.', () async {
          expect(await page.sent('ruddrPlaces'), isEmpty);
        });

        test(
          'then it tells how far down it is, once, where it rests.',
          () async {
            expect(await page.sent('ruddrDepth'), [
              {'y': 600},
            ]);
          },
        );

        test('then its ring stands around the rule still.', () async {
          final ring = await page.evaluate("""(() => {
            const r = document.querySelector('ruddr-layer').shadowRoot
              .querySelector('.ring').getBoundingClientRect();
            return [r.left, r.top, r.right, r.bottom];
          })()""");
          final [_, top, _, bottom] = [
            for (final edge in ring! as List<Object?>)
              (edge! as num).toDouble(),
          ];
          final rule = await page.rectOf('#rule');
          expect(top, inExclusiveRange(rule.top - rule.height, rule.top));
          expect(
            bottom,
            inExclusiveRange(rule.bottom, rule.bottom + rule.height),
          );
        });
      });

      test('when its margin comes beside it as it rests, '
          'then it tells at once where each is.', () async {
        final rule = await page.rectOf('#rule');

        await putLayer(page, follows: true);

        final told = (await page.sent('ruddrPlaces')).single;
        expect(
          [rectIn(told, 'notes', 'n1'), rectIn(told, 'questions', '9')],
          [rectsNear(rule), rectsNear(rule)],
        );
      });

      test('when its margin comes beside it in the midst of a scroll, '
          'then it tells at once where the rule is by then.', () async {
        await scrollFrames(
          page,
          10,
          last:
              "__ruddr.layer({ notes: [{ id: 'n1', path: '#rule', text: '' }], "
              "follows: true }); window.__at = document.querySelector('#rule')"
              '.getBoundingClientRect().top; window.__told = window.__sent.slice()',
        );

        final at = (await page.evaluate('window.__at') as num).toDouble();
        final told =
            await page.evaluate(
                  "window.__told.filter(([name]) => name === 'ruddrPlaces').map(([, data]) => data)",
                )
                as List<Object?>;
        expect(rectIn(told.single, 'notes', 'n1').top, closeTo(at, .05));
      });
    },
  );

  group(
    "Given a page 200 px down with your note on its rule, its card beside it,",
    () {
      late ChromiumPage page;

      setUp(() async {
        page = await chromium.show(tallPage, bridged: true);
        await putLayer(page, follows: true);
        await scrollFrames(page, 10);
        await atRest(page);
        await forgetTold(page);
      });

      tearDown(() => page.close());

      test(
        'when it scrolls over ten frames, '
        'then it tells where the rule is as it goes, last where it stands.',
        () async {
          await scrollFrames(page, 10);
          await atRest(page);

          final told = await page.sent('ruddrPlaces');
          final rule = await page.rectOf('#rule');
          expect(told.length, greaterThan(1));
          expect(rectIn(told.last, 'notes', 'n1'), rectsNear(rule));
        },
      );

      test(
        'when its card goes and it scrolls over ten frames, '
        'then it tells of no place any more, and how far down it is, once.',
        () async {
          await putLayer(page, follows: false);
          await scrollFrames(page, 10);
          await atRest(page);

          expect(
            (
              places: (await page.sent('ruddrPlaces')).length,
              depths: [
                for (final told in await page.sent('ruddrDepth'))
                  (told! as Map<String, Object?>)['y'],
              ].join(', '),
            ),
            (places: 0, depths: '400'),
          );
        },
      );

      test('when its card goes and comes back, the page where it was, '
          'then it tells again where the rule is.', () async {
        final rule = await page.rectOf('#rule');
        await putLayer(page, follows: false);

        await putLayer(page, follows: true);

        expect(
          rectIn((await page.sent('ruddrPlaces')).single, 'notes', 'n1'),
          rectsNear(rule),
        );
      });
    },
  );
}
