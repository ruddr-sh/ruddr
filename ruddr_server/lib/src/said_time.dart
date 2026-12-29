/// [when], in [now]'s zone, as a line for an agent names it: `11:00` on
/// [now]'s day, else `2026-12-02 11:00`.
String timeNamed(DateTime when, DateTime now) {
  final at = now.isUtc ? when.toUtc() : when.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final clock = '${two(at.hour)}:${two(at.minute)}';
  return at.year == now.year && at.month == now.month && at.day == now.day
      ? clock
      : '${at.year}-${two(at.month)}-${two(at.day)} $clock';
}
