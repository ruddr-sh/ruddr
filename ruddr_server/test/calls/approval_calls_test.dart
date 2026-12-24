import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// An Allow? calls (S51's rule, 1): as it opens, Claude's own dialog's
/// included, its stop the same item.
void main() {
  withServerpod('Calls for an Allow?', (sessionBuilder, _) {
    group('Given a working chat,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
      });

      group('when its agent asks to run "git push origin main",', () {
        late String approvalId;
        late List<Call> made;

        setUp(() async {
          approvalId = await world.ask(agent, 'git push origin main');
          made = await world.made();
        });

        test('then one approval call is made, naming that Allow?.', () {
          expect(
            [
              for (final call in made)
                (call.type, call.chatId, call.approvalId),
            ],
            [(CallType.approval, agent.chatId, approvalId)],
          );
        });
      });

      group(
        'when Claude shows its own dialog, blocked on a permission with no Allow? asked,',
        () {
          late String dialogId;
          late List<Call> made;

          setUp(() async {
            dialogId = await world.showDialog(agent, 'git push');
            made = await world.made();
          });

          test(
            'then one approval call is made for the dialog, none as stopped.',
            () {
              expect(
                [for (final call in made) (call.type, call.approvalId)],
                [(CallType.approval, dialogId)],
              );
            },
          );
        },
      );
    });

    group(
      'Given a chat whose agent\'s own dialog for "git push" called, its hook silent,',
      () {
        late CallWorld world;
        late AgentView agent;
        late String dialogId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          dialogId = await world.showDialog(agent, 'git push');
          await world.made();
        });

        group('when its hook asks for "git push origin main" after all,', () {
          late List<Call> made;
          late CallView? read;

          setUp(() async {
            await world.ask(agent, 'git push origin main');
            made = await world.made();
            read = await world.calls.read(
              agent.chatId,
              CallType.approval,
              approvalId: dialogId,
            );
          });

          test('then no second call is made.', () {
            expect(
              [for (final call in made) (call.type, call.approvalId)],
              [(CallType.approval, dialogId)],
            );
          });

          test(
            'then the phone\'s notification of its call reads what the hook asks.',
            () {
              expect(read?.title, 'git push origin main');
            },
          );
        });

        test(
          'when its hook asks after all, and the server restarts, '
          'then no second call is made.',
          () async {
            await world.ask(agent, 'git push origin main');

            await world.restart();

            expect(await world.made(), hasLength(1));
          },
        );
      },
    );

    group(
      'Given a chat whose agent\'s own dialog for "git push" called, and which you allowed, its agent blocked still in the same turn,',
      () {
        late CallWorld world;
        late AgentView agent;
        late String dialogId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          dialogId = await world.showDialog(agent, 'git push');
          await world.made();
          world.answerDialog(agent, 'allow');
        });

        test(
          'when its hook asks for "rm -rf build", the next permission, '
          'then that Allow? calls too.',
          () async {
            final next = await world.ask(agent, 'rm -rf build');

            final made = await world.made();

            expect(
              [for (final call in made) (call.type, call.approvalId)],
              [(CallType.approval, dialogId), (CallType.approval, next)],
            );
          },
        );
      },
    );

    group('Given a chat whose Allow? called,', () {
      late CallWorld world;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        final agent = await world.launch();
        await world.ask(agent, 'git push origin main');
        await world.made();
      });

      test(
        'when the server restarts, '
        'then no second call is made.',
        () async {
          await world.restart();

          expect(await world.made(), hasLength(1));
        },
      );
    });

    group('Given a working chat, and the server down,', () {
      late CallWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        await world.stop();
      });

      group(
        'when its agent asks to run "git push origin main", '
        'and the server starts again,',
        () {
          late String approvalId;
          late List<Call> made;

          setUp(() async {
            approvalId = await world.ask(agent, 'git push origin main');
            await world.restart();
            made = await world.made();
          });

          test('then the Allow? calls once.', () {
            expect(
              [for (final call in made) (call.type, call.approvalId)],
              [(CallType.approval, approvalId)],
            );
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
