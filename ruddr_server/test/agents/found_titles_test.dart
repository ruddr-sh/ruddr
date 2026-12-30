import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/codex/codex_thread_names.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/session_titles.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/found_look.dart';
import 'support/outside_homes.dart';

/// Bring in lists each session by its title, as its agent titles it, else
/// its first message (S197; other-agents.md, Ten parts): a Codex session by
/// the name its thread's newest line in Codex's index gives, as a Claude
/// session by its AI title. The index's lines are a probe's
/// (test/contract/kits/README.md); the rollouts are made up, in scratch
/// homes.
void main() {
  withServerpod('Bring in\'s titles', (sessionBuilder, _) {
    /// This file's own threads, named as the probe's were: one Codex named
    /// "Count fruit.txt lines", then you "Fruit line count", and one it
    /// named "Reply with blue".
    const fruit = '5100e000-0000-4a1a-8a1a-000000000001';
    const blue = '5100e000-0000-4a1a-8a1a-000000000002';

    /// A Claude session of this file's own.
    const nav = '5100e000-0000-4a1a-8a1a-000000000003';

    /// Bring in's list over [homes], and Codex's index there, which it
    /// reads.
    Future<({FoundAgents found, TitleIndex index})> foundIn(
      OutsideHomes homes,
    ) async {
      final titles = SessionTitles({
        AgentKind.codex: CodexThreadNames(homes.codex),
      });
      addTearDown(titles.close);
      final outside = OutsideSessions(
        homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        titles: titles,
      );
      final world = await ChatWorld.start(sessionBuilder, outside: outside);
      return (
        found: FoundAgents(agents: world.agents, outside: outside),
        index: titles.indexOf(AgentKind.codex)!,
      );
    }

    /// The title each session [found] lists has, by its session.
    Future<Map<String, String?>> titlesListed(FoundAgents found) async => {
      for (final repository in await found.look())
        for (final agent in repository.agents) agent.session: agent.title,
    };

    group(
      'Given two Codex sessions, the index naming one "Count fruit.txt lines" then "Fruit line count", and none the other,',
      () {
        late FoundAgents found;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          await homes.codexRollout(
            fruit,
            cwd: await homes.folder('fruit'),
            firstMessage:
                'Read fruit.txt and reply with how many lines it has.',
          );
          await homes.codexRollout(
            blue,
            cwd: await homes.folder('blue'),
            firstMessage: 'Reply with the word blue.',
          );
          await homes.codexIndex([
            codexIndexLine('Count fruit.txt lines', thread: fruit),
            codexIndexLine('Fruit line count', thread: fruit),
          ]);
          (:found, index: _) = await foundIn(homes);
        });

        group('when Bring in lists them,', () {
          late Map<String, String?> listed;

          setUpAll(() async {
            listed = await titlesListed(found);
          });

          test(
            'then the one named is listed by its newest name, "Fruit line count".',
            () {
              expect(listed[fruit], 'Fruit line count');
            },
          );

          test(
            'then the other is listed by its first message, with no closing full stop (L605).',
            () {
              expect(listed[blue], 'Reply with the word blue');
            },
          );
        });
      },
    );

    test(
      'Given Claude\'s session titled "Design pages" then "Review the nav" by its AI titles, '
      'when Bring in lists it, '
      'then it is listed by its last title, "Review the nav".',
      () async {
        final homes = await OutsideHomes.create();
        final transcript = await homes.claudeSession(
          nav,
          cwd: await homes.folder('nav'),
          firstMessage: 'Draw the design pages',
          aiTitle: 'Design pages',
        );
        await homes.claudeRetitle(transcript, nav, 'Review the nav');
        final (:found, index: _) = await foundIn(homes);

        final listed = await titlesListed(found);

        expect(listed[nav], 'Review the nav');
      },
    );

    group('Given a Codex session Bring in listed by its first message,', () {
      late OutsideHomes homes;
      late FoundAgents found;
      late TitleIndex index;

      setUp(() async {
        homes = await OutsideHomes.create();
        await homes.codexRollout(
          blue,
          cwd: await homes.folder('blue'),
          firstMessage: 'Reply with the word blue.',
        );
        (:found, :index) = await foundIn(homes);
        await found.look();
      });

      test(
        'when the index gains the line naming it "Reply with blue" and Bring in\'s list is read again, '
        'then it is listed as "Reply with blue".',
        () async {
          final named = index.titled.first;
          await homes.codexIndex([
            codexIndexLine('Reply with blue', thread: blue),
          ]);
          await named.timeout(hangAfter);
          await found.readFound();
          final listed = await titlesListed(found);

          expect(listed[blue], 'Reply with blue');
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
