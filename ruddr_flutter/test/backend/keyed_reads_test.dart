import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/keyed_reads.dart';

// Reads keyed by what they're for (A144; SPEC §12.5): only the newest read
// for a key lands, and a read is cancelled when its key changes.

void main() {
  group("Given kestrel's roles read twice,", () {
    late KeyedReads<String> reads;
    late KeyedRead<String> older;
    late KeyedRead<String> newer;

    setUp(() {
      reads = KeyedReads();
      older = reads.begin('kestrel');
      newer = reads.begin('kestrel');
    });

    test('when the newer read answers first and the older last, '
        'then the older lands nowhere.', () {
      final landed = [if (newer.lands) 'newer', if (older.lands) 'older'];

      expect(landed, ['newer']);
    });

    test("when Serverpod's roles are read too, "
        "then kestrel's newer read still lands.", () {
      reads.begin('Serverpod');

      expect(newer.lands, isTrue);
    });
  });

  group('Given roles read while Roles and teams shows kestrel,', () {
    late String shown;
    late KeyedRead<String> read;

    setUp(() {
      shown = 'kestrel';
      final reads = KeyedReads<String>((_) => shown);
      read = reads.begin('roles');
    });

    test('when it shows Serverpod before the read answers, '
        'then the read lands nowhere.', () {
      shown = 'Serverpod';

      expect(read.lands, isFalse);
    });

    test('when it shows kestrel still as the read answers, '
        'then the read lands.', () {
      expect(read.lands, isTrue);
    });
  });

  group("Given a peek's definition on its way,", () {
    late KeyedReads<String> reads;
    late KeyedRead<String> read;

    setUp(() {
      reads = KeyedReads();
      read = reads.begin('peek');
    });

    test('when the peek closes before it answers, '
        'then it lands nowhere and none is on its way.', () {
      reads.drop('peek');

      expect(
        (lands: read.lands, reading: reads.reading('peek')),
        (lands: false, reading: false),
      );
    });

    test('when it answers and ends, '
        'then none is on its way.', () {
      read.end();

      expect(reads.reading('peek'), isFalse);
    });
  });
}
