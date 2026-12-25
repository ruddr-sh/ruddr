import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/wifi_relay.dart';

import '../support/local_servers.dart';

// Ruddr's Windows app forwards your Wi-Fi to the server (A310; phone.md, *On
// your own Wi-Fi*), here on the loopback: the relay listens where the
// Wi-Fi's address would be, and passes to a stand-in for the server's Wi-Fi
// listener, each on a free port.

final first = InternetAddress('127.0.0.1');
final second = InternetAddress('127.0.0.2');

/// Every byte [socket] gets until its other side ends it.
Future<List<int>> allOf(Stream<List<int>> socket) =>
    socket.fold(<int>[], (all, bytes) => all..addAll(bytes));

/// The first [count] bytes [socket] gets, read on without ending its side,
/// as a stream's cancel would.
Future<List<int>> firstOf(Stream<List<int>> socket, int count) {
  final got = <int>[];
  final whole = Completer<List<int>>();
  socket.listen(
    (bytes) {
      got.addAll(bytes);
      if (got.length >= count && !whole.isCompleted) whole.complete(got);
    },
    onError: (Object error) {
      if (!whole.isCompleted) whole.completeError(error);
    },
    onDone: () {
      if (!whole.isCompleted) whole.complete(got);
    },
  );
  return whole.future;
}

/// [count] bytes that aren't text: each of 0 to 255 in turn, from [from].
List<int> bytesFrom(int from, int count) => [
  for (var at = 0; at < count; at++) (from + at) % 256,
];

void main() {
  group(
    "Given the relay listening on 127.0.0.1, passing to a stand-in for the server's Wi-Fi listener,",
    () {
      late WifiRelay relay;
      late ServerSocket server;
      late int port;

      setUp(() async {
        [port] = await freePorts(1);
        server = await ServerSocket.bind(first, 0);
        relay = WifiRelay(port: port, to: server.port);
        await relay.listenOn([first]);
        addTearDown(relay.close);
        addTearDown(server.close);
      });

      test(
        'when a phone sends a megabyte that is no text and the server answers with half of one, '
        'then each side gets the other\'s bytes as they were sent.',
        () async {
          final sent = bytesFrom(7, 1 << 20);
          final answer = bytesFrom(200, 1 << 19);
          final phone = await Socket.connect(first, port);
          addTearDown(phone.destroy);
          final side = await server.first.timeout(const Duration(seconds: 10));
          addTearDown(side.destroy);

          phone.add(sent);
          final heard = await firstOf(side, sent.length);
          side.add(answer);
          final told = await firstOf(phone, answer.length);

          expect(
            (heard: heard.length, same: _same(heard, sent)),
            (heard: sent.length, same: true),
          );
          expect(
            (told: told.length, same: _same(told, answer)),
            (told: answer.length, same: true),
          );
        },
      );

      test('when the phone ends its side after its words, '
          "then the server's side gets them and ends too.", () async {
        final phone = await Socket.connect(first, port);
        addTearDown(phone.destroy);
        final side = await server.first.timeout(const Duration(seconds: 10));
        addTearDown(side.destroy);

        phone.write('Hello from the phone');
        await phone.close();
        final heard = await allOf(side);

        expect(utf8.decode(heard), 'Hello from the phone');
      });

      test('when the server ends its side after its words, '
          "then the phone's side gets them and ends too.", () async {
        final phone = await Socket.connect(first, port);
        addTearDown(phone.destroy);
        final side = await server.first.timeout(const Duration(seconds: 10));
        addTearDown(side.destroy);

        side.write('Hello from the server');
        await side.close();
        final told = await allOf(phone);

        expect(utf8.decode(told), 'Hello from the server');
      });

      test(
        'when twenty phones connect at once, each saying its number, and the server answers each with it, '
        'then each phone gets its own number back.',
        () async {
          server.listen((side) async {
            final heard = utf8.decode(await allOf(side));
            side.write('back to $heard');
            await side.close();
          });

          final answers = await Future.wait([
            for (var number = 1; number <= 20; number++)
              Socket.connect(first, port).then((phone) async {
                addTearDown(phone.destroy);
                phone.write('phone $number');
                await phone.close();
                return utf8.decode(await allOf(phone));
              }),
          ]);

          expect(
            answers.join(' / '),
            [
              for (var number = 1; number <= 20; number++)
                'back to phone $number',
            ].join(' / '),
          );
        },
      );

      test("when it's told to listen on no address, "
          "then a phone's connection is refused.", () async {
        await relay.listenOn(const []);

        await expectLater(
          Socket.connect(first, port),
          throwsA(isA<SocketException>()),
        );
      });

      test('when it closes with a phone connected, '
          "then the phone's side ends.", () async {
        final phone = await Socket.connect(first, port);
        addTearDown(phone.destroy);
        final side = await server.first.timeout(const Duration(seconds: 10));
        addTearDown(side.destroy);

        await relay.close();
        final told = await allOf(phone);

        expect(told, isEmpty);
      });
    },
  );

  test(
    'Given the relay listening on 127.0.0.1 and 127.0.0.2, passing to a stand-in for the server, '
    'when a phone connects at each, '
    'then the server answers each through it.',
    () async {
      final [port] = await freePorts(1);
      final server = await ServerSocket.bind(first, 0);
      addTearDown(server.close);
      server.listen((side) async {
        side.write('Ruddr here');
        await side.close();
      });
      final relay = WifiRelay(port: port, to: server.port);
      addTearDown(relay.close);
      await relay.listenOn([first, second]);

      final answers = [
        for (final address in [first, second])
          await Socket.connect(address, port).then((phone) async {
            addTearDown(phone.destroy);
            return utf8.decode(await allOf(phone));
          }),
      ];

      expect(answers.join(' / '), 'Ruddr here / Ruddr here');
    },
  );

  group(
    "Given another program listening on the relay's port at 127.0.0.1, as the app before a Reopen does until it ends,",
    () {
      late ServerSocket other;
      late WifiRelay relay;

      setUp(() async {
        final ports = await freePorts(2);
        other = await ServerSocket.bind(first, ports.first);
        addTearDown(other.close);
        relay = WifiRelay(port: ports.first, to: ports.last);
        addTearDown(relay.close);
      });

      test('when the relay is told to listen on 127.0.0.1 and 127.0.0.2, '
          'then it listens on 127.0.0.2 alone.', () async {
        await relay.listenOn([first, second]);

        expect(relay.listening, {second});
      });

      test(
        'when the relay is told to listen on 127.0.0.1, the other program ends, and the relay is told again, '
        'then it listens on 127.0.0.1.',
        () async {
          await relay.listenOn([first]);
          await other.close();
          await relay.listenOn([first]);

          expect(relay.listening, {first});
        },
      );
    },
  );

  test(
    'Given the relay listening on 127.0.0.1, passing to a port nothing listens on, '
    'when a phone connects, '
    'then its connection ends with nothing said.',
    () async {
      final ports = await freePorts(2);
      final relay = WifiRelay(port: ports.first, to: ports.last);
      addTearDown(relay.close);
      await relay.listenOn([first]);

      final phone = await Socket.connect(first, ports.first);
      addTearDown(phone.destroy);
      final told = await allOf(phone);

      expect(told, isEmpty);
    },
  );
}

/// Whether [got] holds [sent]'s bytes in its order.
bool _same(List<int> got, List<int> sent) {
  if (got.length != sent.length) return false;
  for (var at = 0; at < sent.length; at++) {
    if (got[at] != sent[at]) return false;
  }
  return true;
}
