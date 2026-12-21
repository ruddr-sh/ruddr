import 'dart:io';

import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show newScratch;
import 'support/machine_world.dart' show loopEndsWithin, powershellStandIn;

/// The server's PowerShell loop on the Windows beside WSL (S547): a test's
/// server finds no drive C:, as the tests' wslpath names none, so it
/// starts no loop there; and a server's loop ends with it, however it
/// ends, as the loop ends at its stdin's end, which the server holds alone.
/// Each runs the compiled server in WSL: off it, a server makes no loop.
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
    'Given the development server in WSL, its wslpath naming a scratch folder as Windows\' drive C:, where a stand-in for Windows\' PowerShell writes down that it started, then that it ended once its stdin ended, as the loop does, '
    'and its loop started,',
    () {
      late StartedServer server;
      late File loop;

      setUpAll(() async {
        final scratch = await newScratch('loop-end');
        final drive = '$scratch/c';
        loop = File('$scratch/loop');
        await powershellStandIn(
          drive,
          'echo started >> \'${loop.path}\'\n'
          'cat > /dev/null\n'
          'echo ended >> \'${loop.path}\'',
        );
        final wslpath = writeExecutable(
          '$scratch/wslpath',
          '#!/bin/sh\n'
              'if [ "\$1 \$2" = \'-u C:\\\' ]; then\n'
              '  printf \'%s\\n\' \'$drive\'\n'
              '  exit 0\n'
              'fi\n'
              'exec /usr/bin/wslpath "\$@"\n',
        );
        server = await StartedServer.start(
          programs: {'wslpath': wslpath.path},
        );
        addTearDown(server.stop);
        await until(() => loop.existsSync(), what: 'its loop to start');
      });

      group(
        'when the server is killed with SIGKILL, as the OOM killer ends one,',
        () {
          late List<String> told;

          setUpAll(() async {
            await server.kill();
            await until(
              () => loop.readAsLinesSync().contains('ended'),
              within: loopEndsWithin,
              what: 'its loop to end',
            );
            told = loop.readAsLinesSync();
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
}
