import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// The plugins a Claude launch's [argv] loads, each `--plugin-dir`'s folder
/// in order.
List<String> pluginsIn(Object? argv) {
  final args = (argv! as List).cast<String>();
  return [
    for (var i = 0; i + 1 < args.length; i++)
      if (args[i] == '--plugin-dir') args[i + 1],
  ];
}

/// The session a Claude launch's [argv] resumes, or null.
String? resumeIn(Object? argv) {
  final args = (argv! as List).cast<String>();
  final at = args.indexOf('--resume');
  return at < 0 || at + 1 >= args.length ? null : args[at + 1];
}

/// The quiet skill goes to the agent you talk to in every chat, with a role
/// or without, and never to a member, whose coordinator's state holds its
/// work (quiet.md, Every chat's own agent runs quiet): Claude's launch loads
/// its plugin, `quiet` in the hooks' folder, with a second `--plugin-dir`,
/// as it starts and as it resumes.
void main() {
  withServerpod('The quiet skill in a launch', (sessionBuilder, _) {
    group(
      'Given the hooks in /srv/ruddr/hooks, '
      'when a coordinator is launched and starts its member "server-implementer" on Claude,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate member;

        setUpAll(() async {
          world = await ChatWorld.start(
            sessionBuilder,
            hooksDirectory: '/srv/ruddr/hooks',
            roles: await teamRoles(),
          );
          coordinator = await coordinatorIn(world);
          member = await startIn(
            world,
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
        });

        test(
          'then the coordinator\'s launch loads the CLI\'s plugin, then the quiet skill\'s.',
          () {
            expect(
              pluginsIn(runOf(world.core, coordinator.chatId)['argv']),
              ['/srv/ruddr/hooks/plugin', '/srv/ruddr/hooks/quiet'],
            );
          },
        );

        test('then the member\'s launch loads the CLI\'s plugin alone.', () {
          expect(pluginsIn(runOf(world.core, member.chatId)['argv']), [
            '/srv/ruddr/hooks/plugin',
          ]);
        });
      },
    );

    group(
      'Given the hooks in /srv/ruddr/hooks, a coordinator and its member "server-implementer" on Claude, both paused,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate member;

        setUpAll(() async {
          world = await ChatWorld.start(
            sessionBuilder,
            hooksDirectory: '/srv/ruddr/hooks',
            roles: await teamRoles(),
          );
          coordinator = await coordinatorIn(world);
          member = await startIn(
            world,
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.pause(
            member.chatId,
            session: '5d0c7a21-0000-4000-8000-000000000044',
          );
          await world.pause(
            coordinator.chatId,
            session: '5d0c7a21-0000-4000-8000-000000000043',
          );
        });

        group('when both resume,', () {
          setUpAll(() async {
            await world.agents.resume(coordinator.chatId);
            await world.agents.resume(member.chatId);
          });

          test(
            'then the coordinator\'s resume of its session loads the CLI\'s plugin, then the quiet skill\'s.',
            () {
              final argv = runOf(world.core, coordinator.chatId)['argv'];
              expect(
                [resumeIn(argv), pluginsIn(argv)],
                [
                  '5d0c7a21-0000-4000-8000-000000000043',
                  ['/srv/ruddr/hooks/plugin', '/srv/ruddr/hooks/quiet'],
                ],
              );
            },
          );

          test(
            'then the member\'s resume of its session loads the CLI\'s plugin alone.',
            () {
              final argv = runOf(world.core, member.chatId)['argv'];
              expect(
                [resumeIn(argv), pluginsIn(argv)],
                [
                  '5d0c7a21-0000-4000-8000-000000000044',
                  ['/srv/ruddr/hooks/plugin'],
                ],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
