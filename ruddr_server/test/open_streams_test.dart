import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/loopback.dart';
import 'package:ruddr_server/src/open_streams.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import 'hc/support/waits.dart' show untilDone;

/// The streams a stop ends (S968; [OpenStreams]), on a small server of its own:
/// what the compiled server's devices can't time.
void main() {
  test(
    'Given a server that is to open a stream a device asked for, its answer on its way, '
    'when a stop ends the streams, and that one opens after it, '
    'then its connection is ended too, though the device answers nothing.',
    () async {
      final streams = OpenStreams();
      final asked = Completer<void>();
      final answers = Completer<void>();
      final opened = Completer<void>();
      final app = RelicApp()
        ..get('/stream', (Request request) async {
          asked.complete();
          await untilDone(answers.future, 'the answer to go');
          return streams.opens(
            request,
            WebSocketUpgrade((stream) {
              opened.complete();
              unawaited(stream.events.drain<void>());
            }),
          );
        });
      final server = await onLoopbackOnly(
        () => app.serve(address: InternetAddress.loopbackIPv4, port: 0),
        over: streams.keep,
      );
      addTearDown(server.close);
      final device = await Socket.connect('127.0.0.1', server.port);
      addTearDown(device.destroy);
      // However it ends, as one broken off.
      final ended = device.drain<void>().catchError((Object _) {});
      device.write(
        'GET /stream HTTP/1.1\r\n'
        'Host: 127.0.0.1:${server.port}\r\n'
        'Upgrade: websocket\r\n'
        'Connection: Upgrade\r\n'
        'Sec-WebSocket-Key: ${base64.encode(List.filled(16, 7))}\r\n'
        'Sec-WebSocket-Version: 13\r\n\r\n',
      );
      await untilDone(asked.future, 'the stream to be asked for');

      streams.end();
      answers.complete();

      await untilDone(opened.future, 'the stream to open');
      await expectLater(
        untilDone(ended, 'the device\'s connection to end'),
        completes,
      );
    },
  );
}
