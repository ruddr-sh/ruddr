@Tags(['hc'])
library;

import 'dart:async';
import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_adds.dart';
import 'package:test/test.dart';

import '../agents/launch_scratch_core_test.dart' show scratchAgents;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/stand_in_installs.dart';

/// A chat starts on each agent Ruddr added while the server ran (S580;
/// startup.md, The first minutes), with no restart: its launch goes
/// through your login shell, which finds the program where its installer
/// put it. hc's core is a scratch one of the test's, and each installer a
/// stand-in that puts a stand-in program of the agent's where its maker's
/// puts it, which says it ran ([InstallWorld]).
void main() {
  /// A stand-in installer's body: [name]'s program at [to], under the
  /// home, which writes what it ran with to `~/<name>-ran` (mechanics
  /// only).
  String puts(String name, String to) =>
      'to="\$HOME/$to"\nmkdir -p "\${to%/*}"\n'
      'printf \'#!/bin/sh\\nprintf "%%s\\\\n" "\$*" > "\$HOME/$name-ran"\\n\' '
      '> "\$to"\nchmod +x "\$to"\n';

  withServerpod('A chat on an agent Ruddr added', (builder, _) {
    group(
      'Given a scratch core whose login shells put ~/.local/bin on PATH, the server\'s agents started on it, and a machine with none of the four agents, whose list names stand-ins of their installers, each putting its program where its maker\'s does: Grok\'s in ~/.grok/bin, on PATH by a line in ~/.profile, the others\' in ~/.local/bin,',
      () {
        late ScratchCore core;
        late AgentService agents;
        late MachineAdds adds;

        setUpAll(() async {
          (core, agents) = await scratchAgents(builder, (core) async {
            await File(
              '${core.home}/.profile',
            ).writeAsString('PATH="\$HOME/.local/bin:\$PATH"\n');
          });
          final world = await InstallWorld.make(home: core.home);
          final list = await world.list({
            'claude': world.installer(
              'claude.sh',
              puts('claude', '.local/bin/claude'),
            ),
            'codex': world.installer(
              'codex.sh',
              puts('codex', '.local/bin/codex'),
            ),
            'agy': world.installer('agy.sh', puts('agy', '.local/bin/agy')),
            'grok': world.installer(
              'grok.sh',
              '${puts('grok', '.grok/bin/grok')}'
                  'printf \'PATH="\$HOME/.grok/bin:\$PATH"\\n\' >> "\$HOME/.profile"\n',
            ),
          });
          adds = world.adds(await world.machine(), list: list);
        });

        group('when each is added, and a chat started on each,', () {
          /// What each agent's program ran with, by its command; none for
          /// one that never ran.
          final ran = <String, String>{};

          setUpAll(() async {
            for (final (what, kind) in [
              ('claude', AgentKind.claude),
              ('codex', AgentKind.codex),
              ('grok', AgentKind.grok),
              ('agy', AgentKind.antigravity),
            ]) {
              await adds.add(what);
              await until(() => adds.adding == null, what: '$what added');
              await agents.launch(LaunchRequest(kind: kind, cwd: core.home));
              final marker = File('${core.home}/$what-ran');
              try {
                await until(marker.existsSync, what: 'a chat on $what');
                ran[what] = marker.readAsStringSync();
              } on TimeoutException {
                // It never ran: what its then reads.
              }
            }
          });

          test(
            'then Claude\'s chat ran the claude its installer put in ~/.local/bin.',
            () {
              expect(ran.keys, contains('claude'));
            },
          );

          test(
            'then Codex\'s chat ran the codex its installer put in ~/.local/bin.',
            () {
              expect(ran.keys, contains('codex'));
            },
          );

          test(
            'then Grok\'s chat ran the grok its installer put in ~/.grok/bin.',
            () {
              expect(ran.keys, contains('grok'));
            },
          );

          test(
            'then Antigravity\'s chat ran the agy its installer put in ~/.local/bin.',
            () {
              expect(ran.keys, contains('agy'));
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
