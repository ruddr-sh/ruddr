import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:test/test.dart';

import '../support/executables.dart' show copyExecutable, writeExecutable;

/// The hc Ruddr is tested with, given where a test or a runner asks
/// (S602): `tool/hc_fetch.sh` reads its version and its sum for this
/// machine from `config/hc.txt`, downloads that release's archive, checks
/// it against the sum, and gives its hc in the folder named, printing its
/// path. A copy of the script runs beside an hc.txt of the test's own, a
/// curl that stands in for hc's releases serves archives the test made,
/// and no release is downloaded.
void main() {
  group(
    'Given an hc.txt naming hc 9.9.9 with the sum of its archive for this machine, and the releases serving that archive,',
    () {
      late _Releases releases;

      setUpAll(() async {
        releases = await _Releases.make();
        final archive = await releases.serve('9.9.9');
        await releases.writeHcTxt(
          'version 9.9.9\n${releases.target} ${await _sumOf(archive)}\n',
        );
      });

      group('when it gives hc in an empty folder,', () {
        late ProcessResult result;
        late String folder;

        setUpAll(() async {
          folder = '${releases.root}/given';
          result = await releases.fetch([folder]);
        });

        test('then it prints the path of the folder\'s hc.', () {
          expect(
            [result.exitCode, '${result.stdout}'.trim()],
            [
              0,
              '$folder/hc',
            ],
          );
        });

        test('then that hc says it is hc 9.9.9.', () async {
          expect(await _versionOf('$folder/hc'), 'hc 9.9.9');
        });

        test(
          'then it downloaded hc 9.9.9\'s archive for this machine from hc\'s releases, once, and kept none of it but hc.',
          () {
            expect(
              [
                releases.downloads,
                Directory(
                  folder,
                ).listSync().map((e) => e.uri.pathSegments.last).toSet(),
              ],
              [
                [
                  'https://releases.herdr.dev/core/9.9.9/herdr-core-${releases.target}.tar.gz',
                ],
                {'hc', 'herdr-core'},
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given an hc.txt naming hc 9.9.9 with a sum its archive doesn\'t have, and the releases serving that archive,',
    () {
      late _Releases releases;

      setUpAll(() async {
        releases = await _Releases.make();
        await releases.serve('9.9.9');
        await releases.writeHcTxt(
          'version 9.9.9\n${releases.target} ${'0' * 64}\n',
        );
      });

      group('when it gives hc in an empty folder,', () {
        late ProcessResult result;
        late String folder;

        setUpAll(() async {
          folder = '${releases.root}/given';
          result = await releases.fetch([folder]);
        });

        test('then it refuses, saying the download doesn\'t match.', () {
          expect(
            [result.exitCode, '${result.stdout}', '${result.stderr}'.trim()],
            [
              1,
              '',
              'hc_fetch.sh: the download of hc 9.9.9 for ${releases.target} '
                  'doesn\'t match config/hc.txt\'s sha256: nothing given',
            ],
          );
        });

        test('then the folder holds nothing of it.', () {
          expect(Directory(folder).listSync(), isEmpty);
        });
      });
    },
  );

  group(
    'Given an hc.txt naming hc 9.9.9 with the sum of its archive for this machine, and the releases cutting that archive\'s download midway,',
    () {
      late _Releases releases;

      setUpAll(() async {
        releases = await _Releases.make();
        final archive = await releases.serve('9.9.9');
        await releases.writeHcTxt(
          'version 9.9.9\n${releases.target} ${await _sumOf(archive)}\n',
        );
        await releases.cutMidway('9.9.9');
      });

      group('when it gives hc in an empty folder,', () {
        late ProcessResult result;
        late String folder;

        setUpAll(() async {
          folder = '${releases.root}/given';
          result = await releases.fetch([folder]);
        });

        test('then it refuses, saying the download failed.', () {
          expect(
            [result.exitCode, '${result.stdout}', '${result.stderr}'.trim()],
            [
              1,
              '',
              'hc_fetch.sh: downloading hc 9.9.9 for ${releases.target} '
                  'failed: nothing given',
            ],
          );
        });

        test('then the folder holds nothing of it.', () {
          expect(Directory(folder).listSync(), isEmpty);
        });
      });
    },
  );

  group(
    'Given a GitHub runner, an hc.txt naming hc 9.9.9 with the sum of its archive for this machine, and the releases losing the connection of its first download,',
    () {
      late _Releases releases;

      setUpAll(() async {
        releases = await _Releases.make();
        final archive = await releases.serve('9.9.9');
        await releases.writeHcTxt(
          'version 9.9.9\n${releases.target} ${await _sumOf(archive)}\n',
        );
        await releases.loseFirst();
      });

      group('when the runner is given hc,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await releases.runnerGives('hc');
        });

        test('then it downloads it once more, 10 s after (S694).', () {
          expect(releases.downloads, hasLength(2));
          expect(releases.waits, ['10']);
        });

        test('then the runner has hc 9.9.9 (S694).', () async {
          expect(result.exitCode, 0);
          expect(
            await _versionOf('${releases.root}/runner/hc/hc'),
            'hc 9.9.9',
          );
        });
      });
    },
  );

  group(
    'Given an hc.txt naming hc 9.9.9, and a folder whose hc already is hc 9.9.9,',
    () {
      late _Releases releases;
      late String folder;

      setUpAll(() async {
        releases = await _Releases.make();
        final archive = await releases.serve('9.9.9');
        await releases.writeHcTxt(
          'version 9.9.9\n${releases.target} ${await _sumOf(archive)}\n',
        );
        folder = '${releases.root}/given';
        writeExecutable('$folder/hc', _herdrCore('9.9.9'));
      });

      test(
        'when it gives hc in that folder, then it prints its hc and downloads nothing.',
        () async {
          final result = await releases.fetch([folder]);

          expect(
            [result.exitCode, '${result.stdout}'.trim(), releases.downloads],
            [0, '$folder/hc', isEmpty],
          );
        },
      );
    },
  );

  group(
    'Given an hc.txt naming hc 9.9.9, and the releases serving hc 8.8.8\'s archive,',
    () {
      late _Releases releases;
      late String sum;

      setUpAll(() async {
        releases = await _Releases.make();
        final older = await releases.serve('8.8.8');
        sum = await _sumOf(older);
        await releases.writeHcTxt(
          'version 9.9.9\n${releases.target} ${'0' * 64}\n',
        );
      });

      test(
        'when it gives hc 8.8.8 with that archive\'s sum, as a test of hc\'s update starts from, then the folder\'s hc is hc 8.8.8.',
        () async {
          final folder = '${releases.root}/given';
          final result = await releases.fetch([folder, '8.8.8', sum]);

          expect(
            [result.exitCode, await _versionOf('$folder/hc')],
            [0, 'hc 8.8.8'],
          );
        },
      );
    },
  );
}

/// A scratch copy of the script beside an hc.txt, and a curl first on its
/// PATH that serves the archives in its own folder by their names, as
/// hc's releases do by their URLs, writing down each URL it's asked, and
/// cuts the download of one marked cut ([cutMidway]) after its first
/// bytes, as curl ends a partial file, with 18, and finds no server the
/// first time once told to ([loseFirst]), as curl ends then, with 7; and
/// this repository's tool/ci/runner.sh, which gives a GitHub runner hc by
/// that script (mechanics only). Removed after the group that made it.
final class _Releases {
  _Releases._(this.root);

  static Future<_Releases> make() async {
    final root = (await Directory('/dev/shm').createTemp('s602.')).path;
    addTearDown(() => Directory(root).delete(recursive: true));
    copyExecutable(
      '${Directory.current.path}/tool/hc_fetch.sh',
      '$root/tool/hc_fetch.sh',
    );
    // As the repository holds the two, its server's folder being this one.
    copyExecutable(
      '${Directory.current.parent.path}/tool/ci/runner.sh',
      '$root/repository/tool/ci/runner.sh',
    );
    await Link('$root/repository/ruddr_server').create(root);
    writeExecutable(
      '$root/path/sleep',
      '#!/bin/sh\nprintf "%s\\n" "\$1" >> \'$root/waits\'\n',
    );
    writeExecutable(
      '$root/path/curl',
      '#!/bin/sh\n'
          '# -fsSL -o <file> <url>\n'
          'printf "%s\\n" "\$4" >> \'$root/downloads\'\n'
          'if [ -f \'$root/lose-first\' ]; then\n'
          '  rm \'$root/lose-first\'\n'
          '  exit 7\n'
          'fi\n'
          'name=\$(basename "\$4")\n'
          '[ -f \'$root/served/\'"\$name" ] || exit 22\n'
          'if [ -f \'$root/cut/\'"\$name" ]; then\n'
          '  head -c 64 \'$root/served/\'"\$name" > "\$3"\n'
          '  exit 18\n'
          'fi\n'
          'cp \'$root/served/\'"\$name" "\$3"\n',
    );
    return _Releases._(root);
  }

  final String root;

  /// This machine's target, as hc's releases name it.
  String get target {
    final arch = '${Process.runSync('uname', ['-m']).stdout}'.trim();
    return '${Platform.isMacOS ? 'macos' : 'linux'}-'
        '${arch == 'arm64' ? 'aarch64' : arch}';
  }

  /// Serves [version]'s archive for this machine, a herdr-core that says
  /// it is that hc. Returns its path.
  Future<String> serve(String version) async {
    final build = '$root/build-$version';
    writeExecutable('$build/herdr-core', _herdrCore(version));
    final archive = '$root/served-$version/herdr-core-$target.tar.gz';
    await Directory('$root/served').create(recursive: true);
    await Directory('$root/served-$version').create();
    final packed = await Process.run('tar', [
      '-czf',
      archive,
      '-C',
      build,
      'herdr-core',
    ]);
    if (packed.exitCode != 0) throw StateError('tar: ${packed.stderr}');
    await File(archive).copy('$root/served/herdr-core-$target.tar.gz');
    return archive;
  }

  /// Cuts each download of [version]'s archive for this machine midway.
  Future<void> cutMidway(String version) async {
    await Directory('$root/cut').create();
    await File('$root/cut/herdr-core-$target.tar.gz').writeAsString('');
  }

  /// Has the next download find no server.
  Future<void> loseFirst() => File('$root/lose-first').create();

  /// Gives [need] to a GitHub runner of its own by tool/ci/runner.sh, whose
  /// temporary folder is `runner/` here.
  Future<ProcessResult> runnerGives(String need) async {
    await Directory('$root/runner').create();
    return Process.run(
      '$root/repository/tool/ci/runner.sh',
      [need],
      environment: {
        'PATH': '$root/path:/usr/bin:/bin',
        'GITHUB_ACTIONS': 'true',
        'RUNNER_TEMP': '$root/runner',
        'GITHUB_PATH': '$root/runner/path',
        'GITHUB_ENV': '$root/runner/env',
      },
      includeParentEnvironment: false,
    );
  }

  /// How long each wait of a script was, in seconds, in order.
  List<String> get waits {
    final file = File('$root/waits');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  /// Writes the script's config/hc.txt as [text].
  Future<void> writeHcTxt(String text) async {
    await Directory('$root/config').create();
    await File('$root/config/hc.txt').writeAsString(text);
  }

  /// Each URL the releases were asked, in order.
  List<String> get downloads {
    final file = File('$root/downloads');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }

  /// Runs the script with [arguments], the stand-in curl first on PATH.
  Future<ProcessResult> fetch(List<String> arguments) => Process.run(
    '$root/tool/hc_fetch.sh',
    arguments,
    environment: {'PATH': '$root/path:/usr/bin:/bin'},
    includeParentEnvironment: false,
  );
}

/// A herdr-core that says it is hc [version], as hc's does.
String _herdrCore(String version) =>
    '#!/bin/sh\n[ "\$1" = --version ] && echo "hc $version"\n';

/// [path]'s sha256, in hex.
Future<String> _sumOf(String path) async =>
    '${sha256.convert(await File(path).readAsBytes())}';

/// What [hc] says of its version.
Future<String> _versionOf(String hc) async =>
    '${(await Process.run(hc, ['--version'])).stdout}'.trim();
