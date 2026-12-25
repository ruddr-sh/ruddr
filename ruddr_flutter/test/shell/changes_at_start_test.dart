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
          'version': change.version,
        },
    ]);

/// The release [version]'s [lines] and its [rest] as `bake --release` writes
/// them (S590), each a new one named by its text.
List<Map<String, Object?>> bakedRelease(
  String version, {
  required String at,
  required List<String> lines,
  List<String> rest = const [],
}) => [
  for (final line in lines)
    {
      'file': version,
      'unit': '',
      'type': 'feat',
      'text': line,
      'commit': null,
      'at': at,
      'only': null,
      'version': version,
      'release': 'line',
    },
  for (final (index, change) in rest.indexed)
    {
      'file': '2027010${index + 1}100000-L80.md',
      'unit': 'L80',
      'type': 'feat',
      'text': change,
      'commit': null,
      'at': at,
      'only': null,
      'version': version,
      'release': 'rest',
    },
];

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
const l90 = Change(
  file: '20261111130000-L90.md',
  kind: ChangeKind.fixed,
  text: 'Keeps the window\'s buttons beside the rail on a Mac.',
  only: ChangeOnly.macOS,
);
const l91 = Change(
  file: '20261111140000-L91.md',
  kind: ChangeKind.fixed,
  text: 'Keeps the window\'s size between starts on Linux.',
  only: ChangeOnly.linux,
);
const l92 = Change(
  file: '20261111150000-L92.md',
  kind: ChangeKind.added,
  text: 'Opens the chat you\'re on in a window of its own.',
  only: ChangeOnly.desktop,
);

/// The server's, as it says it runs them: S86 and S83 new, and S72, which
/// landed with the client too, so the app carries it as well.
final s86 = Change(
  file: '20261112175104-S86.md',
  kind: ChangeKind.added,
  text: 'Lets a check name its one answer.',
  at: DateTime.utc(2026, 11, 12, 17, 51),
  server: true,
);
final s83 = Change(
  file: '20261112174303-S83.md',
  kind: ChangeKind.added,
  text: 'Lets an agent take back a page it opened by mistake.',
  at: DateTime.utc(2026, 11, 12, 17, 43),
  server: true,
);
final s72 = Change(
  file: '20261111185907-S72.md',
  kind: ChangeKind.added,
  text: 'Carries a message\'s images to its agent as files.',
  at: DateTime.utc(2026, 11, 11, 18, 59),
  server: true,
);

/// The server's, which it runs once it's installed anew.
final s88 = Change(
  file: '20261112192552-S88.md',
  kind: ChangeKind.fixed,
  text: 'Reads a message another session sends as that session\'s.',
  at: DateTime.utc(2026, 11, 12, 19, 25),
  server: true,
);

/// S72 as the app's asset carries it.
const s72InApp = Change(
  file: '20261111185907-S72.md',
  kind: ChangeKind.added,
  text: 'Carries a message\'s images to its agent as files.',
);

/// [node] as its build and its changes' units, in order, the server's
/// starred: `b2: L81 S86* L79`.
String? describe(ChangeNode? node) => switch (node) {
  final node? =>
    '${node.build}: '
        '${[for (final c in node.changes) '${c.file.split('-').last.split('.').first}${c.server ? '*' : ''}'].join(' ')}',
  null => null,
};

/// Changes' nodes as [describe] gives each.
List<String?> nodesOf(KnownChanges start) => [
  for (final node in start.nodes) describe(node),
];

final firstRan = DateTime.utc(2026, 11, 12, 18);
final nextRan = DateTime.utc(2026, 11, 12, 21);
final laterRan = DateTime.utc(2026, 11, 12, 23);

void main() {
  late Directory folder;
  late BuildsFile kept;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('ruddr-builds');
    kept = BuildsFile(File('${folder.path}/builds.json'));
  });

  tearDown(() => folder.delete(recursive: true));

  group('Given a device that ran no build yet,', () {
    late KnownChanges start;

    setUp(() async {
      start = await KnownChanges.load(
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
      expect((await kept.read()).builds, [
        RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file, l79.file]),
      ]);
    });

    test('when b1 starts carrying L80 and L79, '
        'then Changes has b1\'s node alone, with both, the new first.', () {
      expect(nodesOf(start), ['b1: L80 L79']);
    });
  });

  group("Given a device where b1 ran, and no server of Ruddr's answered,", () {
    Future<KnownChanges> starts(String build) => KnownChanges.load(
      build: build,
      asset: bakedAsset([l80]),
      kept: kept,
      now: firstRan,
      platform: TargetPlatform.windows,
    );
    late KnownChanges first;

    setUp(() async => first = await starts('b1'));

    test('when b1 starts again, '
        'then no server has answered here yet, still (A523).', () async {
      final again = await starts('b1');

      expect(again.awaitsServer, isTrue);
    });

    test('when b2 starts in its place, '
        'then no server has answered here yet, still (A523).', () async {
      final next = await starts('b2');

      expect(next.awaitsServer, isTrue);
    });

    test('when a server answers with what it runs, and b1 starts again, '
        'then one has answered here (A523).', () async {
      const runs = ServerChanges(build: 'b1', changes: []);
      await first.heard(runs).keepIn(kept);

      final again = await starts('b1');

      expect(again.awaitsServer, isFalse);
    });

    test(
      "when a server that can't say what it runs answers, and b1 starts again, "
      'then one has answered here (A523).',
      () async {
        await first.unsaid().keepIn(kept);

        final again = await starts('b1');

        expect(again.awaitsServer, isFalse);
      },
    );
  });

  group(
    "Given a Mac that ran no build yet, and b1's download, which keeps nothing,",
    () {
      late KnownChanges start;

      setUp(() async {
        start = await KnownChanges.load(
          build: 'b1',
          asset: bakedAsset([l80]),
          kept: kept,
          now: firstRan,
          platform: TargetPlatform.macOS,
          keeps: false,
        );
      });

      test('when it starts from Downloads, '
          'then no server has answered here yet (L561, A523).', () {
        expect(start.awaitsServer, isTrue);
      });

      test('when it starts from Downloads, '
          'then the device keeps no build of it (A408).', () async {
        expect((await kept.read()).builds, isEmpty);
      });
    },
  );

  group(
    "Given a Mac that ran b1, which carried L80, and b2's download, which keeps nothing,",
    () {
      final b1 = RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]);
      late KnownChanges start;

      setUp(() async {
        await kept.write(KeptBuilds(builds: [b1]));
        start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.macOS,
          keeps: false,
        );
      });

      test(
        'when it starts from Downloads carrying L81 and L80, '
        'then a server is taken to have answered here before (L561, A523).',
        () {
          expect(start.awaitsServer, isFalse);
        },
      );

      test('when it starts from Downloads carrying L81 and L80, '
          "then What's new shows nothing (A408).", () {
        expect(start.newsNode, isNull);
      });

      test('when it starts from Downloads carrying L81 and L80, '
          'then the device keeps b1 alone, as it was (A408).', () async {
        expect((await kept.read()).builds, [b1]);
      });
    },
  );

  group('Given a device that ran b1, which carried L80,', () {
    setUp(() async {
      await kept.write(
        KeptBuilds(
          builds: [
            RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
          ],
        ),
      );
    });

    group('when b2 starts carrying L79, L81 and L80,', () {
      late KnownChanges start;

      setUp(() async {
        start = await KnownChanges.load(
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
          expect((await kept.read()).builds, [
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
      Future<KnownChanges> startB2() => KnownChanges.load(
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
      late KnownChanges start;

      setUp(() async {
        start = await KnownChanges.load(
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
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l56, l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      expect(start.newsNode?.changes, [l81]);
    });

    test('when b2 starts on the phone carrying L92, for the desktop alone, '
        'and L81, '
        'then What\'s new shows L81 alone (S593).', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l92, l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.android,
      );

      expect(start.newsNode?.changes, [l81]);
    });

    test(
      'when b2 starts on a Mac carrying L92, for the desktop alone, and L81, '
      'then What\'s new shows L92 and L81 (S593).',
      () async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l92, l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.macOS,
        );

        expect(start.newsNode?.changes, [l92, l81]);
      },
    );

    test('when b2 starts on the phone carrying L56, for the phone alone, and '
        'L81, '
        'then What\'s new shows L56 and L81.', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l56, l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.android,
      );

      expect(start.newsNode?.changes, [l56, l81]);
    });

    test(
      'when b2 starts on an iPhone carrying L56, for the phone alone, and L81, '
      "then What's new shows L56 and L81, as on Android (S548).",
      () async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l56, l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.iOS,
        );

        expect(start.newsNode?.changes, [l56, l81]);
      },
    );

    test('when b2 starts on a Mac carrying L90, for macOS alone, and L81, '
        'then What\'s new shows L81 and L90.', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l90, l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.macOS,
      );

      expect(start.newsNode?.changes, [l81, l90]);
    });

    test('when b2 starts on Windows carrying L90, for macOS alone, and L81, '
        'then What\'s new shows L81 alone.', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l90, l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      expect(start.newsNode?.changes, [l81]);
    });

    test(
      'when b2 starts on Linux carrying L91, for Linux alone, L90, for macOS alone, and L81, '
      'then What\'s new shows L81 and L91.',
      () async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l91, l90, l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.linux,
        );

        expect(start.newsNode?.changes, [l81, l91]);
      },
    );

    test('when b2 starts without its asset, as a build of your own, '
        'then it shows nothing and the device keeps b1 alone.', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: () async => null,
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      final builds = (await kept.read()).builds;

      expect(start.newsNode, isNull);
      expect(builds, [
        RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
      ]);
    });
  });

  // The versions an install takes once a release is cut (S590).
  group('Given a device that ran b1, which carried L80 in 1.0.0,', () {
    setUp(() async {
      await kept.write(
        KeptBuilds(
          builds: [
            RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
          ],
        ),
      );
    });

    Change changeIn(String version, {required String file}) => Change(
      file: file,
      kind: ChangeKind.fixed,
      text: 'Fixes what $version fixes.',
      version: version,
    );

    test('when b2 starts carrying changes of 1.1.0-4, 1.1.0-14 and 1.0.1-3, '
        "then What's new names it 1.1.0-14.", () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([
          changeIn('1.1.0-4', file: '20270105100000-L81.md'),
          changeIn('1.1.0-14', file: '20270115100000-L82.md'),
          changeIn('1.0.1-3', file: '20270103100000-L83.md'),
        ]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      expect(start.newsNode?.name, '1.1.0-14');
    });

    test(
      'when b2 starts carrying changes of 1.1.0-4, 1.1.0, 1.1.0-14 and 1.0.1-3, '
      "then What's new names it 1.1.0.",
      () async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([
            changeIn('1.1.0-4', file: '20270105100000-L81.md'),
            changeIn('1.1.0', file: '1.1.0'),
            changeIn('1.1.0-14', file: '20270115100000-L82.md'),
            changeIn('1.0.1-3', file: '20270103100000-L83.md'),
          ]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.windows,
        );

        expect(start.newsNode?.name, '1.1.0');
      },
    );
  });

  test('Given a device that first ran b1, the release 1.0.0, '
      'when b2, the release 1.1.0 of two lines and a rest of one, starts, '
      "then What's new shows 1.1.0's three alone, as 1.1.0.", () async {
    final release100 = bakedRelease(
      '1.0.0',
      at: '2026-12-30T12:00:00.000Z',
      lines: ["Opens your agents' chats.", 'Pairs your phone.'],
    );
    await KnownChanges.load(
      build: 'b1',
      asset: () async => jsonEncode(release100),
      kept: kept,
      now: firstRan,
      platform: TargetPlatform.windows,
    );

    final start = await KnownChanges.load(
      build: 'b2',
      asset: () async => jsonEncode([
        ...bakedRelease(
          '1.1.0',
          at: '2027-01-19T14:20:00.000Z',
          lines: ['Tells B.', 'Tells C.'],
          rest: ['Adds D.'],
        ),
        ...release100,
      ]),
      kept: kept,
      now: nextRan,
      platform: TargetPlatform.windows,
    );

    expect(
      (
        name: start.newsNode?.name,
        shows: [...?start.newsNode?.changes.map((c) => c.text)].join(' '),
      ),
      (name: '1.1.0', shows: 'Tells B. Tells C. Adds D.'),
    );
  });

  group('Given a device that ran b1, which carried L80, and heard the server '
      'before,', () {
    setUp(() async {
      await kept.write(
        KeptBuilds(
          builds: [
            RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
          ],
          heardServer: true,
        ),
      );
    });

    group('when b2 starts carrying L81 and L80, and the server says it runs '
        'S86 and S83,', () {
      late KnownChanges heard;

      setUp(() async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.windows,
        );
        heard = start.heard(ServerChanges(build: 's1', changes: [s86, s83]));
        await heard.keepIn(kept);
      });

      test('then What\'s new shows b2\'s node with L81, then S86 and S83 as '
          'the server\'s, the newest landing first.', () {
        expect(describe(heard.newsNode), 'b2: L81 S86* S83*');
      });

      test('then the device keeps S86 and S83 under b2.', () async {
        expect(
          (await kept.read()).builds.last,
          RanBuild(
            build: 'b2',
            firstRan: nextRan,
            files: [l81.file, s86.file, s83.file],
          ),
        );
      });

      test('then Changes says the server runs s1.', () {
        expect(heard.serverCommit, 's1');
      });
    });

    test('when b2 starts carrying L81, the server says it runs S86, and '
        'What\'s new shows them, '
        'then the server saying it again brings no news.', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );
      final said = ServerChanges(build: 's1', changes: [s86]);
      final shown = start.heard(said).shown();

      final again = shown.heard(said);

      expect((again.newsNode, again.newsHeard), (null, shown.newsHeard));
    });

    test('when b2 starts carrying L81 and the server says it runs S86, then '
        'b2 starts again and the server says the same, '
        'then What\'s new shows nothing the second time.', () async {
      final said = ServerChanges(build: 's1', changes: [s86]);
      Future<KnownChanges> startB2() => KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l81, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );
      await (await startB2()).heard(said).keepIn(kept);

      final again = (await startB2()).heard(said);

      expect(again.newsNode, isNull);
    });

    group('when b2 starts carrying L81 and L80, the server says it runs S86, '
        'then later, installed anew, S88 too,', () {
      late KnownChanges heard;

      setUp(() async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.windows,
        );
        final first = start.heard(ServerChanges(build: 's1', changes: [s86]));
        await first.keepIn(kept);
        heard = first.heard(ServerChanges(build: 's2', changes: [s88, s86]));
        await heard.keepIn(kept);
      });

      test('then What\'s new shows L81 and S86 alone.', () {
        expect(describe(heard.newsNode), 'b2: L81 S86*');
      });

      test('then Changes lists S88 under b2 at once.', () {
        expect(nodesOf(heard).first, 'b2: L81 S86* S88*');
      });

      test('then the device keeps S88 waiting for the next start.', () async {
        expect((await kept.read()).waiting, [s88.file]);
      });
    });

    group(
      "when b2 starts carrying L81 and L80, What's new opens with L81 and closes, and then the server's first answer says it runs S86,",
      () {
        late KnownChanges heard;

        setUp(() async {
          final start = await KnownChanges.load(
            build: 'b2',
            asset: bakedAsset([l81, l80]),
            kept: kept,
            now: nextRan,
            platform: TargetPlatform.windows,
          );
          final closed = start.started().opening().shown();
          heard = closed.heard(ServerChanges(build: 's1', changes: [s86]));
          await heard.keepIn(kept);
        });

        test(
          "then What's new shows nothing, opening no more this start (L437).",
          () {
            expect((heard.newsNode, heard.newsHeard), (null, 0));
          },
        );

        test('then Changes lists S86 under b2 at once.', () {
          expect(nodesOf(heard).first, 'b2: L81 S86*');
        });

        test('then the device keeps S86 waiting for the next start.', () async {
          expect((await kept.read()).waiting, [s86.file]);
        });
      },
    );

    test('when b2 starts carrying S72, and the server says it runs S72 too, '
        'then What\'s new shows S72 once, as the server\'s.', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([s72InApp, l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      final heard = start.heard(ServerChanges(build: 's1', changes: [s72]));

      expect(describe(heard.newsNode), 'b2: S72*');
    });

    test('when b2 starts carrying L80 alone, as a build with no entry of '
        'its own, and the server says it runs S86, '
        'then What\'s new shows b2\'s node with S86.', () async {
      final start = await KnownChanges.load(
        build: 'b2',
        asset: bakedAsset([l80]),
        kept: kept,
        now: nextRan,
        platform: TargetPlatform.windows,
      );

      final heard = start.heard(ServerChanges(build: 's1', changes: [s86]));

      expect(describe(heard.newsNode), 'b2: S86*');
    });
  });

  group('Given a device that ran b2, which carried L81, and heard S86 and '
      'S88 from the server, S88 after b2\'s start,', () {
    setUp(() async {
      await kept.write(
        KeptBuilds(
          builds: [
            RanBuild(
              build: 'b2',
              firstRan: nextRan,
              files: [l81.file, s86.file, s88.file],
            ),
          ],
          heardServer: true,
          waiting: [s88.file],
        ),
      );
    });

    group('when b2 starts again and the server says it runs S88 and S86,', () {
      late KnownChanges heard;

      setUp(() async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l81]),
          kept: kept,
          now: laterRan,
          platform: TargetPlatform.windows,
        );
        heard = start.heard(ServerChanges(build: 's2', changes: [s88, s86]));
        await heard.keepIn(kept);
      });

      test('then What\'s new shows S88.', () {
        expect(describe(heard.newsNode), 'b2: S88*');
      });

      test('then the device keeps nothing waiting.', () async {
        expect((await kept.read()).waiting, isEmpty);
      });
    });
  });

  group('Given a device that ran b1, which carried L80, and never heard a '
      'server,', () {
    setUp(() async {
      await kept.write(
        KeptBuilds(
          builds: [
            RanBuild(build: 'b1', firstRan: firstRan, files: [l80.file]),
          ],
        ),
      );
    });

    group('when b2 starts carrying L81 and L80, and the server says it runs '
        'S86,', () {
      late KnownChanges heard;

      setUp(() async {
        final start = await KnownChanges.load(
          build: 'b2',
          asset: bakedAsset([l81, l80]),
          kept: kept,
          now: nextRan,
          platform: TargetPlatform.windows,
        );
        heard = start.heard(ServerChanges(build: 's1', changes: [s86]));
        await heard.keepIn(kept);
      });

      test('then What\'s new shows L81 alone.', () {
        expect(describe(heard.newsNode), 'b2: L81');
      });

      test('then Changes lists S86 under b1, as before the builds it '
          'knows.', () {
        expect(nodesOf(heard), ['b2: L81', 'b1: L80 S86*']);
      });

      test('then the device keeps that it heard the server.', () async {
        expect((await kept.read()).heardServer, isTrue);
      });
    });
  });
}
