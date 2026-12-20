@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../server_start_test.dart' show StartedServer, getStatus;

/// The folder of the chats in no project (S353; agents.md, Chats with no
/// project) is there from the server's start (L354): a draft's lists in
/// No project are asked of its agent in it before any chat there started.
void main() {
  group(
    'Given a server started in a fresh scratch home, which holds no folder for the chats in no project, '
    'and its Codex playing the lists its kit recorded,',
    () {
      late StartedServer server;

      setUpAll(() async {
        final players = await Directory.systemTemp.createTemp('players.');
        addTearDown(() => players.delete(recursive: true));
        server = await StartedServer.start(
          environment: {
            'RUDDR_CODEX': await Player(
              Kit.named('codex'),
            ).script(players.path, 'codex', 'shortcuts.jsonl'),
          },
        );
        addTearDown(server.stop);
      });

      group('when it answers /readyz,', () {
        late int status;
        late bool there;

        setUpAll(() async {
          status = await getStatus(
            Uri.http('127.0.0.1:${server.port}', '/readyz'),
          );
          there = Directory(
            '${server.home}/.ruddr/agents/no_project',
          ).existsSync();
        });

        test(
          'then it is ready, with `~/.ruddr/agents/no_project` in its home.',
          () {
            expect((status, there), (HttpStatus.ok, true));
          },
        );
      });

      group(
        'when the app asks a new chat\'s lists for Codex in No project\'s folder, `~/.ruddr/agents/no_project`,',
        () {
          late List<ShortcutsEvent> events;

          setUpAll(() async {
            final client = Client('http://127.0.0.1:${server.port}/')
              ..authKeyProvider = PairedKey(await server.appToken);
            try {
              // The first list it tells: the watch stays open after it
              // (A376).
              events = [
                await client.agents
                    .watchShortcutsFor(
                      AgentKind.codex,
                      '~/.ruddr/agents/no_project',
                    )
                    .first
                    .timeout(const Duration(minutes: 2)),
              ];
            } finally {
              client.close();
            }
          });

          test(
            'then Codex\'s skills come, the enabled ones it listed there.',
            () {
              expect(
                [
                  for (final event in events)
                    (
                      event.kind,
                      [
                        for (final skill
                            in event.shortcuts?.skills ??
                                const <AgentShortcut>[])
                          skill.name,
                      ].join(', '),
                    ),
                ],
                [
                  (
                    ShortcutsEventKind.lists,
                    'probe-pineapple, probe-user, create-statusline, '
                        'imagegen, openai-docs, review-agent, skill-creator, '
                        'skill-installer',
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );
}
