import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:ruddr_server/src/account/machine_id.dart';
import 'package:ruddr_server/src/backups/backup_stage.dart' show BackupFailure;
import 'package:ruddr_server/src/backups/backups.dart' show backupFolder;
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:ruddr_server/src/machine/app_gone.dart' show uninstallService;
import 'package:ruddr_server/src/machine/disk_service.dart' show Du;
import 'package:ruddr_server/src/machine/this_machine.dart' show MachineOs;
import 'package:ruddr_server/src/machine/wsl_distro.dart';
import 'package:ruddr_server/src/pairing/wifi_certificate.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import 'github/support/fake_github.dart';
import 'hc/support/waits.dart' show until;
import 'machine/support/machine_world.dart';
import 'support/executables.dart' show writeExecutable;
import 'support/lost_spawner.dart' show isThere;
import 'support/noted_program.dart';
import 'support/scratch_files.dart';
import 'team/support/team_support.dart' show gitRepository;

/// No program the server starts holds it for ever (S902): each has a time to
/// answer, by what it does, and one that ran out is ended with all it started.
/// What waited on it goes on as when it can't run, and says why.
void main() {
  /// The time each program here has to answer, in place of its own.
  const within = Duration(seconds: 1);

  /// What's said of one that had it.
  const ranOut = 'it took more than 1 s, and was ended';

  group(
    'Given a program that never answers, and one it started that stays as it\'s asked to end,',
    () {
      late NotedProgram program;
      late File started;
      late List<String> said;
      late Starts starts;

      setUp(() async {
        final folder = await newScratch('limits');
        started = File('$folder/started');
        program = await NotedProgram.make(
          'program',
          "(trap '' TERM; exec sleep 600) &\n"
              'echo \$! > "${started.path}"\n'
              '${NotedProgram.neverAnswers}',
        );
        said = [];
        starts = Starts(Starts.spawnerHere, log: said.add);
        addTearDown(starts.close);
      });

      group('when the server has given it its time,', () {
        late Object? failure;
        late List<bool> left;

        setUp(() async {
          failure = await starts
              .run(program.path, const [], within: within)
              .then<Object?>((_) => null, onError: (Object error) => error);
          left = [
            isThere(program.runs.single),
            isThere(int.parse(started.readAsStringSync().trim())),
          ];
        });

        test('then it fails as one that can\'t run, saying why.', () {
          expect(
            failure,
            isA<ProcessException>().having(
              (error) => error.message,
              'its words',
              ranOut,
            ),
          );
        });

        test('then neither is there.', () {
          expect(left, [false, false]);
        });

        test('then the server\'s log names it.', () {
          expect(said, ['${program.path}: $ranOut']);
        });
      });
    },
  );

  test(
    'Given a gh that never answers, '
    'when your notifications are read, '
    'then the read fails, saying why.',
    () async {
      final fake = await FakeGitHub.start(
        token: 'gho_fake-1',
        login: 'octo-owner',
      );
      final gh = await NotedProgram.make('gh', NotedProgram.neverAnswers);
      final client = GitHubClient(
        api: fake.api,
        gh: gh.path,
        ghWithin: within,
      );
      addTearDown(client.close);

      final read = client.read('/notifications');

      await expectLater(
        read,
        throwsA(
          isA<GitHubException>()
              .having(
                (error) => error.failure,
                'what failed',
                GitHubFailure.noLogin,
              )
              .having(
                (error) => error.message,
                'its words',
                'could not run gh: $ranOut',
              ),
        ),
      );
    },
  );

  test(
    'Given a df that never answers in WSL, and Windows\' loop saying that the CPU is at 20%, '
    'when the app watches the machine, '
    'then it gets that figure, and none of WSL\'s disk.',
    () async {
      final df = await NotedProgram.make('df', NotedProgram.neverAnswers);
      final world = await MachineWorld.start(
        windows: [
          windowsLine(
            cpu: 20,
            ramTotal: 80,
            available: 27,
            vm: 22,
            diskTotal: 930,
            diskFree: 105,
          ),
        ],
        dfProgram: df.path,
        diskWithin: within,
      );

      final events = world.watching();
      await until(
        () => events.lastOrNull?.machine?.cpu != null,
        what: 'the CPU\'s figure',
      );

      final machine = events.last.machine!;
      expect((machine.cpu, machine.wslDiskUses), (20, null));
    },
  );

  test(
    'Given WSL\'s drive C: at a scratch folder, whose PowerShell never answers, '
    'when a backup looks for where it goes, '
    'then it fails, saying that Windows\' folder wasn\'t found.',
    () async {
      final drive = await newScratch('drive');
      writeExecutable(
        WslDistro.powershellOn(drive),
        '#!/bin/sh\n${NotedProgram.neverAnswers}\n',
      );

      final folder = backupFolder(
        dataFolder: '$drive/data',
        onWsl: true,
        windowsLocalAppData: () => WslDistro.localAppData(
          windowsDrive: () async => drive,
          within: within,
        ),
      );

      await expectLater(
        folder,
        throwsA(
          isA<BackupFailure>().having(
            (error) => error.message,
            'its words',
            'Windows\' local app data wasn\'t found, and backups never go on '
                'WSL\'s disk',
          ),
        ),
      );
    },
  );

  test(
    'Given a systemd-run that never answers, '
    'when the server finds how a land\'s commands give way to the rest, '
    'then they run under nice.',
    () async {
      final systemd = await NotedProgram.make(
        'systemd-run',
        NotedProgram.neverAnswers,
      );

      final lowered = await Landing.lowFound(
        environment: {'PATH': '${systemd.folder}:/usr/bin:/bin'},
        within: within,
      );

      expect(lowered, Landing.niced);
    },
  );

  group('Given an openssl that never answers, and no certificate yet,', () {
    late String dataFolder;
    late NotedProgram openssl;

    setUp(() async {
      dataFolder = await newScratch('wifi-certificate');
      openssl = await NotedProgram.make('openssl', NotedProgram.neverAnswers);
    });

    test(
      'when the Wi-Fi listener\'s certificate is made, '
      'then there\'s none, and the log says why.',
      () async {
        final log = <String>[];

        final made = await WifiCertificate.inFolder(
          dataFolder,
          openssl: openssl.path,
          log: log.add,
          within: within,
        );

        expect(made, isNull);
        expect(log, [
          'openssl couldn\'t make the Wi-Fi listener\'s certificate: $ranOut',
        ]);
      },
    );
  });

  group(
    'Given WSL whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592, and a Windows whose reg.exe never answers,',
    () {
      const guid = '7c9e6679-7425-40de-944b-e07fc1f90ae7';
      late String regExe;
      late MachineId reader;

      setUp(() async {
        final root = await newScratch('machine-id');
        await writeFiles(root, {
          'etc/machine-id': '5d41402abc4b2a76b9719d911017c592\n',
        });
        final drive = await newScratch('windows-c');
        regExe = '$drive/Windows/System32/reg.exe';
        writeExecutable(regExe, '#!/bin/sh\n${NotedProgram.neverAnswers}\n');
        reader = MachineId(
          os: MachineOs.linux,
          vm: 'WSL',
          root: root,
          windowsDrive: () async => drive,
          within: within,
        );
      });

      test(
        'when its id is read, '
        'then it has none, rather than WSL\'s own, another machine\'s to the cloud.',
        () async {
          final id = await reader.read();

          expect(id, isNull);
        },
      );

      test(
        'when its id is read again after that, reg.exe answering 7c9e6679-7425-40de-944b-e07fc1f90ae7 by then, '
        'then it is that one\'s.',
        () async {
          await reader.read();
          writeExecutable(
            regExe,
            '#!/bin/sh\necho "    MachineGuid    REG_SZ    $guid"\n',
          );

          final id = await reader.read();

          expect(id, MachineId.hashOf(guid));
        },
      );
    },
  );

  group(
    'Given WSL whose /etc/machine-id is 5d41402abc4b2a76b9719d911017c592, and whose wslpath never answers where Windows\' drive C: is,',
    () {
      const guid = '7c9e6679-7425-40de-944b-e07fc1f90ae7';
      late String drive;
      late NotedProgram wslpath;
      late List<String> said;
      late MachineId reader;

      setUp(() async {
        final root = await newScratch('machine-id');
        await writeFiles(root, {
          'etc/machine-id': '5d41402abc4b2a76b9719d911017c592\n',
        });
        drive = await newScratch('windows-c');
        writeExecutable(
          '$drive/Windows/System32/reg.exe',
          '#!/bin/sh\necho "    MachineGuid    REG_SZ    $guid"\n',
        );
        wslpath = await NotedProgram.make('wslpath', NotedProgram.neverAnswers);
        said = [];
        reader = MachineId(
          os: MachineOs.linux,
          vm: 'WSL',
          root: root,
          wslpath: wslpath.path,
          within: within,
          log: said.add,
        );
      });

      test(
        'when its id is read, '
        'then it has none, rather than WSL\'s own, another machine\'s to the cloud, and says why.',
        () async {
          final id = await reader.read();

          expect(id, isNull);
          expect(said, [
            'this machine\'s id couldn\'t be read now, so it can\'t sign in: '
                '${wslpath.path}: $ranOut',
          ]);
        },
      );

      test(
        'when its id is read again after that, wslpath answering by then, '
        'then it is Windows\' own.',
        () async {
          await reader.read();
          writeExecutable(wslpath.path, '#!/bin/sh\necho "$drive/"\n');

          final id = await reader.read();

          expect(id, MachineId.hashOf(guid));
        },
      );
    },
  );

  test(
    'Given a Grok whose Node never answers, '
    'when a session of its is read, '
    'then the read fails, saying why.',
    () async {
      final root = await newScratch('grok');
      final lock = await File('$root/lock').writeAsString('{}');
      final sdk = GrokSdk(lock: lock.path, folder: '$root/sdk');
      addTearDown(sdk.close);
      await Directory(
        '$root/sdk/${sha256.convert(await lock.readAsBytes())}',
      ).create(recursive: true);
      final node = await NotedProgram.make('node', NotedProgram.neverAnswers);

      final read = GrokReader(
        node: node.path,
        sdk: sdk,
        within: within,
      ).read('5e55e540-c11c-4a1a-8a1a-000000000902');

      await expectLater(
        read,
        throwsA(
          isA<GrokReaderException>().having(
            (error) => error.message,
            'its words',
            ranOut,
          ),
        ),
      );
    },
  );

  group('Given a land whose runner never says that it runs,', () {
    late NotedProgram runner;
    late Landing landing;

    setUp(() async {
      runner = await NotedProgram.make('runner', NotedProgram.neverAnswers);
      landing = Landing(runner: [runner.path], startsWithin: within);
    });

    test(
      'when it starts a command, '
      'then it fails, saying why, and that runner is gone.',
      () async {
        final folder = await newScratch('land');

        final failure = await landing
            .run(folder, 'true', [])
            .then<Object?>((_) => null, onError: (Object error) => error);
        await until(
          () => !isThere(runner.runs.single),
          what: 'the runner gone',
        );

        expect('$failure', contains('its runner didn\'t start within 1 s'));
      },
    );
  });

  test(
    'Given a gh that ended, and left a program that holds its output open, '
    'when a land has it cancel a run, '
    'then the land is told that gh didn\'t answer.',
    () async {
      final folder = await newScratch('gh');
      final left = File('$folder/left');
      final gh = await NotedProgram.make(
        'gh',
        'sleep 600 &\necho \$! > "${left.path}"',
      );
      addTearDown(
        () => Process.killPid(int.parse(left.readAsStringSync().trim())),
      );
      final landing = Landing(
        gh: gh.path,
        ghWait: within,
        runner: const [],
      );

      final cancelled = landing.cancelRun(folder, '7');

      await expectLater(
        cancelled,
        throwsA(
          isA<LandException>().having(
            (error) => error.message,
            'its words',
            'gh run cancel didn\'t answer within 1 s',
          ),
        ),
      );
    },
  );

  test(
    'Given the project app, on a disk git never reads a commit\'s files from, '
    'when a review writes them in a folder, '
    'then it fails, saying why.',
    () async {
      final app = await gitRepository(name: 'app');
      final git = await NotedProgram.make('git', NotedProgram.neverAnswers);
      final review = ReviewGit(git: git.path, staysWithin: within);

      final written = review.exportTo(app, 'main', '$app/base');

      await expectLater(
        written,
        throwsA(
          isA<ReviewGitException>().having(
            (error) => error.message,
            'its words',
            'git archive: $ranOut',
          ),
        ),
      );
    },
  );

  test(
    'Given a du that told one folder of two, and never the other, '
    'when the disk measures both, '
    'then the measure fails, rather than tell the one.',
    () async {
      final folder = await newScratch('du');
      final du = await NotedProgram.make(
        'du',
        "printf '64\\t1798000000\\t$folder/one\\0'\n"
            '${NotedProgram.neverAnswers}',
      );

      final measured = Du(
        command: [du.path],
        within: within,
      ).measure(['$folder/one', '$folder/two']);

      await expectLater(
        measured,
        throwsA(
          isA<ProcessException>().having(Du.untold, 'says nothing', isTrue),
        ),
      );
    },
  );

  test(
    'Given a systemd that never answers, '
    'when the service goes with its app, '
    'then that fails, saying why.',
    () async {
      final systemd = await NotedProgram.make(
        'systemd-run',
        NotedProgram.neverAnswers,
      );

      final left = uninstallService(
        await newScratch('data'),
        environment: {'PATH': '${systemd.folder}:/usr/bin:/bin'},
        within: within,
      );

      await expectLater(
        left,
        throwsA(
          isA<ProcessException>().having(
            (error) => error.message,
            'its words',
            ranOut,
          ),
        ),
      );
    },
  );
}
