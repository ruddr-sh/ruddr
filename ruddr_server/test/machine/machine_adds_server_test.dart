@Tags(['hc'])
library;

import 'dart:io';

import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import 'support/core_starts.dart';
import 'support/first_minutes_app.dart';
import 'support/scratch_session.dart';
import 'support/stand_in_installs.dart';

/// hc goes in by itself (S580; startup.md, The first minutes: "What Ruddr
/// can add by itself, it adds: its server, and hc"): a server that starts
/// with no hc adds it with hc's own installer, as its list beside it
/// names it, then starts its core as ever (S232). One whose installer
/// fails says why, in the installer's own words, and `machine.add('hc')`
/// tries again. Each runs the compiled server on a scratch session of its
/// own, never your core, its login shell the test's, which finds nothing
/// of this machine's ([InstallWorld]); its hc installer is a stand-in that
/// puts this machine's hc in the session's home.
void main() {
  /// The stand-in of hc's installer: this machine's hc, in the home's
  /// `~/.local/bin`, as hc's own installer puts it there.
  String hcInstaller(InstallWorld world) => world.installer(
    'hc.sh',
    'mkdir -p "\$HOME/.local/bin"\n'
        'ln -s "${ScratchSession.hc}" "\$HOME/.local/bin/hc"\n',
  );

  group(
    'Given no hc on the machine, hc\'s core silent for the server\'s session, and the list beside the server naming a stand-in of hc\'s installer,',
    () {
      late ScratchSession session;
      late InstallWorld world;
      late String start;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        world = await InstallWorld.make();
        await world.list({'hc': hcInstaller(world)});
        start = await startWithoutUnit('${world.root}/start-core.sh');
      });

      group('when the server starts,', () {
        late StartedServer server;
        late MachineRead read;

        setUpAll(() async {
          server = await serverFor(
            session,
            start: start,
            environment: {'RUDDR_HC': '', 'RUDDR_SHELL': world.shell},
            files: {
              'config/installers': File(
                '${world.root}/config/installers',
              ).readAsStringSync(),
            },
          );
          addTearDown(server.stop);
          read = await appReadsMachine(server, until: 'core');
        });

        test('then the app reads that hc\'s core answers.', () {
          expect(read.coreAnswers, isTrue);
        });

        test('then missing names hc no more.', () {
          expect(read.missing, isNot(contains('hc')));
        });

        test(
          'then its log says it added hc where its installer put it.',
          () {
            expect(
              server.output,
              contains(
                'adds: hc was added: ${session.root}/home/.local/bin/hc',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given no hc on the machine, the list beside the server naming a stand-in of hc\'s installer, and the start of hc\'s core as it ships, with no systemd user manager answering for the session,',
    () {
      late ScratchSession session;
      late InstallWorld world;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        world = await InstallWorld.make();
        await world.list({'hc': hcInstaller(world)});
      });

      group('when the server starts, and hc is in,', () {
        late MachineRead read;

        setUpAll(() async {
          final server = await serverFor(
            session,
            start: shippedStart,
            environment: {'RUDDR_HC': '', 'RUDDR_SHELL': world.shell},
            files: {
              'config/installers': File(
                '${world.root}/config/installers',
              ).readAsStringSync(),
            },
          );
          addTearDown(server.stop);
          read = await appReadsMachine(server, until: 'coreSilent');
        });

        test(
          'then the app reads that hc\'s core doesn\'t answer, and why, with nothing asked of the server.',
          () {
            expect(
              (read.coreAnswers, read.coreFailure),
              (
                false,
                'start-core.sh: no systemd user manager answers here, so hc '
                    'can\'t give its core a unit of its own, and the core '
                    'would end with whatever started it: nothing started',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given no hc on the machine, hc\'s core silent for the server\'s session, and the list beside the server naming hc\'s installer as its maker\'s line does, a download piped into sh, its downloader a stand-in that fails as curl does with no network,',
    () {
      late ScratchSession session;
      late InstallWorld world;
      late String downloader;
      late String start;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        world = await InstallWorld.make();
        downloader = world.installer(
          'download',
          'echo "curl: (6) Could not resolve host: releases.herdr.dev" >&2\n'
              'exit 6\n',
        );
        await world.list({'hc': '"$downloader" | sh'});
        start = await startWithoutUnit('${world.root}/start-core.sh');
      });

      group('when the server starts,', () {
        late StartedServer server;
        late MachineRead read;

        setUpAll(() async {
          server = await serverFor(
            session,
            start: start,
            environment: {'RUDDR_HC': '', 'RUDDR_SHELL': world.shell},
            files: {
              'config/installers': File(
                '${world.root}/config/installers',
              ).readAsStringSync(),
            },
          );
          addTearDown(server.stop);
          read = await appReadsMachine(server, until: 'failed');
        });

        test(
          'then the app reads that adding hc failed, in its installer\'s last words.',
          () {
            expect(
              (read.adding, read.failed),
              ('hc', 'curl: (6) Could not resolve host: releases.herdr.dev'),
            );
          },
        );

        test('then missing still names hc.', () {
          expect(read.missing, contains('hc'));
        });

        group(
          'and once its download works, the app adds hc,',
          () {
            late String added;
            late MachineRead after;

            setUpAll(() async {
              // The same line, its download now giving the installer that
              // puts hc in place.
              world.installer('download', 'cat "${hcInstaller(world)}"\n');
              added = await appAdds(server, 'hc');
              after = await appReadsMachine(server, until: 'core');
            });

            test('then its add is taken.', () {
              expect(added, 'ok');
            });

            test('then the app reads that hc\'s core answers.', () {
              expect(after.coreAnswers, isTrue);
            });
          },
        );
      });
    },
  );
}
