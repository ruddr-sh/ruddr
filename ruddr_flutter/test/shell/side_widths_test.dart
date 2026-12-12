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
      const kept = SideWidths(
        rail: 235.5,
        panel: 544.25,
        margin: 300.5,
        reviewList: 310.5,
      );

      await widths.write(kept);
      final read = await widths.read();

      expect(read, kept);
    });

    test(
      "holding a rail's and a panel's widths, kept before a page's "
      "margin's, "
      'when it is read, '
      'then it gives those widths, the margin as wide as it is drawn.',
      () async {
        await widths.file.parent.create(recursive: true);
        await widths.file.writeAsString('{"rail": 240, "panel": 500}');

        final read = await widths.read();

        expect(read, const SideWidths(rail: 240, panel: 500));
        expect(read?.margin, SideWidths.drawnMargin);
      },
    );

    test(
      "holding a rail's, a panel's and a page's margin's widths, kept before a review's list's, "
      'when it is read, '
      'then it gives those widths, the list as wide as it is drawn.',
      () async {
        await widths.file.parent.create(recursive: true);
        await widths.file.writeAsString(
          '{"rail": 240, "panel": 500, "margin": 300}',
        );

        final read = await widths.read();

        expect(read, const SideWidths(rail: 240, panel: 500, margin: 300));
        expect(read?.reviewList, SideWidths.drawnReviewList);
      },
    );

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
