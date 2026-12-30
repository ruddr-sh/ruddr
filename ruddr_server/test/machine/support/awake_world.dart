import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/awake.dart';
import 'package:ruddr_server/src/machine/awake_holder.dart';
import 'package:ruddr_server/src/sleeps.dart';
import 'package:ruddr_server/src/tells_in_order.dart';

/// What keeps a computer awake (S892), as the server has it from [start] on, on
/// a clock the test moves ([passes]): a holder that only notes what's wanted of
/// it, and agents whose work the test says ([says]). Mechanics only.
final class AwakeWorld {
  AwakeWorld(
    this._start, {
    AwakePick pick = AwakePick.working,
    Future<void> Function(DateTime at)? push,
  }) {
    _clock.run((_) {
      sleepsOf = Sleeps(now: now, awake: () => _awake, timer: Timer.new)
        ..watch();
      awake = Awake(
        facts: () => _facts,
        holder: holder,
        tell: () => told.add(awakeNow),
        sleeps: said.add,
        woke: () => said.add('awake'),
        push: push,
        pick: pick,
        sleepsOf: sleepsOf,
        now: now,
        timer: sleepsOf.timer,
        wait: Timer.new,
      );
    });
  }

  final DateTime _start;
  final _clock = FakeAsync();
  final _facts = <int, AwakeFacts>{};
  var _slept = Duration.zero;

  late final Sleeps sleepsOf;
  late final Awake awake;
  final holder = NotedHolder();

  /// What each device was told, in order.
  final told = <MachineAwake>[];

  /// What each app that watches heard of a sleep: when it began, then `awake`.
  final said = <Object>[];

  MachineAwake get awakeNow => awake.now;

  DateTime now() => _start.add(_clock.elapsed + _slept);
  Duration get _awake => _clock.elapsed;

  /// Whether the computer is held now.
  bool get holds => holder.wanted;

  /// [by] passes, with the computer awake.
  void passes(Duration by) => _clock.elapse(by);

  /// The computer sleeps for [by], its clocks standing still, and wakes.
  void sleeps(Duration by) {
    _slept += by;
    _clock.elapse(Sleeps.every);
  }

  /// Agent [chat]'s work from now on, as the server knows it.
  void says(
    int chat, {
    bool works = false,
    DateTime? waits,
    DateTime? resumes,
    bool paused = false,
  }) => _clock.run((_) {
    _facts[chat] = (
      works: works,
      waits: waits,
      resumes: resumes,
      paused: paused,
    );
    awake.moved();
    _clock.elapse(const Duration(seconds: 1));
  });

  /// Runs [action] on the test's clock, and what it leaves to run at once.
  T run<T>(T Function() action) {
    final result = _clock.run((_) => action());
    _clock.flushMicrotasks();
    return result;
  }
}

/// A holder that notes what's wanted of it, and holds it.
final class NotedHolder implements AwakeHolder {
  final _changes = TellsInOrder<void>();
  var wanted = false;

  @override
  void want(bool wanted) => this.wanted = wanted;

  @override
  bool get held => wanted;

  @override
  bool get onBattery => false;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<void> close() => _changes.close();
}
