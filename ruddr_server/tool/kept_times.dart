import 'dart:io';

import 'package:ruddr_client/local_server.dart';

/// What [args] of a script that reads the server's kept times ask for: the
/// `--folder` of them, the installed server's [name] in its data folder by
/// default, and those since `--since`, a local time today as 07:00, else the
/// last [kept]. It says what's wrong with them, and exits, where neither is
/// one.
({String folder, DateTime since}) keptAsked(
  List<String> args, {
  required String name,
  required Duration kept,
}) {
  String? valueOf(String flag) {
    final at = args.indexOf(flag);
    return at >= 0 && at + 1 < args.length ? args[at + 1] : null;
  }

  final data = installedDataFolder(Platform.environment);
  final folder = valueOf('--folder') ?? (data == null ? null : '$data/$name');
  if (folder == null) {
    stderr.writeln('no data folder found: name one with --folder');
    exit(64);
  }
  final now = DateTime.now();
  final time = valueOf('--since');
  if (time == null) return (folder: folder, since: now.subtract(kept));
  final [hours, minutes] = [
    for (final part in time.split(':')) int.tryParse(part) ?? -1,
  ];
  if (hours < 0 || minutes < 0) {
    stderr.writeln('--since takes a time as 07:00');
    exit(64);
  }
  return (
    folder: folder,
    since: DateTime(now.year, now.month, now.day, hours, minutes),
  );
}

/// [value] in milliseconds, as a table shows it.
String ms(double value) => value.toStringAsFixed(value < 10 ? 1 : 0);
