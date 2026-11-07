import 'package:command_flutter/src/theme/motion.dart';

/// A moment inside any transition: half the shortest of motion.md's durations.
final midMotion = Motion.full.short ~/ 2;

/// motion.md's limit: every transition has ended this long after it started.
const motionLimit = Duration(milliseconds: 300);
