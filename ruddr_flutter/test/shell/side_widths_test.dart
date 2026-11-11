import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

void main() {
  group('Given a widths file in a folder of its own,', () {
    late Directory folder;
    late SideWidthsFile widths;

    setUp(() async {
      folder = await Directory.systemTemp.createTemp('ruddr-widths');
      widths = SideWidthsFile(File('${folder.path}/ruddr/widths.json'));
    });

    tearDown(() => folder.delete(recursive: true));

    test('with nothing kept in it, '
        'when it is read, '
        'then it gives no widths.', () async {
      final read = await widths.read();

      expect(read, isNull);
    });

    test('when widths are kept and read back, '
        'then it gives those widths.', () async {
      const kept = SideWidths(rail: 235.5, panel: 544.25);

      await widths.write(kept);
      final read = await widths.read();

      expect(read, kept);
    });

    test('holding what are no widths, '
        'when it is read, '
        'then it gives no widths.', () async {
      await widths.file.parent.create(recursive: true);
      await widths.file.writeAsString('{"rail": 240');

      final read = await widths.read();

      expect(read, isNull);
    });
  });
}
