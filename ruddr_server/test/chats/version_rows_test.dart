import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import 'support/installed_programs.dart';
import 'support/pause_world.dart';

/// What a row tells of its agent's version (S147; agents.md, Onto a new
/// Claude Code or Codex): what its transcript's newest line names once its
/// terminal wrote one, else what was installed as its terminal started,
/// labelled on it, else its transcript's; and the newer one installed that
/// it moves to.
void main() {
  withServerpod('A row\'s version', (builder, _) {
    /// Gives [agent], launched in [world], its transcript [lines] in the
    /// file of [session], idle, and waits for its row to read its turn's
    /// end at [endedAt].
    Future<void> transcriptOf(
      PauseWorld world,
      AgentView agent, {
      required String session,
      required List<String> lines,
      required DateTime endedAt,
    }) async {
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, sessionId: session, path: path);
      await world.status(agent.id, 'idle');
      await until(
        () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == endedAt,
        what: 'chat ${agent.chatId}\'s row to read its turn\'s end',
      );
    }

    group('Given Claude Code 2.1.300 installed,', () {
      late PauseWorld world;

      setUpAll(() async {
        final versions = AgentVersions(
          run: InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          ).run,
        );
        addTearDown(versions.close);
        await versions.read();
        world = await PauseWorld.start(builder, versions: versions);
      });

      group(
        'when Claude is launched, and its transcript names no version,',
        () {
          late AgentView agent;
          late String? label;
          late ChatListRow row;

          setUpAll(() async {
            agent = await world.launch();
            final at = DateTime.now().toUtc();
            await transcriptOf(
              world,
              agent,
              session: 's147-label',
              lines: [
                claudeReply('reply', 'Ready.', at, tokens: 40000),
                claudeTurnEnd('end', at),
              ],
              endedAt: at,
            );
            label = world
                .agents
                .gateway
                .terminals[agent.id]!
                .labels[LaunchRecipe.cliLabel];
            row = world.list.rowOf(agent.chatId)!;
          });

          test('then its terminal is labelled with 2.1.300.', () {
            expect(label, '2.1.300');
          });

          test(
            'then its row tells it runs 2.1.300, with nothing to move to.',
            () {
              expect((row.agentVersion, row.newVersion), ('2.1.300', null));
            },
          );
        },
      );
    });

    group(
      'Given Claude launched with Claude Code 2.1.300 installed, its transcript naming no version,',
      () {
        late PauseWorld world;
        late InstalledPrograms programs;
        late AgentVersions versions;
        late AgentView agent;

        setUpAll(() async {
          programs = InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          );
          versions = AgentVersions(run: programs.run);
          addTearDown(versions.close);
          await versions.read();
          world = await PauseWorld.start(builder, versions: versions);
          agent = await world.launch();
          final at = DateTime.now().toUtc();
          await transcriptOf(
            world,
            agent,
            session: 's147-found',
            lines: [
              claudeReply('reply', 'Ready.', at, tokens: 40000),
              claudeTurnEnd('end', at),
            ],
            endedAt: at,
          );
        });

        group('when Claude Code 2.1.330 is found installed,', () {
          late ChatListRow row;

          setUpAll(() async {
            programs.claude = '2.1.330 (Claude Code)';
            await versions.read();
            row = world.list.rowOf(agent.chatId)!;
          });

          test(
            'then its row tells it runs 2.1.300, and 2.1.330 to move to.',
            () {
              expect(
                (row.agentVersion, row.newVersion),
                ('2.1.300', '2.1.330'),
              );
            },
          );
        });
      },
    );

    test(
      'Given Claude launched with Claude Code 2.1.300 installed, '
      'when its transcript\'s line written since its terminal started names 2.1.330, '
      'then its row tells it runs 2.1.330, with nothing to move to.',
      () async {
        final versions = AgentVersions(
          run: InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          ).run,
        );
        addTearDown(versions.close);
        await versions.read();
        final world = await PauseWorld.start(builder, versions: versions);
        final agent = await world.launch();
        final at = DateTime.now().toUtc();

        await transcriptOf(
          world,
          agent,
          session: 's147-own',
          lines: [
            claudeReply('reply', 'Ready.', at, tokens: 40000),
            claudeTurnEndOn('end', at, '2.1.330'),
          ],
          endedAt: at,
        );

        final row = world.list.rowOf(agent.chatId)!;

        expect((row.agentVersion, row.newVersion), ('2.1.330', null));
      },
    );

    test(
      'Given Claude launched with Claude Code 2.1.300 installed, '
      'when its transcript\'s newest line, from an hour before its terminal started, names 2.1.290, '
      'then its row tells it runs 2.1.300.',
      () async {
        final versions = AgentVersions(
          run: InstalledPrograms(
            claude: '2.1.300 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          ).run,
        );
        addTearDown(versions.close);
        await versions.read();
        final world = await PauseWorld.start(builder, versions: versions);
        final agent = await world.launch();
        final before = DateTime.now().toUtc().subtract(
          const Duration(hours: 1),
        );

        await transcriptOf(
          world,
          agent,
          session: 's147-before',
          lines: [
            claudeReply('reply', 'Ready.', before, tokens: 40000),
            claudeTurnEndOn('end', before, '2.1.290'),
          ],
          endedAt: before,
        );

        expect(world.list.rowOf(agent.chatId)!.agentVersion, '2.1.300');
      },
    );

    test(
      'Given Claude launched with no version known, '
      'when its transcript\'s newest line, from an hour before its terminal started, names 2.1.290, '
      'then its row tells it runs 2.1.290.',
      () async {
        final versions = AgentVersions(
          run: InstalledPrograms(claude: null, codex: null).run,
        );
        addTearDown(versions.close);
        await versions.read();
        final world = await PauseWorld.start(builder, versions: versions);
        final agent = await world.launch();
        final before = DateTime.now().toUtc().subtract(
          const Duration(hours: 1),
        );

        await transcriptOf(
          world,
          agent,
          session: 's147-unlabelled',
          lines: [
            claudeReply('reply', 'Ready.', before, tokens: 40000),
            claudeTurnEndOn('end', before, '2.1.290'),
          ],
          endedAt: before,
        );

        expect(world.list.rowOf(agent.chatId)!.agentVersion, '2.1.290');
      },
    );

    group(
      'Given Claude launched with no version known, its transcript followed, its newest line, from an hour before its terminal started, naming 2.1.290,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          final versions = AgentVersions(
            run: InstalledPrograms(claude: null, codex: null).run,
          );
          addTearDown(versions.close);
          await versions.read();
          world = await PauseWorld.start(builder, versions: versions);
          agent = await world.launch();
          final before = DateTime.now().toUtc().subtract(
            const Duration(hours: 1),
          );
          path = '${(await scratchFolder()).path}/s147-followed.jsonl';
          await writeLines(path, [
            claudeReply('reply', 'Ready.', before, tokens: 40000),
            claudeTurnEndOn('end', before, '2.1.290'),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 's147-followed',
            path: path,
          );
          await world.status(agent.id, 'idle');
          await until(
            () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == before,
          );
        });

        test(
          'when its next turn\'s lines, written now, name 2.1.330, '
          'then its row tells it runs 2.1.330 as it reads that turn\'s end.',
          () async {
            final now = DateTime.now().toUtc();

            await appendLines(path, [
              claudePrompt('next-ask', 'Go on.', now),
              claudeReply('next-reply', 'Done.', now, tokens: 41000),
              claudeTurnEndOn('next-end', now, '2.1.330'),
            ]);
            await until(
              () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == now,
            );

            expect(world.list.rowOf(agent.chatId)!.agentVersion, '2.1.330');
          },
        );
      },
    );

    test(
      'Given Codex launched with Codex 0.169.0 installed, '
      'when its rollout\'s session began on 0.160.0 an hour before its terminal started, '
      'then its row tells it runs 0.169.0.',
      () async {
        final versions = AgentVersions(
          run: InstalledPrograms(
            claude: '2.1.330 (Claude Code)',
            codex: 'codex-cli 0.169.0',
          ).run,
        );
        addTearDown(versions.close);
        await versions.read();
        final world = await PauseWorld.start(builder, versions: versions);
        final agent = await world.launch(kind: AgentKind.codex);
        final before = DateTime.now().toUtc().subtract(
          const Duration(hours: 1),
        );

        await transcriptOf(
          world,
          agent,
          session: 's147-codex',
          lines: [
            codexSessionMeta('s147-codex', before, '0.160.0'),
            codexPrompt('prompt', 'Ready?', before),
            codexReply('reply', 'Ready.', before),
            codexTurnEnd(before),
          ],
          endedAt: before,
        );

        expect(world.list.rowOf(agent.chatId)!.agentVersion, '0.169.0');
      },
    );

    test(
      'Given Codex launched with no version known, '
      'when its rollout\'s session began on 0.160.0 an hour before its terminal started, '
      'then its row tells it runs 0.160.0.',
      () async {
        final versions = AgentVersions(
          run: InstalledPrograms(claude: null, codex: null).run,
        );
        addTearDown(versions.close);
        await versions.read();
        final world = await PauseWorld.start(builder, versions: versions);
        final agent = await world.launch(kind: AgentKind.codex);
        final before = DateTime.now().toUtc().subtract(
          const Duration(hours: 1),
        );

        await transcriptOf(
          world,
          agent,
          session: 's147-codex-unlabelled',
          lines: [
            codexSessionMeta('s147-codex-unlabelled', before, '0.160.0'),
            codexPrompt('prompt', 'Ready?', before),
            codexReply('reply', 'Ready.', before),
            codexTurnEnd(before),
          ],
          endedAt: before,
        );

        expect(world.list.rowOf(agent.chatId)!.agentVersion, '0.160.0');
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
