import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/local_server.dart' show answersAsRuddr;
import 'package:ruddr_flutter/src/backend/backend.dart' show NoWayIn;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/anywhere_ways.dart';
import '../support/iroh.dart' show until;
import '../support/local_servers.dart';
import '../support/pc_tls.dart';

/// A busy PC is still your PC (A726): the phone gives somebody 2 s to be at
/// each of its ways in, then its server 10 s to answer there. So a PC that's
/// off is told as soon as before, and one that takes its time isn't said to
/// have moved. Each PC is a stand-in on scratch loopback ports.
void main() {
  // PhoneWays makes its https the app's own: each test puts back the one
  // before.
  setUp(reachLoopback);

  /// The PC at 127.0.0.1's [port], as its QR has it.
  PairedPc studioPc(int port, {String? endpointId, String key = testPcKey}) =>
      PairedPc(
        addresses: const ['127.0.0.1'],
        port: port,
        key: key,
        name: 'Studio-PC',
        endpointId: endpointId,
      );

  /// The ways of a phone that keeps [pc], nothing looked at yet, with the times
  /// the app gives them.
  Future<PhoneWays> phoneOf(PairedPc? pc, {StandInAnywhere? anywhere}) async {
    final ways = await PhoneWays.ready(
      keep: pc == null ? MemoryTokens() : MemoryTokens('phone-token', pc),
      built: null,
      anywhere: anywhere,
    );
    addTearDown(ways.end);
    return ways;
  }

  /// [phoneOf] one that gives a way in [within] to be taken at, and then
  /// [answersWithin] to answer.
  Future<PhoneWays> phoneGiving(
    PairedPc? pc, {
    required Duration answersWithin,
    Duration within = const Duration(seconds: 2),
    StandInAnywhere? anywhere,
    Duration anywhereWithin = const Duration(seconds: 10),
  }) async {
    final ways = await PhoneWays.ready(
      keep: pc == null ? MemoryTokens() : MemoryTokens('phone-token', pc),
      built: null,
      within: within,
      answersWithin: answersWithin,
      anywhere: anywhere,
      anywhereWithin: anywhereWithin,
    );
    addTearDown(ways.end);
    return ways;
  }

  group('Given a phone on its PC\'s Wi-Fi,', () {
    test('and the PC so busy that its answer takes 6 s, '
        'when the phone looks for it, '
        'then it finds it.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: await _answersAfter(const Duration(seconds: 6)),
      );
      final ways = await phoneOf(studioPc(pc.port));

      await ways.begin();

      expect((ways.server.found, ways.answers.value), (true, true));
    });

    test('and the PC taking its connection and not answering yet, '
        'when the phone looks for it as the app starts, '
        'then it doesn\'t say that the PC isn\'t there.', () async {
      final asked = Completer<void>();
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: () {
          if (!asked.isCompleted) asked.complete();
          return _never;
        },
      );
      final ways = await phoneGiving(
        studioPc(pc.port),
        answersWithin: const Duration(hours: 1),
      );

      unawaited(ways.begin());
      await asked.future.timeout(_soon);

      expect(ways.answers.value, isTrue);
    });

    test('and the PC taking its connection and never answering, '
        'when the phone looks for it, and the time for its answer is over, '
        'then it says that the PC isn\'t there.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: () => _never,
      );
      final ways = await phoneGiving(
        studioPc(pc.port),
        answersWithin: const Duration(milliseconds: 100),
      );

      await ways.begin();

      expect((ways.server.found, ways.answers.value), (false, false));
    });

    test(
      'and the PC off, nobody taking its connection, '
      'when the phone looks for it, giving an answer an hour, '
      'then it says that the PC isn\'t there with no wait for an answer.',
      () async {
        final ways = await phoneGiving(
          studioPc(await _portNobodyTakes()),
          within: const Duration(milliseconds: 100),
          answersWithin: const Duration(hours: 1),
        );

        await ways.begin();

        expect((ways.server.found, ways.answers.value), (false, false));
      },
    );

    test(
      'and another machine at its PC\'s address, '
      'when the phone looks for its PC, giving an answer an hour, '
      'then it says that the PC isn\'t there once that machine answered.',
      () async {
        final other = await fakeRuddr(0, secure: testPcSecurity());
        final ways = await phoneGiving(
          studioPc(other.port, key: otherPcKey),
          answersWithin: const Duration(hours: 1),
        );

        await ways.begin();

        expect((ways.server.found, ways.answers.value), (false, false));
      },
    );

    test(
      'and another machine at its PC\'s address, which the phone found there before, '
      'when the phone looks for its PC again, '
      'then it goes on saying that the PC isn\'t there.',
      () async {
        final other = await fakeRuddr(0, secure: testPcSecurity());
        final ways = await phoneOf(studioPc(other.port, key: otherPcKey));
        await ways.begin();
        final said = [ways.answers.value];
        ways.answers.addListener(() => said.add(ways.answers.value));

        await ways.server.lookAgain();

        expect(said, [false]);
      },
    );

    test('and the PC taking its connection and never answering, '
        'when the phone looks for it twice, '
        'then the PC has one connection of the phone\'s to answer.', () async {
      var taken = 0;
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: () {
          taken++;
          return _never;
        },
      );
      final ways = await phoneGiving(
        studioPc(pc.port),
        answersWithin: const Duration(seconds: 1),
      );

      await ways.begin();
      await ways.server.lookAgain();

      expect(taken, 1);
    });

    test('and the PC answering its second connection, never its first, '
        'when the phone goes on looking for it, '
        'then it finds it.', () async {
      var taken = 0;
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: () => ++taken == 1 ? _never : Future.value(true),
      );
      final ways = await phoneGiving(
        studioPc(pc.port),
        answersWithin: const Duration(milliseconds: 100),
      );
      await ways.begin();

      await until(() async {
        await ways.server.lookAgain();
        return ways.server.found;
      }, what: 'the phone to find its PC');

      expect((ways.server.found, taken), (true, 2));
    });
  });

  group('Given a phone away from home, its PC reached through Anywhere,', () {
    test('and the PC so busy that its answer takes 6 s, '
        'when the phone looks for it, '
        'then it finds it through Anywhere.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: await _answersAfter(const Duration(seconds: 6)),
      );
      final [nobody] = await freePorts(1);
      final ways = await phoneOf(
        studioPc(nobody, endpointId: testServerId),
        anywhere: StandInAnywhere(behind: pc.port),
      );

      await ways.begin();

      expect(
        (ways.server.address, ways.answers.value),
        (PhoneWays.anywhere, true),
      );
    });

    test(
      'and the PC not answering yet, '
      'when the time to reach it is over, '
      'then the phone still waits for its answer, and doesn\'t say that the PC isn\'t there.',
      () async {
        final asked = Completer<void>();
        final answers = Completer<bool>();
        final pc = await fakeRuddr(
          0,
          secure: testPcSecurity(),
          takes: () {
            if (!asked.isCompleted) asked.complete();
            return answers.future;
          },
        );
        final [nobody] = await freePorts(1);
        final ways = await phoneGiving(
          studioPc(nobody, endpointId: testServerId),
          anywhere: StandInAnywhere(behind: pc.port),
          answersWithin: const Duration(hours: 1),
          anywhereWithin: const Duration(seconds: 1),
        );
        final look = ways.begin();
        await asked.future.timeout(_soon);

        // Begun after the dial's 1 s, it ends past it.
        await (await _answersAfter(const Duration(seconds: 2)))();
        final said = ways.answers.value;
        answers.complete(true);
        await look;

        expect((said, ways.server.address), (true, PhoneWays.anywhere));
      },
    );

    test('and the PC never answering, '
        'when the phone looks for it, and the time for its answer is over, '
        'then it says that the PC isn\'t there.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: () => _never,
      );
      final [nobody] = await freePorts(1);
      final ways = await phoneGiving(
        studioPc(nobody, endpointId: testServerId),
        anywhere: StandInAnywhere(behind: pc.port),
        answersWithin: const Duration(milliseconds: 100),
      );

      await ways.begin();

      expect((ways.server.found, ways.answers.value), (false, false));
    });

    test(
      'and the PC off, Anywhere\'s dial reaching nobody, '
      'when the phone looks for it, giving an answer an hour, '
      'then it says that the PC isn\'t there once the dial\'s time is over.',
      () async {
        final [nobody, behind] = await freePorts(2);
        final ways = await phoneGiving(
          studioPc(nobody, endpointId: testServerId),
          anywhere: StandInAnywhere(
            behind: behind,
            answering: Completer<void>().future,
          ),
          answersWithin: const Duration(hours: 1),
          anywhereWithin: const Duration(milliseconds: 100),
        );

        await ways.begin();

        expect((ways.server.found, ways.answers.value), (false, false));
      },
    );

    test(
      'and another machine answering there with a key of its own, '
      'when the phone looks for its PC, giving an answer an hour, '
      'then it says that the PC isn\'t there once that machine answered.',
      () async {
        final other = await fakeRuddr(0, secure: testPcSecurity());
        final [nobody] = await freePorts(1);
        final ways = await phoneGiving(
          studioPc(nobody, endpointId: testServerId, key: otherPcKey),
          anywhere: StandInAnywhere(behind: other.port),
          answersWithin: const Duration(hours: 1),
        );

        await ways.begin();

        expect((ways.server.found, ways.answers.value), (false, false));
      },
    );

    test('and the PC taking its connection there and not answering yet, '
        'when the phone comes home, and finds the PC on its Wi-Fi, '
        'then its connection through Anywhere closes.', () async {
      final behind = await _SilentPc.start();
      final [port] = await freePorts(1);
      final ways = await phoneGiving(
        studioPc(port, endpointId: testServerId),
        anywhere: StandInAnywhere(behind: behind.port),
        answersWithin: const Duration(hours: 1),
      );
      final moves = StreamController<PhoneMove>(sync: true);
      addTearDown(moves.close);
      ways.hear(moves.stream, Reach());
      final look = ways.begin();
      await behind.taken.timeout(_soon);

      await fakeRuddr(port, secure: testPcSecurity());
      moves.add(PhoneMove.network);
      await look.timeout(_soon);
      final closed = await behind.closes(within: _soon);

      expect((ways.server.address.host, closed), ('127.0.0.1', true));
    });
  });

  group('Given a phone that keeps no PC yet,', () {
    test('and a PC so busy that its answer takes 6 s, '
        'when the phone pairs by the QR you scan there, '
        'then it claims its pairing at that PC.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: await _answersAfter(const Duration(seconds: 6)),
      );
      final ways = await phoneOf(null);

      final paired = await ways.pairingWith(
        studioPc(pc.port),
        (address) async => 'claimed at $address',
      );

      expect(paired.claimed, 'claimed at https://127.0.0.1:${pc.port}/');
    });

    test('and a PC so busy that its answer takes 6 s, '
        'when the phone reads the key at the address you type, '
        'then it\'s that PC\'s.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: await _answersAfter(const Duration(seconds: 6)),
      );
      final ways = await phoneOf(null);

      final key = await ways.keyAt('127.0.0.1', pc.port);

      expect(key, testPcKey);
    });

    test('and a PC away from its Wi-Fi, so busy that its answer takes 6 s, '
        'when the phone pairs by the QR you scan, whose ticket lets it through Anywhere, '
        'then it claims its pairing through Anywhere.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: await _answersAfter(const Duration(seconds: 6)),
      );
      final [nobody] = await freePorts(1);
      final ways = await phoneOf(
        null,
        anywhere: StandInAnywhere(behind: pc.port),
      );

      final paired = await ways.pairingWith(
        studioPc(nobody, endpointId: testServerId),
        (address) async => 'claimed at $address',
        ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
      );

      expect(paired.claimed, 'claimed at ${PhoneWays.anywhere}');
    });

    test('and a PC taking its connection and never answering, '
        'when the phone pairs by the QR you scan there, and the time for its answer is over, '
        'then no way in answers.', () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        takes: () => _never,
      );
      final ways = await phoneGiving(
        null,
        answersWithin: const Duration(milliseconds: 100),
      );

      final failure = await _failureOf(
        ways.pairingWith(studioPc(pc.port), (_) async {}),
      );

      expect(failure, isA<NoWayIn>());
    });

    test('and a PC taking its connection and never answering, '
        'when the phone reads the key at the address you type, and the time for its answer is over, '
        'then it reads none, and its connection closes.', () async {
      final pc = await _SilentPc.start();
      final ways = await phoneGiving(
        null,
        answersWithin: const Duration(milliseconds: 100),
      );

      final key = await ways.keyAt('127.0.0.1', pc.port);
      final closed = await pc.closes(within: _soon);

      expect((key, closed), (null, true));
    });

    test('and a PC that\'s off, nobody taking its connection, '
        'when the phone pairs by the QR you scan there, giving an answer an hour, '
        'then no way in answers, with no wait for an answer.', () async {
      final ways = await phoneGiving(
        null,
        within: const Duration(milliseconds: 100),
        answersWithin: const Duration(hours: 1),
      );

      final failure = await _failureOf(
        ways.pairingWith(studioPc(await _portNobodyTakes()), (_) async {}),
      );

      expect(failure, isA<NoWayIn>());
    });

    test('and a PC that\'s off, nobody taking its connection, '
        'when the phone reads the key at the address you type, giving an answer an hour, '
        'then it reads none, with no wait for an answer.', () async {
      final ways = await phoneGiving(
        null,
        within: const Duration(milliseconds: 100),
        answersWithin: const Duration(hours: 1),
      );

      final key = await ways.keyAt('127.0.0.1', await _portNobodyTakes());

      expect(key, isNull);
    });
  });
}

/// What [pairing] failed with; null when it didn't.
Future<Object?> _failureOf(Future<void> pairing) =>
    pairing.then<Object?>((_) => null, onError: (Object failure) => failure);

/// The answer of a PC that never gives one, held here: a connection nothing
/// holds is closed as the memory it stood in is swept.
final Future<bool> _never = Completer<bool>().future;

/// How long a test waits for what's about to come.
const _soon = Duration(seconds: 30);

/// What a busy PC's answer waits for: an ask begun as it was asked, which waits
/// [after], giving up on a server that never answers.
Future<Future<bool> Function()> _answersAfter(Duration after) async {
  final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(silent.close);
  final address = Uri.parse('http://127.0.0.1:${silent.port}/');
  return () => answersAsRuddr(address, within: after).then((_) => true);
}

/// A PC at 127.0.0.1 that takes each connection and says nothing on it.
final class _SilentPc {
  _SilentPc._(this._server) {
    _server.listen((connection) {
      if (!_taken.isCompleted) _taken.complete();
      connection.listen((_) {}, onDone: _closes, onError: (_) => _closes());
    });
  }

  static Future<_SilentPc> start() async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    return _SilentPc._(server);
  }

  final ServerSocket _server;
  final _taken = Completer<void>();
  final _closed = Completer<void>();

  int get port => _server.port;

  /// Done once it took a connection.
  Future<void> get taken => _taken.future;

  void _closes() {
    if (!_closed.isCompleted) _closed.complete();
  }

  /// Whether the phone closes one [within] that long.
  Future<bool> closes({required Duration within}) =>
      _closed.future.then((_) => true).timeout(within, onTimeout: () => false);
}

/// A port of 127.0.0.1 where a connection is neither taken nor refused, as at a
/// PC that's off: its queue is full, and nobody takes from it.
Future<int> _portNobodyTakes() async {
  final full = await ServerSocket.bind(
    InternetAddress.loopbackIPv4,
    0,
    backlog: 1,
  );
  addTearDown(full.close);
  final waiting = <ConnectionTask<Socket>>[];
  addTearDown(() {
    for (final one in waiting) {
      one.cancel();
      one.socket.then((it) => it.destroy()).ignore();
    }
  });
  var taken = true;
  while (taken) {
    final one = await Socket.startConnect('127.0.0.1', full.port);
    waiting.add(one);
    taken = await one.socket
        .then((_) => true)
        .timeout(const Duration(milliseconds: 200), onTimeout: () => false);
  }
  return full.port;
}
