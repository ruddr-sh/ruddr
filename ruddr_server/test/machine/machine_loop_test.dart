import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';

/// Windows' PowerShell loop (S270; platform.md, Windows with WSL): a plain
/// script the server writes beside itself and runs by its path, never an
/// encoded command, its errors read in UTF-8; after three runs in a row
/// that end before a line, or don't start, it stops, the machine saying
/// why in its last error's words, until the machine bar's start runs it
/// again, one run at a time. One that can't run says why from the start.
void main() {
  group(
    'Given Windows\' PowerShell here, the server\'s folder a scratch one, and WSL\'s distro ruddr-test,',
    () {
      late Directory folder;

      setUpAll(() async {
        folder = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => folder.delete(recursive: true));
      });

      group('when the server makes its loop,', () {
        late WindowsLoop loop;
        late String windowsName;

        setUpAll(() async {
          loop = await MachineService.defaultLoop(
            distro: 'ruddr-test',
            folder: folder.path,
          );
          // The script's path as Windows names it, `wslpath`'s.
          windowsName =
              '${(await Process.run('wslpath', ['-w', '${folder.path}/machine.ps1'])).stdout}'
                  .trim();
        });

        test(
          'then it writes the loop for its distro beside it, as machine.ps1, in UTF-8 with its mark.',
          () async {
            expect(await File('${folder.path}/machine.ps1').readAsBytes(), [
              ...[0xEF, 0xBB, 0xBF],
              ...utf8.encode(MachineService.scriptFor('ruddr-test')),
            ]);
          },
        );

        test(
          'then its command runs that file by its path as Windows names it, from Windows\' drive C:, its policy bypassed for that run, its output in UTF-8 first, and no command encoded.',
          () {
            expect(
              [loop.command, loop.folder],
              [
                [
                  MachineService.powershell,
                  '-NoProfile',
                  '-NonInteractive',
                  '-ExecutionPolicy',
                  'Bypass',
                  '-Command',
                  '[Console]::OutputEncoding = [Text.UTF8Encoding]::new(\$false); '
                      'try { & \'$windowsName\' } '
                      r'catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }',
                ],
                '/mnt/c',
              ],
            );
          },
        );
      });
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  group(
    'Given WSL\'s drive C: at a scratch folder that holds no PowerShell, and the server\'s folder a scratch one,',
    () {
      late Directory drive;
      late Directory folder;

      setUpAll(() async {
        drive = await Directory.systemTemp.createTemp('machine-drive.');
        addTearDown(() => drive.delete(recursive: true));
        folder = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => folder.delete(recursive: true));
      });

      group('when the machine starts with the loop the server made,', () {
        late MachineWorld world;

        setUpAll(() async {
          world = await MachineWorld.start(
            loop: await MachineService.defaultLoop(
              distro: 'ruddr-test',
              folder: folder.path,
              windowsDrive: () async => drive.path,
            ),
            meminfo: meminfoOf(total: 60, available: 47),
          );
        });

        test(
          'then the machine says Windows\' figures stopped, as PowerShell isn\'t where WSL puts the drive.',
          () {
            expect(
              world.machine.machine.windowsStopped,
              'Windows\' PowerShell isn\'t at '
              '${drive.path}/Windows/System32/WindowsPowerShell/v1.0/powershell.exe, '
              'where WSL puts Windows\' drive C:, so Windows\' figures can\'t be read.',
            );
          },
        );
      });
    },
  );

  group(
    'Given Windows\' PowerShell here, and the loop the server made for WSL\'s distro ruddr-test in a scratch folder,',
    () {
      late WindowsLoop loop;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => folder.delete(recursive: true));
        loop = await MachineService.defaultLoop(
          distro: 'ruddr-test',
          folder: folder.path,
        );
      });

      group('when the machine runs it,', () {
        late List<MachineEvent> events;

        setUpAll(() async {
          final world = await MachineWorld.start(
            loop: loop,
            meminfo: meminfoOf(total: 60, available: 47),
          );
          events = world.watching();
          await until(
            () => events.lastOrNull?.machine?.cpu != null,
            what: 'the loop\'s first line',
          );
        });

        test('then it is told Windows\' CPU, as the loop reads it.', () {
          expect(events.last.machine!.cpu, inInclusiveRange(0, 100));
        });
      });
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  group(
    'Given Windows\' PowerShell here, and the loop the server made for WSL\'s distro ruddr-test in a scratch folder, run by its command, its first line given,',
    () {
      late Process process;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => folder.delete(recursive: true));
        final loop = await MachineService.defaultLoop(
          distro: 'ruddr-test',
          folder: folder.path,
        );
        final command = loop.command!;
        process = await Process.start(
          command.first,
          command.sublist(1),
          workingDirectory: loop.folder,
        );
        // WSL's stub for it ended, the loop ends at its next line.
        addTearDown(() => process.kill());
        await untilDone(
          process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .first,
          'the loop\'s first line',
        );
      });

      group('when its stdin ends, as it does once its server ended,', () {
        late int code;

        setUpAll(() async {
          await process.stdin.close();
          code = await untilDone(
            process.exitCode,
            'the loop to end',
            within: loopEndsWithin,
          );
        });

        test('then it ends, with 0 (S547).', () {
          expect(code, 0);
        });
      });
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  group(
    'Given Windows\' PowerShell here, and the loop the server made for WSL\'s distro ruddr-test in a scratch folder, run by its command, its first line given, '
    'and its stdin held open and never written, as a copy of its server, killed as it started a process, holds it, forked and never started,',
    () {
      late _LoopRun run;

      setUpAll(() async {
        run = await _LoopRun.start();
      });

      group('when its turns pass with no beat on its stdin,', () {
        late int code;

        setUpAll(() async {
          code = await untilDone(run.process.exitCode, 'the loop to end');
        });

        test(
          'then it ends, with 0, once it heard no beat for 4 of its turns (L485).',
          () {
            expect(code, 0);
          },
        );
      });
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  group(
    'Given Windows\' PowerShell here, and the loop the server made for WSL\'s distro ruddr-test in a scratch folder, run by its command, its first line given, '
    'and a beat on its stdin with each of its lines, as its server beats on it,',
    () {
      late _LoopRun run;

      setUpAll(() async {
        run = await _LoopRun.start(beatEachLine: true);
      });

      group(
        'when 5 more of its lines came, more turns than the 4 with no beat that end it,',
        () {
          late bool ended;

          setUpAll(() async {
            final first = run.lines.length;
            await until(
              () => run.lines.length >= first + 5 || run.ended,
              what: 'the loop\'s 5 more lines',
            );
            ended = run.ended;
          });

          test('then it still runs (L485).', () {
            expect(ended, isFalse);
          });
        },
      );
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  group(
    'Given Windows\' PowerShell here, the loop the server made for WSL\'s distro ruddr-test in a scratch folder, its script then taken away, its restarts held,',
    () {
      late MachineWorld world;
      late String windowsName;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => folder.delete(recursive: true));
        final loop = await MachineService.defaultLoop(
          distro: 'ruddr-test',
          folder: folder.path,
        );
        await File('${folder.path}/machine.ps1').delete();
        windowsName =
            '${(await Process.run('wslpath', ['-w', '${folder.path}/machine.ps1'])).stdout}'
                .trim();
        world = await MachineWorld.start(
          loop: loop,
          restartsDriven: true,
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      group(
        'when it fails three times in a row, started again after each of the first two,',
        () {
          setUpAll(() async {
            await world.failUntilStopped();
          });

          test(
            'then the machine says it stopped in PowerShell\'s own words, read in UTF-8, naming the script.',
            () {
              // PowerShell's words are in Windows' own language.
              expect(
                world.machine.machine.windowsStopped,
                allOf(contains(windowsName), isNot(contains('\uFFFD'))),
              );
            },
          );
        },
      );
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  test(
    'Given the loop\'s trap at the head of a script whose next line fails, "Os contadores do Windows não respondem.", '
    'when Windows\' PowerShell runs it as the loop runs its script, '
    'then it writes those words alone, one line, in UTF-8, and ends with 1.',
    () async {
      final folder = await Directory.systemTemp.createTemp('machine-trap.');
      addTearDown(() => folder.delete(recursive: true));
      final script = File('${folder.path}/trap.ps1');
      // Its words made of ASCII, as the script is read in Windows' code
      // page: `[char]0x00E3` is ã.
      await script.writeAsString(
        '${MachineService.errorTrap}'
        "throw ('Os contadores do Windows n' + [char]0x00E3 + 'o respondem.')\n",
      );
      final windowsName =
          '${(await Process.run('wslpath', ['-w', script.path])).stdout}'
              .trim();
      final command = MachineService.commandFor(
        MachineService.powershell,
        windowsName,
      );

      final ran = await Process.run(
        command.first,
        command.sublist(1),
        workingDirectory: '/mnt/c',
        stderrEncoding: utf8,
      );

      expect(
        (
          ran.exitCode,
          '${ran.stderr}',
        ),
        (1, 'Os contadores do Windows não respondem.\r\n'),
      );
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  group(
    'Given Windows\' loop that fails each time it runs, its first two runs saying "Os contadores do Windows não respondem.", its third Windows\' refusal of its script, its words over two lines, then its details, its restarts held,',
    () {
      late Directory scratch;
      late MachineWorld world;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => scratch.delete(recursive: true));
        world = await MachineWorld.start(
          loop: WindowsLoop([
            '/bin/sh',
            '-c',
            r'''echo run >> "$0"
if [ "$(wc -l < "$0")" -lt 3 ]; then
  echo 'Os contadores do Windows não respondem.' >&2
  exit 1
fi
printf '%s\n' \
  'File C:\ruddr\machine.ps1 cannot be loaded because running scripts is disabled on this system. For more ' \
  'information, see about_Execution_Policies at https:/go.microsoft.com/fwlink/?LinkID=135170.' \
  '    + CategoryInfo          : SecurityError: (:) [], ParentContainsErrorRecordException' \
  '    + FullyQualifiedErrorId : UnauthorizedAccess' >&2
exit 1''',
            '${scratch.path}/runs',
          ]),
          restartsDriven: true,
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      group(
        'when it fails three times in a row, started again after each of the first two,',
        () {
          setUpAll(() async {
            await world.failUntilStopped();
          });

          test(
            'then the machine says it stopped, in its last error\'s words, its details left out.',
            () {
              expect(
                world.machine.machine.windowsStopped,
                r'File C:\ruddr\machine.ps1 cannot be loaded because running scripts is disabled on this system. For more '
                'information, see about_Execution_Policies at https:/go.microsoft.com/fwlink/?LinkID=135170.',
              );
            },
          );

          test('then it ran three times, and waits to start no more.', () {
            expect(
              (
                File('${scratch.path}/runs').readAsLinesSync().length,
                world.restartWaits,
              ),
              (3, false),
            );
          });
        },
      );
    },
  );

  group(
    'Given Windows\' loop whose first two runs fail, its third reading CPU 48.5% then ending, and its next ones failing, its restarts held,',
    () {
      late Directory scratch;
      late MachineWorld world;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => scratch.delete(recursive: true));
        await File('${scratch.path}/line').writeAsString(
          '${jsonEncode(windowsLine(cpu: 48.5, ramTotal: 80, available: 27, vm: 22, diskTotal: 930, diskFree: 124))}\n',
        );
        world = await MachineWorld.start(
          loop: WindowsLoop([
            '/bin/sh',
            '-c',
            r'''echo run >> "$0/runs"
if [ "$(wc -l < "$0/runs")" -eq 3 ]; then cat "$0/line"; exit 0; fi
echo 'Os contadores do Windows não respondem.' >&2
exit 1''',
            scratch.path,
          ]),
          restartsDriven: true,
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      group('when it has run five times, started again after each,', () {
        setUpAll(() async {
          for (var run = 1; run < 5; run++) {
            await until(() => world.restartWaits, what: 'run $run to end');
            world.restartLoop();
          }
          await until(
            () =>
                File('${scratch.path}/runs').readAsLinesSync().length == 5 &&
                world.restartWaits,
            what: 'the fifth run to end',
          );
        });

        test(
          'then it waits to start again, as its failures in a row are two, the run that read counted as none.',
          () {
            expect(world.restartWaits, isTrue);
          },
        );

        test('then the machine doesn\'t say it stopped.', () {
          expect(world.machine.machine.windowsStopped, isNull);
        });
      });
    },
  );

  group(
    'Given Windows\' loop stopped after three runs in a row that failed, its next runs reading CPU 48.5% and running on, its restarts held,',
    () {
      late Directory scratch;
      late MachineWorld world;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => scratch.delete(recursive: true));
        await File('${scratch.path}/line').writeAsString(
          '${jsonEncode(windowsLine(cpu: 48.5, ramTotal: 80, available: 27, vm: 22, diskTotal: 930, diskFree: 124))}\n',
        );
        world = await MachineWorld.start(
          loop: WindowsLoop([
            '/bin/sh',
            '-c',
            r'''echo run >> "$0/runs"
if [ "$(wc -l < "$0/runs")" -gt 3 ]; then exec tail -n +1 -f "$0/line"; fi
echo 'Os contadores do Windows não respondem.' >&2
exit 1''',
            scratch.path,
          ]),
          restartsDriven: true,
          meminfo: meminfoOf(total: 60, available: 47),
        );
        await world.failUntilStopped();
      });

      group('when the machine bar\'s start is asked twice at once,', () {
        late List<int> loops;

        setUpAll(() async {
          await [world.machine.startLoop(), world.machine.startLoop()].wait;
          // The loop's runs under way: this test's children that run in
          // its scratch folder, each started once its start returned.
          final processes = (await ProcReader().read()).processes!.values;
          loops = [
            for (final process in processes)
              if (process.parent == pid &&
                  process.command.any((word) => word.contains(scratch.path)))
                process.pid,
          ];
          addTearDown(() {
            for (final loop in loops) {
              Process.killPid(loop);
            }
          });
        });

        test('then one loop runs.', () {
          expect(loops, hasLength(1));
        });
      });
    },
  );

  group(
    'Given the loop the server made at its start, as it makes it, WSL naming no folder for Windows\' drive C: then,',
    () {
      late Directory drive;
      late MachineWorld world;

      setUp(() async {
        final scratch = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => scratch.delete(recursive: true));
        drive = Directory('${scratch.path}/c');
        world = await MachineWorld.start(
          loop: await MachineService.defaultLoop(
            distro: 'ruddr-test',
            folder: scratch.path,
            // WSL names the drive's folder while it's there.
            windowsDrive: () async => drive.existsSync() ? drive.path : null,
            windowsPath: (path) async => path,
          ),
          // The machine is told again only for what the test does.
          turnsDriven: true,
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      test(
        'when the drive comes back, its PowerShell reading CPU 48.5%, and Start again is asked, '
        'then the machine is told Windows\' CPU, 48.5%, and no longer says Windows\' figures stopped.',
        () async {
          final line = jsonEncode(
            windowsLine(
              cpu: 48.5,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 124,
            ),
          );
          await powershellStandIn(
            drive.path,
            "printf '%s\\n' '$line'\nexec sleep 3600",
          );
          final events = world.watching();

          await world.machine.startLoop();
          await until(
            () => events.lastOrNull?.machine?.cpu != null,
            what: 'the loop\'s first line',
          );

          expect(
            (events.last.machine!.cpu, events.last.machine!.windowsStopped),
            (48.5, null),
          );
        },
      );

      test(
        'when Start again is asked, the drive still missing, '
        'then the machine still says Windows\' figures stopped, as WSL names no folder for the drive.',
        () async {
          await world.machine.startLoop();

          expect(
            world.machine.machine.windowsStopped,
            'WSL names no folder for Windows\' drive C:, so Windows\' figures '
            'can\'t be read.',
          );
        },
      );

      test(
        'when the drive comes back with no PowerShell in it, and Start again is asked, '
        'then the app watching the machine is told Windows\' figures stopped, as PowerShell isn\'t where WSL puts the drive.',
        () async {
          final events = world.watching();
          await drive.create();

          await world.machine.startLoop();
          // The machine as the watch began, then what Start again told.
          await until(() => events.length > 1, what: 'the machine told again');

          expect(
            events.last.machine!.windowsStopped,
            'Windows\' PowerShell isn\'t at '
            '${drive.path}/Windows/System32/WindowsPowerShell/v1.0/powershell.exe, '
            'where WSL puts Windows\' drive C:, so Windows\' figures can\'t be read.',
          );
        },
      );
    },
  );

  group(
    'Given the loop the server made at its start, as it makes it, WSL naming no folder for Windows\' drive C: then, the drive since back with its PowerShell reading CPU 48.5%, and WSL\'s first answer naming it held,',
    () {
      late MachineWorld world;
      late int asked;
      late Completer<void> firstAsked;
      late Completer<void> firstAnswered;

      setUpAll(() async {
        final scratch = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => scratch.delete(recursive: true));
        final drive = '${scratch.path}/c';
        var back = false;
        asked = 0;
        firstAsked = Completer<void>();
        firstAnswered = Completer<void>();
        world = await MachineWorld.start(
          loop: await MachineService.defaultLoop(
            distro: 'ruddr-test',
            folder: scratch.path,
            // WSL names the drive once it's back, its first answer held.
            windowsDrive: () async {
              if (!back) return null;
              if (++asked == 1) {
                firstAsked.complete();
                await firstAnswered.future;
              }
              return drive;
            },
            windowsPath: (path) async => path,
          ),
          turnsDriven: true,
          meminfo: meminfoOf(total: 60, available: 47),
        );
        final line = jsonEncode(
          windowsLine(
            cpu: 48.5,
            ramTotal: 80,
            available: 27,
            vm: 22,
            diskTotal: 930,
            diskFree: 124,
          ),
        );
        await powershellStandIn(
          drive,
          "printf '%s\\n' '$line'\nexec sleep 3600",
        );
        back = true;
      });

      group(
        'when Start again is asked twice, the second while the first waits for WSL\'s answer,',
        () {
          late List<MachineEvent> events;

          setUpAll(() async {
            events = world.watching();
            final first = world.machine.startLoop();
            await untilDone(
              firstAsked.future,
              'the first Start again to ask WSL',
            );
            await untilDone(
              world.machine.startLoop(),
              'the second Start again',
            );
            firstAnswered.complete();
            await untilDone(first, 'the first Start again');
            await until(
              () => events.lastOrNull?.machine?.cpu != null,
              what: 'the loop\'s first line',
            );
          });

          test(
            'then WSL is asked for the drive once, as the loop is looked for once.',
            () {
              expect(asked, 1);
            },
          );

          test(
            'then the machine is told Windows\' CPU, 48.5%, and no longer says Windows\' figures stopped.',
            () {
              expect(
                (events.last.machine!.cpu, events.last.machine!.windowsStopped),
                (48.5, null),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given the loop the server made at its start over Windows\' drive C: at a scratch folder, whose PowerShell fails its first three runs, "Os contadores do Windows não respondem.", then reads CPU 48.5% and runs on, stopped after those three, its restarts held,',
    () {
      late MachineWorld world;

      setUp(() async {
        final scratch = await Directory.systemTemp.createTemp('machine-loop.');
        addTearDown(() => scratch.delete(recursive: true));
        final drive = '${scratch.path}/c';
        final runs = '${scratch.path}/runs';
        final line = jsonEncode(
          windowsLine(
            cpu: 48.5,
            ramTotal: 80,
            available: 27,
            vm: 22,
            diskTotal: 930,
            diskFree: 124,
          ),
        );
        await powershellStandIn(
          drive,
          "echo run >> '$runs'\n"
          "if [ \"\$(wc -l < '$runs')\" -gt 3 ]; then printf '%s\\n' '$line'; exec sleep 3600; fi\n"
          "echo 'Os contadores do Windows não respondem.' >&2\n"
          'exit 1',
        );
        world = await MachineWorld.start(
          loop: await MachineService.defaultLoop(
            distro: 'ruddr-test',
            folder: scratch.path,
            windowsDrive: () async => drive,
            windowsPath: (path) async => path,
          ),
          restartsDriven: true,
          meminfo: meminfoOf(total: 60, available: 47),
        );
        await world.failUntilStopped();
      });

      test(
        'when Start again is asked, '
        'then the machine is told Windows\' CPU, 48.5%, and no longer says Windows\' figures stopped.',
        () async {
          final events = world.watching();

          await world.machine.startLoop();
          await until(
            () => events.lastOrNull?.machine?.cpu != null,
            what: 'the loop\'s first line',
          );

          expect(
            (events.last.machine!.cpu, events.last.machine!.windowsStopped),
            (48.5, null),
          );
        },
      );
    },
  );
}

/// The loop the server made for WSL's distro ruddr-test in a scratch
/// folder, run by its command once its first line came, its lines kept as
/// they come, and with [start]'s `beatEachLine` a beat on its stdin with
/// each, as its server beats on it (mechanics only). Its stdin is held
/// open, never closed; it's killed after the test.
final class _LoopRun {
  _LoopRun._(this.process);

  final Process process;
  final lines = <String>[];
  var ended = false;

  static Future<_LoopRun> start({bool beatEachLine = false}) async {
    final folder = await Directory.systemTemp.createTemp('machine-loop.');
    addTearDown(() => folder.delete(recursive: true));
    final loop = await MachineService.defaultLoop(
      distro: 'ruddr-test',
      folder: folder.path,
    );
    final command = loop.command!;
    final process = await Process.start(
      command.first,
      command.sublist(1),
      workingDirectory: loop.folder,
    );
    addTearDown(() => process.kill());
    final run = _LoopRun._(process);
    unawaited(process.exitCode.then((_) => run.ended = true));
    unawaited(process.stdin.done.catchError((Object _) {}));
    process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          run.lines.add(line);
          if (beatEachLine && !run.ended) process.stdin.writeln();
        });
    await until(() => run.lines.isNotEmpty, what: 'the loop\'s first line');
    return run;
  }
}
