import 'dart:async';

import 'package:test/test.dart';

import 'waits.dart';

void main() {
  test(
    'Given a read that never answers, '
    'when until waits for it within a moment, '
    'then it fails at that moment, naming what it waited for.',
    () async {
      final never = Completer<bool>();

      final waited = until(
        () => never.future,
        within: const Duration(milliseconds: 50),
        what: 'the close',
      );

      await expectLater(
        waited,
        throwsA(
          isA<TimeoutException>().having(
            (error) => error.message,
            'message',
            'waited for the close',
          ),
        ),
      );
    },
  );

  test(
    'Given a read that holds from its third answer on, '
    'when until waits for it, '
    'then it ends once that answer held, reading no more.',
    () async {
      var reads = 0;

      await until(() async => ++reads >= 3, what: 'the third answer');

      expect(reads, 3);
    },
  );
}
