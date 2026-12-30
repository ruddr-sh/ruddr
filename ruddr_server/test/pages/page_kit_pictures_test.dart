import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/pages/headless_chromium.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/tools_here.dart';
import '../team/support/team_support.dart';
import 'support/app_letters.dart';
import 'support/picture_colours.dart';

/// A page from the kit in the app's look (S208; pages.md, The kit), light
/// and dark, wherever it shows: in the server's pictures of it, which
/// answer the kit's live link as the app does, the live kit taking over
/// from the base the page bakes in; and where nothing answers the link, as
/// opened from disk, by that base, its frame's script turning its states
/// and fitting its stage.
void main() {
  withServerpod('A page from the kit pictured', (sessionBuilder, _) {
    group(
      'Given lands.html from page new opened on "lands", pictured by this machine\'s Chromium,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: letteredPictures,
          );
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await world.pages.create(coordinator.token, topic: 'lands');
          await world.pages.open(
            coordinator.token,
            file: '$repository/.ruddr/pages/lands.html',
            topic: 'lands',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        group('when the app asks for v1\'s pictures,', () {
          late Uint8List light;
          late Uint8List dark;

          setUpAll(() async {
            light = bytesOf(
              (await world.pages.picture(pageId, 1, dark: false))!,
            );
            dark = bytesOf((await world.pages.picture(pageId, 1, dark: true))!);
          });

          test(
            'then the light one shows the kit\'s light ground, and the dark one its dark ground.',
            () {
              expect((groundOf(light), groundOf(dark)), ('white', 'black'));
            },
          );
        });
      },
    );

    group(
      'Given lands.html from page new opened on "lands", pictured by this machine\'s Chromium with a live kit since changed to set the page\'s ground yellow and nothing else,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: () =>
                letteredPictures(kit: 'html { background: yellow; }'),
          );
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await world.pages.create(coordinator.token, topic: 'lands');
          await world.pages.open(
            coordinator.token,
            file: '$repository/.ruddr/pages/lands.html',
            topic: 'lands',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          'when the app asks for v1\'s dark picture, '
          'then it shows the live kit\'s yellow ground, the dark ground of the base it baked in set aside.',
          () async {
            final dark = bytesOf(
              (await world.pages.picture(pageId, 1, dark: true))!,
            );

            expect(groundOf(dark), 'yellow');
          },
        );
      },
    );

    group(
      'Given live.html, a page that links the kit and holds no style of its own, opened on "live", pictured by this machine\'s Chromium,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: letteredPictures,
          );
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'live.html',
            '<!doctype html>\n<title>Live</title>\n'
                '<link rel="stylesheet" href="/ruddr/kit.css">\n'
                '<main class="dp"><h1>Live</h1></main>\n',
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/live.html',
            topic: 'live',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          'when the app asks for v1\'s dark picture, '
          'then it shows the kit\'s dark ground, the kit served at its link.',
          () async {
            final dark = bytesOf(
              (await world.pages.picture(pageId, 1, dark: true))!,
            );

            expect(groundOf(dark), 'black');
          },
        );
      },
    );

    group(
      'Given own.html, a page whose own stylesheet at ruddr/kit.css, beside it, sets its ground yellow, opened on "own", pictured by this machine\'s Chromium,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: letteredPictures,
          );
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'own.html',
            '<!doctype html>\n<title>Own</title>\n'
                '<link rel="stylesheet" href="ruddr/kit.css">\n'
                '<h1>Own</h1>\n',
          );
          await writeIn(
            repository,
            'ruddr/kit.css',
            'html { background: yellow; }',
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/own.html',
            topic: 'own',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          'when the app asks for v1\'s light picture, '
          'then it shows its own stylesheet\'s yellow ground, never the kit\'s.',
          () async {
            final light = bytesOf(
              (await world.pages.picture(pageId, 1, dark: false))!,
            );

            expect(groundOf(light), 'yellow');
          },
        );
      },
    );

    group(
      'Given lands.html from page new, copied into a folder of its own, served where nothing answers the kit\'s link, as opened from disk,',
      () {
        late Uri copy;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await world.pages.create(coordinator.token, topic: 'lands');
          final folder = await Directory.systemTemp.createTemp(
            'ruddr-kit-disk-',
          );
          addTearDown(() => folder.delete(recursive: true));
          await File(
            '$repository/.ruddr/pages/lands.html',
          ).copy('${folder.path}/lands.html');
          final server = await _filesOf(folder.path);
          addTearDown(() => server.close(force: true));
          copy = Uri.parse('http://127.0.0.1:${server.port}/lands.html');
        });

        group('when this machine\'s Chromium opens it, light then dark,', () {
          late Uint8List light;
          late Uint8List dark;

          setUpAll(() async {
            final browser = await HeadlessChromium.launch(
              toolHere(Tool.chromium) ??
                  (throw StateError('the kit\'s tests need Chromium')),
              home: Platform.environment['HOME']!,
            );
            addTearDown(browser.stop);
            final tab = await browser.tab();
            await tab.open(copy, dark: false);
            light = await tab.picture(quality: 85);
            await tab.open(copy, dark: true);
            dark = await tab.picture(quality: 85);
          });

          test(
            'then the light one shows the kit\'s light ground, and the dark one its dark ground, by its baked base.',
            () {
              expect((groundOf(light), groundOf(dark)), ('white', 'black'));
            },
          );
        });

        group(
          'when this machine\'s Chromium opens it and clicks its drawing\'s "Two" tab,',
          () {
            late Map<String, Object?> drawn;

            setUpAll(() async {
              final browser = await HeadlessChromium.launch(
                toolHere(Tool.chromium) ??
                    (throw StateError('the kit\'s tests need Chromium')),
                home: Platform.environment['HOME']!,
              );
              addTearDown(browser.stop);
              final tab = await browser.tab();
              await tab.open(copy, dark: false);
              drawn =
                  await tab.evaluate('''(() => {
                    document.querySelector('#drawing [data-go="two"]').click();
                    const all = (s) => Array.from(document.querySelectorAll(s));
                    return {
                      shown: all('#drawing [data-on]').filter((e) => !e.hidden).map((e) => e.dataset.on),
                      selected: all('#drawing [data-go]').filter((b) => b.getAttribute('aria-selected') === 'true').map((b) => b.dataset.go),
                      address: location.hash,
                      zoomHidden: document.querySelector('#drawing [data-zoom]').hidden,
                    };
                  })()''')
                      as Map<String, Object?>;
            });

            test(
              'then its drawing shows state two alone, its tab selected, at the address #drawing-two.',
              () {
                expect(
                  [drawn['shown'], drawn['selected'], drawn['address']],
                  [
                    ['two'],
                    ['two'],
                    '#drawing-two',
                  ],
                );
              },
            );

            test(
              'then its stage fits the drawing at its real size, with no Real size button left to press.',
              () {
                expect(drawn['zoomHidden'], isTrue);
              },
            );
          },
        );

        test(
          'when this machine\'s Chromium opens it at #drawing-two, '
          'then its drawing shows state two alone, its tab selected, not its first state one.',
          () async {
            final browser = await HeadlessChromium.launch(
              toolHere(Tool.chromium) ??
                  (throw StateError('the kit\'s tests need Chromium')),
              home: Platform.environment['HOME']!,
            );
            addTearDown(browser.stop);
            final tab = await browser.tab();

            await tab.open(
              copy.replace(fragment: 'drawing-two'),
              dark: false,
            );
            final drawn =
                await tab.evaluate('''(() => {
                  const all = (s) => Array.from(document.querySelectorAll(s));
                  return [
                    all('#drawing [data-on]').filter((e) => !e.hidden).map((e) => e.dataset.on),
                    all('#drawing [data-go]').filter((b) => b.getAttribute('aria-selected') === 'true').map((b) => b.dataset.go),
                  ];
                })()''')
                    as List<Object?>;

            expect(drawn, [
              ['two'],
              ['two'],
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Serves the files in [folder] on 127.0.0.1 at a free port, each at its
/// name, and nothing else: the kit's address is 404, as a disk answers it.
/// Served, not opened from disk, since snap's Chromium reads no file
/// outside the home folder, and a test's home may be in /tmp.
Future<HttpServer> _filesOf(String folder) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final response = request.response;
    final segments = request.uri.pathSegments;
    final file = File('$folder/${segments.join('/')}');
    if (segments.length == 1 && await file.exists()) {
      response.headers.contentType = ContentType.html;
      await response.addStream(file.openRead());
    } else {
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  });
  return server;
}
