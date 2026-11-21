// Each call's times, as the server kept them (S155; CallTimes): by call,
// how many, the median, the 95th percentile and the slowest, in
// milliseconds, the slowest first.
//
//   dart run tool/call_times.dart [--since 07:00] [--folder <its call-times>]
//
// --since is a local time today, else the last 24 hours; --folder is the
// installed server's `call-times`, in its data folder, by default.
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_server/src/timing/call_times.dart';

Future<void> main(List<String> args) async {
  String? valueOf(String flag) {
    final at = args.indexOf(flag);
    return at >= 0 && at + 1 < args.length ? args[at + 1] : null;
  }

  final data = installedDataFolder(Platform.environment);
  final folder =
      valueOf('--folder') ?? (data == null ? null : '$data/call-times');
  if (folder == null) {
    stderr.writeln('no data folder found: name one with --folder');
    exit(64);
  }
  final now = DateTime.now();
  final DateTime since;
  if (valueOf('--since') case final time?) {
    final [hours, minutes] = [
      for (final part in time.split(':')) int.tryParse(part) ?? -1,
    ];
    if (hours < 0 || minutes < 0) {
      stderr.writeln('--since takes a time as 07:00');
      exit(64);
    }
    since = DateTime(now.year, now.month, now.day, hours, minutes);
  } else {
    since = now.subtract(const Duration(hours: 24));
  }
  final times = await CallTimes.read(folder, since: since);
  final rows = [
    for (final MapEntry(key: call, value: each) in times.entries)
      (call: call, spread: spreadOf(each)!),
  ]..sort((a, b) => b.spread.slowest.compareTo(a.spread.slowest));
  String ms(double value) => value.toStringAsFixed(value < 10 ? 1 : 0);
  final width = rows.fold(
    4,
    (most, row) => row.call.length > most ? row.call.length : most,
  );
  stdout.writeln(
    '${'call'.padRight(width)}  ${'calls'.padLeft(6)}  ${'median'.padLeft(7)}  '
    '${'p95'.padLeft(7)}  ${'slowest'.padLeft(8)}',
  );
  for (final (:call, :spread) in rows) {
    stdout.writeln(
      '${call.padRight(width)}  ${'${spread.count}'.padLeft(6)}  '
      '${ms(spread.median).padLeft(7)}  ${ms(spread.p95).padLeft(7)}  '
      '${ms(spread.slowest).padLeft(8)}',
    );
  }
}
