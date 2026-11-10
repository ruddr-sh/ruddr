import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// An Allow?'s line across a restart (S31, rule 3): its row is written as
/// its card comes, so one that went while the server was down comes to
/// what hc's labels tell at the start, and one first seen at a start takes
/// the start's time as its place.
void main() {
  withServerpod(
    'An Allow?\'s line across a restart',
    (sessionBuilder, _) {
      group(
        'Given a chat whose Allow? to run ls -la you allowed before its hook took it, and the server down,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUpAll(() async {
            world = await ApprovalWorld.start(
              sessionBuilder,
              ackWait: const Duration(milliseconds: 50),
            );
            agent = await world.launch();
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id);
            await world.approvals.answer(id, allow: true);
            await world.stop();
          });

          group(
            'when the hook takes your Allow, and the server starts again,',
            () {
              late DateTime startedAt;
              late ChatItem line;

              setUpAll(() async {
                world.terminals.label(agent.id, {
                  'ruddr.ack.$id': 'allow',
                  'ruddr.ask.$id': '',
                  'ruddr.reply.$id': '',
                });
                startedAt = DateTime.now();
                final next = await world.restart();
                line = await next.lineOnce(agent.chatId, id);
              });

              test('then its line is Allowed.', () {
                expect(line.approvalEnd, ApprovalEnd.allowed);
              });

              test('then its line went at the start, or after.', () {
                expect(
                  line.wentAt!.isBefore(_toTheMillisecond(startedAt)),
                  isFalse,
                );
              });
            },
          );
        },
      );

      group(
        'Given a chat whose Allow? to run ls -la you allowed, its ack tidied once Claude moved on, and the server restarted,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUpAll(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id);
            world.hookTakesReplies();
            await world.approvals.answer(id, allow: true);
            world.terminals.status(agent.id, 'working');
            await until(
              () => world.labelsRemoved(agent.id).contains('ruddr.ack.$id'),
            );
            world = await world.restart();
          });

          group('when its page is read,', () {
            late List<ChatItem> lines;

            setUpAll(() async {
              lines = await world.approvalLinesOf(agent.chatId);
            });

            test('then it shows the line, as Allowed.', () {
              expect(
                [
                  for (final line in lines)
                    (line.approval?.id, line.approvalEnd),
                ],
                [(id, ApprovalEnd.allowed)],
              );
            });
          });
        },
      );

      group(
        'Given a chat whose hook asks to run ls -la, and the server down,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id);
            await world.stop();
          });

          test(
            'when the hook gives up, and the server starts again, '
            'then its line is No answer.',
            () async {
              world.hookGivesUp(agent.id, id);
              final next = await world.restart();

              expect(
                (await next.lineOnce(agent.chatId, id)).approvalEnd,
                ApprovalEnd.noAnswer,
              );
            },
          );
        },
      );

      group(
        'Given a chat whose Claude dialog at turn 5 you allowed, and the server down before Claude moved on,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.block(agent.id, turn: 5);
            id = 'dialog:${agent.id}:5';
            await until(() => world.pendingIds(agent.id).contains(id));
            await world.approvals.answer(id, allow: true);
            await world.stop();
          });

          test(
            'when Claude moves on, and the server starts again, '
            'then its line is Allowed, as its answer\'s label says.',
            () async {
              world.terminals.status(agent.id, 'working', turn: 6);
              final next = await world.restart();

              expect(
                (await next.lineOnce(agent.chatId, id)).approvalEnd,
                ApprovalEnd.allowed,
              );
            },
          );
        },
      );

      group(
        'Given a chat whose hook asked to run ls -la while the server was down,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUpAll(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            await world.stop();
            world.block(agent.id, turn: 1);
            id = 'a${DateTime.now().microsecondsSinceEpoch}000';
            world.terminals.label(agent.id, {
              'ruddr.ask.$id': jsonEncode({'tool': 'Bash', 'what': 'ls -la'}),
            });
          });

          group('when the server starts again, and the hook gives up,', () {
            late DateTime startedAt;
            late ChatItem line;

            setUpAll(() async {
              startedAt = DateTime.now();
              world = await world.restart();
              await until(() => world.pendingIds(agent.id).contains(id));
              world.hookGivesUp(agent.id, id);
              line = await world.lineOnce(agent.chatId, id);
            });

            test('then its line stands at the start, or after.', () {
              expect(
                line.at.isBefore(_toTheMillisecond(startedAt)),
                isFalse,
              );
            });
          });
        },
      );

      group(
        'Given a chat whose hook asks to run ls -la, and the server restarted after its card came,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;
          late DateTime listed;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id);
            listed = DateTime.now();
            world = await world.restart();
            await until(() => world.pendingIds(agent.id).contains(id));
          });

          test(
            'when the hook gives up, '
            'then its line stands where its card first came, before the restart.',
            () async {
              world.hookGivesUp(agent.id, id);

              expect(
                (await world.lineOnce(agent.chatId, id)).at.isAfter(listed),
                isFalse,
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [at] to the millisecond, as the database keeps a time.
DateTime _toTheMillisecond(DateTime at) =>
    DateTime.fromMillisecondsSinceEpoch(at.millisecondsSinceEpoch, isUtc: true);
