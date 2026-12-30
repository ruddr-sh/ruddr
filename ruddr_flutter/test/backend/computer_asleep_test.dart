import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_ways.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/asleep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/phone/push.dart' show keepAsleep;

import '../support/fake_api.dart';
import '../support/keychains.dart';
import '../support/local_servers.dart';
import '../support/pc_tls.dart';
import 'server_backend_test.dart' show backendOver;

// The phone hears its computer's own word that it goes to sleep (S892; A669;
// loading.md, *Your computer asleep*): in the machine's stream while Ruddr is
// open, and by a push the phone keeps while it's in the pocket. It says why
// the server is lost, until the server is heard again.

/// The evening Studio-PC says that it goes to sleep, 22:35, and the next
/// morning, when it wakes.
final _slept = DateTime.utc(2026, 11, 6, 22, 35);
final _woke = DateTime.utc(2026, 11, 7, 6, 50);

/// Studio-PC, as the phone keeps it.
const _studio = PairedPc(
  addresses: ['192.168.1.23'],
  port: 8744,
  key: 'studio-key',
  name: 'Studio-PC',
  endpointId: 'studio',
);

/// A phone paired with Studio-PC, whose Ruddr runs on a server of its own.
/// What it keeps, [keep], outlives it.
final class _Phone {
  _Phone(this.keep);

  final TokenKeep keep;
  final api = FakeApi();
  late final ServerBackend backend = backendOver(api);

  /// Opens Ruddr on the phone, which watches the machine from then on, with its
  /// [ways] to its computer when it pairs anew.
  Future<void> opens({PhoneWays? ways}) async {
    unawaited(
      backend.startPairing(
        keep: keep,
        platform: TargetPlatform.android,
        phone: true,
        ways: ways,
        asleepBehind: AsleepBehind.heard(),
      ),
    );
    await pumpEventQueue();
    final machine = backend.watchMachine().listen((_) {});
    addTearDown(machine.cancel);
    addTearDown(backend.end);
    await pumpEventQueue();
  }

  /// The machine's stream brings [event].
  Future<void> hears(wire.MachineEvent event) async {
    api.machines.last.add(event);
    await pumpEventQueue();
  }

  /// It brings a reading of a computer awake since [since].
  Future<void> reads({required DateTime since}) => hears(
    wire.MachineEvent(
      kind: wire.MachineEventKind.reading,
      machine: wire.Machine(
        awake: wire.MachineAwake(
          pick: wire.AwakePick.working,
          wanted: false,
          held: false,
          onBattery: false,
          working: 0,
          waiting: 0,
          resuming: 0,
          awakeSince: since,
        ),
      ),
    ),
  );

  /// The system ends Ruddr.
  Future<void> ends() => backend.end();

  /// Since when its computer sleeps, as it says why the server is lost; null
  /// where it says that it can't reach it.
  DateTime? get asleepSince => backend.reach.value.asleep?.since.toUtc();
}

/// What a phone paired with Studio-PC keeps in its keychain, [on] an iPhone's
/// when given.
Future<TokenKeep> _pairedWithStudio({IPhoneKeychain? on}) async {
  FlutterSecureStorage.setMockInitialValues({});
  final keep = KeychainTokens(on);
  await keep.writePaired('token-1', _studio);
  return keep;
}

/// The word a push brings that [pc] went to sleep at [at].
ComputerAsleep _pushed(
  DateTime at, {
  String pc = 'studio',
  String name = 'Studio-PC',
}) => ComputerAsleep.ofPush({
  'type': 'asleep',
  'at': '${at.millisecondsSinceEpoch}',
  'name': name,
  'pc': pc,
})!;

void main() {
  setUp(reachLoopback);

  group('Given Ruddr open on a phone paired with Studio-PC, which is awake,', () {
    late _Phone phone;

    setUp(() async {
      phone = _Phone(await _pairedWithStudio());
      await phone.opens();
      await phone.reads(since: DateTime.utc(2026, 11, 5, 19));
    });

    test('when Studio-PC says at 22:35 that it goes to sleep, and is lost, '
        'then it sleeps since 22:35 (A669).', () async {
      await phone.hears(
        wire.MachineEvent(
          kind: wire.MachineEventKind.sleeping,
          sleepsAt: _slept,
        ),
      );
      phone.backend.reach.offline();

      expect(phone.asleepSince, _slept);
    });

    test('when its server is lost with no word, '
        "then the phone can't say that it sleeps (A669).", () {
      phone.backend.reach.offline();

      expect(
        (lost: phone.backend.reach.value.lost, asleep: phone.asleepSince),
        (lost: true, asleep: null),
      );
    });

    test(
      'when a push brings the word that it sleeps, its server lost before, '
      'then it sleeps since 22:35, by the name the push gives it (A669).',
      () async {
        phone.backend.reach.offline();

        await keepAsleep(_pushed(_slept), keep: phone.keep);
        await pumpEventQueue();

        expect(
          (
            since: phone.asleepSince,
            name: phone.backend.reach.value.asleep?.name,
          ),
          (since: _slept, name: 'Studio-PC'),
        );
      },
    );

    test(
      'when it says that it goes to sleep, wakes at 06:50, and the phone then loses its network, '
      "then the phone can't say that it sleeps (A669).",
      () async {
        await phone.hears(
          wire.MachineEvent(
            kind: wire.MachineEventKind.sleeping,
            sleepsAt: _slept,
          ),
        );
        phone.backend.reach.offline();
        await phone.reads(since: _woke);

        phone.backend.reach.offline();

        expect(
          (lost: phone.backend.reach.value.lost, asleep: phone.asleepSince),
          (lost: true, asleep: null),
        );
      },
    );

    test(
      'when it is read awake since 06:50, the push of its last sleep comes late, and the phone then loses its network, '
      "then the phone can't say that it sleeps (A669).",
      () async {
        await phone.reads(since: _woke);
        await keepAsleep(_pushed(_slept), keep: phone.keep);
        await pumpEventQueue();

        phone.backend.reach.offline();

        expect(
          (lost: phone.backend.reach.value.lost, asleep: phone.asleepSince),
          (lost: true, asleep: null),
        );
      },
    );

    test(
      "when a push brings Office-PC's word, a computer the phone was paired with before, "
      'then the phone keeps none (A669).',
      () async {
        await keepAsleep(
          _pushed(_slept, pc: 'office', name: 'Office-PC'),
          keep: phone.keep,
        );
        final kept = await phone.keep.asleepWord();

        expect(kept, isNull);
      },
    );
  });

  group("Given a phone paired with Studio-PC, whose system ended Ruddr,", () {
    late TokenKeep keep;

    setUp(() async => keep = await _pairedWithStudio());

    test(
      'when a push brings the word that it sleeps, and Ruddr opens with no server, '
      'then it sleeps since 22:35 (A669).',
      () async {
        await keepAsleep(_pushed(_slept), keep: keep);

        final phone = _Phone(keep);
        await phone.opens();
        phone.backend.reach.offline();

        expect(phone.asleepSince, _slept);
      },
    );

    test(
      'when it had heard the word in its stream before it ended, and opens with no server, '
      'then it sleeps since 22:35 (A669).',
      () async {
        final before = _Phone(keep);
        await before.opens();
        await before.hears(
          wire.MachineEvent(
            kind: wire.MachineEventKind.sleeping,
            sleepsAt: _slept,
          ),
        );
        await before.ends();

        final phone = _Phone(keep);
        await phone.opens();
        phone.backend.reach.offline();

        expect(phone.asleepSince, _slept);
      },
    );

    test(
      'when it had read Studio-PC awake since 06:50 before it ended, the push of its last sleep comes late, and Ruddr opens with no server, '
      "then the phone can't say that it sleeps (A669).",
      () async {
        final before = _Phone(keep);
        await before.opens();
        await before.reads(since: _woke);
        await before.ends();
        await keepAsleep(_pushed(_slept), keep: keep);

        final phone = _Phone(keep);
        await phone.opens();
        phone.backend.reach.offline();

        expect(
          (lost: phone.backend.reach.value.lost, asleep: phone.asleepSince),
          (lost: true, asleep: null),
        );
      },
    );

    test(
      'when it had read Studio-PC awake since 06:50 before it ended, a push brings the word that it sleeps since 23:10, that of its last sleep comes after it, and Ruddr opens with no server, '
      'then it sleeps since 23:10 (A669).',
      () async {
        final again = DateTime.utc(2026, 11, 7, 23, 10);
        final before = _Phone(keep);
        await before.opens();
        await before.reads(since: _woke);
        await before.ends();
        await keepAsleep(_pushed(again), keep: keep);
        await keepAsleep(_pushed(_slept), keep: keep);

        final phone = _Phone(keep);
        await phone.opens();
        phone.backend.reach.offline();

        expect(phone.asleepSince, again);
      },
    );

    test(
      'when it had heard the word and then read Studio-PC awake before it ended, it is paired with it anew, and Ruddr opens with no server, '
      "then the phone can't say that it sleeps (A669).",
      () async {
        final before = _Phone(keep);
        await before.opens();
        await before.hears(
          wire.MachineEvent(
            kind: wire.MachineEventKind.sleeping,
            sleepsAt: _slept,
          ),
        );
        await before.reads(since: _woke);
        await before.ends();
        await keep.writePaired('token-2', _studio);

        final phone = _Phone(keep);
        await phone.opens();
        phone.backend.reach.offline();

        expect(
          (lost: phone.backend.reach.value.lost, asleep: phone.asleepSince),
          (lost: true, asleep: null),
        );
      },
    );
  });

  test('Given Ruddr open on an iPhone that read Studio-PC awake, '
      'when the iPhone is locked, a push brings the word that Studio-PC sleeps, and the iPhone is unlocked with no server, '
      'then Studio-PC sleeps since 22:35 (A669).', () async {
    final keychain = IPhoneKeychain();
    final phone = _Phone(await _pairedWithStudio(on: keychain));
    await phone.opens();
    await phone.reads(since: DateTime.utc(2026, 11, 5, 19));

    keychain.locked = true;
    await keepAsleep(_pushed(_slept), keep: phone.keep);
    await pumpEventQueue();
    keychain.locked = false;
    phone.backend.reach.offline();

    expect(phone.asleepSince, _slept);
  });

  test('Given a phone that read Studio-PC awake since 06:50 on 7 November, '
      'when it pairs anew with Office-PC, whose clock is behind, and which says that it goes to sleep at 22:35 on 6 November, '
      'then it sleeps since 22:35 (A669).', () async {
    final keep = await _pairedWithStudio();
    final phone = _Phone(keep);
    await phone.opens(ways: await PhoneWays.start(keep: keep, built: null));
    await phone.reads(since: _woke);

    final office = (await fakeRuddr(0, secure: testPcSecurity())).port;
    phone.api.claimAnswers.add(
      wire.PairingToken(token: 'token-2', endpointId: 'office'),
    );
    await phone.backend.pairOnWiFi(
      PairingQr(
        addresses: const ['127.0.0.1'],
        port: office,
        code: 'C2',
        key: testPcKey,
        name: 'Office-PC',
      ),
    );
    await keepAsleep(
      _pushed(_slept, pc: 'office', name: 'Office-PC'),
      keep: keep,
    );
    await pumpEventQueue();
    phone.backend.reach.offline();

    expect(phone.asleepSince, _slept);
  });
}
