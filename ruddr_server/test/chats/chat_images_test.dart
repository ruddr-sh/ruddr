import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// How the server finds the images of a message of yours Claude queues,
/// which names no path for them (S72, probe 17): by its notes of the image
/// messages it typed, in the order it typed them, which keep their images'
/// ids and when, and no words.
void main() {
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
        store.typed(7, ['20261111T150000.000Z-blue.png']);
        store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 30), 1);
        store.taken(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 30), 'q-7');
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
        store.typed(7, ['20261111T150000.000Z-first.png']);
        now = DateTime.utc(2026, 11, 11, 15, 0, 0, 20);
        store.typed(7, ['20261111T150000.020Z-second.png']);
        store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 60), 1);
        store.taken(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 60), 'q-1');
      });

      group(
        'when another reader asks for the same queued message and line, '
        'then for the message Claude queued next, at 15:00:00.080,',
        () {
          late List<List<String>?> found;

          setUpAll(() {
            found = [
              store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 60), 1),
              store.taken(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 60), 'q-1'),
              store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 80), 1),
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
        store.typed(7, ['20261111T150000.000Z-lost.png']);
        now = DateTime.utc(2026, 11, 11, 15, 5);
        store.typed(7, ['20261111T150500.000Z-green.png']);
      });

      test(
        'when Claude queues an image message at 15:05:00.030, '
        'then it shows green.png.',
        () {
          expect(store.queued(7, DateTime.utc(2026, 11, 11, 15, 5, 0, 30), 1), [
            '20261111T150500.000Z-green.png',
          ]);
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
        store.typed(7, ['20261111T150005.000Z-green.png']);
      });

      test(
        'when Claude queues an image message at 15:00:00.030, before it, '
        'then it shows none.',
        () {
          expect(
            store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 30), 1),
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
        store.typed(7, ['20261111T150005.000Z-green.png']);
      });

      test(
        'when Claude queues an image message on its line at 500, dated 15:00:02.600, '
        'then it shows green.png.',
        () {
          final shown = store.queued(
            7,
            DateTime.utc(2026, 11, 11, 15, 0, 2, 600),
            1,
            place: const TranscriptPlace(transcript, 500),
          );

          expect(shown, ['20261111T150005.000Z-green.png']);
        },
      );

      test(
        'when a read back finds an image message queued on its line at 300, dated 15:00:06, '
        'then it shows none.',
        () {
          final shown = store.queued(
            7,
            DateTime.utc(2026, 11, 11, 15, 0, 6),
            1,
            place: const TranscriptPlace(transcript, 300),
          );

          expect(shown, isNull);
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
        store.typed(7, [
          '20261111T150000.000Z-blue.png',
          '20261111T150000.001Z-green.png',
        ]);
      });

      test(
        'when Claude queues a message with one image at 15:00:00.030, '
        'then it shows none.',
        () {
          expect(
            store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 0, 30), 1),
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
        store.typed(7, ['20261111T150000.000Z-blue.png']);
        now = DateTime.utc(2026, 11, 11, 15, 0, 10);
        store.typed(7, ['20261111T150000.000Z-blue.png']);
        now = DateTime.utc(2026, 11, 11, 15, 0, 10, 10);
        store.typed(7, ['20261111T150010.010Z-green.png']);
      });

      group(
        'when Claude queues two image messages, at 15:00:10.030 and 15:00:10.040,',
        () {
          late List<List<String>?> shown;

          setUpAll(() {
            shown = [
              store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 10, 30), 1),
              store.queued(7, DateTime.utc(2026, 11, 11, 15, 0, 10, 40), 1),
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
