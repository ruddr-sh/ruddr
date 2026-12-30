import 'dart:async';

import 'package:flutter/scheduler.dart';

import '../theme/motion.dart';

/// The clock the app's loops step on (avatars.md, *Light on the GPU*), a
/// working avatar's and a turning icon's: every [Motion.loopStep], not at
/// every frame, so that between steps the app asks no frame, and one for
/// every loop, so that one frame draws them all. It tells the frames'
/// clock, as the page runs every avatar on one, which starts with the app;
/// it runs while a loop moves, and set going again, it stands where that
/// clock does.
class LoopSteps {
  LoopSteps._();

  static final instance = LoopSteps._();

  /// The frames' clock at the latest step, or at this frame while no loop
  /// steps, as for one that starts out of sight (A647).
  Duration get now {
    if (_loops.isEmpty) _catchUp();
    return _now;
  }

  var _now = Duration.zero;

  /// What each moving loop steps by.
  final _loops = <VoidCallback>{};

  Timer? _timer;

  /// The frame the step due asked, until it comes.
  int? _frame;

  /// Steps [loop] with the others from now on.
  void join(VoidCallback loop) {
    if (_loops.isEmpty) _start();
    _loops.add(loop);
  }

  /// Steps [loop] no more; the clock stops with the last.
  void leave(VoidCallback loop) {
    _loops.remove(loop);
    if (_loops.isNotEmpty) return;
    _timer?.cancel();
    _timer = null;
    if (_frame case final frame?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
    }
    _frame = null;
  }

  void _start() {
    _catchUp();
    _timer = Timer.periodic(Motion.loopStep, (_) {
      _frame ??= SchedulerBinding.instance.scheduleFrameCallback(_step);
    });
  }

  /// Stands the clock at this frame. A loop joins as it builds, in a frame but
  /// for the app's first, which the clock starts with.
  void _catchUp() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.idle) {
      _now = scheduler.currentFrameTimeStamp;
    }
  }

  /// Steps every loop to [time], the frame's, before the frame builds and
  /// paints them.
  void _step(Duration time) {
    _frame = null;
    _now = time;
    for (final loop in [..._loops]) {
      loop();
    }
  }
}
