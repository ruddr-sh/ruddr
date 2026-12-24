import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import 'support/first_minutes_app.dart';
import 'support/stand_in_installs.dart';

/// A server restarted in the middle of an install (S580; startup.md, The
/// first minutes) leaves nothing that claims to be under way: its stop
/// ends the installer with all it started, and the server started again
/// adds nothing, and names what's still missing. The compiled server runs
/// on a scratch folder of its own, its login shell the test's, which
/// finds nothing of this machine's ([InstallWorld]), and its installer is
/// a stand-in of the test's.
void main() {
  group(
    'Given a server with no Claude, the list beside it naming a stand-in of Claude\'s installer that starts a program, then waits until the test lets it go,',
    () {
      late InstallWorld world;
      late StartedServer server;

      /// The server running now, stopped after the group.
      late StartedServer running;

      setUpAll(() async {
        world = await InstallWorld.make();
        final hold = '${world.root}/hold';
        await Process.run('mkfifo', [hold]);
        await world.list({
          'claude': world.installer(
            'claude.sh',
            'sleep 300 &\necho \$! > "\$HOME/child"\nread line < "$hold"\n',
          ),
        });
        server = await StartedServer.start(
          environment: {'RUDDR_SHELL': world.shell},
          files: {
            'config/installers': File(
              '${world.root}/config/installers',
            ).readAsStringSync(),
          },
        );
        running = server;
        addTearDown(() => running.stop());
      });

      group(
        'when the app adds Claude, and the server restarts as its installer runs,',
        () {
          late String added;
          late MachineRead under;
          late int child;
          late StartedServer again;
          late MachineRead read;

          setUpAll(() async {
            added = await appAdds(server, 'claude');
            under = await appReadsMachine(server, until: 'adding');
            final pid = File('${server.home}/child');
            await until(
              () => pid.existsSync() && pid.readAsStringSync().endsWith('\n'),
              what: 'the installer\'s program',
            );
            child = int.parse(pid.readAsStringSync().trim());
            final token = await server.appToken;
            again = running = await server.restarted();
            read = await appReadsMachine(again, until: 'any', token: token);
          });

          test('then Claude\'s add was under way before.', () {
            expect((added, under.adding, under.failed), ('ok', 'claude', null));
          });

          test('then the server started again adds nothing.', () {
            expect(read.adding, isNull);
          });

          test('then it still names claude missing.', () {
            expect(read.missing, contains('claude'));
          });

          test(
            'then the program its installer started was stopped with it.',
            () {
              expect(Directory('/proc/$child').existsSync(), isFalse);
            },
          );
        },
      );
    },
  );
}
