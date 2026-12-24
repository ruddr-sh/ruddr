/// The machine's own offset from UTC at [at]: Claude reads a cron's hours
/// in its machine's local time (L461's `3 9 * * *` fired at 12:03Z at
/// -03), and so does a routine (S682).
Duration localOffsetAt(DateTime at) => at.toLocal().timeZoneOffset;

/// A cron's five fields, read (S682): the minutes, hours, days of the month,
/// months and days of the week it matches, on a clock of a time zone. The
/// one reading of a cron the server has: a loop's next firing (L461;
/// goals.md) and a routine's next run (routines.md).
///
/// Serverpod's own `Cron` can't serve either: it reads a cron in UTC, which
/// moves with summer time, and it drops a value out of its field's range,
/// as `61`, and then looks for that time for ever.
final class Cron {
  const Cron._({
    required this.minutes,
    required this.hours,
    required this.days,
    required this.months,
    required this.weekdays,
    required this.everyDay,
    required this.everyWeekday,
  });

  /// [text]'s five fields: each `*`, a number, a range `a-b`, each with a
  /// step `/n`, and lists of them; null for one it can't read.
  static Cron? parse(String text) {
    final fields = text.trim().split(RegExp(r'\s+'));
    if (fields.length != 5) return null;
    final [minutes, hours, days, months, weekdays] = [
      _field(fields[0], 0, 59),
      _field(fields[1], 0, 23),
      _field(fields[2], 1, 31),
      _field(fields[3], 1, 12),
      _field(fields[4], 0, 7),
    ];
    if (minutes == null ||
        hours == null ||
        days == null ||
        months == null ||
        weekdays == null) {
      return null;
    }
    return Cron._(
      minutes: minutes,
      hours: hours,
      days: days,
      months: months,
      // Sunday is 0 and 7.
      weekdays: [
        ...{for (final day in weekdays) day % 7},
      ]..sort(),
      everyDay: fields[2] == '*',
      everyWeekday: fields[4] == '*',
    );
  }

  /// What each field matches, the least first; a day of the week from
  /// Sunday, 0, to Saturday, 6.
  final List<int> minutes;
  final List<int> hours;
  final List<int> days;
  final List<int> months;
  final List<int> weekdays;

  /// Whether the day of the month, or of the week, is `*`: a cron that
  /// gives both matches a day either does, as cron's do.
  final bool everyDay;
  final bool everyWeekday;

  /// The first time after [after] it matches, on the clock of the zone whose
  /// offset from UTC [offsetAt] gives, as a moment in UTC; null for one that
  /// matches nothing, as `0 9 31 2 *`.
  ///
  /// Summer time keeps each of its times once: one the clock skips comes as
  /// long after the change as it stood past the hour skipped, 02:30 at
  /// 03:30, and one it shows twice comes the first time alone, but for a
  /// cron of every hour, whose hours each come.
  DateTime? next({
    required DateTime after,
    Duration Function(DateTime at) offsetAt = localOffsetAt,
  }) {
    final from = after.toUtc();
    // The clock its zone shows, held as UTC's fields.
    final shown = from.add(offsetAt(from));
    DateTime? soonest;
    // A leap day comes back within eight years.
    for (var day = 0; day <= _daysAhead; day++) {
      final date = DateTime.utc(shown.year, shown.month, shown.day + day);
      if (!_matches(date)) continue;
      for (final hour in hours) {
        for (final minute in minutes) {
          final at = date.add(Duration(hours: hour, minutes: minute));
          // No change of a clock moves a time by as much.
          if (at.isBefore(shown.subtract(_change))) continue;
          if (soonest != null &&
              at.isAfter(soonest.add(offsetAt(soonest)).add(_change))) {
            return soonest;
          }
          for (final moment in _momentsOf(at, offsetAt)) {
            if (moment.isAfter(from) &&
                (soonest == null || moment.isBefore(soonest))) {
              soonest = moment;
            }
          }
        }
      }
      if (soonest != null) return soonest;
    }
    return null;
  }

  static const _daysAhead = 8 * 366;

  /// More than any change of a clock moves it.
  static const _change = Duration(hours: 3);

  bool _matches(DateTime date) {
    if (!months.contains(date.month)) return false;
    final (day, weekday) = (
      days.contains(date.day),
      weekdays.contains(date.weekday % 7),
    );
    return everyDay || everyWeekday ? day && weekday : day || weekday;
  }

  /// When the clock shows [at], held as UTC's fields: once, but for one it
  /// shows twice, each of them for a cron of every hour, and for one it
  /// skips, read on the clock from before the change.
  List<DateTime> _momentsOf(DateTime at, Duration Function(DateTime) offsetAt) {
    final before = offsetAt(at.subtract(const Duration(days: 1)));
    final since = offsetAt(at.add(const Duration(days: 1)));
    if (before == since) return [at.subtract(before)];
    final shows = [
      for (final moment in {at.subtract(before), at.subtract(since)})
        if (moment.add(offsetAt(moment)) == at) moment,
    ]..sort();
    if (shows.isEmpty) return [at.subtract(before)];
    return hours.length == 24 ? shows : [shows.first];
  }

  /// The values a cron [field] matches, from [low] to [high], the least
  /// first; null for one it can't read.
  static List<int>? _field(String field, int low, int high) {
    final values = <int>{};
    for (final part in field.split(',')) {
      final match = _part.firstMatch(part);
      if (match == null) return null;
      final step = match[3] == null ? 1 : int.tryParse(match[3]!) ?? 0;
      final (from, to) = match[1] == '*'
          ? (low, high)
          : (
              int.tryParse(match[1]!) ?? -1,
              match[2] == null
                  ? (match[3] == null ? int.tryParse(match[1]!) ?? -1 : high)
                  : int.tryParse(match[2]!) ?? -1,
            );
      if (step < 1 || from < low || to > high || from > to) return null;
      for (var value = from; value <= to; value += step) {
        values.add(value);
      }
    }
    return [...values]..sort();
  }

  static final _part = RegExp(r'^(\*|\d+)(?:-(\d+))?(?:/(\d+))?$');
}

/// How often a five-field [cron] fires, in seconds, when it's at a fixed
/// interval Claude's /loop gives one (L461): `*/5 * * * *` every five
/// minutes, `7 * * * *` every hour, `0 */2 * * *` every two hours; null
/// for any other, whose agent's own words say how often.
int? everySecondsOfCron(String? cron) {
  final fields = cron?.trim().split(RegExp(r'\s+'));
  if (fields == null || fields.length != 5) return null;
  if (fields.skip(2).any((field) => field != '*')) return null;
  final [minute, hour, ...] = fields;
  final everyMinutes = RegExp(r'^\*/(\d+)$').firstMatch(minute);
  if (hour == '*') {
    if (minute == '*') return 60;
    if (everyMinutes != null) return int.parse(everyMinutes[1]!) * 60;
    if (int.tryParse(minute) != null) return 3600;
    return null;
  }
  final everyHours = RegExp(r'^\*/(\d+)$').firstMatch(hour);
  if (everyHours != null && int.tryParse(minute) != null) {
    return int.parse(everyHours[1]!) * 3600;
  }
  return null;
}
