import '../agents/restart_words.dart' show commandsWords;
import '../cron.dart';

/// When a routine runs, in words, as its list, its thread's lines and its
/// agent's calls say it (S682; routines.md, *Setting one*), on the PC's
/// clock: "Every day at 08:00", "Weekdays at 09:00", "Sundays at 10:00",
/// "Mondays and Thursdays at 09:00", "The 1st of each month at 09:00",
/// "Every 2 hours". Null for a cron with no such words, whose next run
/// alone says it.
String? wordsOfCron(Cron cron) {
  if (cron.minutes.length != 1 || cron.months.length != 12) return null;
  final days = _daysOf(cron);
  if (days == null) return null;
  final minute = cron.minutes.single;
  final hours = cron.hours;
  if (_hoursApart(cron) case final step?) {
    return [
      step == 1 ? 'Every hour' : 'Every $step hours',
      if (minute != 0) ' at :${_two(minute)}',
    ].join();
  }
  if (hours.length > _listed) return null;
  return '$days$_at'
      '${_listOf([for (final hour in hours) '${_two(hour)}:${_two(minute)}'])}';
}

/// Whether [cron]'s words name times of day, on the PC's clock, and not how
/// many hours apart it runs; false for one with no words.
bool namesTimesOfDay(Cron cron) =>
    wordsOfCron(cron) != null && _hoursApart(cron) == null;

/// The days that [words], as [wordsOfCron] made them, name, and each time of
/// day, in minutes after midnight, for the app to write the hour as its own
/// device does (A676): "Weekdays" and 540 of "Weekdays at 09:00". Read from
/// the words, as a line in the thread keeps those of its time alone. Null
/// where they name no time of day.
({String days, List<int> times})? timesIn(String? words) {
  final at = words?.lastIndexOf(_at) ?? -1;
  if (words == null || at < 0) return null;
  final times = [
    for (final time in words.substring(at + _at.length).split(_apart))
      if (_time.firstMatch(time) case final read?)
        int.parse(read[1]!) * 60 + int.parse(read[2]!),
  ];
  // Every few hours, at a minute of each, is at no time of day.
  return times.isEmpty ? null : (days: words.substring(0, at), times: times);
}

/// What stands between the days and the times, and between two times.
const _at = ' at ';
final _apart = RegExp(', | and ');
final _time = RegExp(r'^(\d\d):(\d\d)$');

/// How many hours apart [cron] runs, every day from its first; null for one
/// that runs at times of its own.
int? _hoursApart(Cron cron) {
  final hours = cron.hours;
  if (_daysOf(cron) != _everyDay || hours.length < 2) return null;
  if (24 % hours.length != 0) return null;
  final step = 24 ~/ hours.length;
  return hours.indexed.every((it) => it.$2 == it.$1 * step) ? step : null;
}

/// The most times of a day, and days of a month, its words list.
const _listed = 4;

const _everyDay = 'Every day';

String? _daysOf(Cron cron) {
  if (cron.everyDay && cron.everyWeekday) return _everyDay;
  if (cron.everyDay) {
    // From Monday on, Sunday last.
    final weekdays = [
      for (final day in cron.weekdays) day == 0 ? 7 : day,
    ]..sort();
    if (weekdays.length == 7) return _everyDay;
    if (weekdays.join() == '12345') return 'Weekdays';
    return _listOf([for (final day in weekdays) '${_weekdays[day - 1]}s']);
  }
  // A day of the month beside one of the week has no words.
  if (!cron.everyWeekday || cron.days.length > _listed) return null;
  return 'The ${_listOf([for (final day in cron.days) _nth(day)])} '
      'of each month';
}

/// When a routine runs next, [at], as its agent's calls say it after its
/// [words]: "next on 27 December", its time after it unless its words name
/// the one time of day it runs at, and its year for one over a year away.
String nextWords(
  DateTime at, {
  required String? words,
  required DateTime now,
  Duration Function(DateTime at) offsetAt = localOffsetAt,
}) {
  DateTime shown(DateTime moment) => moment.toUtc().add(offsetAt(moment));
  final (next, today) = (shown(at), shown(now));
  final clock = '${_two(next.hour)}:${_two(next.minute)}';
  final far = next.difference(today) > const Duration(days: 365);
  return [
    'next on ${next.day} ${_months[next.month - 1]}',
    if (far) ' ${next.year}',
    if (words == null || !words.endsWith(' at $clock')) ' at $clock',
  ].join();
}

/// Why a run that starts its chat fresh goes on in the conversation
/// instead, as its agent reads it (S705; routines.md, *A run*): a fresh
/// start would end the wake it set, where it [wakes], or the [commands] it
/// left running, one nothing names empty; and what lets the next run start
/// fresh. "You set this routine to start fresh, which would end the command
/// you left running, `npm run dev`, so this run goes on in the
/// conversation. Stop what you no longer need, and the next run starts
/// fresh."
String notFreshWords(List<String> commands, {bool wakes = false}) {
  final ends = [
    if (wakes) 'the wake you set',
    if (commands.isNotEmpty || !wakes)
      commandsWords(
        commands.isEmpty ? const [''] : commands,
        running: 'you left running',
      ),
  ].join(' and ');
  return 'You set this routine to start fresh, which would end $ends, so this '
      'run goes on in the conversation. Stop what you no longer need, and the '
      'next run starts fresh.';
}

String _listOf(List<String> words) => words.length == 1
    ? words.single
    : '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}';

String _nth(int day) => switch (day) {
  1 || 21 || 31 => '${day}st',
  2 || 22 => '${day}nd',
  3 || 23 => '${day}rd',
  _ => '${day}th',
};

String _two(int n) => n.toString().padLeft(2, '0');

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _months = [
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
