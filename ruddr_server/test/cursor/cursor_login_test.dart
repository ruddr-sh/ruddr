import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// The turn's end a launch that found Cursor logged out writes in its
/// chat's transcript at [at] (`hooks/cursor/launch.sh`).
String loggedOutEnd(DateTime at) {
  final time = at.toUtc().toIso8601String();
  return jsonEncode({
    'type': 'turnEnded',
    'id': 'login:$time',
    'at': time,
    'failure': 'login',
  });
}

/// A logged-out Cursor (S187; the coordinator's answer of 2026-11-27):
/// its launch ends its turn on the login, and hc's status is `error`, as
/// Claude's refused login tells both, so its chat opens the same check
/// the others do, "Log Cursor in", and goes on once Cursor's login file
/// changes and its agent is ready.
void main() {
  withServerpod('Cursor logged out', (builder, _) {
    group(
      'Given a Cursor agent whose launch found Cursor logged out at 17:00, Cursor\'s login file not there,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late String login;
        late int projectId;

        setUpAll(() async {
          final home = await Directory.systemTemp.createTemp('cursor-home.');
          addTearDown(() => home.delete(recursive: true));
          login = '${home.path}/.config/cursor/auth.json';
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 11, 20, 17)),
            checks: true,
            loginFiles: {AgentKind.cursor: login},
          );
          agent = await world.idleAgent('cursor-login', kind: AgentKind.cursor);
          await world.writes(agent.path, [
            loggedOutEnd(DateTime.utc(2026, 11, 20, 17)),
          ]);
          await world.status(agent.agentId, 'error');
          await until(() => world.interruptionOf(agent.chatId) != null);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        test(
          'when its project\'s checks are read, '
          'then its login\'s check waits for you, in its chat.',
          () {
            final check = world.decisions!.decisionIn(projectId, 'login/c1');
            expect(
              [check?.kind, check?.state, check?.chatId],
              [DecisionKind.check, DecisionState.waiting, agent.chatId],
            );
          },
        );

        test(
          'when its row is read, '
          'then it tells a login, with no next try.',
          () {
            expect(
              (
                world.interruptionOf(agent.chatId)?.cause,
                world.interruptionOf(agent.chatId)?.nextTryAt,
              ),
              (InterruptionCause.login, null),
            );
          },
        );

        group(
          'when you log in at 17:05, its file written, Cursor starts and is ready, and the clock comes to 17:05:30,',
          () {
            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5));
              await File(login).create(recursive: true);
              await File(login).writeAsString('{"accessToken": "a-token"}');
              await world.status(agent.agentId, 'working');
              await world.status(agent.agentId, 'idle');
              world.clock.moveTo(DateTime.utc(2026, 11, 20, 17, 5, 30));
              await until(() => world.typedInto(agent.agentId).isNotEmpty);
              await until(
                () =>
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state ==
                    DecisionState.settled,
              );
            });

            test(
              'then "Continue where you stopped." goes into its agent.',
              () {
                expect(world.typedInto(agent.agentId), [resumeNote]);
              },
            );

            test('then its check is settled.', () {
              expect(
                world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                DecisionState.settled,
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
