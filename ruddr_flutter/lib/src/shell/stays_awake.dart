import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/awake.dart';
import 'machine_state.dart' show machineProvider;
import 'out_of_reach.dart';

// The computer stays awake while your agents work (A667; machine.md, *Awake
// while your agents work*). On Windows the app holds it, its window open or
// closed, since the server is inside WSL; on a Mac and on Linux the server
// does. The server says when it should be ([MachineAwake.wanted]).

/// The computer the app runs on, as its system holds it awake: Windows'
/// ([WindowsAwake]), or a test's.
abstract interface class ComputerAwake {
  /// Whether it runs on its battery, as it changes. Not where the system
  /// doesn't say, as on a computer with none.
  ValueListenable<bool> get onBattery;

  /// Has the system hold it awake, anew where it did, as Windows ends each
  /// hold once the computer slept; or, not [holds], lets it go. Whether it's
  /// held then.
  Future<bool> hold({required bool holds});

  /// Hears it go to sleep, which waits for [sleeps] as long as the system lets
  /// it, and wake again, [wakes]; or, with null for both, hears it no more.
  void hear({
    required Future<void> Function()? sleeps,
    required VoidCallback? wakes,
  });
}

/// Windows, asked by the runner (`windows/runner/stay_awake.cpp`) over
/// `ruddr/awake`. It holds off the sleep that comes from nobody using the
/// computer, and no other: the screen turns off and locks as you've set, and
/// closing the lid, Sleep or a low battery puts it to sleep at once.
/// `powercfg /requests` lists it, with its reason.
class WindowsAwake implements ComputerAwake {
  WindowsAwake._() {
    _channel.setMethodCallHandler(_heard);
  }

  static const _channel = MethodChannel('ruddr/awake');

  static Future<WindowsAwake> start() async {
    final awake = WindowsAwake._();
    awake._onBattery.value =
        await _channel.invokeMethod<bool>('onBattery') ?? false;
    return awake;
  }

  final _onBattery = ValueNotifier(false);

  @override
  ValueListenable<bool> get onBattery => _onBattery;

  Future<void> Function()? _sleeps;
  VoidCallback? _wakes;

  @override
  void hear({
    required Future<void> Function()? sleeps,
    required VoidCallback? wakes,
  }) {
    _sleeps = sleeps;
    _wakes = wakes;
  }

  @override
  Future<bool> hold({required bool holds}) async =>
      await _channel.invokeMethod<bool>('hold', holds) ?? false;

  Future<void> _heard(MethodCall call) async {
    switch (call.method) {
      case 'onBattery':
        _onBattery.value = call.arguments as bool;
      // The runner has Windows wait for the answer.
      case 'sleeps':
        await _sleeps?.call();
      // Where it runs now is known first: it may have been unplugged asleep.
      case 'wakes':
        _onBattery.value = call.arguments as bool;
        _wakes?.call();
    }
  }
}

/// The computer, which `main` sets where the app is who holds it awake: on
/// Windows, for the server of this computer. None anywhere else.
final computerAwakeProvider = Provider<ComputerAwake?>((ref) => null);

/// How long the server may be out of reach before the app lets the computer
/// sleep: what it said last may have ended since.
const letsGoAfter = Duration(minutes: 5);

/// Holds the computer awake as the server says it should be, on its adapter
/// alone, and tells the server so, as the app's root listens to it. Nothing of
/// it with a server that tells no [MachineAwake].
final staysAwakeProvider = Provider<void>((ref) {
  final computer = ref.watch(computerAwakeProvider);
  if (computer == null) return;
  final told = ref.watch(
    machineProvider.select((machine) => machine.value?.awake != null),
  );
  if (!told) return;
  final holds = _Holds(ref, computer, ref.watch(backendProvider));
  ref.onDispose(holds.end);
});

/// The app's hold on [_computer], from the server's first word of it on.
class _Holds {
  _Holds(this._ref, this._computer, this._backend) {
    _ref
      ..listen(
        machineProvider.select(
          (machine) => machine.value?.awake?.wanted ?? false,
        ),
        (_, wanted) {
          _wanted = wanted;
          _settle();
        },
        fireImmediately: true,
      )
      ..listen(
        serverReachProvider,
        (_, _) => _reached(),
        fireImmediately: true,
      );
    _computer.onBattery.addListener(_settle);
    _computer.hear(sleeps: _sleeps, wakes: _wakes);
    // It opens again by itself after a drop.
    _heard = _backend
        .awakeHeld(_says.stream)
        .listen((_) {}, onError: (Object _) {});
  }

  final Ref _ref;
  final ComputerAwake _computer;
  final Backend _backend;

  final _says = StreamController<AwakeHeld>();
  late final StreamSubscription<void> _heard;
  AwakeHeld? _said;

  var _wanted = false;

  /// Until the server has been out of reach for [letsGoAfter]; and whether it
  /// has.
  Timer? _letsGo;
  var _lost = false;

  var _ended = false;

  /// What's asked of the computer, each once the one before it answered.
  Future<void> _turn = Future.value();

  void _settle() => _turn = _turn.then((_) async {
    final onBattery = _computer.onBattery.value;
    final holds = _wanted && !_lost && !_ended && !onBattery;
    final bool held;
    try {
      held = await _computer.hold(holds: holds);
    } catch (error, stack) {
      return _report(error, stack);
    }
    final says = (held: held, onBattery: onBattery);
    if (_ended || says == _said) return;
    _says.add(_said = says);
  });

  void _reached() {
    if (!_ref.read(serverReachProvider).lost) {
      _letsGo?.cancel();
      _letsGo = null;
      if (_lost) {
        _lost = false;
        _settle();
      }
    } else if (!_lost && _letsGo == null) {
      _letsGo = Timer(letsGoAfter, () {
        _letsGo = null;
        _lost = true;
        _settle();
      });
    }
  }

  /// The word goes to your phones before the computer sleeps, which doesn't
  /// wait for one that can't go.
  Future<void> _sleeps() async {
    try {
      await _backend.goesToSleep();
    } catch (_) {
      // The phones say then that they can't reach it.
    }
  }

  /// Windows ended the hold as the computer slept.
  void _wakes() {
    _settle();
    unawaited(_backend.wokeUp().catchError((Object _) {}));
  }

  void end() {
    _ended = true;
    _letsGo?.cancel();
    _computer.onBattery.removeListener(_settle);
    _computer.hear(sleeps: null, wakes: null);
    _settle();
    unawaited(_heard.cancel());
    unawaited(_says.close());
  }

  static void _report(Object error, StackTrace stack) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while holding the computer awake'),
        ),
      );
}
