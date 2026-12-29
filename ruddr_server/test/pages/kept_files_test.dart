import 'dart:io';

import 'package:ruddr_server/src/machine/libc.dart';
import 'package:ruddr_server/src/pages/kept_files.dart';
import 'package:ruddr_server/src/serial.dart';
import 'package:test/test.dart';

import '../backups/support/backup_world.dart' show namesIn, scratchFolder;
import '../hc/support/waits.dart';
import 'support/kept_store.dart';

/// The join of what a server from before S788 kept, its stops and what's
/// kept meanwhile; and versions made at once.
void main() {
  group(
    'Given a store from before S788, where three versions have a copy each of the same font, and a fourth has another font of the same size,',
    () {
      const fonts = [
        '1/design/v1/files/font.ttf',
        '1/design/v2/files/font.ttf',
        '1/other/v1/files/font.ttf',
        '2/report/v1/files/serif.ttf',
      ];
      late String pages;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        writeKept(pages, {
          fonts[0]: 'Mono, regular',
          fonts[1]: 'Mono, regular',
          fonts[2]: 'Mono, regular',
          fonts[3]: 'Serif, italic',
        });
      });

      group('when they are joined, the second version\'s folder watched,', () {
        late List<FileSystemEvent> events;

        setUpAll(() async {
          final font = '$pages/${fonts[1]}';
          events = [];
          final watching = File(font).parent.watch().listen(events.add);
          await untilDone(KeptFiles(pages).join(), 'the join');
          await until(
            () => events.any(
              (event) => event.path == font && event is! FileSystemDeleteEvent,
            ),
            what: 'the second version\'s font to come in',
          );
          await watching.cancel();
        });

        test('then the three copies are one file on disk.', () {
          expect(filesOnDisk(pages, fonts.sublist(0, 3)), 1);
        });

        test('then each version has the font it had.', () {
          expect(textsIn(pages, fonts), [
            'Mono, regular',
            'Mono, regular',
            'Mono, regular',
            'Serif, italic',
          ]);
        });

        test(
          'then the second version\'s font was replaced in place, never taken away.',
          () {
            expect(events.whereType<FileSystemDeleteEvent>(), isEmpty);
          },
        );

        test('then nothing is left beside the pages but that it is done.', () {
          expect(namesIn(pages), [KeptFiles.joinedName, '1', '2']);
        });
      });
    },
  );

  group(
    'Given a store from before S788, where four versions have a copy each of the same font, and a server that stopped as it had joined the second,',
    () {
      const fonts = [
        '1/design/v1/files/font.ttf',
        '1/design/v2/files/font.ttf',
        '1/design/v3/files/font.ttf',
        '1/design/v4/files/font.ttf',
      ];
      late String pages;
      late int left;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        final gate = await scratchFolder('gate');
        writeKept(pages, {for (final font in fonts) font: 'Mono, regular'});
        final stopped = KeptFiles(pages, link: linksWaitingIn(gate));
        final joining = stopped.join();
        await until(
          File('$gate/waits').existsSync,
          what: 'the first copy\'s link',
        );
        final closed = stopped.close();
        File('$gate/go').createSync();
        await untilDone(closed, 'the stop');
        await untilDone(joining, 'the join it stopped');
        left = filesOnDisk(pages, fonts);
      });

      group(
        'when the server starts again, and then once more, with a copy put there by hand meanwhile,',
        () {
          const byHand = '1/design/v5/files/font.ttf';
          late int joined;

          setUpAll(() async {
            await untilDone(KeptFiles(pages).join(), 'the join');
            joined = filesOnDisk(pages, fonts);
            writeKept(pages, {byHand: 'Mono, regular'});
            await untilDone(KeptFiles(pages).join(), 'the next start');
          });

          test(
            'then the first start joins the two copies the stop had left.',
            () {
              expect([left, joined], [3, 1]);
            },
          );

          test('then the next one joins nothing, that copy either.', () {
            expect(filesOnDisk(pages, [...fonts, byHand]), 2);
          });
        },
      );
    },
  );

  group(
    'Given a store from before S788, where two versions have a copy each of the same font, and a server killed as it had linked one beside the pages, not in its place yet,',
    () {
      const fonts = [
        '1/design/v1/files/font.ttf',
        '1/design/v2/files/font.ttf',
      ];
      late String pages;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        writeKept(pages, {for (final font in fonts) font: 'Mono, regular'});
        hardLink('$pages/${fonts.first}', '$pages/.joining');
      });

      test(
        'when the server starts again, '
        'then the two copies are one file on disk, with nothing left beside the pages but that it is done.',
        () async {
          await untilDone(KeptFiles(pages).join(), 'the join');

          expect(
            [filesOnDisk(pages, fonts), namesIn(pages)],
            [
              1,
              [KeptFiles.joinedName, '1'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a store from before S788, where two versions have a copy each of the same font, their join held as it links the second,',
    () {
      late String pages;
      late String gate;
      late String repository;
      late KeyedSerial<int> turns;
      late KeptFiles files;
      late Future<void> joining;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        gate = await scratchFolder('gate');
        repository = await scratchFolder('repository');
        writeKept(pages, {
          '1/design/v1/files/font.ttf': 'Mono, regular',
          '1/design/v2/files/font.ttf': 'Mono, regular',
        });
        turns = KeyedSerial('kept files');
        files = KeptFiles(pages, link: linksWaitingIn(gate), turns: turns);
        joining = files.join();
        await until(
          File('$gate/waits').existsSync,
          what: 'the second copy\'s link',
        );
      });

      test(
        'when a page that names the font is published, waiting behind the join, which then goes on, '
        'then the three versions\' font is one file on disk.',
        () async {
          File('$repository/font.ttf').writeAsStringSync('Mono, regular');
          final kept = await oneMoreWaits(
            turns,
            'Mono, regular'.length,
            () => files.keep(
              '$pages/2/report/v1',
              files: {'files/font.ttf': '$repository/font.ttf'},
              texts: const {},
              json: '{}',
            ),
          );
          File('$gate/go').createSync();
          await untilDone(kept.done, 'the version made');
          await untilDone(joining, 'the join');

          expect(
            filesOnDisk(pages, [
              '1/design/v1/files/font.ttf',
              '1/design/v2/files/font.ttf',
              '2/report/v1/files/font.ttf',
            ]),
            1,
          );
        },
      );
    },
  );

  group(
    'Given a store from before S788, where four versions have a copy each of the same font, their join held as it links the second,',
    () {
      const fonts = [
        '1/design/v1/files/font.ttf',
        '1/design/v2/files/font.ttf',
        '1/design/v3/files/font.ttf',
        '1/design/v4/files/font.ttf',
      ];
      late String pages;
      late String gate;
      late String repository;
      late KeyedSerial<int> turns;
      late KeptFiles files;
      late Future<void> joining;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        gate = await scratchFolder('gate');
        repository = await scratchFolder('repository');
        writeKept(pages, {for (final font in fonts) font: 'Mono, regular'});
        turns = KeyedSerial('kept files');
        files = KeptFiles(pages, link: linksWaitingIn(gate), turns: turns);
        joining = files.join();
        await until(
          File('$gate/waits').existsSync,
          what: 'the second copy\'s link',
        );
      });

      test(
        'when a page with another font of the same size is published between two of its links, '
        'then the four versions\' font is one file on disk.',
        () async {
          File('$repository/serif.ttf').writeAsStringSync('Serif, italic');
          final kept = await oneMoreWaits(
            turns,
            'Serif, italic'.length,
            () => files.keep(
              '$pages/2/report/v1',
              files: {'files/serif.ttf': '$repository/serif.ttf'},
              texts: const {},
              json: '{}',
            ),
          );
          File('$gate/go').createSync();
          await untilDone(kept.done, 'the version made');
          await untilDone(joining, 'the join');

          expect(filesOnDisk(pages, fonts), 1);
        },
      );
    },
  );

  group(
    'Given a store from before S788 whose names are read, where design\'s v1 and v2 have one font, one file on disk, and v1 is made again since, its font another page\'s,',
    () {
      late String pages;
      late KeptFiles files;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        final repository = await scratchFolder('repository');
        writeKept(pages, {
          '1/atlas/v1/files/font.ttf': 'Serif, italic',
          '1/design/v1/files/font.ttf': 'Mono, regular',
        });
        Directory('$pages/1/design/v2/files').createSync(recursive: true);
        hardLink(
          '$pages/1/design/v1/files/font.ttf',
          '$pages/1/design/v2/files/font.ttf',
        );
        files = KeptFiles(pages);
        // The names are read as the first version is kept.
        File('$repository/a.css').writeAsStringSync('a');
        await files.keep(
          '$pages/1/harbor/v1',
          files: {'files/a.css': '$repository/a.css'},
          texts: const {},
          json: '{}',
        );
        await File('$pages/1/design/v1/files/font.ttf').delete();
        writeKept(pages, {'1/design/v1/files/font.ttf': 'Serif, italic'});
      });

      test(
        'when the store is joined, '
        'then v2 has the font it had.',
        () async {
          await untilDone(files.join(), 'the join');

          expect(textsIn(pages, ['1/design/v2/files/font.ttf']), [
            'Mono, regular',
          ]);
        },
      );
    },
  );

  group(
    'Given a store where design\'s v1 has a chart and its caption, and report\'s v1 a caption of two bytes,',
    () {
      late String pages;
      late String gate;
      late String repository;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        gate = await scratchFolder('gate');
        repository = await scratchFolder('repository');
        writeKept(pages, {
          '1/design/v1/files/chart.png': 'a chart',
          '1/design/v1/files/caption.txt': 'Runs a week',
          '2/report/v1/files/caption.txt': 'Hi',
        });
        writeKept(repository, {
          'chart.png': 'a chart',
          'caption.txt': 'Runs a week',
        });
      });

      group(
        'when design\'s v2 is made, its caption saved as those two bytes while its chart is linked,',
        () {
          setUpAll(() async {
            final kept = KeptFiles(pages, link: linksWaitingIn(gate)).keep(
              '$pages/1/design/v2',
              files: {
                'files/chart.png': '$repository/chart.png',
                'files/caption.txt': '$repository/caption.txt',
              },
              texts: const {},
              json: '{}',
            );
            await until(
              File('$gate/waits').existsSync,
              what: 'the chart\'s link',
            );
            writeKept(repository, {'caption.txt': 'Hi'});
            File('$gate/go').createSync();
            await untilDone(kept, 'the version made');
          });

          test('then v2 has the caption as it was saved.', () {
            expect(
              textsIn(pages, [
                '1/design/v2/files/chart.png',
                '1/design/v2/files/caption.txt',
              ]),
              ['a chart', 'Hi'],
            );
          });

          test(
            'then each file of v2 is one on disk with the one that has its bytes.',
            () {
              expect(
                filesOnDisk(pages, [
                  '1/design/v1/files/chart.png',
                  '1/design/v1/files/caption.txt',
                  '2/report/v1/files/caption.txt',
                  '1/design/v2/files/chart.png',
                  '1/design/v2/files/caption.txt',
                ]),
                3,
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a store where design\'s v1 has a chart captioned "Runs a week", and a repository where the caption reads "Runs a year" by now,',
    () {
      late String pages;
      late String gate;
      late String repository;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        gate = await scratchFolder('gate');
        repository = await scratchFolder('repository');
        writeKept(pages, {
          '1/design/v1/files/chart.png': 'a chart',
          '1/design/v1/files/caption.txt': 'Runs a week',
        });
        writeKept(repository, {
          'chart.png': 'a chart',
          'caption.txt': 'Runs a year',
        });
      });

      test(
        'when v2 is made, its caption saved as "Runs a week" again while its chart is linked, '
        'then each file of v2 is one on disk with v1\'s.',
        () async {
          final kept = KeptFiles(pages, link: linksWaitingIn(gate)).keep(
            '$pages/1/design/v2',
            files: {
              // Looked for before the chart, so before the save.
              'files/caption.txt': '$repository/caption.txt',
              'files/chart.png': '$repository/chart.png',
            },
            texts: const {},
            json: '{}',
          );
          await until(
            File('$gate/waits').existsSync,
            what: 'the chart\'s link',
          );
          writeKept(repository, {'caption.txt': 'Runs a week'});
          File('$gate/go').createSync();
          await untilDone(kept, 'the version made');

          expect(
            filesOnDisk(pages, [
              '1/design/v1/files/chart.png',
              '1/design/v1/files/caption.txt',
              '1/design/v2/files/chart.png',
              '1/design/v2/files/caption.txt',
            ]),
            2,
          );
        },
      );
    },
  );

  group(
    'Given two pages that name the same new picture, one of them twice, by two names,',
    () {
      late String pages;
      late String repository;

      setUpAll(() async {
        pages = await scratchFolder('pages');
        repository = await scratchFolder('repository');
        for (final name in ['chart.png', 'copy.png']) {
          File('$repository/$name').writeAsStringSync('a chart');
        }
      });

      test(
        'when their first versions are made at once, '
        'then the picture is one file on disk.',
        () async {
          final files = KeptFiles(pages);
          await Future.wait([
            files.keep(
              '$pages/1/design/v1',
              files: {
                'files/chart.png': '$repository/chart.png',
                'files/copy.png': '$repository/copy.png',
              },
              texts: const {},
              json: '{}',
            ),
            files.keep(
              '$pages/2/report/v1',
              files: {'files/chart.png': '$repository/chart.png'},
              texts: const {},
              json: '{}',
            ),
          ]);

          expect(
            filesOnDisk(pages, [
              '1/design/v1/files/chart.png',
              '1/design/v1/files/copy.png',
              '2/report/v1/files/chart.png',
            ]),
            1,
          );
        },
      );
    },
  );
}
