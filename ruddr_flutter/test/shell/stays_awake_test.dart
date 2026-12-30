import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/awake.dart';
import 'package:ruddr_flutter/src/shell/stays_awake.dart';

import '../support/app.dart';
import '../support/awake.dart';
import '../support/clock_icon.dart';
import '../support/fixtures.dart';

// The app holds Windows awake while your agents work, as the server says when
// (machine.md, *Awake while your agents work*; A667).

/// Three agents at work, so that the computer should be awake.
const atWork = MachineAwake(working: 3, held: false);

/// Nothing at work.
const atRest = MachineAwake(wanted: false, held: false);

void main() {
  late FakeBackend backend;
  late FakeComputer computer;

  setUp(() => backend = FakeBackend(chats: ChatState.atRest));

  /// Starts Ruddr on [computer], with a server that tells [awake].
  Future<void> start(
    WidgetTester tester, {
    required MachineAwake? awake,
    ClosingFrame? frame,
  }) async {
    backend.tellAwake(awake);
    await pumpApp(
      tester,
      backend: backend,
      frame: frame ?? ClosingFrame(),
      overrides: [
        computerAwakeProvider.overrideWithValue(computer),
        ...byTheClock(FakeClockIcon()),
      ],
    );
    await deliver(tester);
  }

  /// The server tells [awake].
  Future<void> tells(WidgetTester tester, MachineAwake awake) async {
    backend.tellAwake(awake);
    await deliver(tester);
  }

  group('Given Ruddr on a computer on its adapter,', () {
    setUp(() => computer = FakeComputer());

    testWidgets('when three agents are at work, '
        'then it is held awake, and the server knows.', (tester) async {
      await start(tester, awake: atWork);

      expect(computer.held, isTrue);
      expect(backend.awakeSaid.last, (held: true, onBattery: false));
    });

    testWidgets('when nothing is at work, '
        'then it is not held.', (tester) async {
      await start(tester, awake: atRest);

      expect(computer.held, isFalse);
      expect(backend.awakeSaid.last, (held: false, onBattery: false));
    });

    testWidgets('when the last agent ends its work, '
        'then it is let go.', (tester) async {
      await start(tester, awake: atWork);

      await tells(tester, atRest);

      expect(computer.held, isFalse);
      expect(backend.awakeSaid.last, (held: false, onBattery: false));
    });

    testWidgets('when three agents are at work and you pick Never, '
        'then it is let go.', (tester) async {
      await start(tester, awake: atWork);

      await backend.setAwakePick(AwakePick.never);
      await deliver(tester);

      expect(computer.held, isFalse);
    });

    testWidgets('when you close its window with three agents at work, '
        'then it is held still.', (tester) async {
      final frame = ClosingFrame();
      await start(tester, awake: atWork, frame: frame);

      frame.close();
      await deliver(tester);

      expect((frame.closed.value, computer.held), (true, true));
    });

    testWidgets('when it is unplugged and plugged in again, '
        'then it is let go, and held again.', (tester) async {
      await start(tester, awake: atWork);

      computer.onBattery.value = true;
      await deliver(tester);
      final unplugged = (held: computer.held, said: backend.awakeSaid.last);
      computer.onBattery.value = false;
      await deliver(tester);

      expect(unplugged, (held: false, said: (held: false, onBattery: true)));
      expect(computer.held, isTrue);
      expect(backend.awakeSaid.last, (held: true, onBattery: false));
    });

    testWidgets('when Windows refuses the hold, '
        "then the server knows that it isn't held.", (tester) async {
      computer.takes = false;

      await start(tester, awake: atWork);

      expect(backend.awakeSaid.last, (held: false, onBattery: false));
    });

    testWidgets('when its server is out of reach for under five minutes, '
        'then it is held still.', (tester) async {
      await start(tester, awake: atWork);

      backend.loseServer(after: Duration.zero);
      await tester.pump(letsGoAfter - const Duration(minutes: 1));

      expect(computer.held, isTrue);
    });

    testWidgets('when its server is out of reach for five minutes, '
        'then it is let go.', (tester) async {
      await start(tester, awake: atWork);

      backend.loseServer(after: Duration.zero);
      await tester.pump(letsGoAfter);
      await deliver(tester);

      expect(computer.held, isFalse);
    });

    testWidgets('when its server is back after five minutes, '
        'then it is held again.', (tester) async {
      await start(tester, awake: atWork);
      backend.loseServer(after: Duration.zero);
      await tester.pump(letsGoAfter);
      await deliver(tester);

      backend.reachServer();
      await deliver(tester);

      expect(computer.held, isTrue);
    });

    testWidgets('when you put it to sleep, '
        'then it sleeps once the server sent the word.', (tester) async {
      await start(tester, awake: atWork);
      final sent = Completer<void>();
      backend.sleepWordHeld = sent.future;

      var asleep = false;
      unawaited(computer.sleep().then((_) => asleep = true));
      await deliver(tester);
      final before = (told: backend.sleepsTold, asleep: asleep);
      sent.complete();
      await deliver(tester);

      expect(before, (told: 1, asleep: false));
      expect(asleep, isTrue);
    });

    testWidgets('when it wakes with three agents at work, '
        'then the server knows, and it is held again.', (tester) async {
      await start(tester, awake: atWork);
      await computer.sleep();
      await deliver(tester);

      computer.wake();
      await deliver(tester);

      expect(backend.wakesTold, 1);
      expect(computer.held, isTrue);
    });

    testWidgets('when it is unplugged asleep, and wakes with three at work, '
        "then it isn't held, and the server knows why.", (tester) async {
      await start(tester, awake: atWork);
      await computer.sleep();
      await deliver(tester);

      computer.wake(onBattery: true);
      await deliver(tester);

      expect(computer.held, isFalse);
      expect(backend.awakeSaid.last, (held: false, onBattery: true));
    });

    testWidgets('when Ruddr ends with three agents at work, '
        'then it is let go, and the server hears it no more.', (tester) async {
      await start(tester, awake: atWork);

      await tester.pumpWidget(const SizedBox());
      await deliver(tester);

      expect((computer.held, backend.awakeHolders), (false, 0));
    });

    testWidgets('when its server is one from before it, '
        'then nothing is held, and the server is told nothing.', (
      tester,
    ) async {
      await start(tester, awake: null);

      expect((computer.held, backend.awakeHolders), (false, 0));
    });
  });

  testWidgets('Given Ruddr on a computer on its battery, '
      'when three agents are at work, '
      'then nothing is held, and the server knows why.', (tester) async {
    computer = FakeComputer(onBattery: true);

    await start(tester, awake: atWork);

    expect(computer.held, isFalse);
    expect(backend.awakeSaid.last, (held: false, onBattery: true));
  });

  group('Given Windows on its battery,', () {
    late List<MethodCall> asked;
    late WindowsAwake windows;

    /// What the runner tells the app: [method], with [arguments]; once the app
    /// answered.
    Future<void> runnerSays(String method, [Object? arguments]) async {
      const codec = StandardMethodCodec();
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            'ruddr/awake',
            codec.encodeMethodCall(MethodCall(method, arguments)),
            (_) {},
          );
    }

    setUp(() async {
      asked = [];
      const channel = MethodChannel('ruddr/awake');
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call);
        return call.method == 'hold' ? call.arguments : true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      windows = await WindowsAwake.start();
    });

    test('when Ruddr starts, '
        'then it knows.', () {
      expect(windows.onBattery.value, isTrue);
    });

    test('when it is plugged in, '
        'then Ruddr knows.', () async {
      await runnerSays('onBattery', false);

      expect(windows.onBattery.value, isFalse);
    });

    test('when Ruddr holds it, '
        'then the runner takes the hold.', () async {
      asked.clear();

      final held = await windows.hold(holds: true);

      expect(held, isTrue);
      expect(asked.single.method, 'hold');
      expect(asked.single.arguments, isTrue);
    });

    test('when it goes to sleep, '
        'then the runner has its answer once the word went.', () async {
      final word = Completer<void>();
      windows.hear(sleeps: () => word.future, wakes: () {});
      var answered = false;

      final told = runnerSays('sleeps').then((_) => answered = true);
      await pumpEventQueue();
      final before = answered;
      word.complete();
      await told;

      expect((before: before, after: answered), (before: false, after: true));
    });

    test('when it is awake again, '
        'then Ruddr hears it.', () async {
      var woke = 0;
      windows.hear(sleeps: () async {}, wakes: () => woke++);

      await runnerSays('wakes', true);

      expect(woke, 1);
    });

    test('when it was plugged in asleep, and is awake again, '
        'then Ruddr knows as it hears it.', () async {
      bool? onBattery;
      windows.hear(
        sleeps: () async {},
        wakes: () => onBattery = windows.onBattery.value,
      );

      await runnerSays('wakes', false);

      expect(onBattery, isFalse);
    });
  });
}
