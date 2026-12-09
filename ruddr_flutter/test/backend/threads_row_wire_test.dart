import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';

import '../support/wire_fixtures.dart';

// A chat's row says whether it has threads and how many wait on you
// (S377), which its Threads door stands on until its model brings its
// threads.

void main() {
  test(
    "Given Retry fix's row saying it has threads, two of them waiting on you, "
    'when the app maps it, '
    'then the chat has threads, two waiting.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(hasThreads: true, threadsWaiting: 2),
      );

      expect((chat.hasThreads, chat.threadsWaiting), (true, 2));
    },
  );

  test("Given Retry fix's row from a server that says nothing of its threads, "
      'when the app maps it, '
      'then the chat has none, and none waits.', () {
    final chat = chatOf(retryFixRow());

    expect((chat.hasThreads, chat.threadsWaiting), (false, 0));
  });
}
