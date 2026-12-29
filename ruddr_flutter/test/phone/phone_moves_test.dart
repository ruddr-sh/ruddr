import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/phone_ways.dart' show PhoneMove;
import 'package:ruddr_flutter/src/phone/phone_moves.dart';

import '../support/network_runner.dart';

// What tells the phone's ways in that the phone may be nearer its PC (A435):
// its network changing, as its runner tells it, and the app coming to the
// front; and that it has no network at all (L673).

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  group("Given the phone's moves listened to, the app in front,", () {
    late Runner runner;
    late List<PhoneMove> moves;
    late StreamSubscription<PhoneMove> listening;

    setUp(() async {
      runner = Runner.stand(binding.defaultBinaryMessenger);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      moves = [];
      listening = phoneMoves().listen(moves.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();
    });

    test('when nothing happens, '
        'then it tells nothing.', () {
      expect(moves, isEmpty);
    });

    test("when the phone's network changes, "
        'then it tells it.', () async {
      runner.networkChanges();
      await pumpEventQueue();

      expect(moves, [PhoneMove.network]);
    });

    test('when the phone is left with no network, '
        'then it tells it has none.', () async {
      runner.networkGoes();
      await pumpEventQueue();

      expect(moves, [PhoneMove.offline]);
    });

    test('when the app goes behind and comes back to the front, '
        'then it tells it, once.', () async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      await pumpEventQueue();

      expect(moves, [PhoneMove.front]);
    });

    test('when it is listened to no more, '
        "then the runner hears its network's changes for no one.", () async {
      await listening.cancel();
      await pumpEventQueue();

      expect(runner.heard, isFalse);
    });
  });
}
