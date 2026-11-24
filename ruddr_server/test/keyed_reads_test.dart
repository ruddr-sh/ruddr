import 'package:ruddr_server/src/keyed_reads.dart';
import 'package:test/test.dart';

/// Reads keyed by what they're for (S185; SPEC §12.5): only the newest
/// read for a key lands, and a read whose key moved on as it read lands
/// none.
void main() {
  group(
    'Given the reads of review 7\'s folders\' code, its folder "app" at head "a1",',
    () {
      late Map<String, String> heads;
      late KeyedReads<String, String?> reads;

      setUp(() {
        heads = {'app': 'a1'};
        reads = KeyedReads((folder) => heads[folder]);
      });

      test(
        'when a read of "app" begins at "a1" and "app" moves to head "a2" before it ends, '
        'then it lands none.',
        () {
          final read = reads.begin('app', at: 'a1');
          heads['app'] = 'a2';

          expect(read.lands, isFalse);
        },
      );

      test(
        'when a read of "app" begins at "a1" and ends with "app" there still, '
        'then it lands.',
        () {
          final read = reads.begin('app', at: 'a1');

          expect(read.lands, isTrue);
        },
      );

      test(
        'when a read of "app" begins at "a1", "app" is told at head "a2", and then back at "a1" before it ends, '
        'then it lands none: its key moved as it read.',
        () {
          final read = reads.begin('app', at: 'a1');
          heads['app'] = 'a2';
          reads.changed((folder) => folder == 'app');
          heads['app'] = 'a1';

          expect(read.lands, isFalse);
        },
      );

      test(
        'when a read of "app" begins at "a1" and "app" is told at head "a2", '
        'then its asker hears it dropped, as a read-ahead\'s server is told to cancel it.',
        () async {
          final read = reads.begin('app', at: 'a1');
          heads['app'] = 'a2';
          reads.changed((folder) => folder == 'app');

          await expectLater(read.whenDropped, completes);
        },
      );

      test(
        'when a read of "app" begins at "a1" and folder "web" is told at head "w2", '
        'then it lands still.',
        () {
          final read = reads.begin('app', at: 'a1');
          heads['web'] = 'w2';
          reads.changed((folder) => folder == 'web');

          expect(read.lands, isTrue);
        },
      );

      test(
        'when a device\'s read of "app" begins at "a1", then another device\'s, and the first ends last, '
        'then both land, each for its asker.',
        () {
          final first = reads.begin('app', at: 'a1');
          final second = reads.begin('app', at: 'a1');
          second.end();

          expect([first.lands, second.lands], [true, true]);
        },
      );
    },
  );

  group('Given the builds of each chat\'s kept turn, the newest alone kept,', () {
    late KeyedReads<int, Null> builds;

    setUp(() {
      builds = KeyedReads((_) => null);
    });

    test(
      'when a build of chat 5 begins, then a newer one, and the older ends last, '
      'then only the newer lands.',
      () {
        final older = builds.begin(5, at: null, newest: true);
        final newer = builds.begin(5, at: null, newest: true);
        newer.end();
        older.end();

        expect([older.lands, newer.lands], [false, true]);
      },
    );

    test(
      'when a build of chat 5 begins and chat 5\'s newest is asked as it reads, '
      'then it\'s that build: one at a time.',
      () {
        final build = builds.begin(5, at: null, newest: true);

        expect(builds.newestOf(5), same(build));
      },
    );

    test(
      'when a build of chat 5 begins, chat 5 is let go, and its newest is asked, '
      'then there\'s none: the next begins anew.',
      () {
        builds.begin(5, at: null, newest: true);
        builds.drop(5);

        expect(builds.newestOf(5), isNull);
      },
    );

    test(
      'when a build of chat 5 begins and chat 5 is let go before it ends, '
      'then it lands none.',
      () {
        final build = builds.begin(5, at: null, newest: true);
        builds.drop(5);

        expect(build.lands, isFalse);
      },
    );

    test(
      'when a build of chat 5 begins, then one of chat 6, '
      'then chat 5\'s lands still.',
      () {
        final five = builds.begin(5, at: null, newest: true);
        builds.begin(6, at: null, newest: true);

        expect(five.lands, isTrue);
      },
    );
  });
}
