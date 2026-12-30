import 'dart:io';

import 'package:ruddr_server/src/ends_in_time.dart';

/// A process that is gone in time (S983; [EndsInTime]), its loop held for good
/// by one piece of work once it wrote `held` in its folder. It asks to end by
/// itself with the code its first argument is, within the seconds its second
/// is.
Future<void> main(List<String> args) async {
  final [code, seconds] = [for (final arg in args) int.parse(arg)];
  final inTime = await EndsInTime.start();
  inTime.ends(code, within: Duration(seconds: seconds));
  File('held').writeAsStringSync('');
  while (true) {}
}
