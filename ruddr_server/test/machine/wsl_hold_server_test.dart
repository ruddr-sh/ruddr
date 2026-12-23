@TestOn('linux')
library;

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import 'support/wsl_stand_in.dart';

/// The server keeps the WSL distro it runs in up from its start to its end
/// (S644), however it ends, with one `wsl.exe` at a time, and runs none
/// outside WSL. Each runs the compiled server, its `wslpath` naming a
/// scratch folder as Windows' drive C:, where a stand-in for `wsl.exe` runs
/// what it's told.
void main() {
  group('Given the server started in WSL\'s distro harbor,', () {
    late WindowsStandIn windows;
    late StartedServer server;

    setUp(() async {
      windows = await WindowsStandIn.make(does: WindowsStandIn.runsWhatItsTold);
      server = await StartedServer.start(
        programs: {'wslpath': windows.wslpath(distro: 'harbor').path},
      );
      addTearDown(() => server.stop());
      await until(() => windows.holding.isNotEmpty, what: 'a wsl.exe');
    });

    test(
      'when it stops, '
      'then the one wsl.exe that held harbor has ended.',
      () async {
        await server.stopProcess();
        await until(() => windows.holding.isEmpty, what: 'its wsl.exe to end');

        expect(windows.asked, ['harbor']);
      },
    );

    test(
      'when it\'s killed with SIGKILL, as the OOM killer ends one, and starts again, '
      'then one wsl.exe holds harbor, the new server\'s.',
      () async {
        final before = windows.holding.single;
        await server.kill();
        server = await server.restarted();
        await until(
          () => windows.asked.length == 2 && windows.holding.length == 1,
          what: 'one wsl.exe alone',
        );

        expect(windows.holding, [isNot(before)]);
      },
    );
  });

  group(
    'Given a Linux that is no WSL, with a wsl.exe in reach all the same,',
    () {
      late WindowsStandIn windows;

      setUp(() async {
        windows = await WindowsStandIn.make(
          does: WindowsStandIn.runsWhatItsTold,
        );
      });

      test(
        'when the server starts and serves, '
        'then it runs no wsl.exe.',
        () async {
          final server = await StartedServer.start(
            programs: {'wslpath': windows.wslpath(distro: null).path},
          );
          addTearDown(server.stop);

          expect(windows.asked, isEmpty);
        },
      );
    },
  );
}
