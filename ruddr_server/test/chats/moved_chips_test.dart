import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/picks.dart';
import 'support/relaunch_fixtures.dart';

/// What you picked in words that wait as their chat moves to another agent
/// reaches that one in its own form, not the form of the agent that had the
/// chat as you wrote them (S757; shortcuts.md, What the agent gets).
void main() {
  withServerpod(
    'What you picked, once its chat moved to another agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// Claude in a chat on session [session], hc saying [state], and Codex
      /// picked to take it over on terra · high.
      Future<(PauseWorld, AgentView)> claudeWithCodexPicked(
        String session, {
        required String state,
        bool decisions = false,
      }) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
          decisions: decisions,
        );
        final claude = await claudeIn(world, session: session, state: state);
        await world.agents.pickAgent(
          claude.chatId,
          NextAgent(
            agentKind: AgentKind.codex,
            runsOn: RunsOn(model: 'terra', effort: 'high'),
          ),
        );
        return (world, claude);
      }

      /// What Codex is typed first once [claude]'s chat moved to it, on
      /// session [session] (mechanics only).
      Future<String> codexFirst(
        PauseWorld world,
        AgentView claude,
        String session,
      ) async {
        final codex = await movedAgentIn(
          world,
          claude.chatId,
          left: claude,
          session: session,
          path: await newTranscript(session),
        );
        await until(
          () => world.typedInto(codex.id).isNotEmpty,
          what: 'Codex\'s first words',
        );
        return world.typedInto(codex.id).first;
      }

      group(
        'Given Claude at work, Codex picked to take its chat over, and your message "Use test on docs/my notes.md" held while it works, the skill and the file picked,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            const words = 'Use test on docs/my notes.md';
            (world, claude) = await claudeWithCodexPicked(
              's757-held',
              state: 'working',
            );
            await world.agents.sendToChat(
              claude.chatId,
              words,
              chips: [
                skillPicked(words, 'test'),
                filePicked(words, 'docs/my notes.md'),
              ],
            );
          });

          test(
            'when the server restarts, its turn ends, and the chat moves, '
            'then Codex is given them in its own form.',
            () async {
              final transcript = transcriptOf(world, claude);
              await world.close();
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                roles: await teamRoles(),
                models: await listing(handoverModels),
              );
              await until(
                () => after.list.rowOf(claude.chatId) != null,
                what: 'its chat read back',
              );
              await appendLines(transcript, [
                claudeTurnEnd('end-s757-restart', DateTime.now().toUtc()),
              ]);
              await after.status(claude.id, 'idle');
              final given = await codexFirst(
                after,
                claude,
                's757-restart-codex',
              );

              expect(given, endsWith('\n\nUse \$test on docs/my notes.md'));
            },
          );

          test(
            'when its turn ends and the chat moves, '
            'then Codex is given them in its own form.',
            () async {
              await appendLines(transcriptOf(world, claude), [
                claudeTurnEnd('end-s757-held', DateTime.now().toUtc()),
              ]);
              await world.status(claude.id, 'idle');
              final given = await codexFirst(world, claude, 's757-held-codex');

              expect(given, endsWith('\n\nUse \$test on docs/my notes.md'));
            },
          );
        },
      );

      group(
        'Given Claude at work, your message "Use test on docs/my notes.md" held as it asks for a permission only hc knows of, the skill and the file picked, and Codex picked since to take its chat over,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            const words = 'Use test on docs/my notes.md';
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await claudeIn(
              world,
              session: 's757-refused',
              state: 'working',
            );
            world.terminals.refuseSend = 'blocked';
            await world.agents.sendToChat(
              claude.chatId,
              words,
              chips: [
                skillPicked(words, 'test'),
                filePicked(words, 'docs/my notes.md'),
              ],
            );
            world.terminals.refuseSend = null;
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
          });

          test(
            'when you send "And its tests.", its turn ends, and the chat moves, '
            'then Codex is given the first in its own form.',
            () async {
              await world.agents.sendToChat(claude.chatId, 'And its tests.');
              await appendLines(transcriptOf(world, claude), [
                claudeTurnEnd('end-s757-refused', DateTime.now().toUtc()),
              ]);
              await world.status(claude.id, 'idle');
              final given = await codexFirst(
                world,
                claude,
                's757-refused-codex',
              );

              expect(given, endsWith('\n\nUse \$test on docs/my notes.md'));
            },
          );
        },
      );

      group(
        'Given a new Claude chat still starting, its first message "Use test on docs/my notes.md" with the skill and the file picked, and Codex picked to take it over,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUp(() async {
            const words = 'Use test on docs/my notes.md';
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            claude = await world.launch(
              task: words,
              chips: [
                skillPicked(words, 'test'),
                filePicked(words, 'docs/my notes.md'),
              ],
            );
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
          });

          test(
            'when you send "Go on.", it comes to rest, and the chat moves, '
            'then Codex is given the first in its own form.',
            () async {
              await world.agents.sendToChat(claude.chatId, 'Go on.');
              await world.labelSession(
                claude.id,
                sessionId: 's757-first',
                path: await newTranscript('s757-first'),
              );
              await world.status(claude.id, 'idle');
              final given = await codexFirst(world, claude, 's757-first-codex');

              expect(given, endsWith('\n\nUse \$test on docs/my notes.md'));
            },
          );
        },
      );

      group(
        'Given Claude at rest, its question "Which way?" open, and Codex picked to take its chat over,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late int question;

          setUp(() async {
            (world, claude) = await claudeWithCodexPicked(
              's757-note',
              state: 'idle',
              decisions: true,
            );
            await world.decisions!.open(
              tokenOf(world.core, claude.chatId),
              topic: 'way',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left\n## B. Right',
            );
            final rows = await Decision.db.find(
              builder.build(),
              where: (t) => t.chatId.equals(claude.chatId),
            );
            question = rows.single.id!;
          });

          test(
            'when you note "Use test on docs/my notes.md" on it, the skill and the file picked, and the chat moves, '
            'then Codex is given them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              await world.decisions!.note(
                question,
                version: 1,
                pin: 'q',
                text: words,
                chips: [
                  skillPicked(words, 'test'),
                  filePicked(words, 'docs/my notes.md'),
                ],
              );
              final given = await codexFirst(world, claude, 's757-note-codex');

              expect(
                given,
                endsWith(
                  '\n\n<ruddr-watch>\n'
                  'way/p1 note n1 on the question · “Use \$test on docs/my notes.md”\n'
                  '</ruddr-watch>',
                ),
              );
            },
          );
        },
      );
    },
  );
}
