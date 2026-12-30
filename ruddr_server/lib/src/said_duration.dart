// A stretch as an agent and the log read it: short in a line ([saidDuration]),
// and in words in a sentence ([limitWords]).

/// [duration] as a line says it, to the second: `300ms`, `45s`, `3m`,
/// `3m 12s`, or, from an hour on, to the minute: `2h`, `1h 24m`.
String saidDuration(Duration duration) {
  String said(int whole, String unit, int rest, String part) =>
      '$whole$unit${rest == 0 ? '' : ' $rest$part'}';
  return switch (duration) {
    Duration(inHours: final hours && > 0) => said(
      hours,
      'h',
      duration.inMinutes % 60,
      'm',
    ),
    Duration(inMinutes: final minutes && > 0) => said(
      minutes,
      'm',
      duration.inSeconds % 60,
      's',
    ),
    Duration(inSeconds: 0, inMilliseconds: final few && > 0) => '${few}ms',
    _ => '${duration.inSeconds}s',
  };
}

/// [limit] in words: its minutes, as `10 minutes`, its seconds, as `30 s`,
/// for one shorter than a minute, or, shorter than a second, `300 ms`.
String limitWords(Duration limit) => switch (limit) {
  Duration(inMinutes: 1) => '1 minute',
  Duration(inMinutes: final minutes && > 0) => '$minutes minutes',
  Duration(inSeconds: 0, inMilliseconds: final few && > 0) => '$few ms',
  _ => '${limit.inSeconds} s',
};
