import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';

import '../support/local_servers.dart';

// A message this app can't read, as a later server's, ends the stream it came on and
// none other on their one connection (A778), through the app's client and a server on
// the loopback.

/// How two streams stand once the second ended: whether the first told something
/// after that, and what the second ended with.
typedef _Told = ({bool stands, List<Object> ended});

/// How long a test waits for what a stream brings, on a loaded machine.
const _waitOut = Duration(seconds: 20);

void main() {
  setUpAll(reachLoopback);

  test(
    "Given the app's client of a server that tells the machine's reading over and over, and on the account's stream an event of a class this app doesn't know, "
    'when the app opens both, '
    "then the account's ends, as one it can't read, and the machine's goes on.",
    () async {
      final server = await fakeRuddr(
        0,
        readsEvery: const Duration(milliseconds: 20),
        tells: {'account.watch': const LaterEvent()},
      );

      final told = await _opensBoth(server);

      expect(told.ended, [
        isA<UnreadEvent>().having((it) => it.call, 'call', 'account.watch'),
      ]);
      expect(told.stands, isTrue);
    },
  );

  test(
    "Given the app's client of a server that tells the machine's reading over and over, and refuses the account's stream in a class this app doesn't know, "
    'when the app opens both, '
    "then the account's ends, as one it can't read, and the machine's goes on.",
    () async {
      final server = await fakeRuddr(
        0,
        readsEvery: const Duration(milliseconds: 20),
        tells: {'account.watch': const LaterRefusal()},
      );

      final told = await _opensBoth(server);

      expect(told.ended, [
        isA<UnreadEvent>().having((it) => it.call, 'call', 'account.watch'),
      ]);
      expect(told.stands, isTrue);
    },
  );
}

/// Opens the machine's stream on [server], and once it told its first reading, the
/// account's.
Future<_Told> _opensBoth(FakeServer server) async {
  final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
  addTearDown(api.close);

  // Each reading as it comes, closed at the stream's end.
  final readings = StreamController<void>.broadcast();
  final machine = api.watchMachine().listen(
    readings.add,
    onError: (Object _) {},
    onDone: readings.close,
  );
  addTearDown(machine.cancel);
  await readings.stream.first.timeout(_waitOut);

  final ended = <Object>[];
  final accountEnds = Completer<void>();
  api.watchAccount().listen(
    (_) {},
    onError: ended.add,
    onDone: accountEnds.complete,
  );
  await accountEnds.future.timeout(_waitOut);

  final over = await readings.stream.isEmpty.timeout(_waitOut);
  return (stands: !over, ended: ended);
}
