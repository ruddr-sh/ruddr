// Each call's times, as the server kept them (S155; CallTimes): by call,
// how many, the median, the 95th percentile and the slowest, in
// milliseconds, the slowest first. Then the 20 slowest calls, each with
// where its time went (S629; CallTime): the chat it was for, a chat's
// call's (L589), each lock it waited for, by name, its wait for a long
// read's turn, its files, its wait for the database's writer, its own
// statements, what none of them took, and how long the event loop was held
// meanwhile. Then the 20 longest times the event loop was held: a call that came meanwhile
// began only after, its own time short. Then the chats' models its devices'
// streams built (S342; ModelBuild), the 20 slowest first, each with its
// chat, its device and stream, its place in that stream, how its map's
// read went, and its whole time and each part's, in milliseconds.
//
//   dart run tool/call_times.dart [--since 07:00] [--folder <its call-times>]
//
// --since is a local time today, else the last 24 hours; --folder is the
// installed server's `call-times`, in its data folder, by default.
import 'dart:io';

import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/timing/model_build.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart' show MapRead;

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
  String timeOf(DateTime at) =>
      at.toLocal().toIso8601String().substring(11, 19);
  final calls = await CallTimes.readCalls(folder, since: since);
  if (calls.isNotEmpty) {
    calls.sort((a, b) => b.call.took.compareTo(a.call.took));
    stdout
      ..writeln()
      ..writeln('the slowest calls, and where each one\'s time went');
    for (final (:at, :call) in calls.take(20)) {
      stdout.writeln(
        '${timeOf(at)}  ${call.call.padRight(width)}  '
        '${'${call.took.inMilliseconds}'.padLeft(7)}  '
        '${call.chat == null ? '' : 'chat ${call.chat} · '}${call.words}',
      );
    }
  }
  final stalls = await CallTimes.readStalls(folder, since: since);
  if (stalls.isNotEmpty) {
    final all = stalls.fold(Duration.zero, (sum, stall) => sum + stall.took);
    stalls.sort((a, b) => b.took.compareTo(a.took));
    stdout
      ..writeln()
      ..writeln(
        'the event loop was held ${stalls.length} times, '
        '${all.inMilliseconds} ms in all, the longest first',
      );
    for (final (:at, :took) in stalls.take(20)) {
      stdout.writeln(
        '${timeOf(at)}  ${'${took.inMilliseconds}'.padLeft(7)}',
      );
    }
  }
  final builds = await CallTimes.readBuilds(folder, since: since);
  if (builds.isEmpty) return;
  final slowest = [...builds]
    ..sort((a, b) => b.build.took.compareTo(a.build.took));
  double msOf(Duration duration) => duration.inMicroseconds / 1000;
  final columns = [
    ('at', 8),
    ('chat', 5),
    ('device', 7),
    ('stream', 6),
    ('place', 5),
    ('map', 8),
    ('whole', 8),
    for (final part in BuildPart.values)
      (part.name, part.name.length < 6 ? 6 : part.name.length),
  ];
  String row(List<String> cells) => [
    for (final (index, (_, width)) in columns.indexed)
      index < 3 || index == 5
          ? cells[index].padRight(width)
          : cells[index].padLeft(width),
  ].join('  ');
  stdout
    ..writeln()
    ..writeln(
      'model builds: ${builds.length}, the '
      '${slowest.length < 20 ? slowest.length : 20} slowest first',
    )
    ..writeln(row([for (final (name, _) in columns) name]));
  for (final (:at, :build) in slowest.take(20)) {
    stdout.writeln(
      row([
        timeOf(at),
        '${build.chatId}',
        build.device ?? '-',
        '${build.stream}',
        '${build.place}',
        switch (build.map) {
          MapRead.kept => 'kept',
          MapRead.extended => 'extended',
          MapRead.cutAnew => 'cut anew',
        },
        ms(msOf(build.took)),
        for (final part in BuildPart.values) ms(msOf(build.of(part))),
      ]),
    );
  }
}
