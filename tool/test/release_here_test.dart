import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'support/changelog_repo.dart';

/// Linux's app of a release, built on a PC of ours (S951;
/// tool/ci/release_here.sh), with stand-ins for podman, whose container says
/// what it was given to build, and for curl, which has Flutter's list and its
/// archive.
void main() {
  group(
    'Given a checkout on the commit that cuts 1.1.0, with a file nobody committed, and a WebKit of a commit whose scripts differ in a comment,',
    () {
      late _Scene scene;
      late String release;

      setUpAll(() async {
        scene = await _Scene.make(container: _container, flutter: '3.44.4');
        await scene.commitWith(
          changelog: '# Changelog\n\n## 1.0.0-9\n',
          webKitScript: '# Builds it for a release.\nversion=2.54.5\n',
        );
        await scene.keepWebKit(from: await headCommit());
        await scene.commitWith(
          changelog: '# Changelog\n\n## 1.1.0\n\n## 1.0.0-9\n',
          webKitScript: '# Builds it for a walk too.\nversion=2.54.5\n',
        );
        release = await headCommit();
        write('ruddr_flutter/lib/draft.dart', 'void main() {}\n');
      });

      group('when 1.1.0 is built from it, over 1.0.0,', () {
        setUpAll(() async {
          await scene.walksHold(on: 'Ubuntu 24.04, Fedora 45');
          await scene.build(release: '1.1.0', before: '/releases/1.0.0');
        });

        test(
          "then the app is that release's, from the commit alone, with its whole history.",
          () {
            expect(
              scene.made('linux/Ruddr-linux-x64.tar.gz'),
              'release 1.1.0 of $release, 2 commits, nothing else\n',
            );
          },
        );

        test(
          "then it's built in GitHub's container, with GitHub's Flutter and that WebKit.",
          () {
            expect(
              scene.made('build.log'),
              'docker.io/library/$_container, Flutter 3.44.4, the WebKit\n',
            );
          },
        );

        test('then the server that the app carries is kept with it.', () {
          expect(scene.made('server/ruddr.tar.gz'), 'the server\n');
        });

        test('then done has the sum of each of them.', () {
          final checked = Process.runSync('sha256sum', [
            '-c',
            'done',
          ], workingDirectory: scene.folder);

          expect(
            checked.stdout,
            'linux/Ruddr-linux-x64.tar.gz: OK\n'
            'server/ruddr.tar.gz: OK\n',
          );
        });

        test('then its app was walked over 1.0.0.', () {
          expect(scene.made('walk/page.md'), 'the app, over /releases/1.0.0\n');
        });

        test('then what the walks had fetched was taken away.', () {
          expect(scene.cleaned, isTrue);
        });

        test(
          'then what it was built from names the systems it was walked on.',
          () {
            expect(
              scene.made('built').trimRight().split('\n').last,
              'walked     Ubuntu 24.04, Fedora 45',
            );
          },
        );

        test('then only what a release takes is left.', () {
          expect(scene.left, [
            'build.log',
            'built',
            'done',
            'linux',
            'server',
            'step',
            'walk',
          ]);
        });
      });
    },
  );

  test(
    'Given a release built here, its walks still going on, '
    'when it is walked again, '
    'then that is refused, and the first walks go on to hand it out.',
    () async {
      final scene = await _Scene.make(container: _container, flutter: '3.44.4');
      await scene.commitWith(
        changelog: '# Changelog\n\n## 1.1.0\n\n## 1.0.0-9\n',
        webKitScript: 'version=2.54.5\n',
      );
      await scene.keepWebKit(from: await headCommit());
      await scene.walksWait();
      final first = scene.build(release: '1.1.0');
      await scene.walksGoOn();

      final again = await scene.walkAgain();
      await scene.letWalksEnd();
      await first.timeout(const Duration(minutes: 1));

      expect(
        [again.exitCode, scene.failed, scene.made('walk/page.md'), scene.left],
        [
          1,
          isNull,
          'the app, over none\n',
          ['build.log', 'built', 'done', 'linux', 'server', 'step', 'walk'],
        ],
      );
    },
  );

  group('Given a release built here whose walks did not hold,', () {
    late _Scene scene;

    setUp(() async {
      scene = await _Scene.make(container: _container, flutter: '3.44.4');
      await scene.commitWith(
        changelog: '# Changelog\n\n## 1.1.0\n\n## 1.0.0-9\n',
        webKitScript: 'version=2.54.5\n',
      );
      await scene.keepWebKit(from: await headCommit());
      await scene.walksFail();
      await scene.build(release: '1.1.0');
    });

    test(
      'when it is looked at, '
      'then nothing of it is handed out, and it names the page that says why.',
      () {
        expect(
          [scene.failed, scene.left],
          [
            "walk: a walk on a fresh system didn't hold: "
                '${scene.folder}/walk/page.md says which\n',
            [
              'build.log',
              'built',
              'done.part',
              'failed',
              'linux',
              'server',
              'step',
              'walk',
            ],
          ],
        );
      },
    );

    test('and another server in the place of the one that was built, '
        'when it is walked again, '
        'then it is refused, with nothing handed out.', () async {
      await scene.walksHold(on: 'Ubuntu 24.04');
      await File(
        '${scene.folder}/server/ruddr.tar.gz',
      ).writeAsString('another server');

      await scene.walkAgain();

      expect(
        [scene.failed, scene.left.contains('done')],
        [
          "walk: what was walked isn't what ${scene.folder} holds now, by the "
              'sums in done.part: build it again\n',
          isFalse,
        ],
      );
    });

    test('when it is walked again and holds, '
        'then it is handed out, with nothing built again.', () async {
      await scene.walksHold(on: 'Ubuntu 24.04');
      await scene.failTheBuild();

      await scene.walkAgain();

      expect(
        [
          scene.failed,
          scene.made('built').trimRight().split('\n').last,
          scene.left,
        ],
        [
          isNull,
          'walked     Ubuntu 24.04',
          ['build.log', 'built', 'done', 'linux', 'server', 'step', 'walk'],
        ],
      );
    });

    test('when it is walked again and holds, and walked once more, '
        'then that is refused, as it is handed out already.', () async {
      await scene.walksHold(on: 'Ubuntu 24.04');
      await scene.walkAgain();

      final again = await scene.walkAgain();

      expect(
        [again.exitCode, again.stderr],
        [
          1,
          'release_here.sh: ${scene.folder} has nothing built that waits for '
              'its walks; nothing changed\n',
        ],
      );
    });
  });

  test('Given a WebKit of a commit whose build has other settings, '
      'when a release is built with it, '
      'then it refuses it, saying how one is built.', () async {
    final scene = await _Scene.make(container: _container, flutter: '3.44.4');
    await scene.commitWith(
      changelog: '# Changelog\n\n## 1.0.0-9\n',
      webKitScript: 'version=2.54.4\n',
    );
    final earlier = await headCommit();
    await scene.keepWebKit(from: earlier);
    await scene.commitWith(
      changelog: '# Changelog\n\n## 1.1.0\n\n## 1.0.0-9\n',
      webKitScript: 'version=2.54.5\n',
    );

    await scene.build(release: '1.1.0');

    expect(
      [scene.failed, scene.left],
      _refused(
        'webkit: the WebKit of ${earlier.substring(0, 10)} is made from other '
        'sources than '
        "${await headCommit()}'s: build it again, with "
        'ruddr_flutter/linux/webkit/build.sh\n',
      ),
    );
  });

  group('Given a checkout on the commit that cuts 1.1.0 and its WebKit,', () {
    late _Scene scene;

    setUp(() async {
      scene = await _Scene.make(container: _container, flutter: '3.44.4');
      await scene.commitWith(
        changelog: '# Changelog\n\n## 1.1.0\n\n## 1.0.0-9\n',
        webKitScript: 'version=2.54.5\n',
      );
      await scene.keepWebKit(from: await headCommit());
    });

    test('and an install landed over it since, '
        'when 1.1.0 is built, '
        'then it refuses, naming both versions.', () async {
      await scene.commitWith(
        changelog: '# Changelog\n\n## 1.1.1-1\n\n## 1.1.0\n\n## 1.0.0-9\n',
        webKitScript: 'version=2.54.5\n',
      );

      await scene.build(release: '1.1.0');

      expect([
        scene.failed,
        scene.left,
      ], _refused('commit: ${await headCommit()} is 1.1.1-1, not 1.1.0\n'));
    });

    test('and the WebKit changed since its sum was taken, '
        'when 1.1.0 is built, '
        'then it refuses that WebKit.', () async {
      await File(
        '${scene.webKit}/webkit-dev.tar.xz',
      ).writeAsString('another WebKit');

      await scene.build(release: '1.1.0');

      expect([
        scene.failed,
        scene.left,
      ], _refused("webkit: webkit-dev.tar.xz isn't the one its sum is of\n"));
    });

    test('and another WebKit in its place, its sum naming a copy of the first, '
        'when 1.1.0 is built, '
        'then it refuses that WebKit.', () async {
      final kept = File('${scene.webKit}/webkit-dev.tar.xz');
      final first = await kept.copy('${scene.webKit}/first.tar.xz');
      final sum = File('${kept.path}.sha256');
      await sum.writeAsString(
        (await sum.readAsString()).replaceFirst(
          'webkit-dev.tar.xz',
          first.path,
        ),
      );
      await kept.writeAsString('another WebKit');

      await scene.build(release: '1.1.0');

      expect([
        scene.failed,
        scene.left,
      ], _refused("webkit: webkit-dev.tar.xz isn't the one its sum is of\n"));
    });

    test('and a Flutter that comes down in part, '
        'when 1.1.0 is built, '
        'then it refuses that Flutter.', () async {
      await scene.cutFlutterShort();

      await scene.build(release: '1.1.0');

      expect(
        [scene.failed, scene.left],
        _refused(
          "flutter: the Flutter 3.44.4 that came isn't the one its list has "
          'the sum of\n',
        ),
      );
    });

    test('and an app that another takes the place of as it is walked, '
        'when 1.1.0 is built, '
        'then neither is handed out.', () async {
      await scene.walksHave('swap');

      await scene.build(release: '1.1.0');

      expect(
        [scene.failed, scene.left.contains('done')],
        [
          "walk: what was walked isn't what ${scene.folder} holds now, by the "
              'sums in done.part: build it again\n',
          isFalse,
        ],
      );
    });

    test('and a walk of another release that goes on, '
        'when 1.1.0 is built, '
        'then it is not handed out, and says how to walk it later.', () async {
      await scene.walksHave('refused');

      await scene.build(release: '1.1.0');

      expect(
        [scene.failed, scene.left.contains('done')],
        [
          "walk: the app wasn't walked, for the reason above: once it's gone, "
              'release_here.sh --walk walks it\n',
          isFalse,
        ],
      );
    });

    test('and walks that end well and leave no word of what they walked, '
        'when 1.1.0 is built, '
        'then it is not handed out.', () async {
      await scene.walksHave('no_record');

      await scene.build(release: '1.1.0');

      expect(
        [scene.failed, scene.left.contains('done')],
        [
          'walk: the walks say nothing of what they walked: '
              '${scene.folder}/walk has no record\n',
          isFalse,
        ],
      );
    });

    test('and walks whose systems cannot be taken away, '
        'when 1.1.0 is built, '
        'then it is handed out, and says that they are still there.', () async {
      await scene.walksHave('stuck');

      final built = await scene.build(release: '1.1.0');

      expect(
        [scene.left.contains('done'), built.stderr],
        [
          isTrue,
          contains(
            'ruddr-walk-ubuntu-24.04 stays\n'
            "release_here.sh: the walks left on this PC what's named above; "
            'tool/ci/day_linux.py clean takes it out\n',
          ),
        ],
      );
    });

    test('and a container whose build fails, '
        'when 1.1.0 is built, '
        'then it hands out nothing, naming the log that says how.', () async {
      await scene.failTheBuild();

      await scene.build(release: '1.1.0');

      expect(
        [scene.failed, scene.left],
        [
          'build: the build ended badly: ${scene.folder}/build.log says how\n',
          ['build.log', 'failed', 'step', 'work'],
        ],
      );
    });
  });
}

/// The container that the checkout's release.yml names.
const _container =
    'ubuntu:22.04@sha256:'
    'abababababababababababababababababababababababababababababababab';

/// What a build refused before it began leaves: [why], and its work.
List<Object> _refused(String why) => [
  why,
  ['failed', 'step', 'work'],
];

/// The checkout that a release is built from, [repo], and a scratch folder
/// with its WebKit, the stand-ins and what the script makes; mechanics only.
final class _Scene {
  _Scene._(this._home);

  final String _home;

  /// Where the script puts what it makes.
  String get folder => '$_home/out';

  /// The folder of the WebKit kept last.
  late String webKit;

  /// Makes a checkout whose files name [container] and [flutter], as GitHub's
  /// jobs take them, with that Flutter on its site.
  static Future<_Scene> make({
    required String container,
    required String flutter,
  }) async {
    await newChangelogRepo();
    final home = await Directory.systemTemp.createTemp('release-here-');
    addTearDown(() => home.delete(recursive: true));
    final scene = _Scene._(home.path);
    for (final path in [
      'tool/ci/release_here.sh',
      'ruddr_flutter/tool/release_steps.sh',
    ]) {
      write(path, await File('../$path').readAsString());
    }
    write(
      '.github/workflows/release.yml',
      '  linux:\n    container: $container\n',
    );
    write(
      '.github/actions/setup/action.yml',
      '        flutter-version: $flutter\n        flutter-version: $flutter\n',
    );
    write('ruddr_flutter/linux/webkit/Containerfile', 'FROM ubuntu:22.04\n');
    write('ruddr_flutter/linux/webkit/sandbox.patch', '+# A line of ours.\n');
    await scene._keepFlutter(flutter);
    await scene._put('podman', _podman);
    await scene._put('curl', _curl);
    write('tool/ci/day_linux.py', _walks);
    await _run('chmod', ['755', '${repo.path}/tool/ci/day_linux.py']);
    await scene.walksHold(on: 'Ubuntu 24.04');
    return scene;
  }

  /// Commits [changelog], and [webKitScript] as what WebKit is built by.
  Future<void> commitWith({
    required String changelog,
    required String webKitScript,
  }) async {
    write('CHANGELOG.md', changelog);
    write('ruddr_flutter/linux/webkit/build.sh', webKitScript);
    await commit(at: '2027-01-19T14:20:00Z');
  }

  /// Keeps a WebKit under the name of the commit [from], with its sum.
  Future<void> keepWebKit({required String from}) async {
    webKit = '$_home/webkit-${from.substring(0, 10)}';
    File('$webKit/webkit-dev.tar.xz')
      ..createSync(recursive: true)
      ..writeAsStringSync('the WebKit');
    File('$webKit/webkit-dev.tar.xz.sha256').writeAsStringSync(
      await _run('sha256sum', ['webkit-dev.tar.xz'], from: webKit),
    );
  }

  /// Has curl give Flutter's archive in part.
  Future<void> cutFlutterShort() =>
      File('$_home/flutter.tar.xz').writeAsString('the fl');

  /// Has the container's build end badly.
  Future<void> failTheBuild() => _put('podman', '#!/bin/sh\nexit 1\n');

  /// Has every walk of the app hold, [on] those systems.
  Future<void> walksHold({required String on}) =>
      File('$_home/walked').writeAsString('$on\n');

  /// Has a walk of the app not hold.
  Future<void> walksFail() async {
    final walked = File('$_home/walked');
    if (walked.existsSync()) await walked.delete();
  }

  /// Gives the walks the [fault] that their stand-in has by that name.
  Future<void> walksHave(String fault) =>
      File('$_home/$fault').writeAsString('');

  /// Has the walks wait, once they've begun, until [letWalksEnd].
  Future<void> walksWait() async {
    await _run('mkfifo', ['$_home/begun', '$_home/ends']);
  }

  /// Done once the walks have begun, and wait.
  Future<void> walksGoOn() =>
      File('$_home/begun').readAsString().timeout(const Duration(minutes: 1));

  Future<void> letWalksEnd() => File('$_home/ends').writeAsString('now\n');

  /// Whether the walks' own images were taken away, last.
  bool get cleaned => File('$_home/cleaned').existsSync();

  /// Builds [release] from the checkout, with the WebKit kept last, to be
  /// walked over the one [before] it.
  Future<ProcessResult> build({
    required String release,
    String before = 'none',
  }) => _here([webKit, before, folder], release: release);

  /// Walks what was built once more.
  Future<ProcessResult> walkAgain() => _here(['--walk', 'none', folder]);

  Future<ProcessResult> _here(List<String> arguments, {String? release}) =>
      Process.run(
        'bash',
        ['${repo.path}/tool/ci/release_here.sh', ...arguments],
        environment: {
          'PATH': '$_home/bin:/usr/bin:/bin',
          'HOME': _home,
          'HERE': _home,
          'RUDDR_RELEASE': ?release,
        },
        includeParentEnvironment: false,
      );

  /// The text of what it made at [path].
  String made(String path) => File('$folder/$path').readAsStringSync();

  /// The names of what it left, sorted.
  List<String> get left => [
    for (final entity in Directory(folder).listSync())
      entity.path.split('/').last,
  ]..sort();

  /// Why it made nothing; null when it did.
  String? get failed {
    final said = File('$folder/failed');
    return said.existsSync() ? said.readAsStringSync() : null;
  }

  /// Flutter's list and its archive, as its site has them.
  Future<void> _keepFlutter(String version) async {
    File('$_home/flutter/version')
      ..createSync(recursive: true)
      ..writeAsStringSync(version);
    await _run('tar', ['-cJf', 'flutter.tar.xz', 'flutter'], from: _home);
    final sum = await _run('sha256sum', ['flutter.tar.xz'], from: _home);
    await File('$_home/releases_linux.json').writeAsString(
      jsonEncode({
        'releases': [
          {
            'version': version,
            'channel': 'stable',
            'archive': 'stable/linux/flutter_linux_$version-stable.tar.xz',
            'sha256': sum.split(' ').first,
          },
        ],
      }),
    );
  }

  Future<void> _put(String name, String script) async {
    final file = File('$_home/bin/$name');
    await file.create(recursive: true);
    await file.writeAsString(script);
    await _run('chmod', ['755', file.path]);
  }

  /// Takes the place of the container: says which it is and what it has, and
  /// leaves an app that says what it was built from, and its server.
  static const _podman = r'''#!/bin/bash
set -eu
release=
while (( $# > 0 )); do
  case $1 in
    -v) of=${2#*:}; eval "at_${of//[^a-z]/_}=\${2%%:*}"; shift ;;
    -e) if [[ $2 == RUDDR_RELEASE=* ]]; then release=${2#*=}; fi; shift ;;
    docker.io/*) image=$1; break ;;
  esac
  shift
done
echo "$image, Flutter $(cat "$at__flutter/version"), $(cat "$at__webkit_ro/webkit-dev.tar.xz")"
cd "$at__ruddr"
echo "release $release of $(git rev-parse HEAD), $(git rev-list --count HEAD) commits, $(git status --porcelain | grep . || echo nothing else)" \
  > "$at__app/Ruddr-linux-x64.tar.gz"
mkdir ruddr_flutter/server
echo 'the server' > ruddr_flutter/server/ruddr.tar.gz
echo 'rustc 1.101.0' > "$at__app/rust"
''';

  /// Takes the place of the walks: says what it was given to walk, and over
  /// which release, and holds on the systems the test says, if any. With
  /// `swap`, another app takes the place of the one it walked; with
  /// `no_record`, it ends well and says nothing of it; with `refused`, it walks
  /// nothing; with `stuck`, a system's image can't be taken away.
  static const _walks = r'''#!/bin/bash
set -eu
if [[ $1 == clean ]]; then
  if [[ -e $HERE/stuck ]]; then
    echo 'ruddr-walk-ubuntu-24.04 stays' >&2
    exit 1
  fi
  touch "$HERE/cleaned"
  exit
fi
rm -f "$HERE/cleaned"
[[ $1 == --again ]]
shift
exec 9> "$HERE/lock"
if [[ -e $HERE/refused ]] || ! flock -n 9; then exit 75; fi
app=$1/linux/Ruddr-linux-x64.tar.gz
sum=$(sha256sum < "$app")
rm -rf "$3"
mkdir "$3"
if [[ -e $HERE/begun ]]; then
  echo begun > "$HERE/begun"
  read -r < "$HERE/ends"
fi
echo "the app, over $2" > "$3/page.md"
if [[ -e $HERE/no_record ]]; then exit; fi
cp "$HERE/walked" "$3/walked"
echo "${sum%% *}" > "$3/archive.sha256"
if [[ -e $HERE/swap ]]; then echo 'another app' > "$app"; fi
''';

  /// Takes the place of Flutter's site.
  static const _curl = r'''#!/bin/bash
set -eu
while (( $# > 1 )); do
  if [[ $1 == -o ]]; then to=$2; fi
  shift
done
case $1 in
  */releases_linux.json) cp "$HERE/releases_linux.json" "$to" ;;
  */stable/linux/flutter_linux_*-stable.tar.xz) cp "$HERE/flutter.tar.xz" "$to" ;;
  *) echo "stand-in curl: nothing at $1" >&2; exit 22 ;;
esac
''';
}

/// Runs [executable], which has to end well, and returns what it printed.
Future<String> _run(
  String executable,
  List<String> arguments, {
  String? from,
}) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: from,
  );
  if (result.exitCode != 0) {
    throw StateError('$executable $arguments: ${result.stderr}');
  }
  return result.stdout as String;
}
