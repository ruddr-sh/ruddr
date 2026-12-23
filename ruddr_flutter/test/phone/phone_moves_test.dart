import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/phone_moves.dart';

// What tells the phone's ways in that the phone may be nearer its PC (A435):
// its network changing, as its runner tells it, and the app coming to the
// front.

/// The runner's side of its channel: what it tells, and whether the app
/// listens to it.
final class Runner extends MockStreamHandler {
  MockStreamHandlerEventSink? _tells;

  bool get heard => _tells != null;

  void networkChanges() => _tells!.success(null);

  @override
  void onListen(Object? arguments, MockStreamHandlerEventSink events) =>
      _tells = events;

  @override
  void onCancel(Object? arguments) => _tells = null;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  group("Given the phone's moves listened to, the app in front,", () {
    late Runner runner;
    late int moves;
    late StreamSubscription<void> listening;

    setUp(() async {
      runner = Runner();
      binding.defaultBinaryMessenger.setMockStreamHandler(
        networkChannel,
        runner,
      );
      addTearDown(
        () => binding.defaultBinaryMessenger.setMockStreamHandler(
          networkChannel,
          null,
        ),
      );
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      moves = 0;
      listening = phoneMoves().listen((_) => moves++);
      addTearDown(listening.cancel);
      await pumpEventQueue();
    });

    test('when nothing happens, '
        'then it tells nothing.', () {
      expect(moves, 0);
    });

    test("when the phone's network changes, "
        'then it tells it.', () async {
      runner.networkChanges();
      await pumpEventQueue();

      expect(moves, 1);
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

      expect(moves, 1);
    });

    test('when it is listened to no more, '
        "then the runner hears its network's changes for no one.", () async {
      await listening.cancel();
      await pumpEventQueue();

      expect(runner.heard, isFalse);
    });
  });
}
