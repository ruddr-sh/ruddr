import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Grok's Allow? (S317, S430; other-agents.md, Grok's column): its own
/// dialog, which it tells hc as a permission it's blocked on, shows as
/// Allow?'s card, which reads what it asks off its screen, Run and the
/// command, Edit and the file (GrokProgram.dialogAskOn), and your answer
/// goes in as the keys its screen numbers (GrokProgram.dialogAnswer): a
/// command's Allow `2` and Reject `3`, a file's Allow `3` and Reject `4`;
/// a reject with your words opens its own box and types them into it,
/// past hc's block, only while hc, asked again after those keys, shows
/// that turn still blocked, so its turn goes on with them (SPEC §10). One
/// answered in its own terminal leaves its card with no answer.
void main() {
  withServerpod('Grok\'s Allow?', (sessionBuilder, _) {
    /// Each `terminal.send` the server made into [agentId], as its text and
    /// whether it went past hc's block, in order.
    List<(String, bool)> sentInto(ApprovalWorld world, String agentId) => [
      for (final (method, params) in world.core.calls)
        if (method == 'terminal.send' && params['terminal'] == agentId)
          (params['text']! as String, params['force'] == true),
    ];

    /// Has [agent] blocked at [turn] on the Grok dialog its kit recorded as
    /// [screen], in its own [words] for it, as hc reports it (mechanics
    /// only).
    void blockedOn(
      ApprovalWorld world,
      AgentView agent, {
      required String screen,
      required String words,
      required int turn,
    }) {
      world.terminals.screens[agent.id] =
          Kit.named('grok').json(screen)['text']! as String;
      world.terminals.status(
        agent.id,
        'blocked',
        kind: 'permission',
        msg: words,
        turn: turn,
      );
    }

    group(
      'Given a Grok agent hc reports blocked on its recorded dialog asking to run `printf probe > notes.txt` (screens/command.json, 2.0.15), in its words "Write probe text to notes.txt", at turn 1,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          blockedOn(
            world,
            agent,
            screen: 'screens/command.json',
            words: 'Write probe text to notes.txt',
            turn: 1,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:1'),
            what: 'its card',
          );
        });

        test(
          'when its card shows, '
          'then it asks to Run printf probe > notes.txt, as its screen shows it (S430).',
          () {
            final card = world.agents.agents[agent.id]!.pendingApprovals.single;

            expect(
              (card.kind, card.tool, card.summary),
              (ApprovalKind.dialog, 'Run', 'printf probe > notes.txt'),
            );
          },
        );

        test(
          'when it is answered in Grok\'s own terminal, and hc reports it working, then idle, '
          'then its card goes, and its line is No answer.',
          () async {
            world.terminals.status(agent.id, 'working', turn: 1);
            world.terminals.status(agent.id, 'idle', turn: 2);
            await until(
              () => world.pendingIds(agent.id).isEmpty,
              what: 'its card going',
            );

            expect(
              (await world.lineOnce(
                agent.chatId,
                'dialog:${agent.id}:1',
              )).approvalEnd,
              ApprovalEnd.noAnswer,
            );
          },
        );

        test(
          'when it is answered and its turn moves on to 2, '
          'then the server removes what it kept of what the dialog asked.',
          () async {
            world.terminals.status(agent.id, 'working', turn: 1);
            world.terminals.status(agent.id, 'done', turn: 2);
            Map<Object?, Object?> labels() =>
                world.terminals.records[agent.id]!['labels']! as Map;
            await until(
              () => !labels().containsKey('ruddr.asked.1'),
              what: 'its label going',
            );

            expect(
              labels().keys.where((key) => '$key'.startsWith('ruddr.asked.')),
              isEmpty,
            );
          },
        );

        test(
          'when you allow its card, '
          'then 2 is pressed in its terminal, once, and no words go in.',
          () async {
            await world.approvals.answer('dialog:${agent.id}:1', allow: true);

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} 2'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when you reject its card with no words, '
          'then 3 is pressed in its terminal, once, and no words go in.',
          () async {
            await world.approvals.answer('dialog:${agent.id}:1', allow: false);

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} 3'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when you reject its card with the words "Leave that file alone.", '
          'then Down, a key and a backspace are pressed, in one press, and your words go into its box past hc\'s block, with no empty line after them.',
          () async {
            await world.approvals.answer(
              'dialog:${agent.id}:1',
              allow: false,
              reason: 'Leave that file alone.',
            );

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} down a backspace'],
                [('Leave that file alone.', true)],
              ],
            );
          },
        );

        test(
          'when you reject its card with the words "Leave that file alone.", and its dialog moves on to turn 2 as those keys go in, '
          'then your words go nowhere, and no key follows them.',
          () async {
            world.terminals.onKeys = (terminal, keys) {
              if (keys.contains('backspace')) {
                world.terminals.status(
                  terminal,
                  'blocked',
                  kind: 'permission',
                  msg: 'Write probe text to notes.txt',
                  turn: 2,
                );
              }
            };

            await world.approvals.answer(
              'dialog:${agent.id}:1',
              allow: false,
              reason: 'Leave that file alone.',
            );

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} down a backspace'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when you reject its card with the words "Leave that file alone.", and it leaves its block at turn 1 as those keys go in, '
          'then your words go nowhere, and no key follows them (S653).',
          () async {
            world.terminals.onKeys = (terminal, keys) {
              if (keys.contains('backspace')) {
                world.terminals.status(terminal, 'working');
              }
            };

            await world.approvals.answer(
              'dialog:${agent.id}:1',
              allow: false,
              reason: 'Leave that file alone.',
            );

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} down a backspace'],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent hc reports blocked on its recorded dialog asking to run `printf probe > notes.txt` (screens/command.json), in its words "Write probe text to notes.txt", at turn 1, its screen\'s read held,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late Completer<void> read;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          read = Completer<void>();
          world.terminals.answeringRead = (_) => read.future;
          addTearDown(() {
            if (!read.isCompleted) read.complete();
          });
          var asked = false;
          world.terminals.onRead = (_) => asked = true;
          blockedOn(
            world,
            agent,
            screen: 'screens/command.json',
            words: 'Write probe text to notes.txt',
            turn: 1,
          );
          await until(() => asked, what: 'its screen\'s read');
        });

        test(
          'when its card falls due, '
          'then it shows no card while its screen is read, never one in its words.',
          () {
            expect(world.pendingIds(agent.id), isEmpty);
          },
        );

        test(
          'when its screen\'s read answers, '
          'then its card shows, asking to Run printf probe > notes.txt.',
          () async {
            read.complete();
            await until(
              () => world.pendingIds(agent.id).isNotEmpty,
              what: 'its card',
            );

            final card = world.agents.agents[agent.id]!.pendingApprovals.single;
            expect(
              (card.tool, card.summary),
              ('Run', 'printf probe > notes.txt'),
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent whose card asks to Run printf probe > notes.txt, read off its recorded dialog\'s screen (screens/command.json) at turn 1, the server stopped, and its screen read as empty since,',
      () {
        late ApprovalWorld first;
        late AgentView agent;

        setUpAll(() async {
          first = await ApprovalWorld.start(sessionBuilder);
          agent = await first.launch(kind: AgentKind.grok);
          blockedOn(
            first,
            agent,
            screen: 'screens/command.json',
            words: 'Write probe text to notes.txt',
            turn: 1,
          );
          await until(
            () => first.pendingIds(agent.id).isNotEmpty,
            what: 'its card',
          );
          await first.stop();
          first.terminals.screens[agent.id] = '';
        });

        group('when the server starts again,', () {
          late ApprovalWorld world;
          late List<ChatItem> lines;

          setUpAll(() async {
            world = await first.restart();
            await until(
              () => world.pendingIds(agent.id).isNotEmpty,
              what: 'its card',
            );
            lines = await world.approvalLinesOf(agent.chatId);
          });

          test(
            'then its card still asks to Run printf probe > notes.txt, as it kept it in hc.',
            () {
              final card =
                  world.agents.agents[agent.id]!.pendingApprovals.single;

              expect(
                (card.tool, card.summary),
                ('Run', 'printf probe > notes.txt'),
              );
            },
          );

          test('then its Allow? has no line, as it still waits.', () {
            expect(lines, isEmpty);
          });
        });
      },
    );

    group(
      'Given a Grok agent blocked at turn 1 on its recorded dialog asking to run `printf probe > notes.txt` (screens/command.json) while a server before S430 kept its card\'s line, its tool ? and its words, and no label of what it asks, that server stopped,',
      () {
        late ApprovalWorld first;
        late AgentView agent;

        setUpAll(() async {
          first = await ApprovalWorld.start(sessionBuilder);
          agent = await first.launch(kind: AgentKind.grok);
          await first.stop();
          final requestedAt = DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          );
          first.terminals.screens[agent.id] =
              Kit.named('grok').json('screens/command.json')['text']! as String;
          first.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Write probe text to notes.txt',
            turn: 1,
            since: requestedAt,
          );
          await ApprovalLine.db.insertRow(
            sessionBuilder.build(),
            ApprovalLine(
              chatId: agent.chatId,
              approvalId: 'dialog:${agent.id}:1',
              agentId: agent.id,
              kind: ApprovalKind.dialog,
              tool: '?',
              summary: 'Write probe text to notes.txt',
              requestedAt: requestedAt,
              at: requestedAt,
            ),
          );
        });

        group('when this server starts, the dialog still open,', () {
          late ApprovalWorld world;
          late ApprovalRequest card;
          late List<ChatItem> lines;

          setUpAll(() async {
            world = await first.restart();
            await until(
              () => world
                  .pendingIds(agent.id)
                  .contains(
                    'dialog:${agent.id}:1',
                  ),
              what: 'its card',
            );
            card = world.agents.agents[agent.id]!.pendingApprovals.single;
            lines = await world.approvalLinesOf(agent.chatId);
          });

          test(
            'then its card asks to Run printf probe > notes.txt, as its screen shows it.',
            () {
              expect(
                (card.tool, card.summary),
                ('Run', 'printf probe > notes.txt'),
              );
            },
          );

          test(
            'then its Allow? has no line, as it still waits, never No answer.',
            () {
              expect(lines, isEmpty);
            },
          );

          group('and you allow its card, and Grok moves on,', () {
            late ChatItem line;

            setUpAll(() async {
              await world.approvals.answer(card.id, allow: true);
              world.terminals.status(agent.id, 'working', turn: 2);
              line = await world.lineOnce(agent.chatId, card.id);
            });

            test(
              'then its line reads Allowed, Run printf probe > notes.txt, as its card showed it, never the ? and words kept before.',
              () {
                expect(
                  (
                    line.approvalEnd,
                    line.approval?.tool,
                    line.approval?.summary,
                  ),
                  (ApprovalEnd.allowed, 'Run', 'printf probe > notes.txt'),
                );
              },
            );
          });
        });
      },
    );

    group(
      'Given a Grok agent hc reports blocked at turn 1 on its recorded dialog asking to run two lines, `printf one > one.txt` then `printf two >> one.txt` (screens/two_lines.json), in its words "Write one then append two",',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          blockedOn(
            world,
            agent,
            screen: 'screens/two_lines.json',
            words: 'Write one then append two',
            turn: 1,
          );
        });

        group('when its card shows, you allow it, and Grok moves on,', () {
          late ApprovalRequest card;
          late ChatItem line;

          setUpAll(() async {
            await until(
              () => world.pendingIds(agent.id).isNotEmpty,
              what: 'its card',
            );
            card = world.agents.agents[agent.id]!.pendingApprovals.single;
            await world.approvals.answer(card.id, allow: true);
            world.terminals.status(agent.id, 'working', turn: 2);
            line = await world.lineOnce(agent.chatId, card.id);
          });

          test('then its card asked both lines, each on its own.', () {
            expect(
              (card.tool, card.summary),
              ('Run', 'printf one > one.txt\nprintf two >> one.txt'),
            );
          });

          test(
            'then its line keeps both on one line, as an Allow?\'s line does.',
            () {
              expect(
                line.approval?.summary,
                'printf one > one.txt printf two >> one.txt',
              );
            },
          );
        });
      },
    );

    group(
      'Given a Grok agent hc reports blocked at turn 1 on its recorded dialog asking to run `printf probe > notes.txt` (screens/command.json), and hc refuses the server\'s first label of what it asks, telling nothing more,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          final refused = Completer<void>();
          final normal = world.core.onCall;
          world.core.onCall = (method, params) {
            if (method == 'terminal.label' &&
                (params['labels'] as Map).containsKey('ruddr.asked.1')) {
              world.core.onCall = normal;
              refused.complete();
              throw FakeHcError('internal', 'a label refused');
            }
            return normal(method, params);
          };
          blockedOn(
            world,
            agent,
            screen: 'screens/command.json',
            words: 'Write probe text to notes.txt',
            turn: 1,
          );
          await untilDone(refused.future, 'hc to refuse the label');
        });

        test(
          'when its dialog stays open, '
          'then its card shows within 3 s, asking to Run printf probe > notes.txt.',
          () async {
            await until(
              () => world.pendingIds(agent.id).isNotEmpty,
              within: const Duration(seconds: 3),
              what: 'its card',
            );

            final card = world.agents.agents[agent.id]!.pendingApprovals.single;
            expect(
              (card.tool, card.summary),
              ('Run', 'printf probe > notes.txt'),
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent hc reports blocked on its recorded dialog asking to change fruit.txt (screens/edit.json, 2.0.15), in words naming another file, "Allow Edit to /work/other.md?", at turn 3,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          blockedOn(
            world,
            agent,
            screen: 'screens/edit.json',
            words: 'Allow Edit to /work/other.md?',
            turn: 3,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:3'),
            what: 'its card',
          );
        });

        test(
          'when its card shows, '
          'then it asks for Edit on fruit.txt, as its screen shows it, never on the file its words name.',
          () {
            final card = world.agents.agents[agent.id]!.pendingApprovals.single;

            expect(
              (card.kind, card.tool, card.summary),
              (
                ApprovalKind.dialog,
                'Edit',
                '/tmp/claude-1000/s429/work/fruit.txt',
              ),
            );
          },
        );

        test(
          'when you allow its card, '
          'then 3 is pressed in its terminal, its one-time Yes, once.',
          () async {
            await world.approvals.answer('dialog:${agent.id}:3', allow: true);

            expect(world.terminals.pressed, ['${agent.id} 3']);
          },
        );

        test(
          'when you reject its card with no words, '
          'then 4 is pressed in its terminal, its reject, once.',
          () async {
            await world.approvals.answer('dialog:${agent.id}:3', allow: false);

            expect(world.terminals.pressed, ['${agent.id} 4']);
          },
        );
      },
    );

    group(
      'Given a Grok agent hc reports blocked on its dialog asking to change a file, in its words "Allow Edit to /work/notes.md?", at turn 2, its screen showing no dialog,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Allow Edit to /work/notes.md?',
            turn: 2,
          );
        });

        test(
          'when its card shows, '
          'then it asks for Edit on /work/notes.md, as its words name it.',
          () async {
            await until(
              () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
              what: 'its card',
            );
            final card = world.agents.agents[agent.id]!.pendingApprovals.single;

            expect(
              (card.kind, card.tool, card.summary),
              (ApprovalKind.dialog, 'Edit', '/work/notes.md'),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
