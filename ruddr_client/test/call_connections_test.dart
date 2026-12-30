import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/call_connections.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import 'support/fake_servers.dart' show addTearDownOf;

/// The connections the app's calls go on (A638), over real sockets to a server
/// that answers a call as the test says. A connection gone quiet is one whose
/// server never answers. The app's own calls, over a phone's network, are in
/// ruddr_flutter/test/backend/calls_left_behind_test.dart.
void main() {
  late CallConnections connections;
  late Client client;

  /// Each message the server got, in order, and on which connection.
  late List<({String words, int port})> got;
  late StreamController<void> comes;

  /// What the server's answer to each waits for, by its words; the others are
  /// answered at once.
  late Map<String, Completer<void>> answersAfter;

  /// How many connections the app opened, and what the next wait for before
  /// they open; none at once.
  late int opened;
  Completer<void>? opensAfter;

  setUp(() async {
    got = [];
    comes = StreamController.broadcast();
    addTearDown(comes.close);
    answersAfter = {};
    opened = 0;
    opensAfter = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDownOf(server);
    server.listen((request) async {
      final body = await utf8.decoder
          .bind(request)
          .join()
          .timeout(const Duration(seconds: 20));
      final words =
          (jsonDecode(body) as Map<String, Object?>)['text']! as String;
      got.add((
        words: words,
        port: request.connectionInfo!.remotePort,
      ));
      comes.add(null);
      Future<void> answers() async {
        request.response.headers.contentType = ContentType.json;
        request.response.write('true');
        await request.response.close();
      }

      final after = answersAfter[words]?.future ?? Future.value();
      unawaited(after.then((_) => answers()));
    });
    connections = CallConnections(
      connect: () => HttpClient()
        ..connectionFactory = (url, _, _) async {
          opened++;
          await opensAfter?.future.timeout(const Duration(seconds: 20));
          return Socket.startConnect(url.host, url.port);
        },
    );
    client = Client(
      'http://127.0.0.1:${server.port}/',
      httpClientOverride: connections.shared,
    );
    addTearDown(() {
      client.close();
      connections.close();
    });
  });

  /// Until the server got [count] messages.
  Future<void> untilGot(int count) async {
    while (got.length < count) {
      await comes.stream.first.timeout(const Duration(seconds: 20));
    }
  }

  test(
    'Given a message on its way that goes again by itself, never answered, '
    'when the server is found nearer, '
    'then it ends, its answer unknown.',
    () async {
      answersAfter['On my way.'] = Completer();
      final ended = CallConnections.goesAgain(
        () => client.agents.sendToChat(1, 'On my way.'),
      ).then<Object?>((_) => 'answered', onError: (Object error) => error);
      await untilGot(1);

      connections.moves();

      expect(await ended, isA<CallCut>());
    },
  );

  group('Given a message on its way, never answered,', () {
    late Future<Object?> ended;

    setUp(() async {
      answersAfter['On my way.'] = Completer();
      ended = client.agents
          .sendToChat(1, 'On my way.')
          .then<Object?>((_) => 'answered', onError: (Object error) => error);
      await untilGot(1);
    });

    test('when its connection is left and the server heard on another, '
        'then it ends, its answer unknown.', () async {
      connections
        ..leaves()
        ..endsLeft();

      expect(await ended, isA<CallCut>());
    });

    test(
      'when its connection is left, and another message is sent, '
      'then that one goes on a connection of its own, and is answered.',
      () async {
        connections.leaves();

        final answer = await client.agents.sendToChat(1, 'And the pulley?');

        expect(
          (answer: answer, apart: got.last.port != got.first.port),
          (answer: true, apart: true),
        );
      },
    );

    test('when the server is heard with no connection left since it went, '
        'and then answers it, '
        'then it is answered.', () async {
      connections.endsLeft();
      answersAfter['On my way.']!.complete();

      expect(await ended, 'answered');
    });

    test(
      'when the server is found nearer, is lost and heard again there, and then answers it, '
      'then it is answered.',
      () async {
        connections
          ..moves()
          ..leaves()
          ..endsLeft();
        answersAfter['On my way.']!.complete();

        expect(await ended, 'answered');
      },
    );

    test('when the server is found elsewhere, '
        'then it ends, its answer unknown.', () async {
      connections.cutsAll();

      expect(await ended, isA<CallCut>());
    });
  });

  test(
    'Given a message on its way to a server that says nothing, and the server found nearer since, '
    'when who waits for its answer has waited its time, '
    'then its connection ends.',
    () async {
      final asked = Completer<void>();
      final ended = Completer<void>();
      final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(silent.close);
      silent.listen(
        (connection) => connection.listen(
          (_) {
            if (!asked.isCompleted) asked.complete();
          },
          onError: (Object _) {},
          onDone: ended.complete,
        ),
      );
      final hasty = Client(
        'http://127.0.0.1:${silent.port}/',
        httpClientOverride: connections.shared,
        connectionTimeout: const Duration(seconds: 1),
      );
      final sent = CallConnections.whileAwaited(
        () => hasty.agents.sendToChat(1, 'On my way.'),
      ).then<Object?>((_) => 'answered', onError: (Object error) => error);
      await asked.future.timeout(const Duration(seconds: 20));
      connections.moves();

      await sent;

      await expectLater(
        ended.future.timeout(const Duration(seconds: 20)),
        completes,
      );
    },
  );

  test(
    'Given a connection left, and a message sent since whose own is yet to open, '
    'when the server is heard again, and it opens, '
    'then the message is answered on it, the only one it asked for.',
    () async {
      await client.agents.sendToChat(1, 'The belt.');
      connections.leaves();
      opensAfter = Completer();
      final before = opened;
      final sent = client.agents.sendToChat(1, 'On my way.');
      await pumpEventQueue();

      connections.endsLeft();
      await pumpEventQueue();
      opensAfter!.complete();
      final answer = await sent;

      expect(
        (answer: answer, opened: opened - before),
        (
          answer: true,
          opened: 1,
        ),
      );
    },
  );

  test('Given a connection left, and a message sent since, '
      'when the server is heard again before it answers, '
      'then the message is answered, having gone once.', () async {
    await client.agents.sendToChat(1, 'The belt.');
    connections.leaves();
    answersAfter['On my way.'] = Completer();
    final sent = client.agents.sendToChat(1, 'On my way.');
    await untilGot(2);

    connections.endsLeft();
    answersAfter['On my way.']!.complete();
    final answer = await sent;

    expect((answer: answer, got: got.length), (answer: true, got: 2));
  });

  group('Given what changes nothing asked, on its way,', () {
    late int asked;
    late Future<String> read;

    /// Asks what [answers] gives, the first time on a connection that never
    /// answers.
    setUp(() {
      asked = 0;
      read = connections.reads(() async {
        if (++asked > 1) return 'b7';
        await connections.apart(() => Completer<void>().future);
        return 'never';
      });
    });

    test('when its connection is left and the server heard on another, '
        'then it is asked again, and answered.', () async {
      connections
        ..leaves()
        ..endsLeft();

      expect((answer: await read, asked: asked), (answer: 'b7', asked: 2));
    });
  });

  test('Given a server on its way down, which ends each handshake, '
      'when a message is sent, '
      'then it fails as one that never got there.', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((connection) => connection.destroy());
    final sends = Client(
      'https://127.0.0.1:${server.port}/',
      httpClientOverride: CallConnections().shared,
    );
    addTearDown(sends.close);

    final ended = await sends.agents
        .sendToChat(1, 'On my way.')
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(
      (
        unreached: ended is ServerpodClientNetworkException,
        cut: ended is CallCut,
      ),
      (unreached: true, cut: false),
    );
  });

  test('Given a server that was never reached, '
      'when what changes nothing is asked of it, '
      'then it ends as unreached, asked once.', () async {
    var asked = 0;

    final ended = await connections
        .reads<void>(() async {
          asked++;
          throw const ServerpodClientNetworkException('Refused');
        })
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(
      (asked: asked, cut: ended is CallCut),
      (asked: 1, cut: false),
    );
  });
}
