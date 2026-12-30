import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/own_server.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../server_start_test.dart' show StartedServer;
import 'support/wifi_clients.dart';

/// The server never waits for a device that has gone silent, as a phone that
/// lost its network or sleeps (S968): the compiled server, on the API's port and
/// the Wi-Fi listener's, with devices whose streams are open, stopped as an
/// update stops it, or moving to your network.
void main() {
  // dart:io's own limit is five times the goodbyes'.
  final isGivenUpInTime = lessThan(OwnServer.goodbyesWithin * 3);

  group(
    'Given the server with its Wi-Fi listener, and your app paired with it,',
    () {
      late StartedServer server;

      /// The Wi-Fi listener's port, past its TLS.
      late int wifi;

      setUp(() async {
        server = await startWithWifi();
        final qr = await shownQr(server, await server.appToken);
        wifi = await pinnedWay(server.wifiPort!, qr.key!);
      });

      test(
        'when it stops with a stream open to a device on its own port that never answers, '
        'then that device is given up once the time for the goodbyes is over.',
        () async {
          final device = await _Silent.on(server.port);

          final stopped = server.stopProcess();
          final heldFor = await device.heldFor;
          await stopped;

          expect(heldFor, isGivenUpInTime);
        },
      );

      test(
        'when it stops with a stream open to a device on your Wi-Fi that never answers, '
        'then that device is given up once the time for the goodbyes is over.',
        () async {
          final device = await _Silent.on(wifi);

          final stopped = server.stopProcess();
          final heldFor = await device.heldFor;
          await stopped;

          expect(heldFor, isGivenUpInTime);
        },
      );

      test(
        'when it stops with a stream open to a device that answers, '
        'then that device is told that the server is going away.',
        () async {
          final device = await WebSocket.connect(
            'ws://127.0.0.1:$wifi/v1/websocket',
          );
          final ended = device.drain<void>();

          await server.stopProcess();
          await untilDone(ended, 'the stream to end');

          expect(device.closeCode, WebSocketStatus.goingAway);
        },
      );

      group(
        'when it stops with a call under way and a stream open to a device on each of its ports, neither of which answers, and the rest of the call comes once both are given up,',
        () {
          late List<Duration> heldFor;
          late List<bool> toldByTheFirst;
          late String answer;

          setUp(() async {
            final call = await Socket.connect('127.0.0.1', server.port);
            addTearDown(call.destroy);
            final answered = utf8.decoder.bind(call).join();
            call.write(
              'POST /ruddr HTTP/1.1\r\n'
              'Host: 127.0.0.1:${server.port}\r\n'
              'Content-Type: application/json\r\n'
              'Content-Length: 21\r\n'
              'Connection: close\r\n\r\n'
              '{"method":',
            );
            await call.flush();
            // Its answer to this one says that it read the call's start.
            final near = await _Silent.on(server.port);
            final far = await _Silent.on(wifi);

            final stopped = server.stopProcess();
            // The call holds the server's process meanwhile.
            await Future.any([near.heldFor, far.heldFor]);
            toldByTheFirst = [near.isTold, far.isTold];
            heldFor = await Future.wait([near.heldFor, far.heldFor]);
            call.write('"identify"}');
            await call.flush();
            answer = await untilDone(answered, 'the call to be answered');
            await stopped;
          });

          test(
            'then each device was given up once the time for the goodbyes was over.',
            () {
              expect(heldFor, everyElement(isGivenUpInTime));
            },
          );

          test(
            'then both devices were told goodbye before either was given up.',
            () {
              expect(toldByTheFirst, everyElement(isTrue));
            },
          );

          test('then the call is answered.', () {
            expect(answer, startsWith('HTTP/1.1 200'));
          });
        },
      );
    },
  );

  test(
    'Given the server on a Linux PC, with a stream open to a device on its Wi-Fi port that never answers, '
    'when you open Pair a phone, which moves that port to your network, '
    'then that device is given up once the time for the goodbyes is over.',
    () async {
      final server = await startWithWifi(kernel: linuxKernel);
      final key = await keyServedOn(server.wifiPort!);
      final device = await _Silent.on(await pinnedWay(server.wifiPort!, key));

      await shownQr(server, await server.appToken);
      final heldFor = await device.heldFor;

      expect(heldFor, isGivenUpInTime);
    },
  );
}

/// A device with a stream open to a server that hears it and never answers its
/// goodbye, as one that lost its network.
///
/// The server ends its own half of the connection with its goodbye, and holds
/// the device's until its answer, which nothing tells the device. So from then
/// on it sends pongs nobody asked for, which answer nothing: the first that
/// finds nobody there breaks its connection.
final class _Silent {
  _Silent._(this._socket) {
    _socket
      ..listen(
        _hears,
        onError: (Object _) {},
        onDone: () {
          if (!_opened.isCompleted) {
            _opened.completeError(StateError('no stream opened: ${_text()}'));
          }
          if (!isTold) _gone();
        },
      )
      ..done.then((_) => _gone(), onError: (Object _) => _gone());
    _held.future.ignore();
  }

  final Socket _socket;
  final _heard = <int>[];
  final _opened = Completer<void>();
  final _held = Completer<Duration>();

  /// Runs from the server's goodbye on.
  final _told = Stopwatch();
  Timer? _pongs;

  /// Whether it heard the server's goodbye.
  bool get isTold => _told.isRunning;

  void _hearsGoodbye() {
    if (isTold) return;
    _told.start();
    _pongs = Timer.periodic(
      const Duration(milliseconds: 20),
      (_) => _socket.add(_pong),
    );
  }

  void _gone() {
    _pongs?.cancel();
    if (_held.isCompleted) return;
    isTold
        ? _held.complete(_told.elapsed)
        : _held.completeError(StateError('ended with no goodbye'));
  }

  String _text() => latin1.decode(_heard);

  void _hears(List<int> bytes) {
    _heard.addAll(bytes);
    final head = _text().indexOf('\r\n\r\n');
    if (head < 0) return;
    if (!_opened.isCompleted) {
      _text().startsWith('HTTP/1.1 101 ')
          ? _opened.complete()
          : _opened.completeError(StateError('no stream: ${_text()}'));
    }
    // Each frame's kind, its length, short in the server's pings and in its
    // goodbye, and what it holds (RFC 6455, 5.2).
    int end(int at) => at + 2 + _heard[at + 1];
    var at = head + 4;
    while (at + 1 < _heard.length && end(at) <= _heard.length) {
      if (_heard[at] == _goodbye) _hearsGoodbye();
      at = end(at);
    }
  }

  static const _goodbye = 0x88;

  /// One of a client's, masked, that holds nothing.
  static const _pong = [0x8a, 0x80, 0, 0, 0, 0];

  /// How long the server held its connection from its goodbye on, once it let go
  /// of it.
  Future<Duration> get heldFor =>
      untilDone(_held.future, 'the device to be given up');

  /// One on 127.0.0.1's [port], its stream open.
  static Future<_Silent> on(int port) async {
    final socket = await Socket.connect('127.0.0.1', port);
    addTearDown(socket.destroy);
    socket.write(
      'GET /v1/websocket HTTP/1.1\r\n'
      'Host: 127.0.0.1:$port\r\n'
      'Upgrade: websocket\r\n'
      'Connection: Upgrade\r\n'
      'Sec-WebSocket-Key: ${base64.encode(List.filled(16, 7))}\r\n'
      'Sec-WebSocket-Version: 13\r\n\r\n',
    );
    final device = _Silent._(socket);
    await untilDone(device._opened.future, 'the stream to open');
    return device;
  }
}
