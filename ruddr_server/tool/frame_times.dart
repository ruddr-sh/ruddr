// What each paired device counted of its frames as you scrolled, as the
// server kept them (S965; FrameTimes): by device, then by view, the one with
// the most of its frames late first, how many stretches of scrolling it told,
// their frames, how many of those were late, and the middle and the slowest
// of each stretch's longest frame, build and raster, in milliseconds. A page
// tells no build and no raster: its web view draws it.
//
//   dart run tool/frame_times.dart [--since 07:00] [--folder <its frame-times>]
//
// --since is a local time today, else the last week; --folder is the
// installed server's `frame-times`, in its data folder, by default.
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/timing/call_times.dart' show CallSpread;
import 'package:ruddr_server/src/timing/frame_times.dart';

import 'kept_times.dart';

Future<void> main(List<String> args) async {
  final (:folder, :since) = keptAsked(
    args,
    name: 'frame-times',
    kept: FrameTimes.kept,
  );
  final views = framesBy(await FrameTimes.read(folder, since: since));
  if (views.isEmpty) {
    stdout.writeln('no device told of its frames since $since');
    return;
  }
  String of(CallSpread? spread) =>
      spread == null ? '-' : '${ms(spread.median)} / ${ms(spread.slowest)}';
  final rows = [
    [
      'view',
      'stretches',
      'frames',
      'late',
      '',
      'frame, mid / slowest',
      'build',
      'raster',
    ],
    for (final each in views)
      [
        switch (each.sheet) {
          null || SheetOver.unknown => each.view.name,
          SheetOver.over => '${each.view.name}, a sheet over it',
          SheetOver.under => '${each.view.name}, in a sheet',
        },
        '${each.stretches}',
        '${each.frames}',
        '${each.late}',
        '${(100 * each.late / each.frames).toStringAsFixed(1)}%',
        of(each.frame),
        of(each.build),
        of(each.raster),
      ],
  ];
  final widths = [
    for (var column = 0; column < rows.first.length; column++)
      rows.fold(
        0,
        (most, row) => row[column].length > most ? row[column].length : most,
      ),
  ];
  void write(List<String> row) => stdout.writeln(
    [
      for (final (column, cell) in row.indexed)
        column == 0
            ? cell.padRight(widths[column])
            : cell.padLeft(widths[column]),
    ].join('  '),
  );
  int? device;
  for (final (index, each) in views.indexed) {
    if (each.device != device) {
      if (device != null) stdout.writeln();
      device = each.device;
      stdout.writeln(
        '${each.model ?? 'device'} (${each.system.name}, app $device)',
      );
      write(rows.first);
    }
    write(rows[index + 1]);
  }
}
