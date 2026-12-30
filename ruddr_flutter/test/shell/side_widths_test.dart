import 'dart:convert';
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
        decision: 430.75,
        panel: 544.25,
        lane: 456.5,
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

    test(
      "holding a panel's width dragged to 1448, kept before a decision had its own, "
      'when it is read, '
      'then a page keeps that width, and a decision stands as wide as it is drawn (threads-lane/p1 A).',
      () async {
        await widths.file.parent.create(recursive: true);
        await widths.file.writeAsString(
          '{"rail": 272, "panel": 1448, "margin": 376, "reviewList": 272}',
        );

        final read = await widths.read();

        expect((read?.panel, read?.decision), (1448, SideWidths.drawnPanel));
      },
    );

    test(
      "holding a panel's width never dragged, kept before a decision had its own, "
      'when it is read, '
      'then a page stands as wide as it is drawn in its window (threads-lane/p1 A).',
      () async {
        await widths.file.parent.create(recursive: true);
        await widths.file.writeAsString(
          '{"rail": 300, "panel": 472, "margin": 376, "reviewList": 272}',
        );

        final read = await widths.read();

        expect(read, const SideWidths(rail: 300));
      },
    );

    test(
      "holding a decision's and a panel's widths, kept before Threads had a lane, "
      'when it is read, '
      'then it gives those widths, the lane as wide as it is drawn (threads-lane/p1 A).',
      () async {
        await widths.file.parent.create(recursive: true);
        await widths.file.writeAsString(
          '{"rail": 272, "panel": 1448, "decision": 520, "margin": 376, "reviewList": 272}',
        );

        final read = await widths.read();

        expect(read, const SideWidths(panel: 1448, decision: 520));
        expect(read?.lane, SideWidths.laneLeast);
      },
    );

    test(
      "when a page's width dragged to a decision's as drawn is kept and read back, "
      'then the page keeps it, as any other width you drag it to (threads-lane/p1 A).',
      () async {
        await widths.write(const SideWidths(panel: SideWidths.drawnPanel));

        final read = await widths.read();

        expect(read?.panel, SideWidths.drawnPanel);
      },
    );

    test(
      "when a page's width never dragged is kept and read back, "
      'then the page still stands as wide as it is drawn in its window (threads-lane/p1 A).',
      () async {
        await widths.write(const SideWidths(rail: 300));

        final read = await widths.read();

        expect(read, const SideWidths(rail: 300));
      },
    );

    test(
      "when a decision's width is kept with a page's never dragged, "
      'then what it holds has a number for the panel, as a Ruddr before the two widths reads.',
      () async {
        await widths.write(const SideWidths(decision: 520));

        final held = jsonDecode(await widths.file.readAsString()) as Map;

        expect((held['panel'], held['decision']), (SideWidths.drawnPanel, 520));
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
