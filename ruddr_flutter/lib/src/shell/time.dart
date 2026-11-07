import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The clock the window tells the time by.
final clockProvider = Provider<Clock>((ref) => clock);

/// The time on [clock], read again when [next] says what the widget shows
/// from it changes, such as a row's time or its quiet mark.
DateTime useTime(Clock clock, DateTime? Function(DateTime now) next) {
  final reads = useState(0);
  final now = clock.now();
  final at = next(now);
  useEffect(() {
    if (at == null || !at.isAfter(now)) return null;
    final timer = Timer(at.difference(now), () => reads.value++);
    return timer.cancel;
  }, [at, reads.value]);
  return now;
}

/// When [at] was, as the rail's rows say it: now within the minute, then as
/// [stampLabel] says it.
String whenLabel(DateTime at, DateTime now) {
  if (now.difference(at) < const Duration(minutes: 1)) return 'now';
  return stampLabel(at, now);
}

/// When [at] was, as a message's label says it: the time that day, Yesterday,
/// and the date before that.
String stampLabel(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  if (_sameDay(day, today)) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(day.hour)}:${two(day.minute)}';
  }
  if (_sameDay(day, DateTime(today.year, today.month, today.day - 1))) {
    return 'Yesterday';
  }
  final date = '${_months[day.month - 1]} ${day.day}';
  return day.year == today.year ? date : '$date, ${day.year}';
}

/// When [whenLabel] of [at] next changes after [now]: a minute after [at]
/// while it says now, at midnight while it gives the time or says Yesterday,
/// on New Year's Day when its date takes the year, and never after that.
DateTime? whenLabelChanges(DateTime at, DateTime now) {
  final minute = at.add(const Duration(minutes: 1));
  if (minute.isAfter(now)) return minute;
  return stampLabelChanges(at, now);
}

/// When [stampLabel] of [at] next changes after [now]: at midnight while it
/// gives the time or says Yesterday, on New Year's Day when its date takes the
/// year, and never after that.
DateTime? stampLabelChanges(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  if (!DateTime(day.year, day.month, day.day).isBefore(yesterday)) {
    return DateTime(today.year, today.month, today.day + 1);
  }
  return day.year == today.year ? DateTime(today.year + 1) : null;
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
