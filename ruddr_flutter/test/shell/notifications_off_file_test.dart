import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/notifications_off.dart';

// What a device keeps of its notifications being off (A599), in its file.

void main() {
  late File file;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('ruddr-off-');
    addTearDown(() => folder.delete(recursive: true));
    file = File('${folder.path}/ruddr/notifications_off.json');
  });

  test('Given a device that keeps nothing of its notifications, '
      'when you close the line that they are off, put Ruddr away at 14:31 and it starts again, '
      'then it reads the line closed, and Ruddr away since 14:31.', () async {
    final away = DateTime(2026, 11, 6, 14, 31);
    final kept = OffKeptFile(file)
      ..keep(OffKept(line: OffLine.closed, away: away));
    await kept.written;

    final read = await OffKeptFile(file).read();

    expect(
      (line: read.line, away: read.away?.isAtSameMomentAs(away)),
      (line: OffLine.closed, away: true),
    );
  });

  test('Given a file of it that holds something else, '
      'when Ruddr starts, '
      'then nothing is said yet, nor Ruddr away.', () async {
    await file.create(recursive: true);
    await file.writeAsString('[1, 2');

    final read = await OffKeptFile(file).read();

    expect(
      (line: read.line, away: read.away),
      (line: OffLine.unsaid, away: null),
    );
  });
}
