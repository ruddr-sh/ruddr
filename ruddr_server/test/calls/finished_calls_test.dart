import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeEnqueue,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A turn you started, or wrote into while it worked, calls once it ends
/// while none of its chat's members works (S51's rule, 5).
void main() {
  withServerpod('Calls for a finished turn', (sessionBuilder, _) {
    group('Given a working chat with its transcript,', () {
      late CallWorld world;
      late AgentView agent;
      late File transcript;
      late DateTime at;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        transcript = await world.transcriptOf(agent);
        at = DateTime.now().toUtc();
      });

      group(
        'when the turn of your prompt "Fix the parser" ends, ',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 3));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                'Fix the parser',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'r1',
                'Fixed.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            made = await world.made();
          });

          test(
            'then one finished call is made for its chat.',
            () {
              expect(
                [for (final call in made) (call.type, call.chatId)],
                [(CallType.finished, agent.chatId)],
              );
            },
          );
        },
      );

      group(
        'when the turn of another agent\'s message ends, ',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 3));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                '<hc from="t9 reviewer">Review the parser</hc>',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'r1',
                'Reviewed.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            made = await world.made();
          });

          test(
            'then no call is made.',
            () {
              expect(made, isEmpty);
            },
          );
        },
      );

      group(
        'when the turn of another agent\'s message ends, your "Also check the tests" put in while it worked and taken into it, ',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 4));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                '<hc from="t9 reviewer">Review the parser</hc>',
                at.add(const Duration(seconds: 1)),
              ),
              claudeEnqueue(
                'Also check the tests',
                at.add(const Duration(seconds: 2)),
              ),
              // Claude takes it mid-turn, as it writes that (S56): the turn
              // answers it (S211; a message still queued at the turn's
              // end is the next turn's prompt).
              claudeRemove(
                'Also check the tests',
                at.add(const Duration(milliseconds: 2500)),
              ),
              claudeTakenMidTurn(
                't1',
                'Also check the tests',
                at.add(const Duration(milliseconds: 2500)),
              ),
              claudeReply(
                'r1',
                'Reviewed.',
                at.add(const Duration(seconds: 3)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            made = await world.made();
          });

          test(
            'then one finished call is made for its chat.',
            () {
              expect(
                [for (final call in made) (call.type, call.chatId)],
                [(CallType.finished, agent.chatId)],
              );
            },
          );
        },
      );

      group(
        'when your prompt\'s turn ends, and another agent\'s message\'s turn ends, ',
        () {
          late List<Call> made;
          late DateTime first;

          setUp(() async {
            first = at.add(const Duration(seconds: 3));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                'Fix the parser',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'r1',
                'Fixed.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', first),
            ], end: first);
            final second = at.add(const Duration(seconds: 6));
            await world.write(agent, transcript, [
              claudePrompt(
                'u2',
                '<hc from="t9 reviewer">Review the parser</hc>',
                at.add(const Duration(seconds: 4)),
              ),
              claudeReply(
                'r2',
                'Reviewed.',
                at.add(const Duration(seconds: 5)),
                tokens: 3000,
              ),
              claudeTurnEnd('e2', second),
            ], end: second);
            made = await world.made();
          });

          test(
            'then only your turn calls.',
            () {
              expect(
                [for (final call in made) call.item],
                ['${agent.chatId}:${first.microsecondsSinceEpoch}'],
              );
            },
          );
        },
      );
    });

    group('Given a working chat whose turn of yours called,', () {
      late CallWorld world;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        final agent = await world.launch();
        final transcript = await world.transcriptOf(agent);
        final at = DateTime.now().toUtc();
        final end = at.add(const Duration(seconds: 3));
        await world.write(agent, transcript, [
          claudePrompt(
            'u1',
            'Fix the parser',
            at.add(const Duration(seconds: 1)),
          ),
          claudeReply(
            'r1',
            'Fixed.',
            at.add(const Duration(seconds: 2)),
            tokens: 3000,
          ),
          claudeTurnEnd('e1', end),
        ], end: end);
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

    group(
      'Given a working coordinator with its transcript, and its implementer working on its coordinator\'s mail "Fix the lexer",',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late File transcript;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          coordinator = await coordinatorIn(world.chats);
          await world.statusOf(coordinator.agent, 'working');
          transcript = await world.transcriptOf(coordinator.agent);
          final implementer = await startIn(
            world.chats,
            coordinator,
            'implementer',
          );
          final at = DateTime.now().toUtc();
          await world.beginTurnOf(
            implementer.agent,
            claudePrompt(
              'task',
              '<hc from="${coordinator.agent.id} coordinator">Fix the lexer</hc>',
              at,
            ),
            at: at,
          );
        });

        group(
          'when the turn of your prompt "Fix the parser" ends, ',
          () {
            late List<Call> made;

            setUp(() async {
              final at = DateTime.now().toUtc();
              final end = at.add(const Duration(seconds: 3));
              await world.write(coordinator.agent, transcript, [
                claudePrompt(
                  'u1',
                  'Fix the parser',
                  at.add(const Duration(seconds: 1)),
                ),
                claudeReply(
                  'r1',
                  'Started the implementer.',
                  at.add(const Duration(seconds: 2)),
                  tokens: 3000,
                ),
                claudeTurnEnd('e1', end),
              ], end: end);
              made = await world.made();
            });

            test(
              'then no call is made.',
              () {
                expect(made, isEmpty);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
