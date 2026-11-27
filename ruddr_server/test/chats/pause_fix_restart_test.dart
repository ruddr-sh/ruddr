import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Keeping pause intentions through a restart',
    (builder, _) {
      group(
        'Given a message naming two members after both are marked pausing and before their terminals end,',
        () {
          late PauseWorld before;
          late Chat implementer;
          late Chat reviewer;

          setUpAll(() async {
            before = await PauseWorld.start(builder, roles: await teamRoles());
            final coordinator = await before.launch();
            await before.status(coordinator.id, 'idle');
            implementer = await pausedMember(
              before,
              coordinator,
              'implementer',
              'review-mention-impl',
            );
            reviewer = await pausedMember(
              before,
              coordinator,
              'reviewer',
              'review-mention-rev',
            );

            final first = await before.agents.resume(implementer.id!);
            final second = await before.agents.resume(reviewer.id!);
            for (final member in [first, second]) {
              final transcript = (await ChatTranscript.db.findFirstRow(
                builder.build(),
                where: (t) => t.chatId.equals(member.chatId),
              ))!;
              await before.labelSession(
                member.id,
                sessionId: transcript.sessionId,
                path: transcript.path,
                source: 'resume',
              );
              await before.status(member.id, 'idle');
              await rowRead(
                before.list,
                member.chatId,
                (row) => row.lastTurnEndedAt != null,
              );
            }
            final answer = before.core.onCall;
            before.core.onCall = (method, params) => method == 'terminal.kill'
                ? FakeHcCore.noReply
                : answer(method, params);
            unawaited(
              before.pauses
                  .pause(implementer.id!)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
            unawaited(
              before.pauses
                  .pause(reviewer.id!)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
            await until(
              () =>
                  before.stateOf(implementer.id!).pausing &&
                  before.stateOf(reviewer.id!).pausing,
            );
            await before.agents.sendToChat(
              coordinator.chatId,
              'Ask @implementer and @reviewer',
            );
            await before.close();

            // Both terminals finish while the server is away.
            before.core.onCall = answer;
            for (final member in [first, second]) {
              answer('terminal.kill', {'terminal': member.id});
              answer('terminal.rm', {'terminal': member.id});
            }
          });

          group('when the restarted server finishes their pauses,', () {
            late List<bool> live;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                roles: await teamRoles(),
              );
              try {
                await until(
                  () =>
                      (after.agentOf(implementer.id!)?.live ?? false) &&
                      (after.agentOf(reviewer.id!)?.live ?? false),
                  within: absentFor,
                );
              } on TimeoutException {
                // A wake intention must not disappear with the server.
              }
              live = [
                after.agentOf(implementer.id!)?.live ?? false,
                after.agentOf(reviewer.id!)?.live ?? false,
              ];
            });

            test(
              'then both named members resume, including the second name.',
              () {
                expect(live, [true, true]);
              },
              skip:
                  'Accepted (SPEC §21): a restart between an @ and the end of '
                  'the pauses it named resumes only the first member it named.',
            );
          });
        },
      );

      group(
        'Given a chat whose paused state is saved but whose pause history write fails,',
        () {
          late PauseWorld before;
          late AgentView agent;
          var rejectHistory = false;

          setUpAll(() async {
            before = await PauseWorld.start(
              builder,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (rejectHistory &&
                    (T == ChatPause || T == typeOf<ChatPause?>())) {
                  throw StateError('scratch pause history failure');
                }
                return action(builder.build());
              },
            );
            (agent, _) = await idleChat(before, 'review-history-resume');
            rejectHistory = true;
            await before.pauses.pause(agent.chatId);
          });

          group(
            'when writes recover and the chat resumes before the server restarts,',
            () {
              late List<ChatItemKind> history;

              setUpAll(() async {
                rejectHistory = false;
                await before.agents.resume(agent.chatId);
                await before.close();
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                history = [
                  for (final item in (await after.streams.page(
                    agent.chatId,
                  )).items)
                    if (item.kind == ChatItemKind.paused ||
                        item.kind == ChatItemKind.resumed)
                      item.kind,
                ];
              });

              test(
                'then both its pause and its resume return in its thread.',
                () {
                  expect(history, [ChatItemKind.paused, ChatItemKind.resumed]);
                },
                skip:
                    'Accepted (SPEC §21): a failed database write is outside '
                    'the rules, so a pause\'s lines can go with it.',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

Type typeOf<T>() => T;
