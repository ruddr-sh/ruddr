import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/installed_programs.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart';

/// On Update all now, a coordinator moves onto a newer Claude Code once its
/// members did (S147; agents.md, Onto a new Claude Code or Codex; §8.6,
/// members first): its move waits while a member's is open.
void main() {
  withServerpod(
    'Members first onto a newer Claude Code',
    (builder, _) {
      /// The index in hc's calls of its first kill of [agentId], or -1.
      int killIndex(PauseWorld world, String agentId) =>
          world.core.calls.indexWhere(
            (call) =>
                call.$1 == 'terminal.kill' && call.$2['terminal'] == agentId,
          );

      group(
        'Given a coordinator and its member "reviewer", both on Claude Code 2.1.300, the coordinator resting, the member working, and 2.1.330 found since,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            final programs = InstalledPrograms(
              claude: '2.1.300 (Claude Code)',
              codex: 'codex-cli 0.169.0',
            );
            world = await PauseWorld.start(
              builder,
              relaunching: true,
              roles: await teamRoles(),
              versions: await versionsOf(programs),
            );
            coordinator = await claudeIn(
              world,
              session: 's147-lead',
              replyModel: 'claude-opus-5-5',
              state: 'idle',
            );
            final named = await world.team.start(
              tokenOf(world.core, coordinator.chatId),
              role: 'implementer',
              task: 'Fix the parser',
              name: 'reviewer',
            );
            final chat = world.agents.chats.values.singleWhere(
              (chat) =>
                  chat.coordinatorChatId == coordinator.chatId &&
                  chat.memberName == named,
            );
            await until(() => world.agents.agentOf(chat.id!) != null);
            member = world.agents.agentOf(chat.id!)!;
            final path = '${(await scratchFolder()).path}/s147-member.jsonl';
            final at = DateTime.now().toUtc().subtract(
              const Duration(seconds: 5),
            );
            await writeLines(path, [
              claudeReply('reply-member', 'Fixed.', at, tokens: 30000),
              claudeTurnEnd('end-member', at),
            ]);
            await world.labelSession(
              member.id,
              sessionId: 's147-member',
              path: path,
            );
            await world.status(member.id, 'idle');
            await until(() => world.agents.waitingCount(chat.id!) == 0);
            // Its task in, its line taken, it works on it (S207).
            await world.status(member.id, 'working');
            await appendLines(path, [
              claudePrompt(
                'task-member',
                'Fix the parser',
                DateTime.now().toUtc(),
              ),
            ]);
            await until(
              () =>
                  world.agents
                      .recordOf(chat.id!)
                      ?.liveAsks
                      .every((it) => it.takenAt != null) ??
                  false,
              what: 'its task\'s line taken',
            );
            programs.claude = '2.1.330 (Claude Code)';
            await world.versions!.read();
          });

          group(
            'when the coordinator\'s turn ends, you Update all now, the member\'s turn ends after it, and it comes back on 2.1.330,',
            () {
              late int memberBack;

              setUpAll(() async {
                await turnEnds(
                  world,
                  coordinator,
                  replyModel: 'claude-opus-5-5',
                );
                await world.versionMoves!.updateAll();
                await turnEnds(world, member, replyModel: 'claude-opus-5-5');
                await world.readyResumed(member);
                memberBack = world.core.calls.lastIndexWhere(
                  (call) =>
                      call.$1 == 'terminal.run' &&
                      (call.$2['labels'] as Map)['ruddr.chat'] ==
                          '${member.chatId}',
                );
                await until(
                  () => stopped(world, coordinator.id),
                  what: 'the coordinator\'s move',
                );
              });

              test(
                'then the coordinator\'s old terminal was stopped once its member came back from its own move.',
                () {
                  expect(
                    killIndex(world, coordinator.id),
                    greaterThan(memberBack),
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
