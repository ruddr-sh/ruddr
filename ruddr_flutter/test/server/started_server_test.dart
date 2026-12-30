@Tags(['server'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show RefusedByServer;

import '../support/iroh.dart' show until;
import '../support/local_servers.dart' show freePorts, reachLoopback;
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// The server the app's tests start, as `ruddr_server/tool/test_server.sh`
/// keeps its build, and with no program of the Windows beside WSL (S547):
/// `flutter test --tags server --run-skipped`.
void main() {
  final inWsl = File(
    '/proc/version',
  ).readAsStringSync().toLowerCase().contains('microsoft');

  late ScratchCore core;

  setUpAll(() async {
    core = await ScratchCore.start();
    addTearDown(core.stop);
  });

  group(
    'Given a started server whose build was last started ten minutes ago,',
    () {
      late StartedServer server;
      late File mark;
      late DateTime aged;

      setUpAll(() async {
        server = await StartedServer.start(core: core);
        addTearDown(server.stop);
        mark = File(
          '${File(server.executable).parent.parent.parent.path}/used',
        );
        aged = DateTime.now().subtract(const Duration(minutes: 10));
        await mark.setLastModified(aged);
      });

      group('when the server restarts,', () {
        late DateTime renewed;

        setUpAll(() async {
          await server.restart();
          renewed = await mark.lastModified();
        });

        test("then its build's mark is renewed to the restart, "
            'so the build is kept an hour from then.', () {
          expect(
            renewed.difference(aged),
            greaterThan(const Duration(minutes: 9)),
          );
        });
      });
    },
  );

  group(
    'Given WSL, and Ruddr\'s cloud at a port nothing listens on,',
    () {
      group('when an app test starts the server, and signs it in,', () {
        late StartedServer server;
        late Object? refused;

        setUpAll(() async {
          reachLoopback();
          final [closed] = await freePorts(1);
          server = await StartedServer.start(
            core: core,
            environment: {'RUDDR_CLOUD': 'http://127.0.0.1:$closed/'},
          );
          addTearDown(server.stop);
          final app = ClientApi.at(
            Uri.parse('http://localhost:${server.port}/'),
          );
          addTearDown(app.client.close);
          await pairAsDesktop(app);
          refused = await app.client.account.signIn().then<Object?>(
            (_) => null,
            onError: (Object error) => error,
          );
          await until(
            () =>
                server.output.contains('machine: the PowerShell loop') &&
                server.output.contains('account: Windows\' MachineGuid'),
            what: 'the server to read the machine and its id',
          );
        });

        test(
          'then it runs no PowerShell loop, as WSL names it no folder for Windows\' drive C:.',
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

        test(
          'then it reads this machine\'s id as WSL\'s own, running no reg.exe, as Windows\' drive C: isn\'t mounted for it.',
          () {
            expect(
              server.output,
              contains(
                'account: Windows\' MachineGuid couldn\'t be read (Windows\' '
                'drive C: isn\'t mounted): this machine\'s id is WSL\'s own '
                '/etc/machine-id, which a new distro changes',
              ),
            );
          },
        );

        test(
          'then the sign-in is refused, as the cloud can\'t be reached.',
          () {
            expect(
              refused,
              isA<RefusedByServer>().having(
                (refused) => refused.kind,
                'kind',
                wire.AgentErrorKind.unavailable,
              ),
            );
          },
        );
      });
    },
    skip: inWsl ? false : 'not in WSL',
  );
}
