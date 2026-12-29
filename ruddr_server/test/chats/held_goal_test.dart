import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/goal_lines.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart' show listing;

/// Your `/goal` or `/loop`, held for an agent that keeps it, reads as its
/// agent's own copy will once it goes in (A375; S531): its words alone,
/// under its goal's or its loop's line, so that a new chat's first message
/// reads as it will from the moment it's held, while its agent starts.
/// What's typed stays the command. The transcripts are made up.
void main() {
  withServerpod('A held goal or loop', (builder, _) {
    /// [items] as the thread reads them: each one's words, its goal's or
    /// its loop's step and interval, and whether the server holds it.
    List<(String?, GoalStep?, bool?, int?, bool)> read(List<ChatItem> items) =>
        [
          for (final item in items)
            (
              item.text,
              item.goalLine?.step,
              item.goalLine?.loop,
              item.goalLine?.everySeconds,
              item.held,
            ),
        ];

    group(
      'Given a new Claude chat whose first message is /goal "Capture B with no search history", its agent still starting,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUp(() async {
          world = await PauseWorld.start(builder);
          agent = await world.launch(
            task: '/goal Capture B with no search history',
          );
        });

        test(
          'when the server reads what it holds for it, '
          'then it holds Capture B with no search history, under its goal\'s line (goals/p1 A).',
          () {
            expect(read(world.agents.heldOf(agent.chatId)), [
              (
                'Capture B with no search history',
                GoalStep.started,
                false,
                null,
                true,
              ),
            ]);
          },
        );

        test(
          'when its agent is ready, '
          'then the server types its command, /goal Capture B with no search history.',
          () async {
            await world.status(agent.id, 'idle');
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              what: 'its first message typed',
            );

            expect(world.typedInto(agent.id), [
              '/goal Capture B with no search history',
            ]);
          },
        );

        test(
          'when its agent is ready and its transcript tells the goal set, as Claude\'s goal_status line does, '
          'then its thread reads Claude\'s own copy in the held one\'s place, the same words under the same line (goals/p1 A).',
          () async {
            final held = read(world.agents.heldOf(agent.chatId));
            final path = '${(await scratchFolder()).path}/a375-goal.jsonl';
            await writeLines(path, const []);
            await world.labelSession(
              agent.id,
              sessionId: 'a375-goal',
              path: path,
            );
            await world.untilTailReads(agent.chatId, path);
            await world.status(agent.id, 'idle');
            await until(
              () => world.typedInto(agent.id).isNotEmpty,
              what: 'its first message typed',
            );
            await appendLines(path, [
              claudeGoalStatus(
                'g1',
                DateTime.now().toUtc(),
                condition: 'Capture B with no search history',
                met: false,
                sentinel: true,
              ),
            ]);
            await until(
              () => world.agents.heldOf(agent.chatId).isEmpty,
              what: 'its held copy gone',
            );
            final page = await world.transcripts.page(agent.chatId);
            final taken = read([
              ...page.items,
              ...world.agents.heldOf(agent.chatId),
            ]);

            expect(
              [held, taken],
              [
                [
                  (
                    'Capture B with no search history',
                    GoalStep.started,
                    false,
                    null,
                    true,
                  ),
                ],
                [
                  (
                    'Capture B with no search history',
                    GoalStep.started,
                    false,
                    null,
                    false,
                  ),
                ],
              ],
            );
          },
        );
      },
    );

    test(
      'Given a new Claude chat whose first message is /loop 5m "Check the nightly build", its agent still starting, '
      'when the server reads what it holds for it, '
      'then it holds Check the nightly build, under its loop\'s line every 300 seconds (goals/p1 A).',
      () async {
        final world = await PauseWorld.start(builder);
        final agent = await world.launch(
          task: '/loop 5m Check the nightly build',
        );

        expect(read(world.agents.heldOf(agent.chatId)), [
          ('Check the nightly build', GoalStep.started, true, 300, true),
        ]);
      },
    );

    /// The models Codex's account lists, [efforts] the one's it has, as the
    /// server kept them (mechanics only).
    Future<ModelLists> codexListing(List<String> efforts) async {
      final kept = '${(await scratchFolder()).path}/models.json';
      await File(kept).writeAsString(
        jsonEncode({
          'codex': [
            {
              'id': 'gpt-6.3-astra',
              'name': 'GPT-6.3-Astra',
              'efforts': efforts,
            },
          ],
        }),
      );
      final reads = ModelReads(keptAt: kept);
      addTearDown(reads.close);
      return listing(
        'codex:\n  models:\n    Astra: gpt-6.3-astra\n',
        reads: reads,
      );
    }

    test(
      'Given a new Codex chat whose first message is /goal "Capture B with no search history", its agent still starting, on an account that lists no model with a persistent mode, '
      'when the server reads what it holds for it, '
      'then it holds Capture B with no search history, under its goal\'s line.',
      () async {
        final world = await PauseWorld.start(
          builder,
          models: await codexListing(['low', 'high']),
        );
        final agent = await world.launch(
          kind: AgentKind.codex,
          task: '/goal Capture B with no search history',
        );

        expect(read(world.agents.heldOf(agent.chatId)), [
          (
            'Capture B with no search history',
            GoalStep.started,
            false,
            null,
            true,
          ),
        ]);
      },
    );

    test(
      'Given a new Codex chat whose first message is /goal "Capture B with no search history", its agent still starting, on an account that lists a model with a persistent mode, where Codex sets no goal, '
      'when the server reads what it holds for it, '
      'then it holds /goal Capture B with no search history as typed, under no line.',
      () async {
        final world = await PauseWorld.start(
          builder,
          models: await codexListing(['low', 'high', 'persistent']),
        );
        final agent = await world.launch(
          kind: AgentKind.codex,
          task: '/goal Capture B with no search history',
        );

        expect(read(world.agents.heldOf(agent.chatId)), [
          ('/goal Capture B with no search history', null, null, null, true),
        ]);
      },
    );

    test(
      'Given a new Codex chat on Second whose first message is /goal "Capture B with no search history", its agent still starting, Main listing a model with a persistent mode and Second none, '
      'when the server reads what it holds for it, '
      'then it holds Capture B with no search history, under its goal\'s line.',
      () async {
        final subscriptions = await keptSubscriptions(builder);
        final models = await codexListing(['low', 'high', 'persistent']);
        addTearDown(
          models.reads!.followAccounts(
            subscriptions,
            read: (kind, login) async => [
              (id: 'gpt-6-luna', name: 'GPT-6-Luna', efforts: ['low', 'high']),
            ],
          ),
        );
        final listed = models.reads!.changes.first;
        final second = await subscriptions.addLogin(
          AgentKind.codex,
          'Second',
          '${(await scratchFolder()).path}/auth.json',
        );
        await listed.timeout(hangAfter);
        final world = await PauseWorld.start(
          builder,
          models: models,
          subscriptions: subscriptions,
          startsOn: () async => second.id,
        );
        final agent = await world.launch(
          kind: AgentKind.codex,
          task: '/goal Capture B with no search history',
        );

        expect(read(world.agents.heldOf(agent.chatId)), [
          (
            'Capture B with no search history',
            GoalStep.started,
            false,
            null,
            true,
          ),
        ]);
      },
    );

    test(
      'Given a new Claude chat whose first message is /goal stop, its agent still starting, Claude\'s /goal stop clearing its goal, '
      'when the server reads what it holds for it, '
      'then it holds /goal stop as typed, under no line.',
      () async {
        final world = await PauseWorld.start(builder);
        final agent = await world.launch(task: '/goal stop');

        expect(read(world.agents.heldOf(agent.chatId)), [
          ('/goal stop', null, null, null, true),
        ]);
      },
    );

    test(
      'Given a new Claude chat whose first message is /loop 99999999999999999999m "Check the nightly build", its agent still starting, '
      'when the server reads what it holds for it, '
      'then it holds its words as typed, under a loop\'s line with no interval, the number too large to read as one.',
      () async {
        final world = await PauseWorld.start(builder);
        final agent = await world.launch(
          task: '/loop 99999999999999999999m Check the nightly build',
        );

        expect(read(world.agents.heldOf(agent.chatId)), [
          (
            '99999999999999999999m Check the nightly build',
            GoalStep.started,
            true,
            null,
            true,
          ),
        ]);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
