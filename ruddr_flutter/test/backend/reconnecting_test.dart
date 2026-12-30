import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart'
    show ServerGone, ServerMoved;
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

/// A server the stream's openings reach, which goes away and listens again
/// on the test's fake time.
class Server {
  Server(this.clock);

  /// The test's fake time.
  final Clock clock;

  var listening = true;

  /// When each opening came, whether the server listened or not.
  final tries = <DateTime>[];

  /// How many openings it took while it listened.
  var opened = 0;

  StreamController<int>? _open;

  Stream<int> open() {
    tries.add(clock.now());
    if (!listening) return Stream.error(const ServerGone());
    opened++;
    final stream = _open = StreamController<int>();
    return stream.stream;
  }

  /// Sends [event] on the stream open now, as the server's answer.
  void say(int event) => _open?.add(event);

  /// Goes away: the stream open now drops, as a closed WebSocket does, and
  /// each opening fails until it listens again.
  void goAway() {
    listening = false;
    _open?.addError(const wire.WebSocketClosedException());
    unawaited(_open?.close());
  }
}

void main() {
  test('Given the first try after a drop, '
      'when the app asks how long to wait, '
      'then it is half a second.', () {
    expect(backoff(0), const Duration(milliseconds: 500));
  });

  test('Given the third try in a row, '
      'when the app asks how long to wait, '
      'then it is two seconds.', () {
    expect(backoff(2), const Duration(seconds: 2));
  });

  test('Given the fourth try in a row, '
      'when the app asks how long to wait, '
      'then it is four seconds.', () {
    expect(backoff(3), const Duration(seconds: 4));
  });

  test('Given the fifth try in a row, '
      'when the app asks how long to wait, '
      'then it is still four seconds.', () {
    expect(backoff(4), const Duration(seconds: 4));
  });

  test('Given the twentieth try in a row, '
      'when the app asks how long to wait, '
      'then it is still four seconds.', () {
    expect(backoff(19), const Duration(seconds: 4));
  });

  testWidgets('Given the server away for 20 s after the stream dropped, '
      'when it listens again, '
      'then the stream is open again within 4 s.', (tester) async {
    final server = Server(tester.binding.clock);
    final listening = reconnecting(server.open).listen((_) {});
    await tester.pump();
    server.goAway();
    await tester.pump(const Duration(seconds: 20));

    server.listening = true;
    await tester.pump(const Duration(seconds: 4));
    final opened = server.opened;
    unawaited(listening.cancel());
    await tester.pump();

    expect(opened, 2);
  });

  testWidgets(
    'Given the server away for 2 minutes after the stream dropped, '
    'when it listens again, '
    'then the app tried at most 4 s apart and the stream is open again within 4 s.',
    (tester) async {
      final server = Server(tester.binding.clock);
      final listening = reconnecting(server.open).listen((_) {});
      await tester.pump();
      server.goAway();
      await tester.pump(const Duration(minutes: 2));

      server.listening = true;
      await tester.pump(const Duration(seconds: 4));
      final tries = server.tries;
      final opened = server.opened;
      unawaited(listening.cancel());
      await tester.pump();

      expect([
        for (var each = 1; each < tries.length; each++)
          tries[each].difference(tries[each - 1]),
      ], everyElement(lessThanOrEqualTo(const Duration(seconds: 4))));
      expect(opened, 2);
    },
  );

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

  group("Given a stream that reconnects, hc's absence a passing error,", () {
    late Openings openings;
    late List<Object> errors;
    late StreamSubscription<int> listening;

    setUp(() async {
      openings = Openings();
      errors = [];
      listening = reconnecting(
        openings.open,
        wait: openings.wait,
        transient: (error) => error.kind == wire.AgentErrorKind.unavailable,
      ).listen((_) {}, onError: errors.add);
      await pumpEventQueue();
    });

    tearDown(() => listening.cancel());

    test(
      "when the server says hc's connection went, "
      'then it opens the stream again, and the listener hears no error.',
      () async {
        openings.opened.last.addError(
          wire.AgentException(
            kind: wire.AgentErrorKind.unavailable,
            message: 'hc connection lost',
          ),
        );
        await openings.opened.last.close();
        await pumpEventQueue();

        expect(openings.opened, hasLength(2));
        expect(errors, isEmpty);
      },
    );
  });

  group('Given a stream that reconnects, 0 its last event,', () {
    late Openings openings;
    late List<int> heard;
    late bool closed;
    late StreamSubscription<int> listening;

    setUp(() async {
      openings = Openings();
      heard = [];
      closed = false;
      listening = reconnecting(
        openings.open,
        wait: openings.wait,
        last: (event) => event == 0,
      ).listen(heard.add, onDone: () => closed = true);
      await pumpEventQueue();
    });

    tearDown(() => listening.cancel());

    test(
      'when 0 comes and the server closes the stream, '
      'then the listener hears 0, the stream ends, and it opens no more.',
      () async {
        openings.opened.last.add(0);
        await openings.opened.last.close();
        await pumpEventQueue();

        expect(heard, [0]);
        expect(closed, isTrue);
        expect(openings.opened, hasLength(1));
      },
    );
  });

  group(
    'Given a stream that dropped three times in a row and tries again,',
    () {
      late Openings openings;
      late Reach reach;

      setUp(() async {
        openings = Openings();
        reach = Reach();
        final listening = reconnecting(
          openings.open,
          wait: openings.wait,
          reach: reach,
        ).listen((_) {});
        addTearDown(listening.cancel);
        await pumpEventQueue();
        await openings.drop();
        await openings.drop();
        await openings.drop();
      });

      test(
        'when the phone comes back in sight and that try and the next fail, '
        'then the waits after them are for a first try and a second.',
        () async {
          reach.tryAnew();
          await openings.drop();
          await openings.drop();

          expect(openings.waits, [0, 1, 2, 0, 1]);
        },
      );

      test('when you ask it to try now and that try fails, '
          'then the wait after it is for a fourth.', () async {
        reach.tryNow();
        await openings.drop();

        expect(openings.waits, [0, 1, 2, 3]);
      });
    },
  );

  group('Given a stream open as you put the phone away,', () {
    late Openings openings;
    late Reach reach;

    setUp(() async {
      openings = Openings();
      reach = Reach();
      final listening = reconnecting(
        openings.open,
        wait: openings.wait,
        reach: reach,
      ).listen((_) {});
      addTearDown(listening.cancel);
      openings.opened.last.add(1);
      await pumpEventQueue();
    });

    test("when you're back, and its end is heard only then, "
        'then it opens again with no wait (A616).', () async {
      reach.tryAnew();
      await openings.drop();

      expect(
        (opened: openings.opened.length, waits: openings.waits.length),
        (opened: 2, waits: 0),
      );
    });

    test(
      "when you're back, its end is heard only then, and the server, as it restarts, refuses it twice, "
      'then it waits as after any drop from the second on: for a first try, then a second.',
      () async {
        reach.tryAnew();
        await openings.drop();
        await openings.drop();
        await openings.drop();

        expect(openings.waits, [0, 1]);
      },
    );

    test("when you're back, it's open again, heard, and drops once more, "
        'then it waits for a first try.', () async {
      reach.tryAnew();
      await openings.drop();
      openings.opened.last.add(2);
      await openings.drop();

      expect(openings.waits, [0]);
    });
  });

  // testWidgets fails a test that leaves a timer pending once it ends.
  group(
    "Given a stream that reconnects, heard once, an hour its wait after a drop, 0 what it says at one,",
    () {
      late int opened;
      late StreamController<int> open;
      late Reach reach;
      late List<int> heard;

      setUp(() async {
        opened = 0;
        reach = Reach();
        heard = [];
        final events = reconnecting(
          () {
            opened++;
            open = StreamController<int>();
            return open.stream;
          },
          wait: (_) => const Duration(hours: 1),
          dropped: () => 0,
          reach: reach,
        ).listen(heard.add);
        addTearDown(events.cancel);
        open.add(1);
        await pumpEventQueue();
      });

      group("when it ends as the phone's PC is found nearer,", () {
        setUp(() async {
          open.addError(const ServerMoved());
          await open.close();
          await pumpEventQueue();
        });

        test('then it is open again at once.', () {
          expect(opened, 2);
        });

        test('then it says what it told starts over.', () {
          expect(heard, [1, 0]);
        });

        test('then the server was never out of reach, nor back.', () {
          expect(
            (lost: reach.value.lost, back: reach.heardAgain.value),
            (lost: false, back: 0),
          );
        });
      });
    },
  );

  group('Given a stream that a server older than the app lacks,', () {
    late Openings openings;
    late Reach reach;
    late List<Object> told;
    late StreamSubscription<int> listening;

    setUp(() async {
      openings = Openings();
      reach = Reach();
      told = [];
      listening = reconnecting(
        openings.open,
        wait: openings.wait,
        reach: reach,
      ).listen(told.add, onError: told.add);
      addTearDown(listening.cancel);
      openings.opened.single.addError(const ServerLacks('issues.watchOpen'));
      await openings.opened.single.close();
      await pumpEventQueue();
    });

    test('when it has said so, '
        'then it says that once, and opens no more.', () {
      expect(
        ('$told', openings.opened.length),
        ('[ServerLacks: issues.watchOpen]', 1),
      );
    });

    test("when the server is back from its update, "
        'then it opens again, and brings what it tells.', () async {
      reach.heardAgain.value++;
      openings.opened.last.add(7);
      await pumpEventQueue();

      expect((openings.opened.length, told.last), (2, 7));
    });

    test('when its listener cancels before the server is back, '
        'then it opens no more.', () async {
      await listening.cancel();
      reach.heardAgain.value++;
      await pumpEventQueue();

      expect(openings.opened, hasLength(1));
    });
  });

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

  testWidgets('Given a stream that waits an hour to open again, '
      'when its listener cancels and two hours pass, '
      'then it opens no more.', (tester) async {
    final openings = Openings();
    final listening = reconnecting(
      openings.open,
      wait: (attempt) {
        openings.wait(attempt);
        return const Duration(hours: 1);
      },
    ).listen((_) {});
    openings.opened.single.addError(const wire.WebSocketClosedException());
    unawaited(openings.opened.single.close());
    await tester.pump();

    // A subscription's cancel completes outside the test's fake time.
    unawaited(listening.cancel());
    await tester.pump(const Duration(hours: 2));

    expect(
      (waits: openings.waits.length, opened: openings.opened.length),
      (waits: 1, opened: 1),
    );
  });

  group(
    'Given a stream opened before the app is paired, which the server refuses for its token, as before its claim (S446),',
    () {
      late Openings openings;
      late Completer<void> paired;
      late List<int> events;
      late Reach reach;
      late StreamSubscription<int> listening;

      Future<void> openRefused(WidgetTester tester) async {
        openings = Openings();
        paired = Completer<void>();
        events = [];
        reach = Reach();
        addTearDown(reach.dispose);
        listening = reconnecting(
          openings.open,
          wait: openings.wait,
          reach: reach,
          dropped: () => -1,
          repaired: () => paired.future,
        ).listen(events.add);
        await tester.pump();
        openings.opened.single.addError(wire.ServerpodClientUnauthorized());
        unawaited(openings.opened.single.close());
        await tester.pump();
      }

      testWidgets(
        'when a minute passes with the app still unpaired, '
        'then it opens no more, tells no drop, waits no time, and the server is never lost.',
        (tester) async {
          await openRefused(tester);

          await tester.pump(const Duration(minutes: 1));
          unawaited(listening.cancel());
          await tester.pump();

          expect(
            {
              'opened': openings.opened.length,
              'told': events,
              'waits': openings.waits,
              'lost': reach.value.lost,
            },
            {'opened': 1, 'told': <int>[], 'waits': <int>[], 'lost': false},
          );
        },
      );

      testWidgets('when the app is paired, '
          'then it opens again at once, telling no drop.', (tester) async {
        await openRefused(tester);

        paired.complete();
        await tester.pump();
        unawaited(listening.cancel());
        await tester.pump();

        expect(
          {'opened': openings.opened.length, 'told': events},
          {'opened': 2, 'told': <int>[]},
        );
      });
    },
  );

  testWidgets('Given a stream opened before the app is paired (S446), '
      'when the app is paired before the server\'s refusal of its token comes, '
      'then the stream opens again at once.', (tester) async {
    final openings = Openings();
    final paired = Completer<void>();
    final listening = reconnecting(
      openings.open,
      wait: openings.wait,
      repaired: () => paired.future,
    ).listen((_) {});
    await tester.pump();

    paired.complete();
    await tester.pump();
    openings.opened.single.addError(wire.ServerpodClientForbidden());
    unawaited(openings.opened.single.close());
    await tester.pump();
    unawaited(listening.cancel());
    await tester.pump();

    expect(
      {'opened': openings.opened.length, 'waits': openings.waits},
      {'opened': 2, 'waits': <int>[]},
    );
  });
}
