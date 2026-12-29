import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// `ruddr agent start <role> --model M --effort E` (L351; SPEC §20;
/// agents-cli/p1 6): a member starts on a model and effort of its own,
/// by their names in its agent's lists, else on its role's, and one its
/// agent doesn't have is refused, as `agent pick` refuses it, before
/// anything starts.
void main() {
  withServerpod(
    'A member starts on a model and effort of its own',
    (
      builder,
      _,
    ) {
      group(
        'Given a coordinator whose reviewer role runs on Codex\'s gpt-6-luna at low, '
        'and whose server lists Codex\'s luna and terra at low, high and xhigh,',
        () {
          late ChatWorld world;
          late Teammate coordinator;

          setUp(() async {
            final roles = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => roles.delete(recursive: true));
            await File('${roles.path}/reviewer.md').writeAsString(
              '---\nagent: codex\nmodel: gpt-6-luna\neffort: low\n---\n'
              'You review the change.\n',
            );
            world = await ChatWorld.start(
              builder,
              roles: Roles(directory: roles.path),
              models: await listing('''
codex:
  models:
    luna: gpt-6-luna
    terra: gpt-6.1-terra
  efforts: [low, high, xhigh]
'''),
            );
            coordinator = await coordinatorIn(world);
          });

          test(
            'when it starts a reviewer with --model terra and --effort xhigh, '
            'then its first launch runs on gpt-6.1-terra at xhigh, with no pick waiting.',
            () async {
              await world.team.start(
                coordinator.token,
                role: 'reviewer',
                task: 'Review the parser',
                model: 'terra',
                effort: 'xhigh',
              );

              final member = memberNamed(world, coordinator.chatId, 'reviewer');
              final argv = (runOf(world.core, member.id!)['argv'] as List)
                  .cast<String>();
              final choices = LaunchRecipe.choicesIn(AgentKind.codex, argv);
              expect(
                (
                  choices.model,
                  choices.effort,
                  world.agents.pickWaiting(member.id!),
                ),
                ('gpt-6.1-terra', 'xhigh', null),
              );
            },
          );

          test(
            'when it starts a reviewer with --model Terra and --effort XHigh, '
            'then its first launch runs on gpt-6.1-terra at xhigh, as the list writes them (L702).',
            () async {
              await world.team.start(
                coordinator.token,
                role: 'reviewer',
                task: 'Review the parser',
                model: 'Terra',
                effort: 'XHigh',
              );

              final member = memberNamed(world, coordinator.chatId, 'reviewer');
              final argv = (runOf(world.core, member.id!)['argv'] as List)
                  .cast<String>();
              final choices = LaunchRecipe.choicesIn(AgentKind.codex, argv);
              expect(
                (choices.model, choices.effort),
                (
                  'gpt-6.1-terra',
                  'xhigh',
                ),
              );
            },
          );

          test(
            'when it starts a reviewer with neither, '
            'then its first launch runs on its role\'s gpt-6-luna at low.',
            () async {
              await world.team.start(
                coordinator.token,
                role: 'reviewer',
                task: 'Review the parser',
              );

              final member = memberNamed(world, coordinator.chatId, 'reviewer');
              final argv = (runOf(world.core, member.id!)['argv'] as List)
                  .cast<String>();
              final choices = LaunchRecipe.choicesIn(AgentKind.codex, argv);
              expect((choices.model, choices.effort), ('gpt-6-luna', 'low'));
            },
          );

          test(
            'when it starts a reviewer with --model astra, which Codex\'s list doesn\'t have, '
            'then it is refused in agent pick\'s words, and its team has no member.',
            () async {
              final failure = await failureOf(
                () => world.team.start(
                  coordinator.token,
                  role: 'reviewer',
                  task: 'Review the parser',
                  model: 'astra',
                  effort: 'xhigh',
                ),
              );
              final team = await world.team.list(coordinator.token);

              expect(
                failure,
                agentError(
                  AgentErrorKind.invalid,
                  'astra isn\'t one of codex\'s models: luna, terra',
                ),
              );
              expect(team, isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
