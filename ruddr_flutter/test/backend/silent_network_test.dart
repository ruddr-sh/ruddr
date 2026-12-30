import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';

import '../support/fake_api.dart' show wireModelOf;
import '../support/iroh.dart' show until;
import '../support/local_servers.dart';
import '../support/on_phone.dart';
import '../support/pc_tls.dart';
import '../support/phone_network.dart';

// A phone at home whose network takes all and answers nothing, or is slow
// (A597; loading.md, *Out of reach*), through the app's own clients, its
// https and its reach, in an isolate of its own, to a server on the loopback.

/// How long the phone may take to say that its PC is out of reach, a loaded
/// machine's delays included: well short of the 40 s Serverpod's own streams
/// wait.
final _saidWithin = Reach.lostAfter * 1.5;

void main() {
  setUp(reachLoopback);

  test(
    'Given a PC that takes the watch of a phone on its Wi-Fi and brings nothing on it, while it answers what the phone asks every 2 s, '
    'when the phone opens its watch, '
    'then it opens the watch again on another connection within seconds.',
    () async {
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        mute: {'machine.watch'},
      );

      final took = await withPhoneWays(
        pairedOnWiFi(pc.port),
        _opensAgain(every: const Duration(seconds: 2)),
      );

      expect(took, lessThan(_saidWithin));
    },
  );

  test(
    "Given a network that carries 12 KB a second, and a PC whose watch's first event takes longer to come down than a silence lasts, "
    'when a phone in front opens its watch there, '
    'then the watch hears its PC at its first opening.',
    () async {
      final network = PhoneNetwork()
        ..goesSlow(
          bytesPerSecond: 12 * 1024,
          later: const Duration(milliseconds: 300),
        );
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        tells: {
          'machine.watch': wire.MachineEvent(
            kind: wire.MachineEventKind.reading,
            machine: wire.Machine(name: _log(kilobytes: 160)),
          ),
        },
      );

      final opening = Stopwatch()..start();
      final phone = await StandingPhone.start(
        pairedOnWiFi(await network.to(pc.port)),
      );
      final took = opening.elapsed;
      final stands = await phone.stands();

      expect(
        (longer: took > Reach.lostAfter, openings: stands.openings),
        (longer: true, openings: 1),
      );
    },
  );

  test(
    'Given a phone in front on its Wi-Fi, and a picture of 10 MB going up at 256 KB a second, '
    'when nothing of its PC comes to the phone for 30 s, '
    'then its PC was out of reach, and the picture is there whole, having gone once.',
    () async {
      final network = PhoneNetwork()
        ..goesSlow(
          bytesPerSecond: 256 * 1024,
          later: const Duration(milliseconds: 100),
        );
      final pictures = PicturesUp();
      final pc = await fakeRuddr(
        0,
        secure: testPcSecurity(),
        readsEvery: const Duration(seconds: 5),
        pictures: pictures,
      );
      final phone = await StandingPhone.start(
        pairedOnWiFi(await network.to(pc.port)),
      );
      const whole = 10 * 1024 * 1024;
      final goesUp = phone.putsUp(bytes: whole);
      await until(
        () => pictures.got.isNotEmpty,
        what: 'the picture to be on its way',
      );

      await network.bringsNothing(const Duration(seconds: 30));
      final before = pictures.got.length;
      await goesUp;
      final stands = await phone.stands();

      expect(
        (
          onItsWay: before < whole,
          everLost: stands.everLost,
          there: pictures.got.length,
          froms: '${pictures.froms}',
        ),
        (onItsWay: true, everLost: true, there: whole, froms: '[0]'),
      );
    },
  );

  group(
    'Given a phone in front on its Wi-Fi, watching its PC, which tells its reading every 5 s,',
    () {
      late PhoneNetwork network;
      late StandingPhone phone;

      setUp(() async {
        network = PhoneNetwork();
        final pc = await fakeRuddr(
          0,
          secure: testPcSecurity(),
          readsEvery: const Duration(seconds: 5),
          calls: {'/agents/sendToChat': (_) => true},
          tells: {
            'chats.watchModels': wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.model,
              chatId: 1,
              model: wireModelOf(
                1,
                turn: wire.ChatTurn(
                  items: [
                    wire.ChatItem(
                      id: 'log',
                      kind: wire.ChatItemKind.assistantText,
                      at: DateTime.utc(2026, 12, 26, 9),
                      text: _log(kilobytes: 160),
                      running: false,
                      truncated: false,
                      queued: false,
                    ),
                  ],
                ),
              ),
            ),
          },
        );
        phone = await StandingPhone.start(
          pairedOnWiFi(await network.to(pc.port)),
        );
      });

      test('when its network answers nothing any more, '
          'then its PC is out of reach within seconds.', () async {
        final silence = Stopwatch()..start();
        network.goesSilent();
        await until(
          () async => (await phone.stands()).everLost,
          what: 'the phone to lose its PC',
        );
        final said = silence.elapsed;

        expect(said, lessThan(_saidWithin));
      });

      test(
        'when its network answers nothing until its PC is out of reach, and is back, '
        'then the phone hears its PC again within seconds.',
        () async {
          network.goesSilent();
          await until(
            () async => (await phone.stands()).everLost,
            what: 'the phone to lose its PC',
          );
          network.returns();
          final waiting = Stopwatch()..start();
          await phone.hearsAgain();
          final took = waiting.elapsed;

          expect(took, lessThan(const Duration(seconds: 10)));
        },
      );

      test(
        'when its network carries 12 KB a second, and a picture goes up for longer than a silence lasts, '
        'then the picture is sent, and the PC was never out of reach.',
        () async {
          network.goesSlow(
            bytesPerSecond: 12 * 1024,
            later: const Duration(milliseconds: 300),
          );
          final sent = await phone.sendsPicture(bytes: 120 * 1024);
          final stands = await phone.stands();

          expect(
            (
              taken: sent.taken,
              longer: sent.took > Reach.lostAfter,
              everLost: stands.everLost,
              openings: stands.openings,
            ),
            (taken: true, longer: true, everLost: false, openings: 1),
          );
        },
      );

      test(
        "when its network carries 12 KB a second, and a chat's model takes longer to come down than a silence lasts, "
        'then the model comes, and the PC was never out of reach.',
        () async {
          network.goesSlow(
            bytesPerSecond: 12 * 1024,
            later: const Duration(milliseconds: 300),
          );
          final opening = Stopwatch()..start();
          await phone.hearsModel();
          final took = opening.elapsed;
          final stands = await phone.stands();

          expect(
            (
              longer: took > Reach.lostAfter,
              everLost: stands.everLost,
              openings: stands.openings,
            ),
            (longer: true, everLost: false, openings: 1),
          );
        },
      );
    },
  );
}

/// How long the phone took to open its machine's watch again, asking its PC
/// something [every] so long meanwhile, all its https heard as the app hears
/// it.
Future<Duration> Function(PhoneWays ways, ClientApi api) _opensAgain({
  required Duration every,
}) => (ways, api) async {
  final reach = ServerBackend.reachOf(api)..inFront = true;
  ways.hear(const Stream.empty(), reach);
  final again = Completer<void>();
  var openings = 0;
  final opened = Stopwatch()..start();
  final asking = Timer.periodic(every, (_) => api.answers(every));
  final watch = reconnecting(() {
    if (++openings == 2) again.complete();
    return api.watchMachine();
  }, reach: reach).listen((_) {});
  await again.future.timeout(const Duration(seconds: 60));
  final took = opened.elapsed;
  asking.cancel();
  await watch.cancel();
  return took;
};

/// A log of [kilobytes], of characters no compression shortens by more than
/// a quarter.
String _log({required int kilobytes}) {
  final random = Random(1);
  return base64.encode([
    for (var byte = 0; byte < kilobytes * 1024 * 3 ~/ 4; byte++)
      random.nextInt(256),
  ]);
}
