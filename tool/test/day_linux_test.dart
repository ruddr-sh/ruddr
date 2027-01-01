import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

/// The walks of a release on fresh Linux systems, on a PC of ours (S954;
/// tool/ci/day_linux.py): which ones it gets, what's red, and what's cleaned.
/// A stand-in takes podman's place, whose systems say what each test has them
/// say; the containers themselves are walked by a release.
void main() {
  test(
    'Given a release and the one before it, '
    'when its walks are listed, '
    'then each system gets a first install, an update and a removal, and what a system can lack or refuse is walked once.',
    () async {
      final scene = await _Scene.make();

      final walks = await scene.list();

      expect(walks, [
        'Ubuntu 26.04, first install',
        'Ubuntu 26.04, update',
        'Ubuntu 26.04, removal',
        'Ubuntu 24.04, first install',
        'Ubuntu 24.04, update',
        'Ubuntu 24.04, removal',
        'Ubuntu 24.04, backup',
        'Ubuntu 24.04, from a terminal',
        'Ubuntu 24.04, no systemd of theirs',
        'Ubuntu 24.04, no lingering',
        'Ubuntu 24.04, full disk',
        'Ubuntu 24.04, no network',
        'Ubuntu 24.04, download cut short',
        'Ubuntu 24.04, a home with a space and an accent',
        'Ubuntu 22.04, first install',
        'Ubuntu 22.04, update',
        'Ubuntu 22.04, removal',
        'Debian 13, first install',
        'Debian 13, update',
        'Debian 13, removal',
        'Debian 12, first install',
        'Debian 12, update',
        'Debian 12, removal',
        'Debian 12, another account',
        'Fedora 45, first install',
        'Fedora 45, update',
        'Fedora 45, removal',
        'Fedora 45, backup',
        'Fedora 45, from a terminal',
        'Ubuntu 20.04, too old',
      ]);
    },
  );

  test('Given a release with none before it, '
      'when its walks are listed, '
      'then no update is among them.', () async {
    final scene = await _Scene.make();

    final walks = await scene.list(before: 'none');

    expect(
      [
        walks.where((walk) => walk.endsWith(', update')),
        walks.where((walk) => walk.endsWith(', first install')).length,
      ],
      [isEmpty, 6],
    );
  });

  group(
    'Given a release that tells a person on Ubuntu 20.04 that their system is too old, '
    'when it is walked there,',
    () {
      late _Scene scene;
      late int ended;

      setUpAll(() async {
        scene = await _Scene.make();
        await scene.says(_tooOld, exit: 1);
        ended = await scene.walk(only: ['Ubuntu 20.04, too old']);
      });

      test('then it ends well, and its page says that it holds.', () {
        expect(
          [ended, scene.page],
          [0, contains('**It holds.**\n\n- **Ubuntu 20.04:** 2 held.\n')],
        );
      });

      test('then its page says what was not tried.', () {
        expect(
          scene.page.split('\n').first,
          'The release walked is of 1a2b3c4d5e, number 1002. '
          'No update was walked: no release before it was given. '
          'Not all of its walks were taken, only those named. '
          'No window of the app was opened, and no ARM PC was tried.',
        );
      });

      test(
        'then the record names the system as refused, and that it is in part.',
        () {
          expect(
            scene.left('walked'),
            'Ubuntu 20.04 (refused as too old), with no update, in part\n',
          );
        },
      );

      test('then what the person read is there, word for word.', () {
        expect(
          scene.left('Ubuntu 20.04, too old/screen.txt'),
          contains('\n$_tooOld\n[ended with 1 after '),
        );
      });

      test('then no container is left.', () {
        expect(scene.containers, isEmpty);
      });
    },
  );

  test(
    'Given a release that tells a person on Ubuntu 20.04 that their system is too old, on a system that gives their terminal orders of its own, '
    'when it is walked there, '
    'then what they read is there without the orders.',
    () async {
      final scene = await _Scene.make();
      await scene.says(
        '\x1b]3008;start=ab;hostname=fresh\x1b\\$_tooOld\x1b[0m',
        exit: 1,
      );

      await scene.walk(only: ['Ubuntu 20.04, too old']);

      expect(
        scene.left('Ubuntu 20.04, too old/screen.txt'),
        contains('\n$_tooOld\n[ended with 1 after '),
      );
    },
  );

  group(
    'Given a release that goes in on Ubuntu 20.04, whose C library it can\'t run with, '
    'when it is walked there,',
    () {
      late _Scene scene;
      late int ended;

      setUpAll(() async {
        scene = await _Scene.make();
        await scene.says('Ruddr is in your apps now.', exit: 0);
        ended = await scene.walk(only: ['Ubuntu 20.04, too old']);
      });

      test('then it ends badly, and its page says why.', () {
        expect(
          [ended, scene.page],
          [
            1,
            allOf(
              contains("**It doesn't hold:** 1 step failed."),
              contains(
                "| a system that's too old is told so, and nothing changes "
                '| **failed:** Ruddr is in your apps now. |',
              ),
            ),
          ],
        );
      });

      test('then a release has no record to carry.', () {
        expect(File('${scene.folder}/walked').existsSync(), isFalse);
      });
    },
  );

  test(
    "Given a system that can't be fetched, and one that can, "
    'when both are walked, '
    'then the first is said to be untried, with why, the second is walked, and it ends badly.',
    () async {
      final scene = await _Scene.make();
      await scene.says(_tooOld, exit: 1);
      await scene.cantFetch('docker.io/library/debian:12');

      final ended = await scene.walk(
        only: ['Debian 12, removal', 'Ubuntu 20.04, too old'],
      );

      expect(
        [ended, scene.page],
        [
          1,
          allOf(
            contains(
              "**It doesn't hold:** 1 step failed, and 1 walk didn't come to an "
              'end.',
            ),
            contains(
              "| **failed:** docker.io/library/debian:12 couldn't be fetched: "
              'Error: no route to host |',
            ),
            contains('- **Ubuntu 20.04:** 2 held.'),
          ),
        ],
      );
    },
  );

  group('Given a release whose install says what it fetches and never ends, '
      'when a walk of it is given 2 seconds,', () {
    late _Scene scene;
    late int ended;

    setUpAll(() async {
      scene = await _Scene.make();
      await scene.hasFault('hangs');
      ended = await scene.walk(only: ['Ubuntu 24.04, removal'], within: '2');
    });

    test('then it ends there, and its page says so.', () {
      expect(
        [ended, scene.page],
        [1, contains('**failed:** it still went on after 2 s |')],
      );
    });

    test('then what the person had read by then is there.', () {
      expect(
        scene.left('Ubuntu 24.04, removal/screen.txt'),
        contains('| sh\nFetching Ruddr.\nIt is nearly th\n'),
      );
    });

    test('then its container goes.', () {
      expect(scene.containers, isEmpty);
    });
  });

  test('Given a release and the one before it, '
      'when a walk of it is given no time at all, '
      'then it is refused, with nothing walked.', () async {
    final scene = await _Scene.make();

    final ended = await scene.walk(
      only: ['Ubuntu 24.04, removal'],
      within: '0',
    );

    expect([ended, Directory(scene.folder).existsSync()], [2, isFalse]);
  });

  test('Given a system whose image is made on this PC, '
      'when a release is walked there, '
      'then both the making and the walk are held to 2 CPUs.', () async {
    final scene = await _Scene.make();
    await scene.says(_tooOld, exit: 1);

    await scene.walk(only: ['Ubuntu 20.04, too old']);

    expect(scene.cpus, ['made: 2', 'runs: 2']);
  });

  group('Given a release and the one before it,', () {
    late _Scene scene;

    setUp(() async => scene = await _Scene.make());

    test(
      'and a system where an update, one that fails and a way back end as they should, '
      'when its update is walked there, '
      'then it holds.',
      () async {
        final ended = await scene.walk(
          only: ['Debian 13, update'],
          overTheOneBefore: true,
        );

        expect([ended, scene.unheld], [0, isEmpty]);
      },
    );

    test(
      'and the release asking for a library that the one before it went without, '
      'when its update is walked there, '
      'then the library is added as it asks, and it holds.',
      () async {
        await scene.hasFault('asks_for_more');

        final ended = await scene.walk(
          only: ['Debian 13, update'],
          overTheOneBefore: true,
        );

        expect(
          [
            ended,
            scene.unheld,
            '\$ sudo apt-get install libgbm1\n'
                .allMatches(scene.left('Debian 13, update/screen.txt'))
                .length,
          ],
          [0, isEmpty, 1],
        );
      },
    );

    test('and a way back that ends well and leaves the release running, '
        'when its update is walked there, '
        'then it fails, and the page names the build that runs.', () async {
      await scene.hasFault('stays_updated');

      final ended = await scene.walk(
        only: ['Debian 13, update'],
        overTheOneBefore: true,
      );

      expect(
        [ended, scene.unheld],
        [
          1,
          [
            allOf(
              startsWith(
                '| the version before answers once back | **failed:** ',
              ),
              contains('what runs is 1a2b3c4d5e6f7a8b9c0d 1002'),
              contains('where 9f8e7d6c5b4a3f2e1d0c 1001'),
            ),
          ],
        ],
      );
    });

    test(
      'and an update that fails and leaves the version before the one it replaced, '
      'when its update is walked there, '
      'then it fails, and the page names the build that runs.',
      () async {
        await scene.hasFault('falls_too_far');

        final ended = await scene.walk(
          only: ['Debian 13, update'],
          overTheOneBefore: true,
        );

        expect(
          [ended, scene.unheld],
          [
            1,
            [
              allOf(
                startsWith(
                  '| the release answers again after it | **failed:** ',
                ),
                contains('what runs is 9f8e7d6c5b4a3f2e1d0c 1001'),
                contains('where 1a2b3c4d5e6f7a8b9c0d 1002'),
              ),
            ],
          ],
        );
      },
    );

    test('and a removal that takes both the app and its server out, '
        'when its removal is walked, '
        'then it holds.', () async {
      final ended = await scene.walk(only: ['Debian 13, removal']);

      expect([ended, scene.unheld], [0, isEmpty]);
    });

    test('and a removal that ends well and leaves the app, its server gone, '
        'when its removal is walked, '
        'then it fails.', () async {
      await scene.hasFault('app_stays');

      final ended = await scene.walk(only: ['Debian 13, removal']);

      expect(
        [ended, scene.unheld],
        [
          1,
          [startsWith('| --remove takes the app and its entry out | **failed')],
        ],
      );
    });

    test("and a system that refuses another account the person's files, "
        'when another account asks for the chats, '
        'then it holds.', () async {
      final ended = await scene.walk(only: ['Debian 12, another account']);

      expect([ended, scene.unheld], [0, isEmpty]);
    });

    test("and a system that opens the person's files to every account, "
        'when another account asks for the chats, '
        'then it fails.', () async {
      await scene.hasFault('open_to_all');

      final ended = await scene.walk(only: ['Debian 12, another account']);

      expect(
        [ended, scene.unheld],
        [
          1,
          [
            startsWith(
              '| that account is refused the chats | **failed:** bob ',
            ),
          ],
        ],
      );
    });

    test(
      'and a system that lets another account read a file with no chat in it, '
      'when another account asks for the chats, '
      'then it fails, as nothing was refused.',
      () async {
        await scene.hasFault('no_words');

        final ended = await scene.walk(only: ['Debian 12, another account']);

        expect(
          [ended, scene.unheld],
          [
            1,
            ['| that account is refused the chats | **failed:** bob 0 |'],
          ],
        );
      },
    );

    test('and a system where no other account can be made, '
        'when another account is to ask for the chats, '
        'then it fails, as nobody asked.', () async {
      await scene.hasFault('nobody_else');

      final ended = await scene.walk(only: ['Debian 12, another account']);

      expect(
        [ended, scene.unheld.first],
        [
          1,
          '| another account asks for them | '
              '**failed:** su: user bob does not exist |',
        ],
      );
    });
  });

  group('Given a PC whose podman cannot remove a container, '
      'when a release that would hold is walked there,', () {
    late _Scene scene;
    late int ended;
    late ProcessResult cleaned;

    setUpAll(() async {
      scene = await _Scene.make();
      await scene.says(_tooOld, exit: 1);
      await scene.hasFault('stuck');
      ended = await scene.walk(only: ['Ubuntu 20.04, too old']);
      cleaned = await scene.clean();
    });

    test('then it ends badly, and its page says that the container stays.', () {
      expect(
        [ended, scene.unheld.single],
        [
          1,
          allOf(
            startsWith('| its container goes | **failed:** ruddr-walk-'),
            endsWith(' stays: Error: device or resource busy |'),
          ),
        ],
      );
    });

    test('then cleaning after it ends badly too, and says that it stays.', () {
      expect(
        [cleaned.exitCode, cleaned.stderr],
        [1, endsWith(' stays: Error: device or resource busy\n')],
      );
    });
  });

  test(
    'Given a walk stopped with no warning, its container, its images, the base it fetched and its lock left, '
    'when they are cleaned, '
    'then all of it goes.',
    () async {
      final scene = await _Scene.make();
      await scene.says(_tooOld, exit: 1);
      await scene.walk(only: ['Ubuntu 20.04, too old']);
      await scene.holds(
        container: 'ruddr-walk-ubuntu-20.04-too-old-7',
        label: 'sh.ruddr.walk',
      );
      await scene.leavesLock();

      await scene.clean();

      expect(
        [scene.containers, scene.images, scene.hasNetwork],
        [isEmpty, isEmpty, isFalse],
      );
    },
  );

  test(
    "Given a PC with a container and an image named as the walks' are, with no label of theirs, and a system's base from before them, "
    'when a release is walked there and cleaned, '
    'then those are left, and they alone.',
    () async {
      final scene = await _Scene.make();
      await scene.says(_tooOld, exit: 1);
      await scene.holds(
        container: 'ruddr-walk-notes-7',
        images: ['localhost/ruddr-walk-notes', _oldUbuntu],
      );
      await scene.walk(only: ['Ubuntu 20.04, too old']);

      await scene.clean();

      expect(
        [scene.containers, scene.images],
        [
          ['ruddr-walk-notes-7'],
          ['localhost/ruddr-walk-notes', _oldUbuntu],
        ],
      );
    },
  );

  group('Given a walk that goes on,', () {
    late _Scene scene;
    late Process walk;

    setUp(() async {
      scene = await _Scene.make();
      await scene.hasFault('hangs');
      walk = await scene.startWalk(only: 'Ubuntu 24.04, removal');
    });

    test('when it is cleaned up after by a program whose caches are elsewhere, '
        'then that is refused, naming the walk, and nothing goes.', () async {
      final cleaned = await scene.clean(cachesIn: 'elsewhere');

      expect(
        [
          cleaned.exitCode,
          cleaned.stderr,
          scene.containers,
          scene.hasNetwork,
          scene.images.last,
        ],
        [
          75,
          'day_linux.py: another call of it goes on, pid ${walk.pid}; '
              'nothing was done\n',
          hasLength(1),
          isTrue,
          'localhost/ruddr-walk-ubuntu-24.04',
        ],
      );
    });

    test(
      'when it is walked again into the same folder, '
      "then that is refused, and the first walk's report is as it was.",
      () async {
        const report = 'Ubuntu 24.04, removal/screen.txt';
        final before = scene.left(report);

        final ended = await scene.walk(
          only: ['Ubuntu 24.04, removal'],
          again: true,
        );

        // The first may have written on since.
        expect(
          [ended, before, scene.left(report)],
          [75, contains('Ubuntu 24.04, removal'), startsWith(before)],
        );
      },
    );

    test('when another walk is started, '
        'then that is refused, with nothing walked.', () async {
      final ended = await scene.walk(
        only: ['Ubuntu 20.04, too old'],
        into: 'others',
      );

      expect(
        [ended, scene.containers, scene.has('others')],
        [75, hasLength(1), isFalse],
      );
    });

    test('when it is stopped from outside, '
        'then its container goes with it.', () async {
      walk.kill();
      await walk.exitCode.timeout(const Duration(minutes: 1));

      expect(scene.containers, isEmpty);
    });
  });

  test(
    'Given a walk whose first system is still being made, with no container yet, '
    'when it is cleaned up after, '
    'then that is refused, and what it needs stays.',
    () async {
      final scene = await _Scene.make();
      await scene.hasFault('slow_to_make');
      await scene.startWalk(only: 'Ubuntu 24.04, removal', asItMakes: true);

      final cleaned = await scene.clean();

      expect(
        [cleaned.exitCode, scene.hasNetwork, scene.images],
        [
          75,
          isTrue,
          ['docker.io/library/ubuntu:24.04'],
        ],
      );
    },
  );

  test('Given a folder with an earlier walk, '
      'when a release is walked into it again, '
      "then it has the new walk's page alone.", () async {
    final scene = await _Scene.make();
    await scene.says('Ruddr is in your apps now.', exit: 0);
    await scene.walk(only: ['Ubuntu 20.04, too old']);
    await scene.says(_tooOld, exit: 1);

    final ended = await scene.walk(
      only: ['Ubuntu 20.04, too old'],
      again: true,
    );

    expect([ended, scene.unheld], [0, isEmpty]);
  });

  test("Given a folder of somebody's own files, "
      'when a release is walked into it again, '
      'then it is refused, and that folder is as it was.', () async {
    final scene = await _Scene.make();
    final notes = File('${scene.folder}/notes.md');
    await notes.create(recursive: true);

    final ended = await scene.walk(
      only: ['Ubuntu 20.04, too old'],
      again: true,
    );

    expect([ended, notes.existsSync()], [1, isTrue]);
  });

  test('Given a folder with the walks of another release, '
      'when a release is to be walked into it, '
      'then it is refused, and that folder is as it was.', () async {
    final scene = await _Scene.make();
    final page = File('${scene.folder}/page.md');
    await page.create(recursive: true);
    await page.writeAsString('**It holds.**');

    final ended = await scene.walk(only: ['Ubuntu 20.04, too old']);

    expect([ended, scene.page], [1, '**It holds.**']);
  });
}

/// What install.sh says where the system's C library is too old for Ruddr.
const _tooOld =
    'Ruddr runs on Ubuntu 22.04, Debian 12 and any Linux as new, and this '
    "one's C library is older. Nothing changed.";

const _oldUbuntu = 'docker.io/library/ubuntu:20.04';

/// A release's folder, the one before it and a stand-in for podman, beside the
/// script itself (mechanics only).
final class _Scene {
  _Scene._(this._home);

  final String _home;

  /// Where the walks go.
  String get folder => '$_home/walks';

  /// One whose release is of the commit 1a2b3c4d5e, number 1002, and the one
  /// before it of 9f8e7d6c5b, number 1001, and whose podman has nothing yet.
  static Future<_Scene> make() async {
    final home = await Directory.systemTemp.createTemp('day-linux-');
    addTearDown(() => home.delete(recursive: true));
    final scene = _Scene._(home.path);
    await Directory('${home.path}/podman/containers').create(recursive: true);
    await scene._write('podman/images', '');
    await scene._run('python3', ['-I', '-c', _emptyDatabase]);
    await Directory('${home.path}/bin').create();
    await Link(
      '${home.path}/bin/podman',
    ).create(File('test/support/stand_in_podman.sh').absolute.path);
    await scene._release(
      'release',
      build: '1a2b3c4d5e6f7a8b9c0d',
      number: 1002,
    );
    await scene._release('before', build: '9f8e7d6c5b4a3f2e1d0c', number: 1001);
    return scene;
  }

  /// Has each system answer the one line with [words], and end with [exit].
  Future<void> says(String words, {required int exit}) async {
    await _write('podman/one_line', '$words\n');
    await _write('podman/one_line_exit', '$exit');
  }

  /// Gives each system the [fault] that stand_in_podman.sh has by that name.
  Future<void> hasFault(String fault) => _write('podman/$fault', '');

  /// Has the registry refuse [image].
  Future<void> cantFetch(String image) => _write('podman/unreachable', image);

  /// Gives this PC a [container] with that [label], if any, and [images], from
  /// before.
  Future<void> holds({
    required String container,
    String label = '',
    List<String> images = const [],
  }) async {
    await _write('podman/containers/$container/label', '$label\n');
    await File('$_home/podman/images').writeAsString(
      [for (final image in images) '$image - -\n'].join(),
      mode: FileMode.append,
    );
  }

  /// Leaves the lock's file, as a program that ended does.
  Future<void> leavesLock() => _write('lock', '');

  /// The walks a release gets, with [before] as the one before it.
  Future<List<String>> list({String? before}) async {
    final ran = await _day(['--list', ?before]);
    return '${ran.stdout}'.trim().split('\n');
  }

  /// Takes the walks named, each for [within] seconds at most, of the release
  /// with none before it, or [overTheOneBefore], into the folder walks or the one
  /// named, [again] or for the first time, and gives what it ended with.
  Future<int> walk({
    required List<String> only,
    String within = '100',
    bool overTheOneBefore = false,
    String into = 'walks',
    bool again = false,
  }) async {
    final ran = await _day([
      '$_home/release',
      if (overTheOneBefore) '$_home/before' else 'none',
      '$_home/$into',
      if (again) '--again',
      '--within',
      within,
      for (final walk in only) ...['--only', walk],
    ]);
    return ran.exitCode;
  }

  /// Starts the walk [only], and gives it once its container is there, or, with
  /// [asItMakes], while the stand-in makes its system's image (`slow_to_make`).
  Future<Process> startWalk({
    required String only,
    bool asItMakes = false,
  }) async {
    final podman = '$_home/podman';
    final reached = Directory(asItMakes ? podman : '$podman/containers')
        .watch(events: FileSystemEvent.create)
        .firstWhere((made) => !asItMakes || made.path == '$podman/making');
    final walk = await Process.start(
      _script,
      ['$_home/release', 'none', folder, '--only', only],
      environment: _environment('.cache'),
      includeParentEnvironment: false,
    );
    addTearDown(walk.kill);
    unawaited(walk.stdout.drain<void>());
    unawaited(walk.stderr.drain<void>());
    await reached.timeout(const Duration(minutes: 1));
    return walk;
  }

  Future<ProcessResult> clean({String cachesIn = '.cache'}) =>
      _day(['clean'], cachesIn: cachesIn);

  /// Whether the folder [name] is there.
  bool has(String name) => Directory('$_home/$name').existsSync();

  /// The text of what the walks left at [path].
  String left(String path) => File('$folder/$path').readAsStringSync();

  String get page => left('page.md');

  /// The lines of the page's table whose step didn't hold.
  List<String> get unheld => [
    for (final line in page.split('\n'))
      if (line.startsWith('| ') && line.contains('**failed')) line,
  ];

  /// The names of the containers there now.
  List<String> get containers => [
    for (final each in Directory('$_home/podman/containers').listSync())
      each.path.split('/').last,
  ];

  /// The images there now, by name, `-` for one that has none.
  List<String> get images => [
    for (final line in File('$_home/podman/images').readAsLinesSync())
      line.split(' ').first,
  ];

  /// Whether the walks' own network is there.
  bool get hasNetwork => File('$_home/podman/network').existsSync();

  /// How many CPUs each image was made by and each system had, in order.
  List<String> get cpus => File('$_home/podman/cpus').readAsLinesSync();

  static final _script = File('ci/day_linux.py').absolute.path;

  Map<String, String> _environment(String cachesIn) => {
    'PATH':
        '$_home/bin:${File(Platform.resolvedExecutable).parent.path}:'
        '/usr/bin:/bin',
    'HOME': _home,
    'HERE': '$_home/podman',
    'XDG_CACHE_HOME': '$_home/$cachesIn',
    // Each test's own, beside a walk of this PC's.
    'RUDDR_WALK_LOCK': '$_home/lock',
  };

  Future<ProcessResult> _day(
    List<String> arguments, {
    String cachesIn = '.cache',
  }) => Process.run(
    _script,
    arguments,
    environment: _environment(cachesIn),
    includeParentEnvironment: false,
  );

  /// Makes the folder [name] of a release whose app and server are of [build].
  Future<void> _release(
    String name, {
    required String build,
    required int number,
  }) async {
    final app = 'work/$name/app/ruddr';
    for (final MapEntry(key: path, value: text) in {
      'work/$name/ruddr/bundle/bin/main': '#!/bin/sh\n',
      'work/$name/ruddr/bundle/lib/libdartaotmain.so': 'the code of $number\n',
      'work/$name/ruddr/config/changes.json':
          '{"build": "$build", "buildNumber": $number, "changes": []}\n',
      '$app/install.sh': '#!/bin/sh\n',
      '$app/ruddr.build': '$build\n',
      '$app/ruddr.number': '$number\n',
    }.entries) {
      await _write(path, text);
    }
    await Directory('$_home/$app/server').create();
    await Directory('$_home/$name/linux').create(recursive: true);
    await _pack('$app/server/ruddr.tar.gz', from: 'work/$name');
    await _pack('$name/linux/Ruddr-linux-x64.tar.gz', from: 'work/$name/app');
  }

  /// Packs the folder ruddr in [from] as [archive].
  Future<void> _pack(String archive, {required String from}) =>
      _run('tar', ['-czf', archive, '-C', from, 'ruddr']);

  Future<void> _write(String path, String text) async {
    final file = File('$_home/$path');
    await file.create(recursive: true);
    await file.writeAsString(text);
  }

  Future<void> _run(String executable, List<String> arguments) async {
    final ran = await Process.run(
      executable,
      arguments,
      workingDirectory: _home,
    );
    if (ran.exitCode != 0) {
      throw StateError('$executable $arguments: ${ran.stderr}');
    }
  }

  /// Makes the database a server has before its first chat, in what the walks
  /// read and write of it.
  static const _emptyDatabase = '''
import sqlite3
database = sqlite3.connect("podman/empty.db")
database.execute("create table project (id integer primary key, name, folder, palette, createdAt)")
database.execute("create table chat (id integer primary key, agentKind, cwd, createdAt, avatarSeed, "
    "name, draft, draftAt, draftVersion, projectId)")
database.commit()
''';
}
