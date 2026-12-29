import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show newScratch;
import 'support/machine_world.dart' show powershellStandIn;

/// The server's PowerShell loop on the Windows beside WSL (S547): a test's
/// server finds no drive C:, as the tests' wslpath names none, so it
/// starts no loop there; and a server's loop ends with it, however it
/// ends, as the loop ends at its stdin's end, or once its server's beats
/// on it stop, though something else holds it open, as the copy of a
/// server killed as it starts a process does (L485). Each runs the
/// compiled server in WSL: off it, a server makes no loop.
void main() {
  final inWsl = ThisMachine.vmOf(MachineOs.linux) == 'WSL';

  group(
    'Given WSL,',
    () {
      group('when the development server starts the tests\' way,', () {
        late StartedServer server;

        setUpAll(() async {
          server = await StartedServer.start();
          addTearDown(server.stop);
          await server.untilSaid('machine: the PowerShell loop');
        });

        test(
          'then it says its PowerShell loop can\'t run, as WSL names no folder for Windows\' drive C:.',
          () {
            expect(
              server.output,
              contains(
                'machine: the PowerShell loop can\'t run: WSL names no '
                'folder for Windows\' drive C:, so Windows\' figures can\'t '
                'be read.',
              ),
            );
          },
        );

        test('then it writes no loop for PowerShell in its folder.', () {
          expect(File('${server.folder}/machine.ps1').existsSync(), isFalse);
        });
      });
    },
    tags: 'here',
    skip: inWsl ? false : 'not in WSL',
  );

  group(
    'Given the development server in WSL, its wslpath naming a scratch folder as Windows\' drive C:, where a stand-in for Windows\' PowerShell writes down that it started, each beat it heard on its stdin, then that it ended once its stdin ended or it heard no beat for 4 of its turns, as the loop does, '
    'and its loop started,',
    () {
      late StartedServer server;
      late _Loop loop;

      setUpAll(() async {
        loop = await _Loop.make();
        server = await loop.startServer();
        addTearDown(server.stop);
        await until(() => loop.started, what: 'its loop to start');
      });

      group(
        'when the server is killed with SIGKILL, as the OOM killer ends one,',
        () {
          late List<String> told;

          setUpAll(() async {
            await server.kill();
            await until(() => loop.ended, what: 'its loop to end');
            told = loop.lines;
          });

          test('then its loop ends.', () {
            expect(told, ['started', 'ended']);
          });
        },
      );
    },
    tags: 'here',
    skip: inWsl ? false : 'not in WSL',
  );

  group(
    'Given the development server in WSL, its wslpath naming a scratch folder as Windows\' drive C:, where a stand-in for Windows\' PowerShell writes down that it started, each beat it heard on its stdin, then that it ended once its stdin ended or it heard no beat for 4 of its turns, as the loop does, '
    'and its loop started,',
    () {
      late _Loop loop;

      setUpAll(() async {
        loop = await _Loop.make();
        final server = await loop.startServer();
        addTearDown(server.stop);
        await until(() => loop.started, what: 'its loop to start');
      });

      group(
        'when the server runs on till its loop heard 5 beats, more than the 4 turns with no beat that end it,',
        () {
          late List<String> told;

          setUpAll(() async {
            await until(() => loop.beats >= 5, what: 'its loop\'s 5 beats');
            told = loop.lines;
          });

          test(
            'then its loop runs on (L485).',
            () {
              expect(told, ['started']);
            },
          );
        },
      );
    },
    tags: 'here',
    skip: inWsl ? false : 'not in WSL',
  );

  group(
    'Given the development server in WSL, its wslpath naming a scratch folder as Windows\' drive C:, where a stand-in for Windows\' PowerShell writes down that it started, each beat it heard on its stdin, then that it ended once its stdin ended or it heard no beat for 4 of its turns, as the loop does, '
    'and its loop started, and a process beside it holding its loop\'s stdin open, as the copy of a server killed as it starts a process holds it, forked and never started,',
    () {
      late StartedServer server;
      late _Loop loop;
      late Process holder;

      setUpAll(() async {
        loop = await _Loop.make();
        server = await loop.startServer();
        addTearDown(server.stop);
        await until(() => loop.started, what: 'its loop to start');
        holder = await loop.heldOpen();
        addTearDown(() => holder.kill(ProcessSignal.sigkill));
      });

      group(
        'when the server is killed with SIGKILL, as the OOM killer ends one,',
        () {
          late List<String> told;
          late bool held;

          setUpAll(() async {
            await server.kill();
            await until(() => loop.ended, what: 'its loop to end');
            told = loop.lines;
            held = loop.heldBy(holder);
          });

          test(
            'then its loop ends, once it heard no beat for 4 of its turns (L485).',
            () {
              expect(told, ['started', 'ended']);
            },
          );

          test(
            'then the process beside it still held its stdin open as it ended.',
            () {
              expect(held, isTrue);
            },
          );
        },
      );
    },
    tags: 'here',
    skip: inWsl ? false : 'not in WSL',
  );
}

/// A stand-in for Windows' PowerShell in a scratch folder named as
/// Windows' drive C: (mechanics only): it writes down its pid, that it
/// started, a line of `beats` for each beat it hears on its stdin, and that
/// it ended once its stdin ended or it heard none for the loop's
/// [MachineService.loopBeatsMissed] turns ([MachineService.loopBeat]
/// each), as the loop does. Asked for anything but the loop, as for where
/// Windows keeps your apps' data (S749), it says nothing and ends.
final class _Loop {
  _Loop._(this._folder);

  final String _folder;

  /// The stand-in's stdin, the pipe [heldOpen] holds, as `/proc` names it.
  String? _pipe;

  static Future<_Loop> make() async {
    final loop = _Loop._(await newScratch('loop-end'));
    final quiet =
        MachineService.loopBeat.inSeconds * MachineService.loopBeatsMissed;
    await powershellStandIn(
      loop._drive,
      'case "\$*" in *${MachineService.scriptName}*) ;; *) exit 1 ;; esac\n'
      'echo \$\$ > \'${loop._folder}/pid\'\n'
      'echo started >> \'${loop._folder}/loop\'\n'
      'bash -c \'while read -r -t $quiet _; do echo beat >> '
      '"${loop._folder}/beats"; done\'\n'
      'echo ended >> \'${loop._folder}/loop\'',
    );
    return loop;
  }

  String get _drive => '$_folder/c';

  /// The development server, its wslpath naming this one's drive as
  /// Windows' drive C:.
  Future<StartedServer> startServer() {
    final wslpath = writeExecutable(
      '$_folder/wslpath',
      '#!/bin/sh\n'
          'if [ "\$1 \$2" = \'-u C:\\\' ]; then\n'
          '  printf \'%s\\n\' \'$_drive\'\n'
          '  exit 0\n'
          'fi\n'
          'exec /usr/bin/wslpath "\$@"\n',
    );
    return StartedServer.start(programs: {'wslpath': wslpath.path});
  }

  List<String> get lines => _linesOf('loop');

  bool get started => lines.contains('started');

  bool get ended => lines.contains('ended');

  int get beats => _linesOf('beats').length;

  /// A process that holds the stand-in's stdin open for writing, writing
  /// nothing, once it said so, as a copy of the server would.
  Future<Process> heldOpen() async {
    final pid = File('$_folder/pid').readAsStringSync().trim();
    _pipe = Link('/proc/$pid/fd/0').targetSync();
    final holder = await Process.start('bash', [
      '-c',
      'exec 3> /proc/$pid/fd/0 && echo held && exec sleep 600',
    ]);
    await untilDone(holder.stdout.transform(utf8.decoder).first, 'the hold');
    return holder;
  }

  /// Whether [holder] holds the stand-in's stdin now: one of its files is
  /// the pipe [heldOpen] held, which outlives the stand-in.
  bool heldBy(Process holder) => Directory(
    '/proc/${holder.pid}/fd',
  ).listSync().any((fd) => Link(fd.path).targetSync() == _pipe);

  List<String> _linesOf(String name) {
    final file = File('$_folder/$name');
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }
}
