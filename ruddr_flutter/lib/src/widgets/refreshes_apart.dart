import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
// When its providers are worked out again is Riverpod's own to say, and it
// offers no other way to say it than what its scope is.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member
import 'package:flutter_riverpod/src/internals.dart'
    show InternalProviderContainer, ProviderScheduler, Task, Vsync;

/// Has the providers over [child] worked out as news comes, with no frame
/// asked for them (A623). Riverpod's scope works them out as it builds, in a
/// frame it asks for, and the engine draws the whole window again at every
/// frame, though nothing in it changed: thirty agents write all day, and most
/// of it shows nowhere. Here only a widget that changed asks for one.
///
/// They're worked out as soon as what changed them has run, while nothing
/// draws and no frame is on its way. News that comes faster than the screen
/// draws waits until a frame's time has passed since, or for a frame that
/// comes first, and with one on its way for that one, as before: they're
/// worked out once for all that came before it.
class RefreshesApart extends StatefulWidget {
  const RefreshesApart({super.key, required this.child});

  final Widget child;

  @override
  State<RefreshesApart> createState() => _RefreshesApartState();
}

class _RefreshesApartState extends State<RefreshesApart> implements Vsync {
  late final ProviderScheduler _scheduler;

  /// Riverpod's own, its scope's, which ask for a frame.
  late final List<Vsync> _framed;

  /// Since they were last worked out here.
  Stopwatch? _since;

  /// The least time between two frames of the screens it's drawn on.
  static const _frame = Duration(milliseconds: 16);

  @override
  void initState() {
    super.initState();
    _scheduler = ProviderScope.containerOf(context, listen: false).scheduler;
    _framed = [..._scheduler.flutterVsyncs];
    _scheduler.flutterVsyncs
      ..clear()
      ..add(this);
  }

  @override
  void dispose() {
    _scheduler.flutterVsyncs
      ..remove(this)
      ..addAll(_framed);
    super.dispose();
  }

  /// Whether nothing draws, and no frame is on its way though one could come,
  /// as none does to a window that's minimized.
  bool get _quiet {
    final frames = SchedulerBinding.instance;
    return frames.framesEnabled &&
        frames.schedulerPhase == SchedulerPhase.idle &&
        !frames.hasScheduledFrame;
  }

  @override
  void Function()? scheduleRefresh(Task task) {
    if (!_quiet) return _byAll((own) => own.scheduleRefresh(task));
    void run() {
      _since = clock.stopwatch()..start();
      task.call();
    }

    final left = _frame - (_since?.elapsed ?? _frame);
    if (left > Duration.zero) return _within(left, run);
    var stands = true;
    scheduleMicrotask(() {
      if (stands) run();
    });
    return () => stands = false;
  }

  /// Has [run] run once [left] has passed, or as a frame begins before that,
  /// which it doesn't ask for; and what calls it off.
  void Function() _within(Duration left, VoidCallback run) {
    final frames = SchedulerBinding.instance;
    late final Timer passed;
    late final int begins;
    void callOff() {
      passed.cancel();
      frames.cancelFrameCallbackWithId(begins);
    }

    void first() {
      callOff();
      run();
    }

    passed = Timer(left, first);
    begins = frames.scheduleFrameCallback(
      (_) => first(),
      scheduleNewFrame: false,
    );
    return callOff;
  }

  @override
  void Function()? scheduleDispose(Task task) =>
      _byAll((own) => own.scheduleDispose(task));

  void Function() _byAll(void Function()? Function(Vsync own) schedules) {
    final cancels = [for (final own in _framed) schedules(own)];
    return () {
      for (final cancel in cancels) {
        cancel?.call();
      }
    };
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
