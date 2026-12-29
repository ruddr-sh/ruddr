import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/pages/kept_files.dart';
import 'package:test/test.dart';

import '../backups/support/backup_world.dart' show scratchFolder;
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/kept_store.dart';

/// A file several pages or versions name is one on disk (S788), and each
/// version still serves its own.
void main() {
  withServerpod('The files the pages keep', (sessionBuilder, _) {
    /// [caller]'s page on [topic], its file design/index.html [html], in
    /// [repository], beside the picture design/[picture], holding [bytes];
    /// returns its row's id (mechanics only).
    Future<int> openShowing(
      DecisionWorld world,
      Teammate caller,
      String repository, {
      required String topic,
      required String html,
      required String picture,
      required String bytes,
    }) async {
      await writeIn(repository, 'design/$picture', bytes);
      await writeIn(repository, 'design/index.html', html);
      await world.pages.open(
        caller.token,
        file: '$repository/design/index.html',
        topic: topic,
      );
      return (await world.pageRowsOf(
        caller,
      )).singleWhere((page) => page.topic == topic).id!;
    }

    /// The text of [path] in version [version] of page [pageId], as the app
    /// is served it.
    Future<String> served(
      DecisionWorld world,
      int pageId,
      int version,
      String path,
    ) async => utf8.decode(
      (await world.pages.file(pageId, version, path)).buffer.asUint8List(),
    );

    group(
      'Given a page that shows chart.png, opened as v1,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'atlas');
          coordinator = await world.coordinatorInRepository(repository);
          pageId = await openShowing(
            world,
            coordinator,
            repository,
            topic: 'design',
            html: 'First. <img src="chart.png">',
            picture: 'chart.png',
            bytes: 'a chart',
          );
        });

        group('when its words change and it is published as v2,', () {
          late int onDisk;
          late List<String> texts;

          setUpAll(() async {
            await writeIn(
              repository,
              'design/index.html',
              'Second. <img src="chart.png">',
            );
            await world.pages.publish(coordinator.token, topic: 'design');
            onDisk = filesOnDisk(world.pageFolderOf(coordinator, 'design'), [
              'v1/files/design/chart.png',
              'v2/files/design/chart.png',
            ]);
            texts = [
              for (final version in [1, 2])
                for (final path in ['design/index.html', 'design/chart.png'])
                  await served(world, pageId, version, path),
            ];
          });

          test('then the two versions\' chart.png is one file on disk.', () {
            expect(onDisk, 1);
          });

          test('then each version serves its own words and chart.png.', () {
            expect(texts, [
              'First. <img src="chart.png">',
              'a chart',
              'Second. <img src="chart.png">',
              'a chart',
            ]);
          });
        });
      },
    );

    group(
      'Given a chat\'s page that shows chart.png, and another chat, in a repository of its own, whose page shows the same picture as plot.png,',
      () {
        late DecisionWorld world;
        late Teammate atlas;
        late Teammate harbor;
        late String harborsRepository;
        late int harborsPage;
        late int onDisk;
        late String plot;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'atlas');
          atlas = await world.coordinatorInRepository(repository);
          await openShowing(
            world,
            atlas,
            repository,
            topic: 'design',
            html: '<img src="chart.png">',
            picture: 'chart.png',
            bytes: 'a chart',
          );
          harborsRepository = await gitRepository(name: 'harbor');
          harbor = await world.coordinatorInRepository(harborsRepository);
        });

        group('when the other chat\'s page is opened,', () {
          setUpAll(() async {
            harborsPage = await openShowing(
              world,
              harbor,
              harborsRepository,
              topic: 'report',
              html: '<img src="plot.png">',
              picture: 'plot.png',
              bytes: 'a chart',
            );
            onDisk = filesOnDisk('', [
              '${world.pageFolderOf(atlas, 'design')}/v1/files/design/chart.png',
              '${world.pageFolderOf(harbor, 'report')}/v1/files/design/plot.png',
            ]);
            plot = await served(world, harborsPage, 1, 'design/plot.png');
          });

          test('then the two pages\' picture is one file on disk.', () {
            expect(onDisk, 1);
          });

          test('then the other chat\'s page serves its plot.png.', () {
            expect(plot, 'a chart');
          });
        });
      },
    );

    group(
      'Given two chats\' pages that show the same picture, one file on disk, and the first page\'s folder gone,',
      () {
        late DecisionWorld world;
        late Teammate harbor;
        late String harborsRepository;
        late int harborsPage;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'atlas');
          final atlas = await world.coordinatorInRepository(repository);
          await openShowing(
            world,
            atlas,
            repository,
            topic: 'design',
            html: '<img src="chart.png">',
            picture: 'chart.png',
            bytes: 'a chart',
          );
          harborsRepository = await gitRepository(name: 'harbor');
          harbor = await world.coordinatorInRepository(harborsRepository);
          harborsPage = await openShowing(
            world,
            harbor,
            harborsRepository,
            topic: 'report',
            html: 'First. <img src="chart.png">',
            picture: 'chart.png',
            bytes: 'a chart',
          );
          await Directory(
            world.pageFolderOf(atlas, 'design'),
          ).delete(recursive: true);
        });

        group('when the other page is published as v2,', () {
          late List<String> pictures;
          late int onDisk;

          setUpAll(() async {
            await writeIn(
              harborsRepository,
              'design/index.html',
              'Second. <img src="chart.png">',
            );
            await world.pages.publish(harbor.token, topic: 'report');
            pictures = [
              for (final version in [1, 2])
                await served(world, harborsPage, version, 'design/chart.png'),
            ];
            onDisk = filesOnDisk(world.pageFolderOf(harbor, 'report'), [
              'v1/files/design/chart.png',
              'v2/files/design/chart.png',
            ]);
          });

          test('then both its versions serve the picture.', () {
            expect(pictures, ['a chart', 'a chart']);
          });

          test('then their picture is one file on disk.', () {
            expect(onDisk, 1);
          });
        });
      },
    );

    group('Given a page that shows chart.png, opened as v1,', () {
      late DecisionWorld world;
      late String repository;
      late Teammate coordinator;
      late int pageId;

      setUpAll(() async {
        world = await DecisionWorld.start(sessionBuilder);
        repository = await gitRepository(name: 'atlas');
        coordinator = await world.coordinatorInRepository(repository);
        pageId = await openShowing(
          world,
          coordinator,
          repository,
          topic: 'design',
          html: '<img src="chart.png">',
          picture: 'chart.png',
          bytes: 'a chart, 1',
        );
      });

      test(
        'when chart.png changes by one byte, its size the same, and the page is published as v2, '
        'then each version serves its own chart.png.',
        () async {
          await writeIn(repository, 'design/chart.png', 'a chart, 2');
          await world.pages.publish(coordinator.token, topic: 'design');

          expect(
            [
              for (final version in [1, 2])
                await served(world, pageId, version, 'design/chart.png'),
            ],
            ['a chart, 1', 'a chart, 2'],
          );
        },
      );
    });

    group(
      'Given a page of a Markdown file, notes.md, whose drawn page the server keeps too, opened as v1,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'atlas');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'notes.md', '# Notes');
          await world.pages.open(
            coordinator.token,
            file: '$repository/notes.md',
            topic: 'notes',
          );
        });

        test(
          'when it is published as v2 with nothing changed, '
          'then the two versions\' files, the page as drawn and as written, are two on disk.',
          () async {
            await world.pages.publish(coordinator.token, topic: 'notes');

            expect(
              filesOnDisk(world.pageFolderOf(coordinator, 'notes'), [
                'v1/files/notes.md',
                'v1/files/notes.md.html',
                'v2/files/notes.md',
                'v2/files/notes.md.html',
              ]),
              2,
            );
          },
        );
      },
    );

    group(
      'Given a server whose disk takes no links, with a page that shows chart.png, opened as v1,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder, linkFile: noLinks);
          repository = await gitRepository(name: 'atlas');
          coordinator = await world.coordinatorInRepository(repository);
          pageId = await openShowing(
            world,
            coordinator,
            repository,
            topic: 'design',
            html: 'First. <img src="chart.png">',
            picture: 'chart.png',
            bytes: 'a chart',
          );
        });

        group('when it is published as v2 and v3, its words changed,', () {
          late List<String> texts;
          late int onDisk;

          setUpAll(() async {
            for (final words in ['Second', 'Third']) {
              await writeIn(
                repository,
                'design/index.html',
                '$words. <img src="chart.png">',
              );
              await world.pages.publish(coordinator.token, topic: 'design');
            }
            texts = [
              for (final version in [1, 2, 3])
                for (final path in ['design/index.html', 'design/chart.png'])
                  await served(world, pageId, version, path),
            ];
            onDisk = filesOnDisk(world.pageFolderOf(coordinator, 'design'), [
              'v1/files/design/chart.png',
              'v2/files/design/chart.png',
              'v3/files/design/chart.png',
            ]);
          });

          test('then each version serves its own words and chart.png.', () {
            expect(texts, [
              'First. <img src="chart.png">',
              'a chart',
              'Second. <img src="chart.png">',
              'a chart',
              'Third. <img src="chart.png">',
              'a chart',
            ]);
          });

          test('then each version has a chart.png of its own.', () {
            expect(onDisk, 3);
          });
        });
      },
    );

    group(
      'Given two chats\' pages that show the same picture, each with a copy of its own, as a server from before S788 kept them,',
      () {
        late DecisionWorld world;
        late List<String> pictures;
        late List<int> pageIds;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder, linkFile: noLinks);
          pictures = [];
          pageIds = [];
          for (final name in ['atlas', 'harbor']) {
            final repository = await gitRepository(name: name);
            final caller = await world.coordinatorInRepository(repository);
            pageIds.add(
              await openShowing(
                world,
                caller,
                repository,
                topic: name,
                html: '<img src="chart.png">',
                picture: 'chart.png',
                bytes: 'a chart',
              ),
            );
            pictures.add(
              '${world.pageFolderOf(caller, name)}/v1/files/design/chart.png',
            );
          }
        });

        group(
          'when the server starts again, updated, and joins them, held at the first link until each page was asked for the picture,',
          () {
            late List<int> onDisk;
            late List<String> meanwhile;
            late List<String> joined;

            setUpAll(() async {
              final gate = await scratchFolder('gate');
              Future<List<String>> asked() async => [
                for (final pageId in pageIds)
                  await served(world, pageId, 1, 'design/chart.png'),
              ];

              await world.restart(linkFile: linksWaitingIn(gate));
              await until(
                File('$gate/waits').existsSync,
                what: 'the join to link one',
              );
              meanwhile = await untilDone(asked(), 'the pictures');
              final before = filesOnDisk('', pictures);
              File('$gate/go').createSync();
              await until(
                File(
                  '${world.directory}/pages/${KeptFiles.joinedName}',
                ).existsSync,
                what: 'the pages\' files joined',
              );
              onDisk = [before, filesOnDisk('', pictures)];
              joined = await asked();
            });

            test('then their two copies on disk are one file.', () {
              expect(onDisk, [2, 1]);
            });

            test('then each page serves the picture as they are joined.', () {
              expect(meanwhile, ['a chart', 'a chart']);
            });

            test('then each page serves the picture once they are.', () {
              expect(joined, ['a chart', 'a chart']);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
