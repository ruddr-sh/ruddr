import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart' show asOwner;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart' show listing;

/// What an agent can do reaches the apps ahead of their chats (A621), and as
/// it changes, with their chats open (S534): Codex sets a goal only where none
/// of its account's models has a persistent mode, so its list of models read
/// anew may give or take the box's goal.
void main() {
  withServerpod(
    'What an agent can do, with the chats',
    (builder, endpoints) {
      test(
        'Given an app following the chats, Codex keeping a goal there, as its account listed no model with a persistent mode, '
        'when Codex lists its models anew, one with that mode among them, '
        'then the app is told Codex keeps none.',
        () async {
          final reads = await _codexKeepingGoals();
          final world = await PauseWorld.start(
            builder,
            models: await listing(
              'codex:\n  models:\n    Luna: gpt-6-luna\n',
              reads: reads,
            ),
          );
          final told = <ChatListEvent>[];
          final following = world.list.watchList().listen(told.add);
          addTearDown(following.cancel);
          await until(() => told.isNotEmpty, what: 'the chats told');

          await reads.read(AgentKind.codex);
          await until(
            () => told.any((event) => event.kind == ChatListEventKind.agents),
            what: 'the agents told',
          );

          final codex = told.last.agents!.singleWhere(
            (agent) => agent.kind == AgentKind.codex,
          );
          expect(codex.can, isNot(contains(AgentCan.goals)));
        },
      );

      group('Given a server whose chats are listed,', () {
        setUpAll(() async {
          final world = await PauseWorld.start(builder);
          RuddrServices.chatList = world.list;
          addTearDown(() => RuddrServices.chatList = null);
        });

        test(
          'when an app that takes its agents with its chats follows them, '
          'then its agents come first, as a call for them reads them, and then every chat (A621).',
          () async {
            final told = await endpoints.chats
                .watchList(asOwner(builder), agents: true)
                .take(2)
                .toList()
                .timeout(hangAfter);

            final read = await endpoints.agents.descriptors(asOwner(builder));
            expect(
              [for (final event in told) event.kind],
              [ChatListEventKind.agents, ChatListEventKind.snapshot],
            );
            expect(jsonEncode(told.first.agents), jsonEncode(read));
          },
        );

        test('when an app from before A621 follows them, '
            'then every chat comes first, with no agents.', () async {
          final first = await endpoints.chats
              .watchList(asOwner(builder))
              .first
              .timeout(hangAfter);

          expect(
            (first.kind, first.agents),
            (ChatListEventKind.snapshot, null),
          );
        });
      });

      group(
        'Given a server whose chats wait for hc, followed by an app that takes its agents with them, Codex keeping a goal there,',
        () {
          late ModelReads reads;
          late FakeHcCore core;
          late Future<FakeHcClient> waiting;
          late List<ChatListEvent> told;

          setUpAll(() async {
            reads = await _codexKeepingGoals();
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            core.holdSubscribeReply = true;
            waiting = core.nextSubscriber();
            final world = await PauseWorld.start(
              builder,
              core: core,
              waitForCore: false,
              models: await listing(
                'codex:\n  models:\n    Luna: gpt-6-luna\n',
                reads: reads,
              ),
            );
            told = [];
            final following = world.list
                .watchList(tellsAgents: true)
                .listen(told.add);
            addTearDown(following.cancel);
            await until(() => told.isNotEmpty, what: 'the agents told');
          });

          group(
            'when Codex lists its models anew, one with a persistent mode among them, and hc then answers,',
            () {
              late List<(ChatListEventKind, bool?)> events;

              setUpAll(() async {
                await reads.read(AgentKind.codex);
                await until(
                  () => told.length > 1,
                  what: 'the agents told anew',
                );
                core.holdSubscribeReply = false;
                (await waiting).drop();
                await until(
                  () => told.any(
                    (event) => event.kind == ChatListEventKind.snapshot,
                  ),
                  what: 'the chats told',
                );

                events = [
                  for (final event in told)
                    (
                      event.kind,
                      event.agents
                          ?.singleWhere(
                            (agent) => agent.kind == AgentKind.codex,
                          )
                          .can
                          .contains(AgentCan.goals),
                    ),
                ];
              });

              test(
                'then the app is told its agents at once, then Codex keeping none, and then every chat (A621).',
                () {
                  expect(events, [
                    (ChatListEventKind.agents, true),
                    (ChatListEventKind.agents, false),
                    (ChatListEventKind.snapshot, null),
                  ]);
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

/// Codex's models as last read, none with a persistent mode, so that it keeps
/// a goal; read anew, one of them has that mode.
Future<ModelReads> _codexKeepingGoals() async {
  final kept = '${(await scratchFolder()).path}/models.json';
  await File(kept).writeAsString(
    jsonEncode({
      'codex': [
        {
          'id': 'gpt-6-luna',
          'name': 'GPT-6-Luna',
          'efforts': ['low', 'high'],
        },
      ],
    }),
  );
  final reads = ModelReads(
    keptAt: kept,
    programs: {
      AgentKind.codex: Player(Kit.named('codex')).programTaking('models.jsonl'),
    },
  );
  addTearDown(reads.close);
  return reads;
}
