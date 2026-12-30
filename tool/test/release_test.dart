import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'support/release_scene.dart';

/// A release's way out (S586; platform.md, *How people get it*;
/// tool/release.sh), against a stand-in for GitHub: what its draft holds,
/// what never becomes one, and that nothing's public before `--publish`.
void main() {
  group(
    "Given the release 1.1.0 on main, with Linux's app, its server, Windows' package and the Mac's files built from it as 2431,",
    () {
      late ReleaseScene scene;

      setUpAll(() async {
        scene = await ReleaseScene.make(changelog: _release110);
        await scene.keep(
          run: '41',
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: (scene.head, 2431, '1.1.0'),
          onMac: (scene.head, 2431, '1.1.0'),
          line: 'Adds a window for each chat.',
        );
      });

      group('when its files are taken,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await scene.draft(run: '41');
        });

        test(
          'then GitHub has a draft of it, of its commit, with its lines as the text.',
          () {
            expect(scene.github.release('v1.1.0'), (
              isDraft: true,
              target: scene.head,
              title: 'Ruddr 1.1.0',
              notes:
                  '- Adds a window for each chat.\n'
                  "- Fixes the tray's icon.\n",
            ));
          },
        );

        test('then nothing is public.', () {
          expect(
            [scene.github.tags, scene.github.latest],
            [
              ['v1.1.0'],
              null,
            ],
          );
        });

        test(
          'then the draft has each file by the name every release gives it.',
          () {
            expect(scene.github.filesOf('v1.1.0'), [
              'Ruddr-linux-x64.tar.gz',
              'Ruddr-linux-x64.tar.gz.sig',
              'Ruddr.dmg',
              'SHA256SUMS',
              'appcast.xml',
              'install.sh',
              'latest.json',
            ]);
          },
        );

        test(
          'then latest.json has the version, its commit, its number and its lines.',
          () {
            expect(
              jsonDecode(
                scene.github.read('releases/v1.1.0/files/latest.json'),
              ),
              {
                'version': '1.1.0',
                'build': scene.head,
                'buildNumber': 2431,
                'changes': [
                  {'text': 'Adds a window for each chat.', 'version': '1.1.0'},
                ],
              },
            );
          },
        );

        test("then the .sig is Ruddr's key's, on the archive.", () {
          final files = '${scene.github.folder}/releases/v1.1.0/files';

          final checked = Process.runSync('openssl', [
            ...['dgst', '-sha256', '-verify', '${scene.key}.pub'],
            ...['-signature', '$files/Ruddr-linux-x64.tar.gz.sig'],
            '$files/Ruddr-linux-x64.tar.gz',
          ]);

          expect(checked.stdout, 'Verified OK\n');
        });

        test(
          "then the Mac's feed names this release's disk image, its version and its number, for the macOS it runs on.",
          () {
            final feed = scene.github.read('releases/v1.1.0/files/appcast.xml');

            expect(
              [
                for (final named in [
                  'sparkle:bundleIdentifier',
                  'sparkle:version',
                  'sparkle:shortVersionString',
                  'sparkle:minimumSystemVersion',
                ])
                  RegExp('<$named>(.*)</$named>').firstMatch(feed)?[1],
                RegExp('<enclosure url="([^"]*)"').firstMatch(feed)?[1],
              ],
              [
                'sh.ruddr.app',
                '2431',
                '1.1.0',
                '13.0',
                'https://github.com/ruddr-sh/ruddr/releases/download/v1.1.0/Ruddr.dmg',
              ],
            );
          },
        );

        test(
          "then the Mac's feed says what the release brings, as latest.json does.",
          () {
            final feed = scene.github.read('releases/v1.1.0/files/appcast.xml');

            expect(
              RegExp(
                '<ruddr:latest>(.*)</ruddr:latest>',
                dotAll: true,
              ).firstMatch(feed)?[1],
              scene.github.read('releases/v1.1.0/files/latest.json'),
            );
          },
        );

        test(
          "then the Mac's key signed the disk image, as the feed says, and the feed itself.",
          () async {
            final feed = scene.github.read('releases/v1.1.0/files/appcast.xml');
            final [content, signatures] = feed.split(
              '<!-- sparkle-signatures:\n',
            );
            final image = utf8.encode(
              scene.github.read('releases/v1.1.0/files/Ruddr.dmg'),
            );
            String named(String pattern, String text) =>
                RegExp(pattern).firstMatch(text)![1]!;

            expect(
              [
                named('length="([0-9]*)"', content),
                await scene.macSigned(
                  image,
                  signature: named('sparkle:edSignature="([^"]*)"', content),
                ),
                named('length: ([0-9]*)', signatures),
                await scene.macSigned(
                  utf8.encode(content),
                  signature: named('edSignature: (.*)', signatures),
                ),
              ],
              ['${image.length}', true, '${utf8.encode(content).length}', true],
            );
          },
        );

        test('then SHA256SUMS has the sum of each other file.', () {
          final checked = Process.runSync(
            'sha256sum',
            ['-c', 'SHA256SUMS'],
            workingDirectory: '${scene.github.folder}/releases/v1.1.0/files',
          );

          expect(
            checked.stdout,
            'Ruddr-linux-x64.tar.gz: OK\n'
            'Ruddr-linux-x64.tar.gz.sig: OK\n'
            'Ruddr.dmg: OK\n'
            'appcast.xml: OK\n'
            'install.sh: OK\n'
            'latest.json: OK\n',
          );
        });

        test(
          "then Windows' package stays beside the draft's files, for the Store.",
          () {
            expect(scene.left, ['Ruddr.msix', 'files', 'step']);
          },
        );

        test('then it says how the draft goes public.', () {
          expect(
            result.stdout,
            endsWith(
              'Ruddr 1.1.0 is a draft. Once the owner approves it: '
              'tool/release.sh --publish 1.1.0\n',
            ),
          );
        });

        test("then it says neither key nor its path.", () {
          final said = '${result.stdout}${result.stderr}';

          expect(
            said,
            isNot(
              anyOf(
                contains(scene.key),
                contains(scene.macKey),
                contains('PRIVATE'),
              ),
            ),
          );
        });
      });
    },
  );

  test("Given Linux's app and the Mac's of two commits, "
      'when their files are taken, '
      "then it refuses them, naming each one's commit.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (_anotherCommit, 2431, '1.1.0'),
    );

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "files: they aren't of one build:\n"
        '${scene.head} 2431 Ruddr-linux-x64.tar.gz\n'
        '${scene.head} 2431 the server it carries\n'
        '${scene.head} 2431 Ruddr.msix\n'
        '$_anotherCommit 2431 Ruddr.dmg\n',
      ),
    );
  });

  test("Given Linux's app and the Mac's of one commit and two numbers, "
      'when their files are taken, '
      "then it refuses them, naming each one's number.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 1634, '1.1.0'),
    );

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "files: they aren't of one build:\n"
        '${scene.head} 2431 Ruddr-linux-x64.tar.gz\n'
        '${scene.head} 2431 the server it carries\n'
        '${scene.head} 2431 Ruddr.msix\n'
        '${scene.head} 1634 Ruddr.dmg\n',
      ),
    );
  });

  test("Given Linux's app carrying another commit's server, "
      'when its files are taken, '
      "then it refuses them, naming each one's commit.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (_anotherCommit, 2430, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "files: they aren't of one build:\n"
        '${scene.head} 2431 Ruddr-linux-x64.tar.gz\n'
        '$_anotherCommit 2430 the server it carries\n'
        '${scene.head} 2431 Ruddr.msix\n'
        '${scene.head} 2431 Ruddr.dmg\n',
      ),
    );
  });

  test("Given Linux's app and Windows' package of two commits, "
      'when their files are taken, '
      "then it refuses them, naming each one's commit.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (_anotherCommit, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "files: they aren't of one build:\n"
        '${scene.head} 2431 Ruddr-linux-x64.tar.gz\n'
        '${scene.head} 2431 the server it carries\n'
        '$_anotherCommit 2431 Ruddr.msix\n'
        '${scene.head} 2431 Ruddr.dmg\n',
      ),
    );
  });

  test("Given the Mac's files saying twice which build they are, "
      "when a release takes them with Linux's app and Windows' package, "
      'then it refuses them, naming what each says.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    await File(
      '${scene.mac}/ruddr.number',
    ).writeAsString('2431\n${scene.head} 2431\n');

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        'files: one of them says which build it is more than once:\n'
        '${scene.head} 2431 Ruddr-linux-x64.tar.gz\n'
        '${scene.head} 2431 the server it carries\n'
        '${scene.head} 2431 Ruddr.msix\n'
        '${scene.head} 2431\n'
        '${scene.head} 2431 Ruddr.dmg\n',
      ),
    );
  });

  test("Given Windows' package carrying a server of its own build, "
      "when a release takes it with Linux's app, "
      'then it refuses them, as both carry the very one.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
      windowsServer: 'the same commit, built again',
    );

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "files: Windows' package carries another server than Linux's app\n",
      ),
    );
  });

  test(
    "Given Linux's app built for no release, whose newest changes are 1.0.0-9's, "
    'when the release 1.1.0 takes them, '
    "then it refuses them, naming each one's version.",
    () async {
      final scene = await ReleaseScene.make(changelog: _release110);
      await scene.keep(
        run: '41',
        linux: (scene.head, 2431, '1.0.0-9'),
        server: (scene.head, 2431, '1.1.0'),
        windows: (scene.head, 2431, '1.1.0'),
        onMac: (scene.head, 2431, '1.1.0'),
      );

      await scene.draft(run: '41');

      expect(
        [scene.failed, scene.github.tags],
        _refused(
          "version: they aren't all of 1.1.0: build them for it, with "
          '-f version=1.1.0 on GitHub and RUDDR_RELEASE=1.1.0 on the Mac:\n'
          '1.0.0-9 Ruddr-linux-x64.tar.gz\n'
          '1.1.0 the server it carries\n'
          '1.1.0 Ruddr.msix\n'
          '1.1.0 Ruddr.dmg\n',
        ),
      );
    },
  );

  test(
    "Given a server built for no release, which says it's 1.0.0-9, in both apps of 1.1.0, "
    'when the release 1.1.0 takes them, '
    "then it refuses them, naming each one's version.",
    () async {
      final scene = await ReleaseScene.make(changelog: _release110);
      await scene.keep(
        run: '41',
        linux: (scene.head, 2431, '1.1.0'),
        server: (scene.head, 2431, '1.0.0-9'),
        windows: (scene.head, 2431, '1.1.0'),
        onMac: (scene.head, 2431, '1.1.0'),
      );

      await scene.draft(run: '41');

      expect(
        [scene.failed, scene.github.tags],
        _refused(
          "version: they aren't all of 1.1.0: build them for it, with "
          '-f version=1.1.0 on GitHub and RUDDR_RELEASE=1.1.0 on the Mac:\n'
          '1.1.0 Ruddr-linux-x64.tar.gz\n'
          '1.0.0-9 the server it carries\n'
          '1.1.0 Ruddr.msix\n'
          '1.1.0 Ruddr.dmg\n',
        ),
      );
    },
  );

  test(
    "Given Windows' package built for no release, whose newest changes are 1.0.0-9's, "
    'when the release 1.1.0 takes them, '
    "then it refuses them, naming each one's version.",
    () async {
      final scene = await ReleaseScene.make(changelog: _release110);
      await scene.keep(
        run: '41',
        linux: (scene.head, 2431, '1.1.0'),
        server: (scene.head, 2431, '1.1.0'),
        windows: (scene.head, 2431, '1.0.0-9'),
        onMac: (scene.head, 2431, '1.1.0'),
      );

      await scene.draft(run: '41');

      expect(
        [scene.failed, scene.github.tags],
        _refused(
          "version: they aren't all of 1.1.0: build them for it, with "
          '-f version=1.1.0 on GitHub and RUDDR_RELEASE=1.1.0 on the Mac:\n'
          '1.1.0 Ruddr-linux-x64.tar.gz\n'
          '1.1.0 the server it carries\n'
          '1.0.0-9 Ruddr.msix\n'
          '1.1.0 Ruddr.dmg\n',
        ),
      );
    },
  );

  test("Given the Mac's files built for no release, which name none, "
      'when the release 1.1.0 takes them, '
      "then it refuses them, naming each one's version.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, null),
    );

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "version: they aren't all of 1.1.0: build them for it, with "
        '-f version=1.1.0 on GitHub and RUDDR_RELEASE=1.1.0 on the Mac:\n'
        '1.1.0 Ruddr-linux-x64.tar.gz\n'
        '1.1.0 the server it carries\n'
        '1.1.0 Ruddr.msix\n'
        'none Ruddr.dmg\n',
      ),
    );
  });

  test("Given Windows' package named as a test's, "
      'when a release takes it, '
      'then it refuses it, saying what gives it its own name.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
      store: 'Ruddr.Test',
    );

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "version: Ruddr.msix has a test's identity, which the Store takes for "
        "nobody's: give the repository the variables RUDDR_STORE_NAME, "
        'RUDDR_STORE_PUBLISHER and RUDDR_STORE_PUBLISHER_NAME, and build '
        'again\n',
      ),
    );
  });

  test("Given the Mac's files with no Ruddr.dmg and no ruddr.number, "
      'when a release takes them, '
      'then it refuses, naming both.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    await File('${scene.mac}/Ruddr.dmg').delete();
    await File('${scene.mac}/ruddr.number').delete();

    await scene.draft(run: '41');

    expect([
      scene.failed,
      scene.github.tags,
    ], _refused('files: missing: Ruddr.dmg ruddr.number\n'));
  });

  test("Given a Ruddr.dmg that came over from the Mac in part, "
      'when a release takes it, '
      "then it refuses it, as not the one its done has the sum of.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    await File('${scene.mac}/Ruddr.dmg').writeAsString('the im');

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "files: Ruddr.dmg isn't the one macos/release.sh handed out: its done "
        'has another sum\n',
      ),
    );
  });

  test("Given a run that kept no Linux app, "
      'when a release takes its files, '
      'then it refuses, naming what the run lacks.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    scene.github.keepRun('41', title: 'Release', conclusion: 'success');

    await scene.draft(run: '41');

    expect([
      scene.failed,
      scene.github.tags,
    ], _refused('run: the run 41 has no Linux app to give\n'));
  });

  test("Given a run whose Windows' package is gone, "
      'when a release takes its files, '
      'then it refuses, naming what the run lacks.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    await scene.github.artifact('41', 'windows').delete(recursive: true);

    await scene.draft(run: '41');

    expect([
      scene.failed,
      scene.github.tags,
    ], _refused('run: the run 41 has no Windows package to give\n'));
  });

  test("Given a night's rehearsal, which built every file of 1.1.0, "
      'when a release takes its files, '
      "then it refuses them, saying how a release's run starts.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    scene.github.keepRun('41', title: 'Rehearsal', conclusion: 'success');

    await scene.draft(run: '41');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "run: the run 41 isn't a release's: start one with gh workflow run "
        'release.yml --ref main -f version=<version>\n',
      ),
    );
  });

  test("Given a run that failed after it built Linux's app, "
      'when a release takes its files, '
      'then it refuses them, saying how the run ended.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    scene.github.keepRun('41', title: 'Release', conclusion: 'failure');

    await scene.draft(run: '41');

    expect([
      scene.failed,
      scene.github.tags,
    ], _refused("run: the run 41 didn't end well: failure\n"));
  });

  test("Given Linux's app, whose install.sh checks against Ruddr's key, "
      'when a release signs it with another key, '
      'then it refuses it, as nobody could install it.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    await scene.newKey('${scene.folder}/another.pem');

    await scene.draft(run: '41', signedBy: '${scene.folder}/another.pem');

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "sign: that key isn't the one install.sh checks with, so nobody could "
        'install it\n',
      ),
    );
  });

  test(
    "Given the Mac's app, which checks its next versions against Ruddr's key for them, "
    'when a release signs them with another key, '
    'then it refuses it, as nobody would get them.',
    () async {
      final scene = await ReleaseScene.make(changelog: _release110);
      await scene.keep(
        run: '41',
        linux: (scene.head, 2431, '1.1.0'),
        server: (scene.head, 2431, '1.1.0'),
        windows: (scene.head, 2431, '1.1.0'),
        onMac: (scene.head, 2431, '1.1.0'),
      );
      await scene.newMacKey('${scene.folder}/another.pem');

      await scene.draft(run: '41', macSignedBy: '${scene.folder}/another.pem');

      expect(
        [scene.failed, scene.github.tags],
        _refused(
          "sign: that key for the Mac isn't the one its app checks with, so "
          'nobody would get its next version\n',
        ),
      );
    },
  );

  test('Given a draft of 1.1.0 on GitHub already, '
      'when its files are taken again, '
      'then it refuses, saying to delete that draft first.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );
    await scene.draft(run: '41');
    await Directory('${scene.folder}/out').delete(recursive: true);

    await scene.draft(run: '41');

    expect(
      scene.failed,
      'version: v1.1.0 has a draft already: delete it first, with '
      'gh release delete v1.1.0 --repo ruddr-sh/ruddr\n',
    );
  });

  group(
    "Given files built from 1.1.0-14, an install and no release, with a test's package for Windows,",
    () {
      late ReleaseScene scene;

      setUp(() async {
        scene = await ReleaseScene.make(changelog: _install110);
        await scene.keep(
          run: '41',
          linux: (scene.head, 2431, '1.1.0-14'),
          server: (scene.head, 2431, '1.1.0-14'),
          windows: (scene.head, 2431, '1.1.0-14'),
          onMac: (scene.head, 2431, null),
          store: 'Ruddr.Test',
        );
      });

      test('when a release takes them, '
          "then it refuses them, as no release's.", () async {
        await scene.draft(run: '41');

        expect(
          [scene.failed, scene.github.tags],
          _refused(
            'version: ${scene.head} is 1.1.0-14, which is no release: cut one '
            'first, or try it with --trial\n',
          ),
        );
      });

      test(
        'when a trial takes them, '
        "then GitHub has a draft that no version's --publish takes.",
        () async {
          await scene.draft(run: '41', options: ['--trial']);

          expect(
            [scene.github.tags, scene.github.release('trial-2431')],
            [
              ['trial-2431'],
              (
                isDraft: true,
                target: scene.head,
                title: 'Trial 2431, of 1.1.0-14',
                notes: "A trial of a release. It's never public.\n",
              ),
            ],
          );
        },
      );
    },
  );

  group(
    "Given the release 1.1.0 on main, on which a PC of ours says every check passed, with Linux's app, Windows' package and the Mac's files built from it there,",
    () {
      late ReleaseScene scene;

      setUpAll(() async {
        scene = await ReleaseScene.make(changelog: _release110);
        scene.github.compareMain(scene.head, status: 'identical');
        scene.github.tellStatus(
          scene.head,
          context: 'every-check',
          state: 'success',
          description: '12,410 tests',
        );
        await scene.keepBuilt(
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: (scene.head, 2431, '1.1.0'),
          onMac: (scene.head, 2431, '1.1.0'),
        );
      });

      group('when they are taken,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await scene.draftBuilt();
        });

        test('then GitHub has a draft of it, of its commit.', () {
          final release = scene.github.release('v1.1.0');

          expect(
            [release?.isDraft, release?.target, release?.title],
            [true, scene.head, 'Ruddr 1.1.0'],
          );
        });

        test(
          'then the draft has every file that a run of GitHub gives it.',
          () {
            expect(scene.github.filesOf('v1.1.0'), [
              'Ruddr-linux-x64.tar.gz',
              'Ruddr-linux-x64.tar.gz.sig',
              'Ruddr.dmg',
              'SHA256SUMS',
              'appcast.xml',
              'install.sh',
              'latest.json',
            ]);
          },
        );

        test("then Windows' package stays beside them, for the Store.", () {
          expect(scene.left, ['Ruddr.msix', 'files', 'step']);
        });

        test('then it says how many tests passed on the commit.', () {
          expect(
            result.stdout,
            contains(
              'Every check passed on ${scene.head}, on a PC of ours: '
              '12,410 tests\n',
            ),
          );
        });
      });
    },
  );

  test('Given files of 1.1.0 built on a PC, from a commit that main has not, '
      'when a release takes them, '
      "then it refuses them, as the commit isn't main's.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    scene.github.compareMain(scene.head, status: 'diverged');
    scene.github.tellStatus(
      scene.head,
      context: 'every-check',
      state: 'success',
      description: '12,410 tests',
    );
    await scene.keepBuilt(
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
    );

    await scene.draftBuilt();

    expect([
      scene.failed,
      scene.github.tags,
    ], _refused("commit: ${scene.head} isn't on main\n"));
  });

  test(
    "Given files of 1.1.0 built on a PC, from main's commit, on which nothing says that every check passed, "
    'when a release takes them, '
    'then it refuses them, with the command that runs every check.',
    () async {
      final scene = await ReleaseScene.make(changelog: _release110);
      scene.github.compareMain(scene.head, status: 'ahead');
      await scene.keepBuilt(
        linux: (scene.head, 2431, '1.1.0'),
        server: (scene.head, 2431, '1.1.0'),
        windows: (scene.head, 2431, '1.1.0'),
        onMac: (scene.head, 2431, '1.1.0'),
      );

      await scene.draftBuilt();

      expect(
        [scene.failed, scene.github.tags],
        _refused(
          'commit: no run of every check has passed on ${scene.head}. Start '
          'one, and this one again once it passes:\n'
          '  gh workflow run ci.yml --ref main\n',
        ),
      );
    },
  );

  test(
    "Given files of 1.1.0 built on a PC, from main's commit, of which GitHub can't give what it was told, "
    'when a release takes them, '
    'then it refuses them, with why GitHub gave nothing.',
    () async {
      final scene = await ReleaseScene.make(changelog: _release110);
      scene.github.compareMain(scene.head, status: 'identical');
      scene.github.refuseStatus(scene.head);
      await scene.keepBuilt(
        linux: (scene.head, 2431, '1.1.0'),
        server: (scene.head, 2431, '1.1.0'),
        windows: (scene.head, 2431, '1.1.0'),
        onMac: (scene.head, 2431, '1.1.0'),
      );

      await scene.draftBuilt();

      expect(
        [scene.failed, scene.github.tags],
        _refused(
          'commit: gh: Resource not accessible by integration (HTTP 403)\n'
          "GitHub didn't say what it was told of the checks on ${scene.head}, "
          'so nothing says they passed. Start this again once it does.\n',
        ),
      );
    },
  );

  group(
    'Given the release 1.1.0 on main, every check passed on it, with files built from it on a PC,',
    () {
      late ReleaseScene scene;

      setUp(() async {
        scene = await ReleaseScene.make(changelog: _release110);
        scene.github.compareMain(scene.head, status: 'identical');
        scene.github.tellStatus(
          scene.head,
          context: 'every-check',
          state: 'success',
          description: '12,410 tests',
        );
      });

      test("and Linux's app changed since, "
          'when a release takes them, '
          "then it refuses it, as not the one done has the sum of.", () async {
        await scene.keepBuilt(
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: (scene.head, 2431, '1.1.0'),
          onMac: (scene.head, 2431, '1.1.0'),
        );
        await File(
          '${scene.built}/linux/Ruddr-linux-x64.tar.gz',
        ).writeAsString('another app');

        await scene.draftBuilt();

        expect(
          [scene.failed, scene.github.tags],
          _refused(
            "built: Ruddr-linux-x64.tar.gz isn't the one that was built: done "
            'has another sum\n',
          ),
        );
      });

      test("and no done yet, as Linux's app still builds, "
          'when a release takes them, '
          'then it refuses, naming what the folder lacks.', () async {
        await scene.keepBuilt(
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: (scene.head, 2431, '1.1.0'),
          onMac: (scene.head, 2431, '1.1.0'),
        );
        await File('${scene.built}/done').delete();

        await scene.draftBuilt();

        expect([
          scene.failed,
          scene.github.tags,
        ], _refused('built: ${scene.built} has no Linux app to give\n'));
      });

      test("and none of them Windows' package, "
          'when a release takes them, '
          'then it refuses, naming how a release goes without it.', () async {
        await scene.keepBuilt(
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: null,
          onMac: (scene.head, 2431, '1.1.0'),
        );

        await scene.draftBuilt();

        expect(
          [scene.failed, scene.github.tags],
          _refused(
            'built: ${scene.built} has no Windows package to give: add it, or '
            'leave it out with --no-windows\n',
          ),
        );
      });

      test("and Windows' package among them built for no release, "
          'when a release takes them, '
          "then it refuses them, naming each one's version.", () async {
        await scene.keepBuilt(
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: (scene.head, 2431, '1.0.0-9'),
          onMac: (scene.head, 2431, '1.1.0'),
        );

        await scene.draftBuilt();

        expect(
          [scene.failed, scene.github.tags],
          _refused(
            "version: they aren't all of 1.1.0: build them for it, with "
            'RUDDR_RELEASE=1.1.0 here and on the Mac:\n'
            '1.1.0 Ruddr-linux-x64.tar.gz\n'
            '1.1.0 the server it carries\n'
            '1.0.0-9 Ruddr.msix\n'
            '1.1.0 Ruddr.dmg\n',
          ),
        );
      });

      test("and Windows' package among them named as a test's, "
          'when a release takes them, '
          'then it refuses it, saying what gives it its own name.', () async {
        await scene.keepBuilt(
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: (scene.head, 2431, '1.1.0'),
          onMac: (scene.head, 2431, '1.1.0'),
          store: 'Ruddr.Test',
        );

        await scene.draftBuilt();

        expect(
          [scene.failed, scene.github.tags],
          _refused(
            "version: Ruddr.msix has a test's identity, which the Store takes "
            "for nobody's: give its build RUDDR_STORE_NAME, "
            'RUDDR_STORE_PUBLISHER and RUDDR_STORE_PUBLISHER_NAME, and build '
            'again\n',
          ),
        );
      });
    },
  );

  group(
    "Given the release 1.1.0 on main, every check passed on it, with Linux's app and the Mac's files built from it on a PC and nothing for Windows,",
    () {
      late ReleaseScene scene;

      setUpAll(() async {
        scene = await ReleaseScene.make(changelog: _release110);
        scene.github.compareMain(scene.head, status: 'identical');
        scene.github.tellStatus(
          scene.head,
          context: 'every-check',
          state: 'success',
          description: '12,410 tests',
        );
        await scene.keepBuilt(
          linux: (scene.head, 2431, '1.1.0'),
          server: (scene.head, 2431, '1.1.0'),
          windows: null,
          onMac: (scene.head, 2431, '1.1.0'),
        );
      });

      group('when they are taken with --no-windows,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await scene.draftBuilt(options: ['--no-windows']);
        });

        test(
          "then GitHub has a draft of it, with Linux's files and the Mac's.",
          () {
            expect(
              [
                scene.github.release('v1.1.0')?.isDraft,
                scene.github.filesOf('v1.1.0'),
              ],
              [
                true,
                [
                  'Ruddr-linux-x64.tar.gz',
                  'Ruddr-linux-x64.tar.gz.sig',
                  'Ruddr.dmg',
                  'SHA256SUMS',
                  'appcast.xml',
                  'install.sh',
                  'latest.json',
                ],
              ],
            );
          },
        );

        test(
          'then it says that Windows is missing, and which commit its package is of.',
          () {
            expect(
              result.stdout,
              contains(
                'It has nothing for Windows, as --no-windows asked: build its '
                'package from ${scene.head}\n',
              ),
            );
          },
        );

        test('then nothing for the Store stays beside the files.', () {
          expect(scene.left, ['files', 'step']);
        });
      });
    },
  );

  test("Given the Mac's files saying twice which build they are, "
      "when a release takes them and Linux's app with --no-windows, "
      'then it refuses them, naming what each says.', () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keepBuilt(
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: null,
      onMac: (scene.head, 2431, '1.1.0'),
    );
    await File(
      '${scene.mac}/ruddr.number',
    ).writeAsString('2431\n${scene.head} 2431\n');

    await scene.draftBuilt(options: ['--no-windows']);

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        'files: one of them says which build it is more than once:\n'
        '${scene.head} 2431 Ruddr-linux-x64.tar.gz\n'
        '${scene.head} 2431 the server it carries\n'
        '${scene.head} 2431\n'
        '${scene.head} 2431 Ruddr.dmg\n',
      ),
    );
  });

  test("Given Linux's app and the Mac's of two commits, "
      'when a release takes them with --no-windows, '
      "then it refuses them, naming each one's commit.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keepBuilt(
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: null,
      onMac: (_anotherCommit, 2431, '1.1.0'),
    );

    await scene.draftBuilt(options: ['--no-windows']);

    expect(
      [scene.failed, scene.github.tags],
      _refused(
        "files: they aren't of one build:\n"
        '${scene.head} 2431 Ruddr-linux-x64.tar.gz\n'
        '${scene.head} 2431 the server it carries\n'
        '$_anotherCommit 2431 Ruddr.dmg\n',
      ),
    );
  });

  test("Given a run whose Windows' package has a test's name, "
      'when a release takes its files with --no-windows, '
      "then GitHub has a draft of it, whatever that package is.", () async {
    final scene = await ReleaseScene.make(changelog: _release110);
    await scene.keep(
      run: '41',
      linux: (scene.head, 2431, '1.1.0'),
      server: (scene.head, 2431, '1.1.0'),
      windows: (scene.head, 2431, '1.1.0'),
      onMac: (scene.head, 2431, '1.1.0'),
      store: 'Ruddr.Test',
    );

    await scene.draft(run: '41', options: ['--no-windows']);

    expect(
      [scene.github.release('v1.1.0')?.isDraft, scene.left],
      [
        true,
        ['files', 'step'],
      ],
    );
  });

  group('Given the draft of 1.1.0,', () {
    late ReleaseScene scene;

    setUp(() async {
      scene = await ReleaseScene.make(changelog: _release110);
      await scene.keep(
        run: '41',
        linux: (scene.head, 2431, '1.1.0'),
        server: (scene.head, 2431, '1.1.0'),
        windows: (scene.head, 2431, '1.1.0'),
        onMac: (scene.head, 2431, '1.1.0'),
      );
      await scene.draft(run: '41');
    });

    test('when 1.1.0 is published, '
        "then it's public, and the newest.", () async {
      await scene.publish('1.1.0');

      expect(
        (scene.github.release('v1.1.0')?.isDraft, scene.github.latest),
        (false, 'v1.1.0'),
      );
    });

    test('and its Ruddr.dmg changed since, '
        'when 1.1.0 is published, '
        'then it refuses, naming the file, and the draft stays one.', () async {
      await File(
        '${scene.github.folder}/releases/v1.1.0/files/Ruddr.dmg',
      ).writeAsString('another image');

      final result = await scene.publish('1.1.0');

      expect(
        (result.stderr, scene.github.release('v1.1.0')?.isDraft),
        (
          "release.sh: the draft's files aren't those it was made with: "
              'Ruddr.dmg; nothing changed.\n',
          true,
        ),
      );
    });

    test('and its appcast.xml gone since, '
        'when 1.1.0 is published, '
        'then it refuses, naming the file, and the draft stays one.', () async {
      await File(
        '${scene.github.folder}/releases/v1.1.0/files/appcast.xml',
      ).delete();

      final result = await scene.publish('1.1.0');

      expect(
        (result.stderr, scene.github.release('v1.1.0')?.isDraft),
        (
          "release.sh: the draft's files aren't those it was made with: "
              'appcast.xml; nothing changed.\n',
          true,
        ),
      );
    });

    test('when 1.2.0 is published, '
        "then it refuses, as there's no draft of it.", () async {
      final result = await scene.publish('1.2.0');

      expect(
        (result.stderr, scene.github.release('v1.1.0')?.isDraft),
        ("release.sh: there's no draft of 1.2.0; nothing changed.\n", true),
      );
    });
  });
}

/// A commit that isn't the checkout's.
const _anotherCommit = '9f8e7d6c5b4a39281706f5e4d3c2b1a098765432';

/// A changelog on top of which 1.1.0 is a release.
const _release110 =
    '# Changelog\n\n'
    '## 1.1.0\n'
    '<!-- at 1a2b3c4d -->\n'
    '<!-- released 2027-01-19T14:20:00Z -->\n\n'
    '- feat: Adds a window for each chat.\n'
    "- fix: Fixes the tray's icon.\n";

/// A changelog on top of which 1.1.0-14 is an install.
const _install110 =
    '# Changelog\n\n'
    '## 1.1.0-14\n'
    '<!-- at 1a2b3c4d -->\n\n'
    '- feat: Adds a window for each chat. <!-- 20270104100000-L80.md -->\n';

/// What a release that made no draft leaves: [why], and nothing on GitHub.
List<Object> _refused(String why) => [why, const <String>[]];
