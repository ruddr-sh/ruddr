/// [duration] as a log line says it, to the second: `45s`, `3m`, `3m 12s`.
String saidDuration(Duration duration) {
  final seconds = duration.inSeconds;
  return seconds < 60
      ? '${seconds}s'
      : '${seconds ~/ 60}m${seconds % 60 == 0 ? '' : ' ${seconds % 60}s'}';
}

/// [limit] in words: its minutes, as `10 minutes`, or its seconds, as
/// `30 s`, for one shorter than a minute.
String limitWords(Duration limit) => limit.inMinutes > 0
    ? '${limit.inMinutes} minute${limit.inMinutes == 1 ? '' : 's'}'
    : '${limit.inSeconds} s';
