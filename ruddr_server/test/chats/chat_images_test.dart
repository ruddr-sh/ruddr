import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// How the server finds the images of a message Claude queues or takes, whose
/// line names no path for them (S72, probe 17): by its notes of the messages with
/// images it typed, which keep their images' ids, when, and what their words are
/// known by (S919). Of those that read alike, the first typed is first.
void main() {
  /// Notes your [words] with images [ids] typed into chat 7, as the server types
  /// them (mechanics only).
  void types(ChatImages store, String words, List<String> ids) {
    final typed = ChatImages.messageWith(words, [
      for (final id in ids) store.pathOf(7, id),
    ]);
    store.typed(7, typed, yours: typed);
  }

  group(
    'Given a store that noted blue.png\'s message typed into chat 7 at 15:00, '
    'matched it to the image message Claude queued at 15:00:00.030, and kept it as the one Claude took as item "q-7",',
    () {
      late String folder;

      setUpAll(() async {
        folder = (await scratchFolder()).path;
        final store = ChatImages(
          directory: folder,
          now: () => DateTime.utc(2026, 11, 11, 15),
        );
        types(store, '', ['20261111T150000.000Z-blue.png']);
        store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 30), '[Image #1]');
        store.drawn(
          7,
          'q-7',
          '[Image #1]',
          at: DateTime.utc(2026, 11, 11, 15, 0, 0, 30),
        );
      });

      test(
        'when a new store on the same folder reads item "q-7"\'s images, '
        'then they are blue.png\'s.',
        () {
          final again = ChatImages(directory: folder);

          expect(again.itemImages(7, 'q-7'), [
            '20261111T150000.000Z-blue.png',
          ]);
        },
      );
    },
  );

  group(
    'Given a store that noted first.png\'s message typed into chat 7 at 15:00:00.000, then second.png\'s at 15:00:00.020, '
    'and a reader that found the message Claude queued at 15:00:00.060 and took as item "q-1",',
    () {
      late ChatImages store;

      setUpAll(() async {
        var now = DateTime.utc(2026, 11, 11, 15);
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => now,
        );
        types(store, '', ['20261111T150000.000Z-first.png']);
        now = DateTime.utc(2026, 11, 11, 15, 0, 0, 20);
        types(store, '', ['20261111T150000.020Z-second.png']);
        store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 60), '[Image #1]');
        store.drawn(
          7,
          'q-1',
          '[Image #1]',
          at: DateTime.utc(2026, 11, 11, 15, 0, 0, 60),
        );
      });

      group(
        'when another reader asks for the same queued message and line, '
        'then for the message Claude queued next, at 15:00:00.080,',
        () {
          late List<List<String?>?> found;

          setUpAll(() {
            found = [
              store
                  .queued(
                    7,
                    DateTime.utc(2026, 11, 11, 15, 0, 0, 60),
                    '[Image #1]',
                  )
                  ?.ids,
              store
                  .drawn(
                    7,
                    'q-1',
                    '[Image #1]',
                    at: DateTime.utc(2026, 11, 11, 15, 0, 0, 60),
                  )
                  ?.ids,
              store
                  .queued(
                    7,
                    DateTime.utc(2026, 11, 11, 15, 0, 0, 80),
                    '[Image #1]',
                  )
                  ?.ids,
            ];
          });

          test(
            'then it finds first.png, first.png again, then second.png.',
            () {
              expect(found, [
                ['20261111T150000.000Z-first.png'],
                ['20261111T150000.000Z-first.png'],
                ['20261111T150000.020Z-second.png'],
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a store that noted an image message typed into chat 7 at 15:00, which its agent never recorded, '
    'and green.png\'s typed at 15:05,',
    () {
      late ChatImages store;

      setUpAll(() async {
        var now = DateTime.utc(2026, 11, 11, 15);
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => now,
        );
        types(store, '', ['20261111T150000.000Z-lost.png']);
        now = DateTime.utc(2026, 11, 11, 15, 5);
        types(store, '', ['20261111T150500.000Z-green.png']);
      });

      test(
        'when Claude queues an image message at 15:05:00.030, '
        'then it shows green.png.',
        () {
          expect(
            store
                .queued(
                  7,
                  DateTime.utc(2026, 11, 11, 15, 5, 0, 30),
                  '[Image #1]',
                )
                ?.ids,
            [
              '20261111T150500.000Z-green.png',
            ],
          );
        },
      );
    },
  );

  group(
    'Given a store that noted green.png\'s message typed into chat 7 at 15:00:05,',
    () {
      late ChatImages store;

      setUpAll(() async {
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => DateTime.utc(2026, 11, 11, 15, 0, 5),
        );
        types(store, '', ['20261111T150005.000Z-green.png']);
      });

      test(
        'when Claude queues an image message at 15:00:00.030, before it, '
        'then it shows none.',
        () {
          expect(
            store
                .queued(
                  7,
                  DateTime.utc(2026, 11, 11, 15, 0, 0, 30),
                  '[Image #1]',
                )
                ?.ids,
            isNull,
          );
        },
      );
    },
  );

  group(
    'Given a store that noted green.png\'s message typed into chat 7 at 15:00:05, its transcript read to its line at 400,',
    () {
      const transcript = '/scratch/atlas.jsonl';
      late ChatImages store;

      setUp(() async {
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => DateTime.utc(2026, 11, 11, 15, 0, 5),
        )..placeNow = (_) => const TranscriptPlace(transcript, 400);
        types(store, '', ['20261111T150005.000Z-green.png']);
      });

      test(
        'when Claude queues an image message on its line at 500, dated 15:00:02.600, '
        'then it shows green.png.',
        () {
          final shown = store
              .queued(
                7,
                DateTime.utc(2026, 11, 11, 15, 0, 2, 600),
                '[Image #1]',
                place: const TranscriptPlace(transcript, 500),
              )
              ?.ids;

          expect(shown, ['20261111T150005.000Z-green.png']);
        },
      );

      test(
        'when a read back finds an image message queued on its line at 300, dated 15:00:06, '
        'then it shows none.',
        () {
          final shown = store
              .queued(
                7,
                DateTime.utc(2026, 11, 11, 15, 0, 6),
                '[Image #1]',
                place: const TranscriptPlace(transcript, 300),
              )
              ?.ids;

          expect(shown, isNull);
        },
      );
    },
  );

  group(
    'Given a store that noted first.png\'s message, then second.png\'s, neither with words, and both queued by Claude, the first at 15:00:00.030 and the second at 15:00:00.040,',
    () {
      final firstAt = DateTime.utc(2026, 11, 11, 15, 0, 0, 30);
      final secondAt = DateTime.utc(2026, 11, 11, 15, 0, 0, 40);
      late ChatImages store;

      setUp(() async {
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => DateTime.utc(2026, 11, 11, 15),
        );
        types(store, '', ['20261111T150000.000Z-first.png']);
        types(store, '', ['20261111T150000.001Z-second.png']);
        store.queued(7, firstAt, '[Image #1]');
        store.queued(7, secondAt, '[Image #2]');
      });

      test(
        'when Claude takes the second alone, which its queue\'s line names as "q-2", '
        'then "q-2" shows second.png (S919).',
        () {
          store.left(7, secondAt, '[Image #2]', pulled: false, itemId: 'q-2');
          final shown = store.drawn(7, 'q-2', '[Image #2]', at: secondAt);

          expect(shown?.ids, ['20261111T150000.001Z-second.png']);
        },
      );

      test(
        'when Up pulls the first back, and a line shows an image alone with no name of its own in the queue, '
        'then that line shows second.png (S919).',
        () {
          store.left(7, firstAt, '[Image #1]', pulled: true);
          final shown = store.drawn(7, 'u-2', '[Image #2]', at: secondAt);

          expect(shown?.ids, ['20261111T150000.001Z-second.png']);
        },
      );

      test(
        'when a page reads a line whose images Claude named by second.png\'s path, '
        'then that line shows second.png (S919).',
        () {
          final shown = store.drawn(
            7,
            'u-4',
            '[Image #2]',
            at: secondAt,
            ids: ['20261111T150000.001Z-second.png'],
            inOrder: false,
          );

          expect(shown?.ids, ['20261111T150000.001Z-second.png']);
        },
      );

      test(
        'when a page reads the line of one of them, before any tail did, '
        'then it shows neither, as nothing tells which it is (S919).',
        () {
          final shown = store.drawn(
            7,
            'u-3',
            '[Image #2]',
            at: secondAt,
            inOrder: false,
          );

          expect(shown, isNull);
        },
      );
    },
  );

  test(
    'Given a store that noted first.png\'s message, then second.png\'s, neither with words, the first queued by Claude at 15:00:00.030, '
    'when the server starts again and Claude queues an image alone at 15:00:00.040, '
    'then it shows second.png (S919).',
    () async {
      final folder = (await scratchFolder()).path;
      DateTime now() => DateTime.utc(2026, 11, 11, 15);
      final before = ChatImages(directory: folder, now: now);
      types(before, '', ['20261111T150000.000Z-first.png']);
      types(before, '', ['20261111T150000.001Z-second.png']);
      before.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 30), '[Image #1]');

      final shown = ChatImages(directory: folder, now: now).queued(
        7,
        DateTime.utc(2026, 11, 11, 15, 0, 0, 40),
        '[Image #2]',
      );

      expect(shown?.ids, ['20261111T150000.001Z-second.png']);
    },
  );

  test(
    'Given a store that noted a routine\'s run naming its project\'s plan.png, which its agent takes out of it, typed into chat 7 at 15:00, '
    'when Claude queues that run, its placeholder first, '
    'then the image is known to be there, as none of the chat\'s and none of yours (S919).',
    () async {
      final store = ChatImages(
        directory: (await scratchFolder()).path,
        now: () => DateTime.utc(2026, 11, 11, 15),
      );
      const run =
          '<ruddr-routine name="The plan">\n'
          'Compare it with the code.\n'
          '/scratch/atlas/plan.png\n'
          '</ruddr-routine>';
      store.typed(7, run, attaches: (line) => line.endsWith('/plan.png'));

      final shown = store.queued(
        7,
        DateTime.utc(2026, 11, 11, 15, 0, 0, 30),
        '[Image #1]<ruddr-routine name="The plan">\n'
        'Compare it with the code.\n'
        '</ruddr-routine>',
      );

      expect([shown?.ids.single, shown?.yours.length], [null, 0]);
    },
  );

  group(
    'Given a store that noted your "Look at the graph" with graph.png typed into chat 7 at 15:00,',
    () {
      late ChatImages store;

      setUp(() async {
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => DateTime.utc(2026, 11, 11, 15),
        );
        types(store, 'Look at the graph', ['20261111T150000.000Z-graph.png']);
      });

      test(
        'when Claude queues your "[Image #7] is too dark", sent with no image, '
        'then it shows none (S919).',
        () {
          final shown = store.queued(
            7,
            DateTime.utc(2026, 11, 11, 15, 0, 0, 30),
            '[Image #7] is too dark',
          );

          expect(shown, isNull);
        },
      );

      test(
        'when Claude takes it mid-turn, with no line of its queue read before, '
        'then its line shows graph.png (S919).',
        () {
          final shown = store.drawn(
            7,
            'q-9',
            '[Image #3]Look at the graph',
            at: DateTime.utc(2026, 11, 11, 15, 0, 0, 30),
            count: 1,
          );

          expect(shown?.ids, ['20261111T150000.000Z-graph.png']);
        },
      );
    },
  );

  group(
    'Given a store that noted the message with blue.png and green.png typed into chat 7 at 15:00,',
    () {
      late ChatImages store;

      setUpAll(() async {
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => DateTime.utc(2026, 11, 11, 15),
        );
        types(store, '', [
          '20261111T150000.000Z-blue.png',
          '20261111T150000.001Z-green.png',
        ]);
      });

      test(
        'when Claude queues a message with one image at 15:00:00.030, '
        'then it shows none.',
        () {
          expect(
            store
                .queued(
                  7,
                  DateTime.utc(2026, 11, 11, 15, 0, 0, 30),
                  '[Image #1]',
                )
                ?.ids,
            isNull,
          );
        },
      );
    },
  );

  group(
    'Given a store that noted blue.png\'s message typed into chat 7 at 15:00:00, '
    'typed again at 15:00:10, as one refused while its agent started and typed once it was ready, '
    'then green.png\'s at 15:00:10.010,',
    () {
      late ChatImages store;

      setUpAll(() async {
        var now = DateTime.utc(2026, 11, 11, 15);
        store = ChatImages(
          directory: (await scratchFolder()).path,
          now: () => now,
        );
        types(store, '', ['20261111T150000.000Z-blue.png']);
        now = DateTime.utc(2026, 11, 11, 15, 0, 10);
        types(store, '', ['20261111T150000.000Z-blue.png']);
        now = DateTime.utc(2026, 11, 11, 15, 0, 10, 10);
        types(store, '', ['20261111T150010.010Z-green.png']);
      });

      group(
        'when Claude queues two image messages, at 15:00:10.030 and 15:00:10.040,',
        () {
          late List<List<String?>?> shown;

          setUpAll(() {
            shown = [
              store
                  .queued(
                    7,
                    DateTime.utc(2026, 11, 11, 15, 0, 10, 30),
                    '[Image #1]',
                  )
                  ?.ids,
              store
                  .queued(
                    7,
                    DateTime.utc(2026, 11, 11, 15, 0, 10, 40),
                    '[Image #1]',
                  )
                  ?.ids,
            ];
          });

          test('then the first shows blue.png, the second green.png.', () {
            expect(shown, [
              ['20261111T150000.000Z-blue.png'],
              ['20261111T150010.010Z-green.png'],
            ]);
          });
        },
      );
    },
  );
}
