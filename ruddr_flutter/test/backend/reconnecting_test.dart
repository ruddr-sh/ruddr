import 'dart:async';

import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/backend/reconnecting.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server stream the test drives, opened anew each time it is asked for.
class Openings {
  final opened = <StreamController<int>>[];

  /// The tries the waits were asked for, in order.
  final waits = <int>[];

  Stream<int> open() {
    final stream = StreamController<int>();
    opened.add(stream);
    return stream.stream;
  }

  Duration wait(int attempt) {
    waits.add(attempt);
    return Duration.zero;
  }

  /// Drops the stream open now, as a closed WebSocket does.
  Future<void> drop() async {
    opened.last.addError(const wire.WebSocketClosedException());
    await opened.last.close();
    await pumpEventQueue();
  }
}

void main() {
  test('Given the first try after a drop, '
      'when the app asks how long to wait, '
      'then it is half a second.', () {
    expect(backoff(0), const Duration(milliseconds: 500));
  });

  test('Given the fourth try in a row, '
      'when the app asks how long to wait, '
      'then it is four seconds.', () {
    expect(backoff(3), const Duration(seconds: 4));
  });

  test('Given the twentieth try in a row, '
      'when the app asks how long to wait, '
      'then it is half a minute.', () {
    expect(backoff(19), const Duration(seconds: 30));
  });

  group('Given a stream that reconnects,', () {
    late Openings openings;
    late List<int> heard;
    late List<Object> errors;
    late StreamSubscription<int> listening;

    setUp(() async {
      openings = Openings();
      heard = [];
      errors = [];
      listening = reconnecting(
        openings.open,
        wait: openings.wait,
      ).listen(heard.add, onError: errors.add);
      await pumpEventQueue();
    });

    tearDown(() => listening.cancel());

    test(
      'when its connection drops, '
      'then it opens the stream again, and the drop stays unheard.',
      () async {
        await openings.drop();

        expect(openings.opened, hasLength(2));
        expect(errors, isEmpty);
      },
    );

    test('when it drops twice with nothing between, '
        'then the second wait is for the second try.', () async {
      await openings.drop();
      await openings.drop();

      expect(openings.waits, [0, 1]);
    });

    test('when it drops after an event came, '
        'then the wait is for a first try again.', () async {
      await openings.drop();
      openings.opened.last.add(7);
      await pumpEventQueue();
      await openings.drop();

      expect(openings.waits, [0, 0]);
    });

    test('when events come after it opened again, '
        'then each reaches the listener.', () async {
      openings.opened.last.add(1);
      await openings.drop();
      openings.opened.last.add(2);
      await pumpEventQueue();

      expect(heard, [1, 2]);
    });

    test('when the server says the chat isn\'t there, '
        'then the listener hears it and the stream opens no more.', () async {
      openings.opened.last.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.notFound,
          message: 'no chat 9',
        ),
      );
      await openings.opened.last.close();
      await pumpEventQueue();

      expect(errors.single, isA<wire.AgentException>());
      expect(openings.opened, hasLength(1));
    });
  });

  // testWidgets fails a test that leaves a timer pending once it ends.
  testWidgets('Given a stream that waits an hour to open again, '
      'when its listener cancels, '
      'then no wait is left pending.', (tester) async {
    final openings = Openings();
    final listening = reconnecting(
      openings.open,
      wait: (_) => const Duration(hours: 1),
    ).listen((_) {});
    openings.opened.single.addError(const wire.WebSocketClosedException());
    unawaited(openings.opened.single.close());
    await tester.pump();

    // A subscription's cancel completes outside the test's fake time.
    unawaited(listening.cancel());
    await tester.pump();
  });

  test('Given a stream that waits to open again, '
      'when its listener cancels, '
      'then it opens no more.', () async {
    final openings = Openings();
    final waiting = Completer<void>();
    final listening = reconnecting(
      openings.open,
      wait: (attempt) {
        waiting.complete();
        return const Duration(milliseconds: 50);
      },
    ).listen((_) {});
    await pumpEventQueue();
    await openings.drop();
    await waiting.future;

    await listening.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(openings.opened, hasLength(1));
  });
}
