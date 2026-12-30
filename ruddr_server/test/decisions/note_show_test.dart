import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// `ruddr note show` and `ruddr note ls` on a page's notes and a decision's
/// (S979): the thread as its agent reads it back, under whose each message is
/// and when.
void main() {
  withServerpod(
    'A page\'s and a decision\'s threads, read back',
    (
      sessionBuilder,
      _,
    ) {
      /// What time it is where the pages and the decisions are kept.
      var now = DateTime(2026, 12, 29, 16);

      void nowIs(int hour, int minute) =>
          now = DateTime(2026, 12, 29, hour, minute);

      group(
        'Given the page design with your note "Too long?" of 16:00 on its rules, and its agent\'s answer "Cut to six." of 16:01,',
        () {
          late DecisionWorld world;
          late Teammate agent;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, now: () => now);
            final repository = await gitRepository(name: 'app');
            agent = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
            await world.pages.open(
              agent.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            final pageId = (await world.pageRowsOf(agent)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            nowIs(16, 0);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Too long?',
            );
            nowIs(16, 1);
            await world.pages.reply(agent.token, 'design/n1', 'Cut to six.');
          });

          test(
            'when its agent shows the note\'s thread, '
            'then it reads what the note is on, and each message with whose it is and when.',
            () async {
              expect(
                await world.pages.showNote(agent.token, 'design/n1'),
                'design/n1 · on the owner · on #rules “Rules”\n'
                '\n'
                '[n1 · the owner · 16:00]\n'
                'Too long?\n'
                '\n'
                '[n2 · you · 16:01]\n'
                'Cut to six.',
              );
            },
          );

          test(
            'when its agent lists the page\'s threads, '
            'then the note has a line: what it\'s on, and that it\'s your turn.',
            () async {
              expect(
                await world.pages.listNotes(agent.token, 'design'),
                'design/n1 · on #rules “Rules” · on the owner',
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 with your note "Too small?" of 16:00 on its A, its agent\'s reply "Wider now." of 16:01, and your answer A, "Good.", of 16:02,',
        () {
          late DecisionWorld world;
          late Teammate agent;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, now: () => now);
            agent = await world.coordinatorOf('desk');
            await world.decisions.open(
              agent.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which layout?\n## A. Compact\n## B. Wide',
            );
            final id = (await world.rowsOf(agent)).single.id!;
            nowIs(16, 0);
            await world.decisions.note(
              id,
              version: 1,
              pin: 'A',
              text: 'Too small?',
            );
            nowIs(16, 1);
            await world.decisions.reply(
              agent.token,
              'shell/p1',
              'n1',
              'Wider now.',
            );
            nowIs(16, 2);
            await world.decisions.answer(
              id,
              version: 1,
              options: ['A'],
              note: 'Good.',
            );
          });

          test(
            'when its agent shows the note, '
            'then it reads the decision\'s thread, whole, each message with whose it is and when.',
            () async {
              expect(
                await world.pages.showNote(agent.token, 'shell/p1/n1'),
                'shell/p1 · waiting · on you\n'
                '\n'
                '[n1 · the owner, on A · 16:00]\n'
                'Too small?\n'
                '\n'
                '[n2 · its agent, to n1 · 16:01]\n'
                'Wider now.\n'
                '\n'
                '[n3 · the owner\'s answer, A · 16:02]\n'
                'Good.',
              );
            },
          );

          test(
            'when its agent shows n9, which the decision doesn\'t have, '
            'then it\'s refused as not found.',
            () async {
              await expectLater(
                world.pages.showNote(agent.token, 'shell/p1/n9'),
                throwsA(
                  agentError(
                    AgentErrorKind.notFound,
                    'shell/p1 has no note n9',
                  ),
                ),
              );
            },
          );

          test(
            'when another chat\'s agent shows the note, '
            'then it\'s refused, saying whose the decision is.',
            () async {
              final other = await world.coordinatorBeside(agent);

              await expectLater(
                world.pages.showNote(other.token, 'shell/p1/n1'),
                throwsA(
                  agentError(
                    AgentErrorKind.invalid,
                    'shell/p1 is chat:${agent.chatId}\'s: only its own agent reads '
                    'its threads',
                  ),
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
