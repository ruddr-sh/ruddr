import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/awake.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'machine_test.dart' show reading;
import 'server_backend_test.dart' show backendOver;

// What keeps the computer awake, over the wire (S892; machine.md, *Awake while
// your agents work*).

void main() {
  group("Given the machine's stream,", () {
    late FakeApi api;
    late Heard<Machine> machines;

    setUp(() {
      api = FakeApi();
      machines = Heard(backendOver(api).watchMachine());
    });

    test('when three agents are at work, one waits for you and one resumes, '
        'then the machine has them, its pick and its hold, as told.', () async {
      final since = DateTime.utc(2026, 12, 28, 8);
      final resumes = DateTime.utc(2026, 12, 29, 3);

      await api.tellMachine(
        reading(
          wire.Machine(
            awake: wire.MachineAwake(
              pick: wire.AwakePick.always,
              wanted: true,
              held: false,
              onBattery: true,
              working: 3,
              waiting: 1,
              resuming: 1,
              resumesAt: resumes,
              awakeSince: since,
            ),
          ),
        ),
      );

      expect(
        machines.said.single.awake,
        MachineAwake(
          pick: AwakePick.always,
          held: false,
          onBattery: true,
          working: 3,
          waiting: 1,
          resuming: 1,
          resumesAt: resumes,
          awakeSince: since,
        ),
      );
    });

    test("when a later server's pick comes, "
        'then it reads as where the pick starts.', () async {
      await api.tellMachine(
        reading(
          wire.Machine(
            awake: wire.MachineAwake(
              pick: wire.AwakePick.unknown,
              wanted: true,
              held: true,
              onBattery: false,
              working: 1,
              waiting: 0,
              resuming: 0,
              awakeSince: DateTime.utc(2026, 12, 28, 8),
            ),
          ),
        ),
      );

      expect(machines.said.single.awake?.pick, AwakePick.working);
    });

    test('when a server from before it tells its machine, '
        'then it has none of it.', () async {
      await api.tellMachine(reading(wire.Machine()));

      expect(machines.said.single.awake, isNull);
    });
  });

  test('Given the machine, '
      'when you pick Never, '
      'then the server is asked for it.', () async {
    final api = FakeApi();

    await backendOver(api).setAwakePick(AwakePick.never);

    expect(api.calls, [
      ['setAwakePick', wire.AwakePick.never],
    ]);
  });

  test("Given a server that can't keep a pick, "
      'when you pick Never, '
      "then it fails as the server's refusal, in its words.", () async {
    final api = FakeApi()
      ..awakePickFailure = wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: "the settings file can't be written",
      );

    final failure = await backendOver(api)
        .setAwakePick(AwakePick.never)
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(switch (failure) {
      Refused(:final reason) => reason,
      _ => failure,
    }, "The settings file can't be written.");
  });

  group('Given an app that holds its computer awake, and says so,', () {
    late FakeApi api;
    late StreamController<AwakeHeld> says;
    late StreamSubscription<void> hold;

    setUp(() async {
      api = FakeApi();
      says = StreamController();
      hold = backendOver(api).awakeHeld(says.stream).listen((_) {});
      addTearDown(hold.cancel);
      says.add((held: true, onBattery: false));
      await pumpEventQueue();
    });

    test('when it is unplugged, '
        'then the server has each, in order.', () async {
      says.add((held: false, onBattery: true));
      await pumpEventQueue();

      expect(api.awakeHolds.single.said, [(true, false), (false, true)]);
    });

    test('when the connection drops, '
        'then the server hears the last again, at once.', () async {
      final opened = api.awakeOpened;
      await api.awakeHolds.single.drop();
      await opened;
      await pumpEventQueue();

      expect(api.awakeHolds, hasLength(2));
      expect(api.awakeHolds.last.said, [(true, false)]);
    });

    test('when the app ends, '
        'then the server hears it no more.', () async {
      await hold.cancel();
      await pumpEventQueue();

      expect(api.awakeHolds.single.open, isFalse);
    });
  });

  test('Given a computer that goes to sleep, '
      'when it wakes, '
      'then the server heard both.', () async {
    final api = FakeApi();
    final backend = backendOver(api);

    await backend.goesToSleep();
    await backend.wokeUp();

    expect(api.calls, [
      ['goesToSleep'],
      ['wokeUp'],
    ]);
  });
}
