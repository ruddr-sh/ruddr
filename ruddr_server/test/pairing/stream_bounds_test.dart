@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/stream_bounds.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart';

/// A message on a stream of the Wi-Fi listener's has a size (S962; SPEC §15):
/// the compiled server over real connections, sent what our apps send, and what
/// anybody on your network may.
void main() {
  group(
    'Given the server with its Wi-Fi listener, and your app paired with it,',
    () {
      late StartedServer server;
      late String token;
      late String key;

      /// The Wi-Fi listener's port, past its TLS.
      late int wifi;

      setUpAll(() async {
        server = await startWithWifi();
        token = await server.appToken;
        key = (await shownQr(server, token)).key!;
        wifi = await pinnedWay(server.wifiPort!, key);
      });

      test(
        'when somebody with no token sends a ping as large as a message may be, '
        'then it is answered.',
        () async {
          expect(
            await _sent(
              wifi,
              PingCommand.buildMessage().padRight(StreamBounds.mostInMessage),
              compression: CompressionOptions.compressionOff,
            ),
            (answer: PongCommand.buildMessage(), closed: null),
          );
        },
      );

      test(
        'when somebody with no token sends a compressed ping, as large as a message may be once it is inflated, '
        'then it is answered.',
        () async {
          expect(
            await _sent(
              wifi,
              PingCommand.buildMessage().padRight(StreamBounds.mostInMessage),
            ),
            (answer: PongCommand.buildMessage(), closed: null),
          );
        },
      );

      test(
        'when somebody with no token sends a compressed ping, one byte larger than a message may be once it is inflated, '
        'then it is never answered, and its connection is ended as too large.',
        () async {
          expect(
            await _sent(
              wifi,
              PingCommand.buildMessage().padRight(
                StreamBounds.mostInMessage + 1,
              ),
            ),
            (answer: null, closed: WebSocketStatus.messageTooBig),
          );
        },
      );

      test(
        'when somebody with no token begins a message one byte larger than one may be, '
        'then its connection is ended as too large before any of it is sent.',
        () async {
          expect(
            await _closedOver(wifi, _frameOf(StreamBounds.mostInMessage + 1)),
            WebSocketStatus.messageTooBig,
          );
        },
      );

      test(
        'when somebody with no token sends a message in two parts, together one byte larger than one may be, '
        'then its connection is ended as too large before the second is sent.',
        () async {
          expect(
            await _closedOver(wifi, [
              ..._frameOf(StreamBounds.mostInMessage, last: false),
              ...Uint8List(StreamBounds.mostInMessage),
              ..._frameOf(1, first: false),
            ]),
            WebSocketStatus.messageTooBig,
          );
        },
      );

      test(
        'when somebody with no token sends one byte of a message, and then begins a part that says it holds the most a length can, '
        'then its connection is ended as too large before any of that part is sent.',
        () async {
          expect(
            await _closedOver(wifi, [
              ..._frameOf(1, last: false),
              ...Uint8List(1),
              ..._frameOf(_mostALengthSays, first: false),
            ]),
            WebSocketStatus.messageTooBig,
          );
        },
      );

      test(
        'when somebody with no token sends the first bytes of a compressed part that says it holds the most a length can, which inflate to one byte more than a message may be, '
        'then its connection is ended as too large.',
        () async {
          expect(
            await _closedOver(wifi, [
              ..._frameOf(_mostALengthSays, compressed: true),
              ...ZLibEncoder(
                raw: true,
              ).convert(Uint8List(StreamBounds.mostInMessage + 1)),
            ]),
            WebSocketStatus.messageTooBig,
          );
        },
      );

      test(
        'when your app sends 768 KB of text you paste in a terminal, the most it ever sends in one message, '
        'then the server takes it whole, and answers that no such terminal is open.',
        () async {
          final stream = const Uuid().v4obj();

          final sent = await _sent(
            wifi,
            MethodStreamMessage.buildMessage(
              endpoint: 'agents',
              method: 'sizedTerminal',
              connectionId: stream,
              parameter: 'view',
              object: TerminalView(
                kind: TerminalViewKind.input,
                bytes: ByteData.sublistView(utf8.encode('a' * 768 * 1024)),
              ),
              serializationManager: Protocol(),
            ),
          );

          expect(
            sent,
            (
              answer: CloseMethodStreamCommand.buildMessage(
                endpoint: 'agents',
                method: 'sizedTerminal',
                connectionId: stream,
                parameter: 'view',
                reason: CloseReason.error,
              ),
              closed: null,
            ),
          );
        },
      );

      test(
        'when your app sends a message larger than one may be on a stream of its own, '
        'then that stream ends.',
        () async {
          final app = await wifiClient(server.wifiPort!, key, token: token);
          addTearDown(app.close);
          final place = StreamController<AppPlace>();
          addTearDown(place.close);
          final ended = failureOf(() => app.calls.watch(place.stream).drain());
          place.add(
            AppPlace(
              platform: DevicePlatform.android,
              front: true,
              reads: ['a' * StreamBounds.mostInMessage],
            ),
          );

          expect(
            await untilDone(ended, 'the stream to end'),
            isA<WebSocketClosedException>(),
          );
        },
      );

      test(
        'when somebody makes a call and then opens the streams on the same connection, whose messages nothing bounds, '
        'then the call is answered and the streams don\'t open.',
        () async {
          expect(
            await _answersTo(wifi, [
              'POST /ruddr HTTP/1.1\r\n'
                  'Host: 192.168.0.12:8744\r\n'
                  'Content-Type: application/json\r\n'
                  'Content-Length: 21\r\n\r\n'
                  '{"method":"identify"}',
              _opening,
            ]),
            [HttpStatus.ok, HttpStatus.badRequest],
          );
        },
      );

      test(
        'when somebody opens the streams with a request whose lines each end in a line feed alone, '
        'then the streams don\'t open.',
        () async {
          expect(
            await _answersTo(wifi, [_opening.replaceAll('\r\n', '\n')]),
            [HttpStatus.badRequest],
          );
        },
      );
    },
  );
}

/// What opens the method streams' WebSocket, written by hand.
final _opening =
    'GET /v1/websocket HTTP/1.1\r\n'
    'Host: 192.168.0.12:8744\r\n'
    'Upgrade: websocket\r\n'
    'Connection: Upgrade\r\n'
    'Sec-WebSocket-Key: ${base64.encode(List.filled(16, 7))}\r\n'
    'Sec-WebSocket-Version: 13\r\n\r\n';

/// The first answer to [message] on a connection of the streams to 127.0.0.1's
/// [port], or none and the code the server closed it with. It goes compressed
/// where the server agrees to it, as an app's does, unless [compression] says.
Future<({Object? answer, int? closed})> _sent(
  int port,
  String message, {
  CompressionOptions compression = CompressionOptions.compressionDefault,
}) async {
  final socket = await WebSocket.connect(
    'ws://127.0.0.1:$port/v1/websocket',
    compression: compression,
  );
  try {
    socket.add(message);
    final answer = await untilDone(
      socket.cast<Object?>().firstWhere((_) => true, orElse: () => null),
      'an answer to the message',
    );
    return (answer: answer, closed: socket.closeCode);
  } finally {
    await socket.close();
  }
}

/// The most a frame's length can say it holds (RFC 6455, 5.2).
const _mostALengthSays = 0x7fffffffffffffff;

/// The start of a frame that holds [length] bytes of text under a mask of zeros
/// (RFC 6455, 5.2): the [first] of its message, or one that goes on with it, and
/// its [last], or one that more follow; [compressed] or as it is.
List<int> _frameOf(
  int length, {
  bool first = true,
  bool last = true,
  bool compressed = false,
}) => [
  (last ? 0x80 : 0) | (compressed ? 0x40 : 0) | (first ? 0x1 : 0x0),
  0x80 | 127,
  ...Uint8List.sublistView(ByteData(8)..setUint64(0, length)),
  ...Uint8List(4),
];

/// The code the server closes a connection of the streams to 127.0.0.1's [port]
/// with once it's sent [frames], and nothing after them.
Future<int> _closedOver(int port, List<int> frames) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  try {
    socket
      ..write(_opening)
      ..add(frames);
    final came = await untilDone(
      socket
          .handleError((Object _) {})
          .fold(<int>[], (all, bytes) => all..addAll(bytes)),
      'the server to end the connection',
    );
    // After the answer to the opening, the server's one frame: a close, its
    // length, then its code in two bytes.
    final close = latin1.decode(came).indexOf('\r\n\r\n') + 4;
    return came[close] == 0x88
        ? came[close + 2] << 8 | came[close + 3]
        : throw StateError('the server sent no close');
  } finally {
    socket.destroy();
  }
}

/// The status each of [requests] is answered with, sent on one connection to
/// 127.0.0.1's [port], each once the one before it is answered.
Future<List<int>> _answersTo(int port, List<String> requests) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  try {
    final lines = StreamIterator(
      utf8.decoder.bind(socket).transform(const LineSplitter()),
    );
    final statuses = <int>[];
    for (final (at, request) in requests.indexed) {
      socket.write(request);
      while (statuses.length <= at) {
        if (!await untilDone(lines.moveNext(), 'the answer to a request')) {
          throw StateError('the server ended the connection unanswered');
        }
        // An answer's body may have no line's end, and its status then stands
        // at the end of the line it's on.
        if (_status.firstMatch(lines.current)?[1] case final status?) {
          statuses.add(int.parse(status));
        }
      }
    }
    return statuses;
  } finally {
    socket.destroy();
  }
}

/// The first line of an answer.
final _status = RegExp(r'HTTP/1\.1 (\d{3})');
