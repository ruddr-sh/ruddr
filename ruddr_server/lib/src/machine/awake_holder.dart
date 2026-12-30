import 'dart:async';
import 'dart:io';

import '../tells_in_order.dart';
import 'libc.dart' show macOnBattery;

/// What keeps this computer awake as its system has it (S892; machine.md, *Who
/// holds it*): off the sleep that comes from nobody using it, and no other,
/// and never on its battery.
abstract interface class AwakeHolder {
  /// Holds from now on, or lets go.
  void want(bool wanted);

  /// Whether something holds the computer now: false only once it's sure that
  /// nothing does.
  bool get held;

  /// Whether it runs on its battery; false while nobody said.
  bool get onBattery;

  /// Told as [held] or [onBattery] changes.
  Stream<void> get changes;

  /// Lets go, for good.
  Future<void> close();
}

/// A server that holds no computer, as a development run's beside the
/// installed one.
final class NoHolder implements AwakeHolder {
  const NoHolder();

  @override
  void want(bool wanted) {}

  @override
  bool get held => false;

  @override
  bool get onBattery => false;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<void> close() async {}
}

/// A Mac, held by its own `caffeinate -i` (S892), which keeps off the sleep of
/// a Mac nobody uses and no other: the Sleep you pick, the lid and a low
/// battery put it to sleep at once. Its `-s` would refuse the Sleep you pick
/// too. It ends with the server, killed too, as it watches it (`-w`). On its
/// battery the server lets go, which it looks at each [looksEvery].
final class MacHolder implements AwakeHolder {
  MacHolder({
    this.caffeinate = '/usr/bin/caffeinate',
    bool Function()? battery,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _battery = battery ?? macOnBattery,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {}) {
    _onBattery = _battery();
    _looksNext();
  }

  final String caffeinate;
  final bool Function() _battery;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// How often it looks whether the Mac runs on its battery, and starts a hold
  /// again that ended by itself.
  static const looksEvery = Duration(seconds: 15);

  final _changes = TellsInOrder<void>();
  var _wanted = false;
  late bool _onBattery;
  Timer? _next;
  Process? _holds;
  var _starting = false;
  var _closed = false;

  /// Whether the last start of it failed, logged once.
  var _fails = false;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  bool get held => _wanted && !_onBattery && (_holds != null || _starting);

  @override
  bool get onBattery => _onBattery;

  @override
  void want(bool wanted) {
    _wanted = wanted;
    _follow();
  }

  void _looksNext() => _next = _timer(looksEvery, () {
    final battery = _battery();
    final changed = battery != _onBattery;
    _onBattery = battery;
    _follow();
    if (changed) _tell();
    _looksNext();
  });

  /// Holds, or lets go, as it's wanted now.
  void _follow() {
    if (_closed) return;
    if (!_wanted || _onBattery) {
      _holds?.kill();
      _holds = null;
    } else if (_holds == null && !_starting) {
      unawaited(_hold());
    }
  }

  Future<void> _hold() async {
    _starting = true;
    try {
      final process = await Process.start(caffeinate, ['-i', '-w', '$pid']);
      _starting = false;
      _fails = false;
      unawaited(process.stdout.drain<void>());
      unawaited(process.stderr.drain<void>());
      if (_closed) {
        process.kill();
        return;
      }
      _holds = process;
      unawaited(
        process.exitCode.then((exit) {
          if (!identical(_holds, process)) return;
          _holds = null;
          _log('caffeinate ended by itself with exit $exit');
          _tell();
        }),
      );
      _follow();
    } on ProcessException catch (error) {
      _starting = false;
      if (!_fails) _log('the Mac isn\'t held awake: ${error.message}');
      _fails = true;
      _tell();
    }
  }

  void _tell() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<void> close() async {
    _closed = true;
    _next?.cancel();
    _holds?.kill();
    _holds = null;
    await _changes.close();
  }
}
