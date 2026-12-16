import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart';

/// A coordinator's compaction with a focus, on every agent of
/// other-agents.md's table (S483 A): each types its bare `/compact`, and the
/// whole focus, of any lines and length, goes after it as the server's note
/// once it compacted. Typed into the command, a long focus reached Claude as
/// a folded paste, "[Pasted text]", a message rather than its `/compact`.
void main() {
  withServerpod('A compaction\'s focus', (builder, _) {
    /// A focus of three lines, 2,000 characters in all.
    final focus = [
      'Keep S483 in hand.',
      'Its map: ${'x' * 1961}',
      'Then L404.',
    ].join('\n');

    /// The server's note of [focus], as it types it once its agent
    /// compacted.
    final note =
        '<ruddr-watch>\n'
        'compacted as asked, to carry on from this focus:\n'
        '$focus\n'
        '</ruddr-watch>';

    /// Compacts [agent] in [world] with [focus], as its coordinator's
    /// `ruddr agent compact` asks, has it work on its `/compact` and rest,
    /// and returns what the server typed into it once its note went in.
    Future<List<String>> compactedWithFocus(
      CompactionWorld world,
      AgentView agent,
      String focus,
    ) async {
      await world.compactor.compactMember(agent.chatId, focus: focus);
      await until(
        () => world.typedInto(agent.id).isNotEmpty,
        what: 'its /compact to go in',
      );
      await world.status(agent.id, 'working');
      await world.status(agent.id, 'idle');
      await until(
        () => world.typedInto(agent.id).length == 2,
        what: 'the note of its focus to go in',
      );
      return world.typedInto(agent.id);
    }

    group('Given an idle Claude chat,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await CompactionWorld.start(builder);
        agent = await world.launch(kind: AgentKind.claude);
        await world.status(agent.id, 'idle');
      });

      group(
        'when its coordinator compacts it with a focus of three lines and 2,000 characters, and it works on its /compact and rests,',
        () {
          late List<String> typed;

          setUpAll(() async {
            typed = await compactedWithFocus(world, agent, focus);
          });

          test(
            'then a bare /compact goes in, then the whole focus, its lines kept, as the note after it.',
            () {
              expect(typed, ['/compact', note]);
            },
          );
        },
      );
    });

    group('Given an idle Codex chat,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await CompactionWorld.start(builder);
        agent = await world.launch(kind: AgentKind.codex);
        await world.status(agent.id, 'idle');
      });

      group(
        'when its coordinator compacts it with a focus of three lines and 2,000 characters, and it works on its /compact and rests,',
        () {
          late List<String> typed;

          setUpAll(() async {
            typed = await compactedWithFocus(world, agent, focus);
          });

          test(
            'then a bare /compact goes in, then the whole focus, its lines kept, as the note after it.',
            () {
              expect(typed, ['/compact', note]);
            },
          );
        },
      );
    });

    group('Given an idle Grok chat,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await CompactionWorld.start(builder);
        agent = await world.launch(kind: AgentKind.grok);
        await world.status(agent.id, 'idle');
      });

      group(
        'when its coordinator compacts it with a focus of three lines and 2,000 characters, and it works on its /compact and rests,',
        () {
          late List<String> typed;

          setUpAll(() async {
            typed = await compactedWithFocus(world, agent, focus);
          });

          test(
            'then a bare /compact goes in, then the whole focus, its lines kept, as the note after it.',
            () {
              expect(typed, ['/compact', note]);
            },
          );
        },
      );
    });

    group('Given an idle Antigravity chat,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await CompactionWorld.start(builder);
        agent = await world.launch(kind: AgentKind.antigravity);
        await world.status(agent.id, 'idle');
      });

      group(
        'when its coordinator compacts it with a focus of three lines and 2,000 characters, and it works on its /compact and rests,',
        () {
          late List<String> typed;

          setUpAll(() async {
            typed = await compactedWithFocus(world, agent, focus);
          });

          test(
            'then a bare /compact goes in, then the whole focus, its lines kept, as the note after it.',
            () {
              expect(typed, ['/compact', note]);
            },
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
