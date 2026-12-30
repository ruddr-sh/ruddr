import 'package:flutter/foundation.dart';
import 'package:ruddr_flutter/src/shell/stays_awake.dart';

/// The computer the app runs on, on its adapter unless [onBattery], as its
/// system holds it awake for a test.
class FakeComputer implements ComputerAwake {
  FakeComputer({bool onBattery = false}) : onBattery = ValueNotifier(onBattery);

  @override
  final ValueNotifier<bool> onBattery;

  /// Whether it's held awake now.
  bool held = false;

  /// Whether its system takes a hold.
  bool takes = true;

  @override
  Future<bool> hold({required bool holds}) async => held = holds && takes;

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

  /// You put it to sleep, which ends each hold: once the app let it.
  Future<void> sleep() async {
    held = false;
    await _sleeps?.call();
  }

  /// It's awake again, [onBattery] where it was unplugged asleep.
  void wake({bool onBattery = false}) {
    this.onBattery.value = onBattery;
    _wakes?.call();
  }
}
