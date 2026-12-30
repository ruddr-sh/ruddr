import 'dart:io';

import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

import '../../../tool/notices.dart' show simpleIconsDrawn;
import '../support/scratch_files.dart' show newScratch;

/// The NOTICES of the server's bundle, as build_bundle.sh has
/// tool/notices.dart write it from a checkout's locks (S584).
void main() {
  group(
    'Given a checkout with its server\'s and its agents\' CLI\'s packages fetched, each where its lock puts it,',
    () {
      late String checkout;
      late Map<String, Set<String>> locked;
      late Set<String> released;

      setUpAll(() async {
        checkout = await newScratch('notices');
        await _linkCheckout(checkout, apart: {'ruddr_server', 'ruddr_client'});
        // The server's lock is the repository's. The CLI has none there: a
        // build makes its own.
        await File(
          'pubspec.lock',
        ).copy('$checkout/ruddr_server/pubspec.lock');
        locked = {};
        released = {};
        for (final package in ['ruddr_server', 'ruddr_client']) {
          await _fetchPackages('$checkout/$package');
          final lock = File('$checkout/$package/pubspec.lock');
          for (final held in RegExp(
            r'^  (\w+):\n(?:    .*\n)*?    version: "(.+)"$',
            multiLine: true,
          ).allMatches(lock.readAsStringSync())) {
            (locked[held[1]!] ??= {}).add(held[2]!);
          }
          released.addAll(await _releasedBy('$checkout/$package'));
        }
      });

      group('when a build writes its NOTICES,', () {
        late ProcessResult ran;
        late List<({List<String> names, String text})> notices;

        setUpAll(() async {
          final out = '$checkout/NOTICES';
          ran = await Process.run(Platform.resolvedExecutable, [
            'run',
            'tool/notices.dart',
            'server',
            '--out',
            out,
          ], workingDirectory: checkout);
          notices = [
            for (final notice in File(
              out,
            ).readAsStringSync().split('\n${'-' * 80}\n'))
              (
                names: notice.substring(0, notice.indexOf('\n\n')).split('\n'),
                text: notice.substring(notice.indexOf('\n\n') + 2),
              ),
          ];
        });

        /// The texts under [name].
        List<String> of(String name) => [
          for (final (:names, :text) in notices)
            if (names.contains(name)) text,
        ];

        test('then it succeeds.', () {
          expect(ran.exitCode, 0, reason: '${ran.stderr}');
        });

        test(
          'then serverpod\'s says where its source is, at the version carried, and holds its whole licence.',
          () {
            final version = locked['serverpod']!.single;
            expect(
              of('serverpod').first,
              allOf(
                contains(
                  'https://pub.dev/api/archives/serverpod-$version.tar.gz',
                ),
                contains('Server Side Public License\n'),
                contains('13. Offering the Program as a Service.'),
                contains('END OF TERMS AND CONDITIONS'),
              ),
            );
          },
        );

        test('then hc_client\'s licence and its NOTICE stand.', () {
          expect(of('hc_client'), [
            contains('Apache License\n'),
            contains('an independent client of herdr-core'),
          ]);
        });

        test(
          'then of the packages locked, it names those that pub itself says a release takes, and none that only development does.',
          () {
            final named = {for (final (:names, text: _) in notices) ...names};
            expect(named.intersection(locked.keys.toSet()), released);
          },
        );

        test(
          'then the libraries it carries have theirs: iroh\'s crates, SQLite and relic\'s Zig.',
          () {
            expect(
              {
                for (final name in ['tokio', 'SQLite', 'zio', 'tls.zig'])
                  name: of(name).length,
              },
              {'tokio': 1, 'SQLite': 1, 'zio': 1, 'tls.zig': 1},
            );
            expect(
              of('SQLite').single,
              contains('The author disclaims copyright to this source code'),
            );
          },
        );

        test(
          'then zlib.js, which archive\'s inflate is from, has its copyright and its whole permission.',
          () {
            expect(
              of('zlib.js').single,
              allOf(
                contains('Copyright (c) 2012 imaya'),
                contains('Permission is hereby granted, free of charge'),
                contains('THE SOFTWARE IS PROVIDED "AS IS"'),
              ),
            );
          },
        );

        test(
          'then Simple Icons\' stand at each version that a mark is drawn from, and at no other.',
          () {
            final drawn = simpleIconsDrawn('..');

            expect(drawn, isNotEmpty);
            expect({
              for (final text in of('Simple Icons'))
                RegExp(r'^Of Simple Icons ([\d.]+):').firstMatch(text)?[1],
            }, drawn);
          },
        );

        test(
          'then the letters it draws a page\'s pictures in have theirs: Geist, Geist Mono, JetBrains Mono and Literata (A633).',
          () {
            expect(
              [
                for (final family in [
                  'Geist',
                  'Geist Mono',
                  'JetBrains Mono',
                  'Literata',
                ])
                  of(family),
              ],
              everyElement([contains('SIL OPEN FONT LICENSE Version 1.1')]),
            );
          },
        );

        test(
          'then SQLite\'s names the version that the library the server carries says it is.',
          () {
            expect(
              of('SQLite').single,
              startsWith(
                'Of SQLite ${sqlite3.version.libVersion}, in sqlite3 ',
              ),
            );
          },
        );

        test(
          'then each text stands once, lru\'s naming both what SQLite\'s pool and iroh carry of it.',
          () {
            final seen = <String>{};
            expect([
              for (final (:names, :text) in notices)
                if (!seen.add(_wordsOf(text))) names.first,
            ], isEmpty);
            expect(
              of('lru').single.split('\n').first,
              allOf(
                matches(RegExp(r'lru [\d.]+, in sqlite3_connection_pool ')),
                matches(RegExp(r'lru [\d.]+, in iroh_quic ')),
              ),
            );
          },
        );

        test(
          'then each that says what package carries it names a version its lock holds.',
          () {
            expect({
              for (final (names: _, :text) in notices)
                if (text.startsWith('Of '))
                  for (final carried in RegExp(
                    r' in ([a-z_0-9]+) ([^;:\s]+)[;:]',
                  ).allMatches(text.split('\n').first))
                    if (!(locked[carried[1]] ?? {}).contains(carried[2]))
                      carried[0],
            }, isEmpty);
          },
        );
      });
    },
  );
}

/// Makes [checkout] this repository's, by links to all it holds, so a fetch
/// there writes nothing here: the packages [apart] are folders of their own,
/// linked file by file, with no lock and nothing fetched.
Future<void> _linkCheckout(
  String checkout, {
  required Set<String> apart,
}) async {
  final repository = Directory.current.parent.path;
  Future<void> link(String folder, Set<String> without) async {
    await Directory('$checkout/$folder').create(recursive: true);
    for (final entry in Directory('$repository/$folder').listSync()) {
      final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (name.startsWith('.') || without.contains(name)) continue;
      await Link('$checkout/$folder/$name').create(entry.path);
    }
  }

  await link('.', apart);
  for (final package in apart) {
    await link(package, const {'pubspec.lock'});
  }
}

/// Fetches the packages of the one in [folder] from this machine's cache.
Future<void> _fetchPackages(String folder) async {
  final got = await Process.run(Platform.resolvedExecutable, [
    'pub',
    'get',
    '--offline',
  ], workingDirectory: folder);
  if (got.exitCode != 0) throw StateError('$folder: ${got.stderr}');
}

/// The packages that the one in [folder] takes outside its development, as pub
/// lists them.
Future<Set<String>> _releasedBy(String folder) async {
  final listed = await Process.run(Platform.resolvedExecutable, [
    'pub',
    'deps',
    '--no-dev',
    '--style=compact',
  ], workingDirectory: folder);
  if (listed.exitCode != 0) throw StateError('$folder: ${listed.stderr}');
  return {
    for (final package in RegExp(
      r'^- (\w+) ',
      multiLine: true,
    ).allMatches('${listed.stdout}'))
      package[1]!,
  };
}

/// The words of a notice's [text], without the line that says what it's of.
String _wordsOf(String text) => text
    .replaceFirst(RegExp(r'^Of .+:\n\n'), '')
    .split(RegExp(r'\s+'))
    .join(' ')
    .trim();
