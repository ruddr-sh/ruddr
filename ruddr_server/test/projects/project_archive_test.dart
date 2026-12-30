import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/rename_world.dart';

/// A project put away and brought back (S837; small-r10/p2 A; agents.md, A
/// project you're done with): its chats go with it, each by its own Archive,
/// and its Reopen brings back those it put away, and no other.
void main() {
  withServerpod('A project put away', rollbackDatabase: RollbackDatabase.disabled, (
    builder,
    _,
  ) {
    /// Archives the chat of [agent], in [world], by itself, until it's paused.
    Future<void> archiveChat(RenameWorld world, AgentView agent) async {
      await world.chats.pauses.archive(agent.chatId);
      await until(
        () => world.chats.agentOf(agent.chatId) == null,
        what: 'chat ${agent.chatId} paused',
      );
    }

    group('Given project atlas with three chats, the last archived before,', () {
      late RenameWorld world;
      late AgentView parser;
      late AgentView lexer;
      late AgentView before;

      Future<AgentView> chat(String session) => world.claude(
        session: session,
        model: 'claude-haiku-5-5',
        effort: 'low',
      );

      setUp(() async {
        world = await RenameWorld.start(builder, name: 'atlas');
        await world.archives.start();
        addTearDown(world.archives.close);
        parser = await chat('s837-parser');
        lexer = await chat('s837-lexer');
        before = await chat('s837-before');
        await archiveChat(world, before);
      });

      /// Which of the three are archived.
      List<bool> archived() => [
        for (final each in [parser, lexer, before])
          world.isArchived(each.chatId),
      ];

      /// Archives atlas, until the agents it pauses are.
      Future<void> putAway() async {
        await world.archives.archive(world.projectId);
        await until(
          () => [parser, lexer].every(
            (each) => world.chats.agentOf(each.chatId) == null,
          ),
          what: 'both agents paused',
        );
      }

      test('when you archive it, '
          'then each of its chats is archived.', () async {
        await putAway();

        expect(archived(), [true, true, true]);
      });

      test(
        'when you archive it, '
        'then the chats it put away have its own time, and the one before another.',
        () async {
          await putAway();
          final at = world.told.archivedAt;

          expect(
            [
              for (final each in [parser, lexer, before])
                world.chats.stateOf(each.chatId).archivedAt == at,
            ],
            [true, true, false],
          );
        },
      );

      test('when you archive it, '
          'then every device is told when.', () async {
        await putAway();

        expect(world.told.archivedAt, isNotNull);
      });

      test(
        'when you archive it and reopen it, '
        'then the two it put away are back, and the one you had archived stays so.',
        () async {
          await putAway();
          await world.archives.reopen(world.projectId);

          expect(archived(), [false, false, true]);
        },
      );

      test('when you archive it and reopen it, '
          'then it stands in your list again.', () async {
        await putAway();
        await world.archives.reopen(world.projectId);

        expect(world.told.archivedAt, isNull);
      });

      test('when you archive it and reopen one of its chats by itself, '
          'then it\'s back with that chat alone.', () async {
        await putAway();
        await world.chats.pauses.reopen(parser.chatId);
        await until(
          () => world.told.archivedAt == null,
          what: 'atlas back in the list',
        );

        expect(archived(), [false, true, true]);
      });

      test('when you archive it and start a chat in its folder, '
          'then it\'s back with that chat alone.', () async {
        await putAway();
        await chat('s837-new');
        await until(
          () => world.told.archivedAt == null,
          what: 'atlas back in the list',
        );

        expect(archived(), [true, true, true]);
      });

      test('when you archive it and New project takes its folder, '
          'then it\'s back, its chats archived still.', () async {
        await putAway();
        await world.projects.make(world.folder, name: 'atlas');

        expect(
          [world.told.archivedAt, ...archived()],
          [null, true, true, true],
        );
      });

      test(
        'when its archive failed with one of two chats put away, and you archive it again and reopen it, '
        'then both are back, and the one you had archived stays so.',
        () async {
          final at = DateTime.utc(2026, 12, 28, 9);
          await world.projects.keepArchive(
            world.projectId,
            at: at,
            step: ProjectStep.archiving,
          );
          await world.chats.pauses.archive(parser.chatId, at: at);
          await until(
            () => world.chats.agentOf(parser.chatId) == null,
            what: 'the first chat paused',
          );
          await putAway();
          await world.archives.reopen(world.projectId);

          expect(archived(), [false, false, true]);
        },
      );

      test('when a stop left its archive midway, and the server starts again, '
          'then each of its chats is archived, and it too.', () async {
        await world.projects.keepArchive(
          world.projectId,
          at: DateTime.utc(2026, 12, 28, 9),
          step: ProjectStep.archiving,
        );
        await world.archives.start();

        expect(
          [world.told.archivedAt == null, ...archived()],
          [false, true, true, true],
        );
      });
    });

    test(
      'Given project atlas with a coordinator and its member review, archived before it, '
      'when you archive the project and reopen it, '
      'then the coordinator is back, and its member stays archived.',
      () async {
        final world = await RenameWorld.start(
          builder,
          name: 'atlas',
          roles: await teamRoles(),
        );
        final lead = await world.claude(
          session: 's837-lead',
          model: 'claude-haiku-5-5',
          effort: 'low',
        );
        final member = await world.member(
          lead,
          role: 'implementer',
          task: 'Look at the parser',
          session: 's837-member',
        );
        await archiveChat(world, member);

        await world.archives.archive(world.projectId);
        await until(
          () => world.chats.agentOf(lead.chatId) == null,
          what: 'the coordinator paused',
        );
        await world.archives.reopen(world.projectId);

        expect(
          [lead, member].map((each) => world.isArchived(each.chatId)),
          [false, true],
        );
      },
    );
  });
}
