import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The clock the window tells the time by.
final clockProvider = Provider<Clock>((ref) => clock);
