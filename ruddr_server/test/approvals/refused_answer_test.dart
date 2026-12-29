import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// An answer to an Allow? that hc doesn't take says so in Ruddr's words,
/// never hc's of itself (S755), and one that hc may have taken, whichever
/// way it says so, counts as taken: the hook may have it.
void main() {
  withServerpod(
    'An answer hc doesn\'t take',
    (sessionBuilder, _) {
      group('Given a Claude chat whose Allow? for `ls -la` waits,', () {
        late ApprovalWorld world;
        late AgentView agent;
        late String ask;

        /// Has hc answer the server's write of your answer with [kind] and
        /// [words] (mechanics only).
        void answersWrites(String kind, String words) {
          final answer = world.core.onCall;
          world.core.onCall = (method, params) => method == 'terminal.label'
              ? throw FakeHcError(kind, words)
              : answer(method, params);
        }

        /// What you're told of [answering] (mechanics only).
        Future<Object> toldOf(Future<ApprovalAnswer> answering) =>
            answering.then<Object>(
              (answer) => (answer.outcome, answer.allow),
              onError: (Object error) => switch (error) {
                AgentException(:final kind, :final message) => (kind, message),
                _ => error,
              },
            );

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.status(agent.id, 'working');
          world.block(agent.id, turn: 5);
          ask = await world.ask(agent.id);
        });

        test(
          'when you allow it, and hc refuses the answer as its launch settles, '
          'then you\'re told the agent\'s terminal isn\'t ready yet, in Ruddr\'s words.',
          () async {
            answersWrites(
              'unavailable',
              '${agent.id} is still starting; nothing was typed',
            );

            final told = await toldOf(world.approvals.answer(ask, allow: true));

            expect(told, (
              AgentErrorKind.failed,
              'the agent\'s terminal isn\'t ready yet',
            ));
          },
        );

        test(
          'when you allow it, and hc refuses the answer as its terminal finished, '
          'then you\'re told the agent\'s terminal has ended, in Ruddr\'s words.',
          () async {
            answersWrites(
              'finished',
              '${agent.id} has finished',
            );

            final told = await toldOf(world.approvals.answer(ask, allow: true));

            expect(told, (
              AgentErrorKind.stopped,
              'the agent\'s terminal has ended',
            ));
          },
        );

        test(
          'when you allow it, and hc says that may already have completed, telling nothing more yet, and you deny it after, '
          'then you\'re told that answer was lost, and then that your Allow stands.',
          () async {
            answersWrites(
              'unavailable',
              'registry persistence timed out; the operation may already have '
                  'completed',
            );

            final first = await toldOf(
              world.approvals.answer(ask, allow: true),
            );
            final second = await toldOf(
              world.approvals.answer(ask, allow: false),
            );

            expect(
              [first, second],
              [
                (
                  AgentErrorKind.unavailable,
                  'its answer was lost, so it may have gone through',
                ),
                (ApprovalOutcome.alreadyAnswered, true),
              ],
            );
          },
        );
      });

      test(
        'Given a Claude chat at its trust dialog, '
        'when you allow its card, and hc refuses the keys as its launch settles, '
        'then you\'re told the agent\'s terminal isn\'t ready yet, in Ruddr\'s words.',
        () async {
          final world = await ApprovalWorld.start(sessionBuilder);
          final agent = await world.launch();
          world.terminals.screens[agent.id] =
              Kit.named('claude').json('screens/2.1.332/trust.json')['text']!
                  as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'trust this folder',
            turn: 2,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
            what: 'its trust dialog\'s card',
          );
          final answer = world.core.onCall;
          world.core.onCall = (method, params) => method == 'terminal.keys'
              ? throw FakeHcError(
                  'unavailable',
                  '${agent.id} is still starting; nothing was typed',
                )
              : answer(method, params);

          final told = await world.approvals
              .answer('dialog:${agent.id}:2', allow: true)
              .then<Object>((answer) => answer, onError: (Object it) => it);

          expect(
            told,
            isA<AgentException>().having(
              (error) => error.message,
              'message',
              'the agent\'s terminal isn\'t ready yet',
            ),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
