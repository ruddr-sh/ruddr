/// [duration] as a log line says it, to the second: `45s`, `3m`, `3m 12s`.
String saidDuration(Duration duration) {
  final seconds = duration.inSeconds;
  return seconds < 60
      ? '${seconds}s'
      : '${seconds ~/ 60}m${seconds % 60 == 0 ? '' : ' ${seconds % 60}s'}';
}
