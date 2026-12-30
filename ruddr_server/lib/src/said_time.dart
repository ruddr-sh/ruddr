// A time as an agent reads it, in this machine's zone: a line has its day as
// numbers, which sort and which a command takes back ([timeNamed]), and a
// sentence as words ([timeInWords]).

/// How late what's due at a time may come before its line says when it was
/// due: a routine's run, an agent's wake, a night's (S866).
const saysDuePast = Duration(minutes: 5);

/// The months, as a sentence names them.
const monthNames = [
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

/// [at]'s month in three letters, as `Dec`.
String shortMonthOf(DateTime at) => monthNames[at.month - 1].substring(0, 3);

/// [when], in [now]'s zone, as a line for an agent names it: `11:00` on
/// [now]'s day, else `2026-12-02 11:00`; with no [now], in this machine's
/// zone, always with its day.
String timeNamed(DateTime when, DateTime? now) {
  final at = now?.isUtc ?? false ? when.toUtc() : when.toLocal();
  return _isDayOf(at, now)
      ? _clockOf(at)
      : '${at.year}-${_two(at.month)}-${_two(at.day)} ${_clockOf(at)}';
}

/// [at], as it stands in its own zone, as a sentence for an agent names it:
/// `22:17` on [now]'s day, else `01:10 on 23 December`; always with its day
/// where [now] is null, for words read on a day nobody knows yet.
String timeInWords(DateTime at, {required DateTime? now}) => _isDayOf(at, now)
    ? _clockOf(at)
    : '${_clockOf(at)} on ${at.day} ${monthNames[at.month - 1]}';

bool _isDayOf(DateTime at, DateTime? now) =>
    at.year == now?.year && at.month == now?.month && at.day == now?.day;

String _clockOf(DateTime at) => '${_two(at.hour)}:${_two(at.minute)}';

String _two(int n) => n.toString().padLeft(2, '0');
