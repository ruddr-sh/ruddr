import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;

import 'local_servers.dart';

// L527: the stand-in for a PC's server hears nothing more once its stop
// starts. A socket's close waits for its close frame to go out while what
// comes in meanwhile still arrives, so a message the app sent as the test
// ended was once answered into a socket the stop had closed, failing the
// test after it had ended ("StreamSink is closed").

void main() {
  setUp(reachLoopback);

  group(
    'Given the stand-in for a PC\'s server, with a WebSocket of the app\'s open to it, '
    'and its first ping answered,',
    () {
      late Future<void> Function() stop;
      late WebSocket app;
      late StreamIterator<Object?> answers;
      late List<Object> failed;

      setUp(() async {
        final [port] = await freePorts(1);
        failed = [];
        // What the stand-in does with what it hears runs in this zone, so
        // a failure there is caught here.
        await runZonedGuarded(
          () async => stop = await fakeRuddr(port),
          (error, _) => failed.add(error),
        );
        app = await WebSocket.connect('ws://127.0.0.1:$port/websocket');
        answers = StreamIterator(app);
        addTearDown(answers.cancel);
        app.add(wire.PingCommand.buildMessage());
        await answers.moveNext();
      });

      test(
        'when the app pings again as the stand-in stops, its ping sent before the stop starts and read after, '
        'then nothing fails.',
        () async {
          app.add(wire.PingCommand.buildMessage());
          await stop();
          // What the app hears, till the stand-in's close ends it: the
          // stand-in read the ping before it, in the order they went.
          while (await answers.moveNext()) {}

          expect(failed, isEmpty);
        },
      );
    },
  );

  group(
    'Given the stand-in for a PC\'s server, holding each stream\'s answer until the test lets it go, '
    'and a WebSocket of the app\'s open to it, asking for machine.watch, its opening heard,',
    () {
      late Future<void> Function() stop;
      late Completer<void> held;
      late StreamIterator<Object?> answers;
      late List<Object> failed;

      setUp(() async {
        final [port] = await freePorts(1);
        failed = [];
        held = Completer();
        final heard = Completer<void>();
        // What the stand-in does with what it hears runs in this zone, so
        // a failure there is caught here.
        await runZonedGuarded(
          () async => stop = await fakeRuddr(
            port,
            opens: (_) {
              if (!heard.isCompleted) heard.complete();
              return held.future;
            },
          ),
          (error, _) => failed.add(error),
        );
        final app = await WebSocket.connect('ws://127.0.0.1:$port/websocket');
        answers = StreamIterator(app);
        addTearDown(answers.cancel);
        app.add(
          wire.OpenMethodStreamCommand.buildMessage(
            endpoint: 'machine',
            method: 'watch',
            args: const {},
            connectionId: const wire.Uuid().v4obj(),
            inputStreams: const [],
          ),
        );
        await heard.future.timeout(const Duration(seconds: 10));
      });

      test('when the stand-in stops and then its answer is let go, '
          'then nothing fails.', () async {
        await stop();
        held.complete();
        // What the app hears, till the stand-in's close ends it.
        while (await answers.moveNext()) {}

        expect(failed, isEmpty);
      });
    },
  );
}
