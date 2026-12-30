@Tags(['hc'])
library;

import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_archives.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../agents/launch_scratch_core_test.dart' show scratchAgents;
import '../chats/support/chat_world.dart' show scratchGit;
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// A project put away and brought back (S837) over a scratch core of the
/// test's own, with Claude's CLI played from its recorded launch:
/// `dart test -P hc`.
void main() {
  final claude = Player(Kit.named('claude'));

  withServerpod(
    'A project put away, on a scratch core',
    (builder, _) {
      group('Given project atlas with Claude at rest in it,', () {
        late AgentService agents;
        late ProjectArchives archives;
        late AgentView launched;
        late int projectId;

        /// Whether hc runs a live terminal of the chat's.
        bool runs() => agents.gateway.terminals.values.any(
          (terminal) =>
              terminal.live &&
              terminal.labels['ruddr.chat'] == '${launched.chatId}',
        );

        setUp(() async {
          final projects = ProjectService(
            withSession: <T>(action) => action(builder.build()),
            environment: scratchGit,
          );
          await projects.start();
          addTearDown(projects.close);
          final (core, started) = await scratchAgents(
            builder,
            (core) => claude.onPath(core, 'claude', 'terminal/launch.jsonl'),
            projects: projects,
          );
          agents = started;
          final team = TeamService(
            agents: agents,
            worktrees: Worktrees(environment: scratchGit),
          );
          final transcripts = TranscriptService(
            gateway: agents.gateway,
            withSession: agents.withSession,
            chatOf: agents.chat,
            addressOf: agents.addressOf,
          );
          addTearDown(transcripts.close);
          final list = ChatList(agents: agents, transcripts: transcripts)
            ..start();
          addTearDown(list.close);
          archives = ProjectArchives(
            projects: projects,
            agents: agents,
            pauses: Pauses(
              agents: agents,
              list: list,
              team: team,
              compactor: Compactor(
                agents: agents,
                transcripts: transcripts,
                list: list,
                log: CompactionLog(withSession: agents.withSession),
              ),
            ),
          );
          final folder = await Directory('${core.home}/atlas').create();
          launched = await agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
          );
          projectId = agents.chat(launched.chatId)!.projectId!;
          await hcHolds(
            agents.gateway,
            address: launched.id,
            shows: (terminal) => terminal.labels.containsKey('ruddr.session'),
          );
          await until(
            () => agents.agents[launched.id]?.status?.state == AgentState.idle,
            what: 'Claude at rest',
          );
          await until(
            () => agents.refusalOf(launched.chatId, const m.Archive()) == null,
            what: 'its chat no longer on its way',
          );
        });

        test('when you archive it, '
            'then hc runs no terminal of its chat.', () async {
          await archives.archive(projectId);
          await until(
            () => agents.agentOf(launched.chatId) == null,
            what: 'the chat paused',
          );

          expect(runs(), isFalse);
        });

        test('when you archive it and reopen it, '
            'then hc runs its chat again.', () async {
          await archives.archive(projectId);
          await until(
            () => agents.agentOf(launched.chatId) == null,
            what: 'the chat paused',
          );
          await archives.reopen(projectId);

          expect(runs(), isTrue);
        });
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
