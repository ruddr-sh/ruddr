@Tags(['server'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;

import '../support/local_servers.dart';

// What a call fails with says by itself that the PC can't be reached (A570;
// loading.md, *Out of reach*), before any of the app's streams does: through
// Serverpod's own client, over a real socket.

/// What pausing a chat on the server at [port] fails with.
Future<Object?> _pauseAt(int port) async {
  final backend = ServerBackend(
    ClientApi.at(Uri.parse('http://127.0.0.1:$port/')),
  );
  try {
    await backend.pause(const ChatId(1));
    return null;
  } on Object catch (error) {
    return error;
  }
}

void main() {
  setUp(reachLoopback);

  test('Given a PC with no server listening, '
      'when a chat is paused there, '
      "then what it fails with says that the PC wasn't reached.", () async {
    final [port] = await freePorts(1);

    final error = await _pauseAt(port);

    expect(isUnreached(error!), isTrue);
  });

  test('Given a server whose connection drops as it takes a call, '
      'when a chat is paused there, '
      'then what it fails with says that the PC went.', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((socket) => socket.listen((_) => socket.destroy()));

    final error = await _pauseAt(server.port);

    expect(isUnreached(error!), isTrue);
  });

  test("Given the server's refusal of a pause, "
      'when it is asked what it says of the connection, '
      'then it says that the PC is there.', () {
    const refusal = Refused('hc is unavailable');

    final unreached = isUnreached(refusal);

    expect(unreached, isFalse);
  });
}
