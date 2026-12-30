import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/pages/page_pictures.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/app_letters.dart';
import 'support/picture_colours.dart';

/// A page's pictures (S93; pages.md, A page's picture): each version
/// pictured as it's opened or published, light and dark, its top at 1,280
/// by 800, kept with it and given to the app by version and theme; a
/// version from before pictured as it's first asked for.
void main() {
  withServerpod('A page pictured', (sessionBuilder, _) {
    group(
      'Given the page on "design" opened yellow in the light and blue in the dark, pictured by this machine\'s Chromium,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: letteredPictures,
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            pageIn(light: 'yellow', dark: 'blue'),
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        group(
          'when its coordinator makes it white in the light and black in the dark, publishes v2, '
          'and the app asks for each version\'s pictures once v2\'s are kept,',
          () {
            late bool keptBeforeAsked;
            late Uint8List light;
            late Uint8List dark;
            late Uint8List firstLight;
            late Uint8List firstDark;

            setUpAll(() async {
              await writeIn(
                repository,
                'design/index.html',
                pageIn(light: 'white', dark: 'black'),
              );
              await world.pages.publish(coordinator.token, topic: 'design');
              final folder = '${world.pageFolderOf(coordinator, 'design')}/v2';
              keptBeforeAsked = await until(
                () =>
                    File('$folder/picture-light.webp').existsSync() &&
                    File('$folder/picture-dark.webp').existsSync(),
                within: const Duration(minutes: 2),
              ).then((_) => true, onError: (Object _) => false);
              light = bytesOf(
                (await world.pages.picture(pageId, 2, dark: false))!,
              );
              dark = bytesOf(
                (await world.pages.picture(pageId, 2, dark: true))!,
              );
              firstLight = bytesOf(
                (await world.pages.picture(pageId, 1, dark: false))!,
              );
              firstDark = bytesOf(
                (await world.pages.picture(pageId, 1, dark: true))!,
              );
            });

            test('then v2 was pictured as it was published, unasked.', () {
              expect(keptBeforeAsked, isTrue);
            });

            test(
              'then v2\'s light picture is white, and its dark one black.',
              () {
                expect((colourOf(light), colourOf(dark)), ('white', 'black'));
              },
            );

            test(
              'then each of v2\'s pictures is the page\'s top at 1,280 by 800.',
              () {
                expect(
                  (sizeOf(light), sizeOf(dark)),
                  ((1280, 800), (1280, 800)),
                );
              },
            );

            test(
              'then v1\'s pictures, taken as it was opened, are its yellow and its blue.',
              () {
                expect(
                  (colourOf(firstLight), colourOf(firstDark)),
                  ('yellow', 'blue'),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" opened, pictured by this machine\'s Chromium, and rewritten to show an image its server holds until it\'s let go,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late String folder;
        late List<String> logged;
        late Completer<void> imageAsked;
        late Completer<void> imageLetGo;

        setUpAll(() async {
          logged = [];
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: () => letteredPictures(log: logged.add),
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            pageIn(light: 'yellow', dark: 'blue'),
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          imageAsked = Completer<void>();
          imageLetGo = Completer<void>();
          final images = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          addTearDown(() => images.close(force: true));
          images.listen((request) async {
            if (!imageAsked.isCompleted) imageAsked.complete();
            await imageLetGo.future;
            request.response.statusCode = HttpStatus.notFound;
            await request.response.close();
          });
          await writeIn(
            repository,
            'design/index.html',
            '<!doctype html>\n<title>Held</title>\n'
                '<img src="http://127.0.0.1:${images.port}/held.png">\n',
          );
          folder = '${world.pageFolderOf(coordinator, 'design')}/v2';
        });

        group(
          'when its coordinator publishes v2, and the image is let go once publish has answered and its browser has asked for it,',
          () {
            late List<String> endedBeforeTheAnswer;
            late bool picturedOnceLetGo;

            setUpAll(() async {
              await world.pages.publish(coordinator.token, topic: 'design');
              // A picture ends logged, taken or not, and while the image is
              // held it can only end failing.
              endedBeforeTheAnswer = [
                for (final line in logged)
                  if (line.contains(folder)) line,
              ];
              await untilDone(
                imageAsked.future,
                'its browser to ask for the image',
              );
              imageLetGo.complete();
              picturedOnceLetGo = await until(
                () =>
                    File(
                      PagePictures.fileOf(folder, dark: false),
                    ).existsSync() &&
                    File(PagePictures.fileOf(folder, dark: true)).existsSync(),
                within: const Duration(minutes: 2),
              ).then((_) => true, onError: (Object _) => false);
            });

            test(
              'then publish answered while v2\'s pictures waited on the image.',
              () {
                expect(endedBeforeTheAnswer, isEmpty);
              },
            );

            test('then v2 is pictured once the image is let go.', () {
              expect(picturedOnceLetGo, isTrue);
            });
          },
        );
      },
    );

    group(
      'Given the page on "design" opened white in the light and black in the dark while the server took no pictures,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            pageIn(light: 'white', dark: 'black'),
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        group(
          'when the server starts again with this machine\'s Chromium and the app asks for v1\'s pictures,',
          () {
            late Uint8List light;
            late Uint8List dark;
            late String folder;

            setUpAll(() async {
              await world.restart(pictures: letteredPictures);
              light = bytesOf(
                (await world.pages.picture(pageId, 1, dark: false))!,
              );
              dark = bytesOf(
                (await world.pages.picture(pageId, 1, dark: true))!,
              );
              folder = '${world.pageFolderOf(coordinator, 'design')}/v1';
            });

            test(
              'then it gets v1 pictured, white in the light and black in the dark.',
              () {
                expect((colourOf(light), colourOf(dark)), ('white', 'black'));
              },
            );

            test('then both are kept in v1\'s folder.', () {
              expect(
                File('$folder/picture-light.webp').readAsBytesSync(),
                light,
              );
              expect(File('$folder/picture-dark.webp').readAsBytesSync(), dark);
            });
          },
        );
      },
    );

    group(
      'Given the Markdown file sled.md opened as a page while the server took no pictures, '
      'and its v1 kept as a server from before drew it, with a script of the file\'s that turns it blue,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          const turnsBlue =
              '<script>document.documentElement.style.background="blue"</script>';
          await writeIn(repository, 'sled.md', '# Sled\n\n$turnsBlue\n');
          await world.pages.open(
            coordinator.token,
            file: '$repository/sled.md',
            topic: 'sled',
          );
          final page = (await world.pageRowsOf(coordinator)).single;
          pageId = page.id!;
          await writeIn(
            '${world.pageFolderOf(coordinator, 'sled')}/v1/files',
            '${page.file}.html',
            '<!doctype html><title>Sled</title><h1>Sled</h1>$turnsBlue',
          );
        });

        test(
          'when the server starts again with this machine\'s Chromium and the app asks for v1\'s light picture, '
          'then it gets v1 as the app shows it, on white, its script never run.',
          () async {
            await world.restart(pictures: chromiumPictures);

            final light = await world.pages.picture(pageId, 1, dark: false);

            expect(groundOf(bytesOf(light!)), 'white');
          },
        );
      },
    );

    group(
      'Given the page on "design" opened on a machine with no Chromium,',
      () {
        late DecisionWorld world;
        late List<String> logged;
        late int pageId;

        setUpAll(() async {
          logged = [];
          world = await DecisionWorld.start(
            sessionBuilder,
            pictures: () => PagePictures(
              chromium: null,
              home: Platform.environment['HOME']!,
              letters: appLetters,
              log: logged.add,
            ),
          );
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            pageIn(light: 'white', dark: 'black'),
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          'when the app asks for v1\'s light picture, '
          'then it gets none, and the log says why once.',
          () async {
            final picture = await world.pages.picture(pageId, 1, dark: false);

            expect(picture, isNull);
            expect(logged, [
              'no Chromium on this machine: pages have no pictures',
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);

  group(
    'Given a version whose light picture is kept, and no dark one, its pictures read off the server\'s loop,',
    () {
      late String folder;
      late PagePictures pictures;
      late int reads;

      setUp(() async {
        folder = (await scratchFolder()).path;
        await File(
          PagePictures.fileOf(folder, dark: false),
        ).writeAsString('v1 in the light');
        final aside = ReadsAside();
        addTearDown(aside.close);
        reads = 0;
        pictures = PagePictures(
          chromium: null,
          home: folder,
          letters: appLetters,
          readAside: <R>(read) {
            reads++;
            return aside.run(read);
          },
        );
        addTearDown(pictures.close);
      });

      test(
        'when a phone and a PC ask for the light one at once, '
        'then both have it, and it was read once.',
        () async {
          final both = await Future.wait([
            pictures.kept(folder, dark: false),
            pictures.kept(folder, dark: false),
          ]);

          expect(
            [for (final picture in both) utf8.decode(picture!)],
            ['v1 in the light', 'v1 in the light'],
          );
          expect(reads, 1);
        },
      );

      test(
        'when the dark one is asked for, '
        'then it\'s told as not there.',
        () async {
          final picture = await pictures.kept(folder, dark: true);

          expect(picture, isNull);
        },
      );
    },
  );
}
