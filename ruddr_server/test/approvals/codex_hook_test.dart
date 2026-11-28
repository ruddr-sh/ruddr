import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/approvals/pending_approvals.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// Codex's own screen on a permission, as its hook gave up or asked
/// nothing.
const _codexScreen = '''
 Would you like to run the following command?
   ls -la
 › 1. Yes, proceed
   2. No, and tell Codex what to do differently
''';

/// Codex's Allow? through its PermissionRequest hook (S189): its hook asks
/// and holds it while Codex reports it works, until you answer; once the
/// hook gives up, Codex's own screen comes to you.
void main() {
  /// A Codex terminal at hc turn 2, whose hook asked [ask] for Bash on
  /// `touch notes.txt`, at the time its id names, hc saying [state] since
  /// [sinceMs].
  HcTerminal codexAsking({
    required String ask,
    required String state,
    required int sinceMs,
  }) => HcTerminal(
    address: 't7',
    state: 'live',
    labels: {
      'app': 'ruddr',
      'ruddr.agent': 'codex',
      'ruddr.chat': '1',
      '$askPrefix$ask': jsonEncode({'tool': 'Bash', 'what': 'touch notes.txt'}),
    },
    status: HcStatus(state),
    statusMs: sinceMs,
    turn: 2,
  );

  test(
    'Given a Codex terminal hc has reported working since its turn began, '
    'and its hook\'s ask for `touch notes.txt` a minute since, with no answer taken, '
    'when its approvals are read, '
    'then it has that ask\'s card: Codex works on as its hook holds it.',
    () {
      const askedMs = 1794038400000;
      final approvals = approvalsOf(
        codexAsking(
          ask: 'a${askedMs}000000',
          state: 'working',
          sinceMs: askedMs - 5000,
        ),
        now: DateTime.fromMillisecondsSinceEpoch(askedMs + 60000),
        dialogAfter: const Duration(seconds: 2),
      );

      expect(
        [
          for (final approval in approvals)
            (approval.kind, approval.tool, approval.summary),
        ],
        [(ApprovalKind.hook, 'Bash', 'touch notes.txt')],
      );
    },
  );

  test(
    'Given a Codex terminal hc has reported idle for a minute, '
    'and its hook\'s ask for `touch notes.txt` from before its turn ended, with no answer taken, '
    'when its approvals are read, '
    'then it has none: Codex moved past it.',
    () {
      const askedMs = 1794038400000;
      final approvals = approvalsOf(
        codexAsking(
          ask: 'a${askedMs}000000',
          state: 'idle',
          sinceMs: askedMs + 1000,
        ),
        now: DateTime.fromMillisecondsSinceEpoch(askedMs + 61000),
        dialogAfter: const Duration(seconds: 2),
      );

      expect(approvals, isEmpty);
    },
  );

  withServerpod(
    'Codex\'s Allow? through its hook',
    (sessionBuilder, _) {
      (ApprovalOutcome, bool?) told(ApprovalAnswer answer) =>
          (answer.outcome, answer.allow);

      group(
        'Given a Codex agent that works on, its hook asking to run `touch notes.txt`, '
        'and an agent a moment out of its asking state counting as moved past its ask,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUpAll(() async {
            world = await ApprovalWorld.start(
              sessionBuilder,
              movedPastAfter: Duration.zero,
            );
            agent = await world.launch(kind: AgentKind.codex);
            world.terminals.status(agent.id, 'working');
            id = await world.ask(agent.id, what: 'touch notes.txt');
            world.hookTakesReplies();
          });

          group('when you allow it and the hook takes the answer,', () {
            late ApprovalAnswer answer;

            setUpAll(() async {
              answer = await world.approvals.answer(id, allow: true);
            });

            test('then the answer is done, as Allow.', () {
              expect(told(answer), (ApprovalOutcome.done, true));
            });

            test('then its hook is told allow.', () {
              expect(world.repliesWritten, [
                (agent.id, 'ruddr.reply.$id', 'allow'),
              ]);
            });
          });
        },
      );

      group(
        'Given a Codex agent that works on, its hook asking to run `touch notes.txt`, '
        'and an agent a moment out of its asking state counting as moved past its ask,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUpAll(() async {
            world = await ApprovalWorld.start(
              sessionBuilder,
              movedPastAfter: Duration.zero,
            );
            agent = await world.launch(kind: AgentKind.codex);
            world.terminals.status(agent.id, 'working');
            id = await world.ask(agent.id, what: 'touch notes.txt');
            world.hookTakesReplies();
          });

          group(
            'when you deny it with your words "Use the fixture." and the hook takes the answer,',
            () {
              late ApprovalAnswer answer;

              setUpAll(() async {
                answer = await world.approvals.answer(
                  id,
                  allow: false,
                  reason: 'Use the fixture.',
                );
              });

              test('then the answer is done, as Deny.', () {
                expect(told(answer), (ApprovalOutcome.done, false));
              });

              test('then its hook is told deny, with your words.', () {
                expect(
                  [
                    ...world.repliesWritten,
                    ...world.labelsWritten('ruddr.why.'),
                  ],
                  [
                    (agent.id, 'ruddr.reply.$id', 'deny'),
                    (agent.id, 'ruddr.why.$id', 'Use the fixture.'),
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given a watched chat whose Codex agent works on, its hook asking to run `ls -la`,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch(kind: AgentKind.codex);
            world.terminals.status(agent.id, 'working');
            world.terminals.screens[agent.id] = _codexScreen;
            events = [];
            final watching = world.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
            id = await world.ask(agent.id);
          });

          group(
            'when its hook gives up at its wait\'s end, and Codex shows its own screen, blocked on that permission,',
            () {
              setUpAll(() async {
                world.hookGivesUp(agent.id, id);
                world.terminals.status(
                  agent.id,
                  'blocked',
                  kind: 'permission',
                  msg: 'approve exec: ls -la',
                  turn: 3,
                );
                await until(
                  () => events.any(
                    (event) => event.kind == ChatEventKind.needsAttention,
                  ),
                );
              });

              test('then the chat brings its screen\'s text to you.', () {
                expect(
                  [
                    for (final event in events)
                      if (event.kind == ChatEventKind.needsAttention)
                        event.screenText,
                  ],
                  [_codexScreen],
                );
              });

              test('then no card is pending for it.', () {
                expect(world.pendingIds(agent.id), isEmpty);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
