@Tags(['hc'])
library;

import 'dart:io';

import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import '../support/executables.dart';
import 'support/core_starts.dart';
import 'support/first_minutes_app.dart';
import 'support/scratch_session.dart';
import 'support/stand_in_installs.dart';

/// An agent you install, or remove, while the server runs is told to the app
/// as the app has the server look (S864; `machine.lookForAgents`), with no
/// restart: the compiled server, on a scratch session of its own, never your
/// core, its login shell the test's, which finds nothing of this machine's
/// ([InstallWorld]). Its codex is a stand-in that says you're signed out, as
/// Codex's own does.
void main() {
  group('Given a server running on a machine with no agent,', () {
    late ScratchSession session;
    late StartedServer server;
    late String codex;

    setUpAll(() async {
      session = await ScratchSession.make();
      addTearDown(session.stop);
      final world = await InstallWorld.make();
      codex = '${session.root}/home/.local/bin/codex';
      server = await serverFor(
        session,
        start: await startWithoutUnit('${world.root}/start-core.sh'),
        environment: {'RUDDR_SHELL': world.shell},
      );
      addTearDown(server.stop);
    });

    group(
      'when you install Codex in ~/.local/bin, signed out, and the app has the server look,',
      () {
        late MachineRead before;
        late MachineRead read;

        setUpAll(() async {
          before = await appReadsMachine(server, until: 'gone:codex');
          writeExecutable(
            codex,
            '#!/bin/sh\n'
            'case "\$1" in\n'
            '  --version) echo "codex-cli 0.169.0" ;;\n'
            '  login) echo "Not logged in" >&2; exit 1 ;;\n'
            '  *) exit 1 ;;\n'
            'esac\n',
          );
          await appLooksForAgents(server);
          read = await appReadsMachine(server, until: 'out:codex');
        });

        test('then the app reads that Codex is missing no more.', () {
          expect(
            (
              before: before.missing.contains('codex'),
              after: read.missing.contains('codex'),
            ),
            (before: true, after: false),
          );
        });

        test("then the app reads that Codex says you're signed out.", () {
          expect(read.signedOut, ['codex']);
        });

        group('and you remove it, and the app has the server look again,', () {
          late MachineRead after;

          setUpAll(() async {
            await File(codex).delete();
            await appLooksForAgents(server);
            after = await appReadsMachine(server, until: 'gone:codex');
          });

          test(
            'then the app reads that Codex is missing, signed out no more.',
            () {
              expect(
                (
                  missing: after.missing.contains('codex'),
                  out: after.signedOut.length,
                ),
                (missing: true, out: 0),
              );
            },
          );
        });
      },
    );
  });
}
