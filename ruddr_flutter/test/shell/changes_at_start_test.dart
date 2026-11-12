import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';

/// [changes] as `bake --for app` writes them in a build's asset.
Future<String?> Function() bakedAsset(List<Change> changes) =>
    () async => jsonEncode([
      for (final change in changes)
        {
          'file': change.file,
          'unit': change.file.split('-').last.split('.').first,
          'type': switch (change.kind) {
            ChangeKind.added => 'feat',
            ChangeKind.fixed => 'fix',
            ChangeKind.faster => 'perf',
            ChangeKind.changed => 'refactor',
          },
          'text': change.text,
          'commit': null,
          'at': null,
          'only': change.only?.name,
        },
    ]);

const l80 = Change(
  file: '20261112180501-L80.md',
  kind: ChangeKind.added,
  text: 'Moves the chats to their place between Chats and Projects.',
);
const l81 = Change(
  file: '20261112200638-L81.md',
  kind: ChangeKind.added,
  text: 'Orders the chat list by when a chat last had something for you.',
);
const l79 = Change(
  file: '20261112172216-L79.md',
  kind: ChangeKind.fixed,
  text: 'Wraps a long inline code span with the words around it.',
);
const l56 = Change(
  file: '20261111120000-L56.md',
  kind: ChangeKind.added,
  text: 'Opens a page on the phone.',
  only: ChangeOnly.phone,
);

/// [node] as its build and its changes' units, in order: `b2: L81 L79`.
String? describe(ChangeNode? node) => switch (node) {
  final node? =>
    '${node.build}: '
        '${[for (final c in node.changes) c.file.split('-').last.split('.').first].join(' ')}',
  null => null,
};

/// Changes' nodes as [describe] gives each.
List<String?> nodesOf(ChangesAtStart start) => [
  for (final node in start.nodes) describe(node),
];

final firstRan = DateTime.utc(2026, 11, 12, 18);
final nextRan = DateTime.utc(2026, 11, 12, 21);

void main() {
  late Directory folder;
  late BuildsFile kept;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('ruddr-builds');
    kept = BuildsFile(File('${folder.path}/builds.json'));
  });

  tearDown(() => folder.delete(recursive: true));

  group('Given a device that ran no build yet,', () {
    late ChangesAtStart start;

    setUp(() async {
      start = await ChangesAtStart.load(
        build: 'b1',
        asset: bakedAsset([l80, l79]),
        kept: kept,
        now: firstRan,
        platform: TargetPlatform.windows,
      );
    });

    test('when b1 starts carrying L80 and L79, '
        'then What\'s new shows nothing.', () {
      expect(start.newsNode, isNull);
    });

    test('when b1 starts carrying L80 and L79, '
        'then the device keeps b1 as bringing both.', () async {
      expect(await kept.read(), [
        RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file, l79.file]),
      ]);
    });

    test('when b1 starts carrying L80 and L79, '
        'then Changes has b1\'s node alone, with both, the new first.', () {
      expect(nodesOf(start), ['b1: L80 L79']);
    });
  });

  group('Given a device that ran b1, which carried L80,', () {
    setUp(() async {
      await kept.write([
        RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
      ]);
    });

    group('when b2 starts carrying L79, L81 and L80,', () {
      late ChangesAtStart start;

      setUp(() async {
        start = await ChangesAtStart.load(
          build: 'b2',
          asset: bakedAsset([l79, l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.windows,
        );
      });

      test('then What\'s new shows b2\'s node with L81 and L79, '
          'the new first.', () {
        expect(
          (node: describe(start.newsNode), running: start.newsNode?.running),
          (node: 'b2: L81 L79', running: true),
        );
      });

      test('then Changes has b2\'s node, then b1\'s, each with what it '
          'brought.', () {
        expect(nodesOf(start), ['b2: L81 L79', 'b1: L80']);
      });

      test(
        'then the device keeps b2 after b1, as bringing L79 and L81.',
        () async {
          expect(await kept.read(), [
            RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
            RanBuild(
              build: 'b2',
              firstRan: nextRan,
              files: [l79.file, l81.file],
            ),
          ]);
        },
      );
    });

    test('when b2 starts, then starts again, '
        'then What\'s new shows nothing the second time.', () async {
      Future<ChangesAtStart> startB2() => ChangesAtStart.load(
        build: 'b2',
        asset: bakedAsset([l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );
      await startB2();

      final again = await startB2();

      expect(again.newsNode, isNull);
    });

    group('when b2 starts carrying L80 alone, as a build with no entry of its '
        'own,', () {
      late ChangesAtStart start;

      setUp(() async {
        start = await ChangesAtStart.load(
          build: 'b2',
          asset: bakedAsset([l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.windows,
        );
      });

      test('then What\'s new shows nothing.', () {
        expect(start.newsNode, isNull);
      });

      test('then Changes draws no node for b2.', () {
        expect([for (final node in start.nodes) node.build], ['b1']);
      });
    });

    test('when b2 starts on Windows carrying L56, for the phone alone, and '
        'L81, '
        'then What\'s new shows L81 alone.', () async {
      final start = await ChangesAtStart.load(
        build: 'b2',
        asset: bakedAsset([l56, l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      expect(start.newsNode?.changes, [l81]);
    });

    test('when b2 starts on the phone carrying L56, for the phone alone, and '
        'L81, '
        'then What\'s new shows L56 and L81.', () async {
      final start = await ChangesAtStart.load(
        build: 'b2',
        asset: bakedAsset([l56, l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.android,
      );

      expect(start.newsNode?.changes, [l56, l81]);
    });

    test('when b2 starts without its asset, as a build of your own, '
        'then it shows nothing and the device keeps b1 alone.', () async {
      final start = await ChangesAtStart.load(
        build: 'b2',
        asset: () async => null,
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      final builds = await kept.read();

      expect(start.newsNode, isNull);
      expect(builds, [
        RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
      ]);
    });
  });
}
