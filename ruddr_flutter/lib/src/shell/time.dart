import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/clock.dart';
import '../model/count_label.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;

export '../backend/clock.dart' show clockProvider;

/// The time on [clock], read again when [next] says what the widget shows
/// from it changes, such as a row's time or its quiet mark, and each time the
/// app comes back to the front: its timer may not have run while the app was
/// away, as while the computer slept. Kept out of sight ([TickerMode]), it
/// waits, and reads it again as it shows, only once what it shows changed
/// meanwhile (A181).
DateTime useTime(Clock clock, DateTime? Function(DateTime now) next) {
  final reads = useState(0);
  useOnAppLifecycleStateChange((_, state) {
    if (state == AppLifecycleState.resumed) reads.value++;
  });
  final shown = TickerMode.getValuesNotifier(useContext());
  final now = clock.now();
  final at = next(now);
  useEffect(() {
    if (at == null || !at.isAfter(now)) return null;
    Timer? timer;
    void wait() {
      timer?.cancel();
      timer = null;
      if (!shown.value.enabled) return;
      final left = at.difference(clock.now());
      if (left <= Duration.zero) {
        reads.value++;
      } else {
        timer = Timer(left, () => reads.value++);
      }
    }

    wait();
    shown.addListener(wait);
    return () {
      shown.removeListener(wait);
      timer?.cancel();
    };
  }, [at, reads.value, shown]);
  return now;
}

/// How this device writes the time of day, by its own system's choice: 2:31 PM
/// or 14:31. What draws an hour reads it here, so that it's drawn again as you
/// change it there with Ruddr open (`system_hours.dart`).
enum Hours {
  twelve,
  twentyFour;

  /// The system's, as what's over [context] has it.
  static Hours of(BuildContext context) =>
      where(twentyFour: MediaQuery.alwaysUse24HourFormatOf(context));

  /// The one a system that says [twentyFour] writes.
  static Hours where({required bool twentyFour}) =>
      twentyFour ? Hours.twentyFour : Hours.twelve;
}

/// When [at] was, as the rail's rows say it: now within the minute, then as
/// [stampLabel] says it.
String whenLabel(DateTime at, DateTime now, Hours hours) {
  if (now.difference(at) < const Duration(minutes: 1)) return 'now';
  return stampLabel(at, now, hours);
}

/// How a message's time over its bubble is drawn (the chat page's `.who`),
/// and the working line's timer with it (L94).
TextStyle stampStyle(BuildContext context) =>
    TextStyle(fontSize: FontSizes.xs, color: Palette.of(context).ink3);

/// When [at] was, as a message's label says it: the time that day, Yesterday,
/// and the date before that.
String stampLabel(DateTime at, DateTime now, Hours hours) {
  final day = at.toLocal();
  final today = now.toLocal();
  if (_sameDay(day, today)) return hourLabel(day, hours);
  if (_sameDay(day, DateTime(today.year, today.month, today.day - 1))) {
    return 'Yesterday';
  }
  final date = '${_months[day.month - 1]} ${day.day}';
  return day.year == today.year ? date : '$date, ${day.year}';
}

/// [what] and when it was, at [at], as a line in words says it: at its time
/// today, then yesterday, then on its date, as "Paused at 18:42", "Resolved by
/// you yesterday". It changes as [stampLabel] does.
String whenLabelOf(String what, DateTime at, DateTime now, Hours hours) {
  final when = stampLabel(at, now, hours);
  if (_sameDay(at.toLocal(), now.toLocal())) return '$what at $when';
  return '$what ${when == 'Yesterday' ? 'yesterday' : 'on $when'}';
}

/// When something was, [at], as [says] words it, [stampLabel]'s time where
/// it's left out, following the clock: said again as it changes, at midnight
/// and on New Year's Day ([stampLabelChanges]).
class Stamp extends HookConsumerWidget {
  const Stamp(
    this.at, {
    super.key,
    this.says = stampLabel,
    this.style,
    this.maxLines,
  });

  final DateTime at;
  final String Function(DateTime at, DateTime now, Hours hours) says;
  final TextStyle? style;

  /// How many lines it takes at the most, cut at its end.
  final int? maxLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelChanges(at, now),
    );
    return Text(
      says(at, now, Hours.of(context)),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// The time of day [at] is, as a message's label says it on its day: 14:45, or
/// 2:45 PM.
String hourLabel(DateTime at, Hours hours) {
  final local = at.toLocal();
  return hourOfDayLabel(local.hour, local.minute, hours);
}

/// The time of day [hour] and [minute] are on any clock, as every hour the app
/// says is written: 14:45, or 2:45 PM, whose two parts no line breaks between.
String hourOfDayLabel(int hour, int minute, Hours hours) {
  String two(int n) => n.toString().padLeft(2, '0');
  return switch (hours) {
    Hours.twentyFour => '${two(hour)}:${two(minute)}',
    Hours.twelve =>
      '${(hour + 11) % 12 + 1}:${two(minute)}'
          '\u00A0${hour < 12 ? 'AM' : 'PM'}',
  };
}

/// How much wider the widest hour is as this device writes it than 14:31, set
/// in [style] under [context]: what a column drawn for 14:31 widens by, none
/// where hours are written so.
double hourWidens(BuildContext context, TextStyle style) {
  double widest(Hours hours) => math.max(
    lineWidthOf(context, hourOfDayLabel(10, 0, hours), style: style),
    lineWidthOf(context, hourOfDayLabel(22, 0, hours), style: style),
  );
  final hours = Hours.of(context);
  return hours == Hours.twentyFour
      ? 0
      : widest(hours) - widest(Hours.twentyFour);
}

/// When a build first ran at [at], as its node on the changes' timeline
/// names it (design page 13): Today or Yesterday, else its date as
/// [stampLabel] gives it, then its time.
String buildLabel(DateTime at, DateTime now, Hours hours) {
  final time = hourLabel(at, hours);
  if (sameDay(at, now)) return 'Today $time';
  return '${stampLabel(at, now, hours)} $time';
}

/// When [at] was, as a since still running says it with its time, as a
/// land's row in To land says when its check started (state.md, *Today and
/// Next*): its time today, then yesterday or its date, as the team's strip
/// says a since (`sinceWhen`), followed by its time, so that one begun
/// before midnight still says when.
String sinceTimeLabel(DateTime at, DateTime now, Hours hours) {
  final time = hourLabel(at, hours);
  if (sameDay(at, now)) return time;
  final when = stampLabel(at, now, hours);
  return '${when == 'Yesterday' ? 'yesterday' : when} $time';
}

/// When a computer went to sleep, [at], as the phone says it (loading.md,
/// *Your computer asleep*): the hour alone within a day of it, which can only
/// be the last one, 22:35, and from then on its day alone, `yesterday` or
/// `Dec 26`.
String sleptLabel(DateTime at, DateTime now, Hours hours) {
  if (now.isBefore(at.add(_aDay))) return hourLabel(at, hours);
  final day = stampLabel(at, now, hours);
  return day == 'Yesterday' ? 'yesterday' : day;
}

/// [sleptLabel] of [at] in the fewest letters: from a day after on, its date
/// alone, yesterday's too, with no year, `Dec 26`.
String sleptShortLabel(DateTime at, DateTime now, Hours hours) =>
    now.isBefore(at.add(_aDay)) ? hourLabel(at, hours) : _dateOf(at);

/// When [sleptLabel] of [at] next changes after [now]: a day after [at], then
/// as [stampLabel]'s does.
DateTime? sleptLabelChanges(DateTime at, DateTime now) {
  final day = at.add(_aDay);
  return now.isBefore(day) ? day : stampLabelChanges(at, now);
}

const _aDay = Duration(days: 1);

/// When [sinceTimeLabel] of [at] next changes after [now]: as
/// [stampLabel]'s does.
DateTime? sinceTimeLabelChanges(DateTime at, DateTime now) =>
    stampLabelChanges(at, now);

/// When [buildLabel] of [at] next changes after [now]: as [stampLabel]'s
/// does.
DateTime? buildLabelChanges(DateTime at, DateTime now) =>
    stampLabelChanges(at, now);

/// When [at] was, as a line of a chat's state says it on its timeline
/// (quiet.md, *A block is its title over a timeline*): the time that day,
/// and the date before that, as [dayLabel] gives it.
String lineTimeLabel(DateTime at, DateTime now, Hours hours) =>
    sameDay(at, now) ? hourLabel(at, hours) : dayLabel(at, now);

/// When [lineTimeLabel] of [at] next changes after [now]: at midnight while
/// it gives the time, then as [dayLabelChanges] says.
DateTime? lineTimeLabelChanges(DateTime at, DateTime now) {
  final today = now.toLocal();
  if (_sameDay(at.toLocal(), today)) {
    return DateTime(today.year, today.month, today.day + 1);
  }
  return dayLabelChanges(at, now);
}

/// The day [at] was, as a note says when it was last updated (the shell
/// page, notes): its date, today's too, with its year once it isn't this
/// year's.
String dayLabel(DateTime at, DateTime now) {
  final day = at.toLocal();
  final date = _dateOf(at);
  return day.year == now.toLocal().year ? date : '$date, ${day.year}';
}

/// [at]'s date by this device's clock, as `Jan 5`.
String _dateOf(DateTime at) {
  final day = at.toLocal();
  return '${_months[day.month - 1]} ${day.day}';
}

/// [text], the server's own words, which name the day [at] is on as [said],
/// by its machine's clock, with that day by this device's in its place
/// (S846): the next day's for a phone some hours east of it, near midnight.
String inYourDay(String text, {required String said, required DateTime at}) =>
    text.replaceAll(said, _dateOf(at));

/// The day [at], a time to come, is at [now], as the R says when your plan
/// renews or ends (design page 79, #r-in: "Renews Jan 9"): its date, with
/// its year only once it's a year or more away.
String aheadDayLabel(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  final date = _dateOf(at);
  return day.isBefore(DateTime(today.year + 1, today.month, today.day))
      ? date
      : '$date, ${day.year}';
}

/// The date [at] is on, whole, as a routine's times say it (design page
/// 117): "3 January", with its year only once it's a year or more from
/// [now], either way.
String wholeDateLabel(DateTime at, DateTime now) {
  final day = at.toLocal();
  final date = '${day.day} ${_wholeMonths[day.month - 1]}';
  return daysUntil(at, now).abs() < 365 ? date : '$date ${day.year}';
}

/// The day a routine's next run, [at], is on at [now], as its row says it
/// (design page 117): "today at 14:00", "tomorrow", and the date after that,
/// "on 3 January".
String nextRunLabel(DateTime at, DateTime now, Hours hours) =>
    switch (daysUntil(at, now)) {
      <= 0 => 'today at ${hourLabel(at, hours)}',
      1 => 'tomorrow',
      _ => 'on ${wholeDateLabel(at, now)}',
    };

/// A routine's next run, [at], at [now], as the routine opened says it
/// (design page 117): "Today, 14:00", "Tomorrow, 08:00", and the date after
/// that, "3 January, 10:00".
String nextRunTimeLabel(DateTime at, DateTime now, Hours hours) {
  final day = switch (daysUntil(at, now)) {
    <= 0 => 'Today',
    1 => 'Tomorrow',
    _ => wholeDateLabel(at, now),
  };
  return '$day, ${hourLabel(at, hours)}';
}

/// A routine's next run, [at], at [now], in the phone's Overview's short
/// words (design page 117's `#phone-project`): its day of the week within a
/// week, "Mon, 02:00", and its date after that, "10 January, 09:00".
String nextRunShortLabel(DateTime at, DateTime now, Hours hours) {
  final day = daysUntil(at, now) < 7
      ? _weekdays[at.toLocal().weekday - 1]
      : wholeDateLabel(at, now);
  return '$day, ${hourLabel(at, hours)}';
}

/// When a routine ran, [at], as its line in the thread opens with it at
/// [now] (design page 117): its day of the week within a week, "Sunday
/// 10:00", and its date before that, "3 January 10:00".
String ranAtLabel(DateTime at, DateTime now, Hours hours) {
  final day = daysUntil(at, now) > -7
      ? _wholeWeekdays[at.toLocal().weekday - 1]
      : wholeDateLabel(at, now);
  return '$day ${hourLabel(at, hours)}';
}

/// The day [at] was, as the label beside a thread's thumb names it on the
/// phone as you drag it (scroll.md): Today, Yesterday, and the date before
/// that, as [dayLabel] gives it.
String dayNameLabel(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  if (_sameDay(day, today)) return 'Today';
  if (_sameDay(day, DateTime(today.year, today.month, today.day - 1))) {
    return 'Yesterday';
  }
  return dayLabel(at, now);
}

/// When [dayLabel] of [at] next changes after [now]: on New Year's Day, when
/// its date takes the year, and never after that.
DateTime? dayLabelChanges(DateTime at, DateTime now) {
  final year = now.toLocal().year;
  return at.toLocal().year == year ? DateTime(year + 1) : null;
}

/// When [whenLabel] of [at] next changes after [now]: a minute after [at]
/// while it says now, at midnight while it gives the time or says Yesterday,
/// on New Year's Day when its date takes the year, and never after that.
DateTime? whenLabelChanges(DateTime at, DateTime now) {
  final minute = at.add(const Duration(minutes: 1));
  if (minute.isAfter(now)) return minute;
  return stampLabelChanges(at, now);
}

/// When the first of [stampLabel] of each of [ats] next changes after
/// [now], as a thread's stamps change ([stampLabelChanges]); none once none
/// changes again. The later a time, the sooner its label changes, so the
/// latest of them says it for all, however many they are.
DateTime? stampLabelsChange(Iterable<DateTime> ats, DateTime now) {
  DateTime? latest;
  for (final at in ats) {
    if (latest == null || at.isAfter(latest)) latest = at;
  }
  return latest == null ? null : stampLabelChanges(latest, now);
}

/// When [stampLabel] of [at] next changes after [now]: at midnight while it
/// gives the time or says Yesterday, on New Year's Day when its date takes the
/// year, and never after that. The days are [now]'s own, and [at] is compared
/// with them as an instant: its own local date is one more question to the
/// system for the time zone, which Windows takes long to answer (A692).
DateTime? stampLabelChanges(DateTime at, DateTime now) {
  final today = now.toLocal();
  if (!at.isBefore(DateTime(today.year, today.month, today.day - 1))) {
    return DateTime(today.year, today.month, today.day + 1);
  }
  return at.isBefore(DateTime(today.year)) ? null : DateTime(today.year + 1);
}

/// When [at], a chat's archiving, was, as its row at the list's foot says
/// it (design page 17, archived): how long ago that day, `10 min` or `5 h`,
/// then `yesterday`, then how many days ago, `5 d`.
String archivedLabel(DateTime at, DateTime now) => switch (_daysAgo(at, now)) {
  0 => spanLabel(now.difference(at)),
  1 => 'yesterday',
  final days => '$days d',
};

/// When [at], a chat's archiving, was, as its foot's bar and its project's
/// Overview say it (design page 17): `10 min ago`, `yesterday`, `5 days
/// ago`.
String archivedAgoLabel(DateTime at, DateTime now) =>
    switch (_daysAgo(at, now)) {
      0 => '${spanLabel(now.difference(at))} ago',
      1 => 'yesterday',
      final days => '$days days ago',
    };

/// When [at], a worktree's last use, was, as its row in Machine says it
/// (design page 24's round 2, `#d-wt`): `used today`, `used yesterday`,
/// `used 10 days ago`.
String usedLabel(DateTime at, DateTime now) => switch (_daysAgo(at, now)) {
  <= 0 => 'used today',
  1 => 'used yesterday',
  final days => 'used $days days ago',
};

/// How old what began [at] is, as each row of GitHub's lists says it, a pull
/// request, an issue, its badge's card and what you haven't posted (L719): how
/// long ago that day, `10 min` or `5 h`, then the calendar's days, `3 d`, and
/// from a year on its years, `1 y`.
String ageLabel(DateTime at, DateTime now) => switch (_daysAgo(at, now)) {
  <= 0 => spanLabel(now.difference(at)),
  final days when days < 365 => '$days d',
  final days => '${days ~/ 365} y',
};

/// When the first of [ageLabel] of each of [ats] next changes after [now]: at
/// its next whole minute or hour that day, and at midnight; none for none.
DateTime? ageLabelsChange(Iterable<DateTime> ats, DateTime now) {
  if (ats.isEmpty) return null;
  var soonest = nextMidnight(now);
  for (final at in ats) {
    if (_daysAgo(at, now) > 0) continue;
    final next = waitLabelChanges(at, now);
    if (next.isBefore(soonest)) soonest = next;
  }
  return soonest;
}

/// When [at], a line's commit, was, as its blame says it (A153): as
/// [archivedAgoLabel] says it, `2 h ago`, `yesterday`, `5 days ago`, under
/// 30 days; from then its date, as [dayLabel] gives it, as History does.
String blameLabel(DateTime at, DateTime now) =>
    _daysAgo(at, now) < 30 ? archivedAgoLabel(at, now) : dayLabel(at, now);

/// When [archivedLabel] and [archivedAgoLabel] may next change after
/// [now]: at its next minute.
DateTime archivedLabelChanges(DateTime now) =>
    DateTime(now.year, now.month, now.day, now.hour, now.minute + 1);

/// How many days before [now]'s [at]'s is, where the clock is.
int _daysAgo(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  return (DateTime(
            today.year,
            today.month,
            today.day,
          ).difference(DateTime(day.year, day.month, day.day)).inHours /
          24)
      .round();
}

/// How long [span] is, as a wait says it: in minutes, at least one, then in
/// hours and in days.
String spanLabel(Duration span) {
  if (span < const Duration(hours: 1)) {
    return '${span.inMinutes < 1 ? 1 : span.inMinutes} min';
  }
  if (span < const Duration(days: 1)) return '${span.inHours} h';
  return '${span.inDays} d';
}

/// How long [limit], what a wait is given, is, as the words of one that ran
/// out say it: `5 min`, or its seconds under a minute, `20 s`.
String limitLabel(Duration limit) => limit < const Duration(minutes: 1)
    ? '${limit.inSeconds} s'
    : spanLabel(limit);

/// When the disk was measured, at [at], as Disk's title says it at [now]:
/// "measured just now" within the minute its reading came (page 66's
/// `#disk`), then as [spanLabel] says how long ago, "measured 14 min ago".
String measuredLabel(DateTime at, DateTime now) {
  final span = now.difference(at);
  return span < const Duration(minutes: 1)
      ? 'measured just now'
      : 'measured ${spanLabel(span)} ago';
}

/// How long the agent has been at what it does now, from [since], as its
/// live line counts it (the chat page's `.live`): `6 s` within the minute,
/// then `1:12`, and `1:02:03` past the hour.
String elapsedLabel(DateTime since, DateTime now) {
  final seconds = math.max(0, now.difference(since).inSeconds);
  if (seconds < 60) return '$seconds s';
  String two(int n) => n.toString().padLeft(2, '0');
  final minutes = seconds ~/ 60;
  return minutes < 60
      ? '$minutes:${two(seconds % 60)}'
      : '${minutes ~/ 60}:${two(minutes % 60)}:${two(seconds % 60)}';
}

/// When [elapsedLabel] of [since] next changes after [now]: at its next
/// whole second.
DateTime elapsedLabelChanges(DateTime since, DateTime now) => since.add(
  Duration(seconds: math.max(0, now.difference(since).inSeconds) + 1),
);

/// How long a check of a PR took, as its row in the review says it (design
/// page 98's `.ck-t`): `22 s`, at least one, then `6 min 12 s`, and
/// `1 h 4 min` past the hour.
String tookLabel(Duration span) {
  final seconds = math.max(1, span.inSeconds);
  if (seconds < 60) return '$seconds s';
  final (whole, unit, rest, small) = seconds < 60 * 60
      ? (seconds ~/ 60, 'min', seconds % 60, 's')
      : (seconds ~/ 3600, 'h', seconds % 3600 ~/ 60, 'min');
  return rest == 0 ? '$whole $unit' : '$whole $unit $rest $small';
}

/// How long a check that began at [since] has run at [now], as its row says
/// it while it runs (design page 98's `.ck-t`): `22 s so far` within the
/// minute, then its whole minutes, `4 min so far`.
String soFarLabel(DateTime since, DateTime now) =>
    '${roundTookLabel(now.difference(since))} so far';

/// [span] as [tookLabel] says it, to its whole minutes once it's one: `22 s`,
/// `6 min`, `1 h 4 min` (design page 163's `.jr em`).
String roundTookLabel(Duration span) => tookLabel(
  span < const Duration(minutes: 1) ? span : Duration(minutes: span.inMinutes),
);

/// The same of one of its steps, to the second (design page 149's `.sp`):
/// `4 min 20 s so far`. It changes as [elapsedLabel] does.
String stepSoFarLabel(DateTime since, DateTime now) =>
    '${tookLabel(now.difference(since))} so far';

/// When [soFarLabel] of [since] next changes after [now]: at its next whole
/// second within the first minute, then at its next whole minute.
DateTime soFarLabelChanges(DateTime since, DateTime now) {
  final span = now.difference(since);
  return since.add(
    span < const Duration(minutes: 1)
        ? Duration(seconds: math.max(1, span.inSeconds + 1))
        : Duration(minutes: span.inMinutes + 1),
  );
}

/// [minutes] as Orca shows a span, as the status bar does a reset's: 2d
/// 18h, then 2h 10m, then 45m; a whole day or hour alone as [spanLabel] says
/// one, 2 d and 1 h.
String shortSpanLabel(int minutes) {
  const day = 24 * 60;
  if (minutes >= day) {
    final (days, hours) = (minutes ~/ day, minutes % day ~/ 60);
    return hours == 0 ? '$days d' : '${days}d ${hours}h';
  }
  if (minutes >= 60) {
    final (hours, rest) = (minutes ~/ 60, minutes % 60);
    return rest == 0 ? '$hours h' : '${hours}h ${rest}m';
  }
  return '${minutes}m';
}

/// How long a session that began at [since] has run at [now], as Pause
/// all's sheet ends each row (the shell page, pausing, note 4): its whole
/// minutes as [shortSpanLabel] gives them, at least one.
String ranLabel(DateTime since, DateTime now) =>
    shortSpanLabel(math.max(1, now.difference(since).inMinutes));

/// When [ranLabel] of [since] next changes after [now]: at its next whole
/// minute past the first.
DateTime ranLabelChanges(DateTime since, DateTime now) => since.add(
  Duration(minutes: math.max(2, now.difference(since).inMinutes + 1)),
);

/// How long what came at [at] has waited, as Needs you says it: now within
/// the minute, then as [spanLabel] says it.
String waitLabel(DateTime at, DateTime now) {
  final waited = now.difference(at);
  if (waited < const Duration(minutes: 1)) return 'now';
  return spanLabel(waited);
}

/// When [waitLabel] of [at] next changes after [now], and [spanLabel] of
/// the time since [at] with it: at the next whole minute it has waited
/// within the hour, then at the next whole hour, then at the next whole
/// day.
DateTime waitLabelChanges(DateTime at, DateTime now) {
  final waited = now.difference(at);
  final step = waited < const Duration(hours: 1)
      ? const Duration(minutes: 1)
      : waited < const Duration(days: 1)
      ? const Duration(hours: 1)
      : const Duration(days: 1);
  final steps = waited.isNegative
      ? 1
      : waited.inMicroseconds ~/ step.inMicroseconds + 1;
  return at.add(step * steps);
}

/// How many of the window's days lie from [now] to [at]: 0 on its day, and
/// fewer once it passed.
int daysUntil(DateTime at, DateTime now) {
  final day = at.toLocal();
  final today = now.toLocal();
  // Between the two dates, so that a change of summer time doesn't make a
  // day of 23 hours.
  return DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
}

/// When [at], a time to come, is at [now], as an interruption's next try
/// and a window's run-out say it: its time on its day, "17:42"; within the
/// week, its weekday too, "Fri 00:10"; and later, its date, "Nov 28 00:10".
String tryLabel(DateTime at, DateTime now, Hours hours) {
  final time = hourLabel(at, hours);
  final days = daysUntil(at, now);
  if (days <= 0) return time;
  if (days < 7) return '${_weekdays[at.toLocal().weekday - 1]} $time';
  return '${dayLabel(at, now)} $time';
}

/// When [tryLabel] of [at] next reads otherwise after [now]: at the next
/// midnight while [at] is on a day to come; never once it is [now]'s day
/// or past.
DateTime? tryLabelChanges(DateTime at, DateTime now) =>
    daysUntil(at, now) > 0 ? nextMidnight(now) : null;

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const _wholeWeekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _wholeMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// What a chat's thread ends with from 15 days before its agent, [agent] by
/// its name, starts deleting its history at [at] (SPEC §9.1; A147), as
/// Claude does: "Claude deletes this chat's history from Dec 2, in 12
/// days", then "in 1 day", and "today" on the day. Once the day passed, "at
/// its next start", as Claude deletes when it next starts. Null while the
/// day is more than 15 days away.
String? expiryNotice(String agent, DateTime at, DateTime now) {
  final days = daysUntil(at, now);
  if (days > 15) return null;
  final day = at.toLocal();
  final when = switch (days) {
    < 0 => 'at its next start',
    0 => 'today',
    _ => 'in ${countLabel(days, 'day')}',
  };
  return "$agent deletes this chat's history from "
      '${_months[day.month - 1]} ${day.day}, $when';
}

/// The window's next midnight after [now], when days are counted again.
DateTime nextMidnight(DateTime now) {
  final today = now.toLocal();
  return DateTime(today.year, today.month, today.day + 1);
}

/// Whether [a] and [b] fall on one day, here.
bool sameDay(DateTime a, DateTime b) => _sameDay(a.toLocal(), b.toLocal());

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
