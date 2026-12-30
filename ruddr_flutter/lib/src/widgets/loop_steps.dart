import 'dart:async';

import 'package:flutter/scheduler.dart';

import '../theme/motion.dart';

/// The clock the app's loops step on (avatars.md, *Light on the GPU*), a
/// working avatar's and a turning icon's: every [Motion.loopStep], not at
/// every frame, so that between steps the app asks no frame, and one for
/// every loop, so that one frame draws them all. It tells the frames'
/// clock, as the page runs every avatar on one, which starts with the app;
/// it runs while a loop moves, and set going again, it stands where that
/// clock does. While no frame is drawn, as with the window minimised, it
/// rests, and goes on with the next frame (A653).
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

  /// What asks each step's frame; none while no loop moves, nor while the
  /// frame of the step before is still to come.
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
    _run();
  }

  /// Stands the clock at this frame. A loop joins as it builds, in a frame but
  /// for the app's first, which the clock starts with.
  void _catchUp() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.idle) {
      _now = scheduler.currentFrameTimeStamp;
    }
  }

  /// Asks a frame every [Motion.loopStep], until one asked hasn't come by the
  /// next: none is drawn then, and the one asked runs it again as it comes.
  void _run() => _timer = Timer.periodic(Motion.loopStep, (_) {
    if (_frame == null) {
      _frame = SchedulerBinding.instance.scheduleFrameCallback(_step);
    } else {
      _timer?.cancel();
      _timer = null;
    }
  });

  /// Steps every loop to [time], the frame's, before the frame builds and
  /// paints them.
  void _step(Duration time) {
    _frame = null;
    if (_timer == null) _run();
    _now = time;
    for (final loop in [..._loops]) {
      loop();
    }
  }
}
