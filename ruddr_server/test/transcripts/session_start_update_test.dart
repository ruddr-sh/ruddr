import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../cursor/support/hook_run.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show copyExecutable, writeExecutable;

/// An agent the server launched before S268 takes its new SessionStart
/// hook with no restart (SPEC §8.6): its launch's settings run the hook
/// from the server's hooks folder, which an update swaps whole, so the
/// next session it starts runs the new hook, whose labels the server
/// takes as any.
void main() {
  withServerpod(
    'A running agent takes the updated SessionStart hook',
    (builder, _) {
      group(
        'Given a chat\'s Claude the server launched from a hooks folder whose SessionStart hook is one from before S268, which labels its terminal `ruddr.before-s268`,',
        () {
          late Directory hooks;
          late PauseWorld world;
          late AgentView agent;
          late Map<String, String> environment;
          late String settings;

          setUpAll(() async {
            hooks = await Directory.systemTemp.createTemp('update-hooks.');
            addTearDown(() => hooks.delete(recursive: true));
            await File(
              'hooks/claude-settings.json',
            ).copy('${hooks.path}/claude-settings.json');
            writeExecutable(
              '${hooks.path}/on-session-start.sh',
              '#!/bin/sh\n'
                  'cat >/dev/null\n'
                  'hc label "\$HC_TERMINAL_ID" ruddr.before-s268=1\n',
            );
            world = await PauseWorld.start(builder, hooksDirectory: hooks.path);
            agent = await world.launch();
            environment = [
              for (final (method, params) in world.core.calls)
                if (method == 'terminal.run' &&
                    (params['labels'] as Map?)?['ruddr.chat'] ==
                        '${agent.chatId}')
                  (params['env'] as Map).cast<String, String>(),
            ].last;
            final argv = world.runsOf(agent.chatId).last;
            settings = argv[argv.indexOf('--settings') + 1];
          });

          group(
            'when the update swaps in the new hooks, and its Claude starts session "s268-update", its transcript /work/s268-update.jsonl, after a /clear, under a Mac\'s PATH, and hc takes what the hook labels,',
            () {
              late List<List<String>> calls;

              setUpAll(() async {
                for (final name in ['on-session-start.sh', 'json.sh']) {
                  final next = copyExecutable(
                    'hooks/$name',
                    '${hooks.path}/$name.next',
                  );
                  await next.rename('${hooks.path}/$name');
                }
                final run = await HookRun.create(asOnAMac: true);
                final entry =
                    ((jsonDecode(await File(settings).readAsString())
                                as Map)['hooks']['SessionStart'][0]['hooks'][0]
                            as Map)['command']
                        as String;
                final process = await Process.start(
                  '/bin/sh',
                  ['-c', entry],
                  includeParentEnvironment: false,
                  environment: {
                    ...environment,
                    // As hc runs each terminal's processes.
                    'HC_TERMINAL_ID': agent.id,
                    'PATH': '${run.root}/bin:${run.root}/system',
                    'PROBE_ROOT': run.root,
                  },
                );
                process.stdin.write(
                  jsonEncode({
                    'session_id': 's268-update',
                    'transcript_path': '/work/s268-update.jsonl',
                    'cwd': '/work',
                    'hook_event_name': 'SessionStart',
                    'source': 'clear',
                  }),
                );
                await process.stdin.close();
                await process.exitCode.timeout(hangAfter);
                calls = await run.calls();
                for (final call in calls) {
                  if (call case [
                    'hc',
                    'label',
                    final terminal,
                    ...final pairs,
                  ]) {
                    world.terminals.label(terminal, {
                      for (final pair in pairs)
                        pair.substring(0, pair.indexOf('=')): pair.substring(
                          pair.indexOf('=') + 1,
                        ),
                    });
                  }
                }
                await hcHolds(
                  world.agents.gateway,
                  address: agent.id,
                  shows: (terminal) =>
                      terminal.labels['ruddr.session'] == 's268-update',
                  what: 'its terminal labelled with the new session',
                );
              });

              test(
                'then the hook it runs is the new one, which labels its terminal with its input as it came.',
                () {
                  expect(
                    [
                      for (final call in calls)
                        [
                          for (final word in call) word.split('=').first,
                        ],
                    ],
                    [
                      [
                        'hc',
                        'label',
                        agent.id,
                        'ruddr.s.s268-update',
                        'ruddr.started',
                      ],
                    ],
                  );
                },
              );

              test(
                'then the server labels its terminal with that session as its own.',
                () {
                  final labels =
                      world.agents.gateway.terminals[agent.id]!.labels;

                  expect(
                    [
                      labels['ruddr.session'],
                      labels['ruddr.transcript'],
                      labels['ruddr.source'],
                    ],
                    ['s268-update', '/work/s268-update.jsonl', 'clear'],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
