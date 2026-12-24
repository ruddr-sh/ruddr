@Tags(['hc'])
library;

import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show writeExecutable;
import 'launch_scratch_core_test.dart' show scratchAgents;

/// What a real hc types of another agent's message (S684): its `caller`
/// names a sender only once that one's terminal has told its status, so the
/// server names it itself: `dart test -P hc`.
void main() {
  /// Stand-ins on [core]'s login shells' PATH: a `claude` that tells hc it
  /// rests, then keeps what's typed into it in `typed`, and a `codex` that
  /// tells hc nothing, as one still starting.
  Future<void> install(ScratchCore core) async {
    final bin = await Directory('${core.home}/bin').create();
    await File('${core.home}/.profile').writeAsString(
      'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n',
    );
    writeExecutable(
      '${bin.path}/claude',
      '#!/bin/sh\n'
          'printf \'\\033]7501;state=idle:app=claude\\007\'\n'
          'exec cat > "\$HOME/typed"\n',
    );
    writeExecutable('${bin.path}/codex', '#!/bin/sh\nexec sleep 300\n');
  }

  withServerpod('Mails on a scratch core', (builder, _) {
    group(
      'Given Release notes, a chat whose agent rests, and Docs pass, one whose agent has told hc no status yet,',
      () {
        late ScratchCore core;
        late AgentView reader;
        late AgentView sender;
        late Future<void> Function(String words) mail;

        setUpAll(() async {
          final (started, agents) = await scratchAgents(builder, install);
          core = started;
          reader = await agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: core.home),
          );
          sender = await agents.launch(
            LaunchRequest(kind: AgentKind.codex, cwd: core.home),
          );
          await agents.rename(sender.chatId, 'Docs pass');
          await until(
            () =>
                agents.agents[reader.id]?.status?.state == AgentState.idle &&
                agents.agents.containsKey(sender.id),
            what: 'Release notes at rest, and Docs pass in the fleet',
          );
          mail = (words) =>
              agents.sendToChat(reader.chatId, words, caller: sender.id);
        });

        test(
          'when Docs pass\'s agent mails Release notes "The docs are in.", '
          'then Release notes\' agent is typed it once, as from Docs pass.',
          () async {
            await mail('The docs are in.');

            final typed = File('${core.home}/typed');
            await until(
              () => typed.readAsStringSync().endsWith('\n'),
              what: 'its line typed',
            );
            expect(
              typed.readAsStringSync(),
              '<hc from="${sender.id} Docs pass">The docs are in.</hc>\n',
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
