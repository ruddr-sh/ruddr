import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/pages/headless_chromium.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/tools_here.dart';
import '../team/support/team_support.dart';
import 'support/app_letters.dart';
import 'support/picture_colours.dart';

/// A state of a page's drawing shot at a capture's size and theme (L305;
/// pages.md, *A drawing stays true to the app*): reached through the
/// page's own address, its drawing alone at the window's top left corner
/// at real size, in the capture's theme, whatever page drew it.
void main() {
  withServerpod('A page\'s state shot', (sessionBuilder, _) {
    group(
      'Given strip.html, whose section strip draws a red box in its state built and a green one in other, its default, on a ground blue in the light and yellow in the dark, fitted to half its 1600 px under a red header, '
      'and a capture of 300 × 80 at 2 pixels each, recorded light,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late String capture;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: letteredPictures,
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/strip.html', _stripPage);
          capture = await _capture(
            'strip.png',
            width: 300,
            height: 80,
            ratio: 2,
            theme: 'light',
          );
        });

        group('when its state built is shot,', () {
          late String line;
          late Uint8List shot;

          setUpAll(() async {
            line = await world.pages.shot(
              coordinator.token,
              file: '$repository/design/strip.html',
              address: '#strip-built',
              capture: capture,
            );
            shot = await File(
              '${capture.substring(0, capture.length - 4)}.shot.png',
            ).readAsBytes();
          });

          test('then the shot is the capture\'s 600 × 160 pixels.', () {
            expect(pngSizeOf(shot), (600, 160));
          });

          test(
            'then its red box stands at its top left corner at real size, 50 × 40 px, on the light ground blue.',
            () {
              expect(
                [
                  pngColourAt(shot, 0, 0),
                  pngColourAt(shot, 98, 78),
                  pngColourAt(shot, 102, 10),
                  pngColourAt(shot, 10, 82),
                ],
                ['red', 'red', 'blue', 'blue'],
              );
            },
          );

          test(
            'then nothing of the page around the drawing shows: its bottom right corner is the drawing\'s blue.',
            () {
              expect(pngColourAt(shot, 599, 159), 'blue');
            },
          );

          test(
            'then its line names the shot, the state, its size and theme, and the record they came from.',
            () {
              expect(
                line,
                '${capture.substring(0, capture.length - 4)}.shot.png · '
                '#strip-built at 300×80, 2×, light, from strip.json',
              );
            },
          );
        });

        test(
          'when its state gone is shot, '
          'then it\'s refused, naming the section\'s states.',
          () async {
            final refused = world.pages.shot(
              coordinator.token,
              file: '$repository/design/strip.html',
              address: '#strip-gone',
              capture: capture,
            );

            await expectLater(
              refused,
              throwsA(
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  '#strip-gone: its section strip has no state gone: its '
                      'states are built, other',
                ),
              ),
            );
          },
        );
      },
    );

    group(
      'Given strip.html, whose section strip draws a red box in its state built on a ground blue in the light and yellow in the dark, '
      'and a capture of 300 × 80 at 1 pixel each, recorded dark,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late String capture;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: letteredPictures,
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/strip.html', _stripPage);
          capture = await _capture(
            'strip.dark.png',
            width: 300,
            height: 80,
            ratio: 1,
            theme: 'dark',
          );
        });

        test(
          'when its state built is shot to strip-dark.png, '
          'then the drawing\'s ground is the dark one, yellow, beside its red box.',
          () async {
            final out = '${File(capture).parent.path}/strip-dark.png';

            await world.pages.shot(
              coordinator.token,
              file: '$repository/design/strip.html',
              address: 'strip-built',
              capture: capture,
              out: out,
            );

            final shot = await File(out).readAsBytes();
            expect(
              [pngColourAt(shot, 10, 10), pngColourAt(shot, 150, 10)],
              ['red', 'yellow'],
            );
          },
        );
      },
    );

    group(
      'Given lands.html as page new wrote it, opened on "lands", '
      'and a capture of 400 × 120 at 1 pixel each with no record beside it,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late String capture;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: letteredPictures,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          final file = await world.pages.create(
            coordinator.token,
            topic: 'lands',
          );
          await world.pages.open(coordinator.token, file: file, topic: 'lands');
          capture = await _capture('lands.png', width: 400, height: 120);
        });

        group('when its topic\'s state #drawing-two is shot,', () {
          late String line;
          late Uint8List shot;

          setUpAll(() async {
            line = await world.pages.shot(
              coordinator.token,
              topic: 'lands',
              address: '#drawing-two',
              capture: capture,
            );
            shot = await File(
              '${capture.substring(0, capture.length - 4)}.shot.png',
            ).readAsBytes();
          });

          test('then the shot is the capture\'s 400 × 120 pixels.', () {
            expect(pngSizeOf(shot), (400, 120));
          });

          test(
            'then its drawing stands at the top left corner at real size: its card\'s pin, in ink, at the drawing\'s 28 px padding less 10, on the kit\'s white ground.',
            () {
              expect(
                [pngColourAt(shot, 4, 4), pngColourAt(shot, 21, 29)],
                ['white', 'black'],
              );
            },
          );

          test(
            'then its line says it had no record, so the capture\'s own size, light.',
            () {
              expect(
                line,
                '${capture.substring(0, capture.length - 4)}.shot.png · '
                '#drawing-two at 400×120, 1×, light, no record beside '
                'lands.png: its own size, light',
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);

  group(
    'Given a page 5000 px down to its section, open in this machine\'s Chromium,',
    () {
      late ChromiumTab tab;

      setUp(() async {
        final browser = await HeadlessChromium.launch(
          toolHere(Tool.chromium)!,
          home: Platform.environment['HOME']!,
        );
        addTearDown(browser.stop);
        tab = await browser.tab();
        await tab.open(
          Uri.dataFromString(
            '<body style="margin: 0"><div style="height: 5000px"></div>'
            '<section style="height: 3000px"></section>',
            mimeType: 'text/html',
          ),
          dark: false,
        );
      });

      test(
        'when its script scrolls smoothly to the section, '
        'then it stands there at once, no scroll left under way to move a shot.',
        () async {
          final top = await tab.evaluate(
            'document.querySelector("section")'
            '.scrollIntoView({behavior: "smooth"}), scrollY',
          );

          expect(top, 5000);
        },
      );
    },
  );
}

/// A capture of the app [width] by [height] logical pixels at [ratio]
/// pixels each, its pixels blank, at [name] in a scratch folder of its
/// own, with its record beside it as the capture run writes it (L302) when
/// [theme] is given. Returns its path.
Future<String> _capture(
  String name, {
  required int width,
  required int height,
  int ratio = 1,
  String? theme,
}) async {
  final folder = await Directory.systemTemp.createTemp('captures.');
  addTearDown(() => folder.delete(recursive: true));
  final path = '${folder.path}/$name';
  await File(path).writeAsBytes(
    img.encodePng(img.Image(width: width * ratio, height: height * ratio)),
  );
  if (theme != null) {
    await File('${path.substring(0, path.length - 4)}.json').writeAsString(
      jsonEncode({
        'commit': '0000000000000000000000000000000000000000',
        'changed': false,
        'test': 'a capture',
        'width': width,
        'height': height,
        'pixelRatio': ratio,
        'theme': theme,
      }),
    );
  }
  return path;
}

/// A page drawn before `page shot`, with a script of its own for its
/// address, `#strip-<state>`: its section's drawing 1600 px wide, fitted
/// to half that on its stage under a red header, its ground blue in the
/// light and yellow in the dark, a red box 50 × 40 at its top left corner
/// in the state built and a green one in other.
const _stripPage = '''<!doctype html>
<title>Strip</title>
<style>
  :root { --ground: #0000ff; }
  @media (prefers-color-scheme: dark) { :root { --ground: #ffff00; } }
  html, body { margin: 0; background: #ffffff; }
  h1 { height: 300px; margin: 0; background: #ff0000; }
  .dp-stage { padding: 18px; background: #00ff00; }
  .dp-fit { position: relative; width: calc(var(--w) * var(--k) * 1px); height: calc(var(--h) * var(--k) * 1px); }
  .dp-fit > * { position: absolute; top: 0; left: 0; width: calc(var(--w) * 1px); height: calc(var(--h) * 1px); transform: scale(var(--k)); transform-origin: 0 0; }
  .drawing { background: var(--ground); }
  .box { width: 50px; height: 40px; }
</style>
<h1>A header</h1>
<section class="dp-sec" id="strip" data-states="built other" data-def="other">
  <button data-go="built">Built</button><button data-go="other">Other</button>
  <div class="dp-stage"><div class="dp-fit" style="--w:1600;--h:80;--k:0.5"><div class="drawing">
    <div class="box" data-on="built" style="background: #ff0000"></div>
    <div class="box" data-on="other" style="background: #00ff00"></div>
  </div></div></div>
</section>
<script>
  const sec = document.getElementById('strip');
  const show = (state) => {
    if (!sec.dataset.states.split(' ').includes(state)) state = sec.dataset.def;
    for (const el of sec.querySelectorAll('[data-on]')) el.hidden = el.dataset.on !== state;
    for (const tab of sec.querySelectorAll('[data-go]')) tab.setAttribute('aria-selected', String(tab.dataset.go === state));
  };
  show(location.hash.startsWith('#strip-') ? location.hash.slice(7) : sec.dataset.def);
</script>
''';
