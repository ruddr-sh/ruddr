@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'launch_scratch_core_test.dart' show scratchAgents;

/// A credential per process, on a real hc core (S203; subscriptions.md, A
/// credential per process): a chat on Second launches through the real
/// recipe, login shell included, with Claude played from its kit's
/// recorded terminal, and its process gets Second's token in its own
/// environment, read by its shell from a file it then removes; hc keeps
/// none of it, in what it answers or in what it writes to its folders,
/// which keep a terminal's whole environment as `terminal.run` gives it.
/// `dart test -P hc`.
void main() {
  final claude = Player(Kit.named('claude'));
  const token = 'sk-ant-oat01-second-made-up';

  withServerpod(
    'A chat on Second on a scratch core',
    (builder, _) {
      group(
        'Given a scratch core whose login shell finds Claude, played from its recorded launch, and Second kept, new chats starting on it,',
        () {
          late ScratchCore core;
          late AgentService agents;
          late String credentials;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            credentials = '${(await scratchFolder()).path}/credentials';
            (core, agents) = await scratchAgents(
              builder,
              (core) => claude.onPath(core, 'claude', 'terminal/launch.jsonl'),
              subscriptions: subscriptions,
              credentials: credentials,
              startsOn: () async => second,
            );
          });

          group('when a Claude chat launches and reports ready,', () {
            late AgentView launched;
            late Map<String, String> environment;
            late Object? kept;

            setUpAll(() async {
              launched = await agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: core.home),
              );
              await until(
                () =>
                    agents.agents[launched.id]?.status?.state ==
                    AgentState.idle,
              );
              environment = Player.environmentIn(core.home);
              kept = await agents.gateway.call('terminal.get', {
                'terminal': launched.id,
              });
            });

            test(
              'then Claude\'s process got Second\'s token in its own environment.',
              () {
                expect(environment[LaunchRecipe.credentialVariable], token);
              },
            );

            test('then its shell removed the token\'s file.', () {
              expect(Directory(credentials).listSync(), isEmpty);
            });

            test(
              'then what hc answers of its terminal holds no token, its command line naming the file alone.',
              () {
                expect(jsonEncode(kept), isNot(contains(token)));
              },
            );

            test(
              'then no file hc keeps in its folders holds the token.',
              () {
                expect(
                  [
                    for (final folder in ['state', 'config', 'data'])
                      for (final file in Directory(
                        '${Directory(core.home).parent.path}/$folder',
                      ).listSync(recursive: true).whereType<File>())
                        if (latin1
                            .decode(file.readAsBytesSync(), allowInvalid: true)
                            .contains(token))
                          file.path,
                  ],
                  isEmpty,
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
