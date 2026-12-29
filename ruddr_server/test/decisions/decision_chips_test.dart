import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/picks.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// What you pick in a decision's box, its note's, its answer's or an
/// edit's, reaches its agent in that agent's own form, as a message's in
/// its chat does (S757; shortcuts.md, What the agent gets), and the
/// decision keeps your words with it, as you picked it.
void main() {
  withServerpod(
    'What you pick in a decision\'s box',
    (builder, endpoints) {
      group(
        'Given a Claude, a Codex and an Antigravity chat in app, each with its question "Which layout?" open,',
        () {
          late DecisionWorld world;
          late Teammate claude;
          late Teammate codex;
          late Teammate antigravity;

          setUp(() async {
            world = await _served(builder);
            final app = await gitRepository(name: 'app');
            claude = await idleChatOf(
              world.chats,
              AgentKind.claude,
              cwd: app,
            );
            codex = await idleChatOf(world.chats, AgentKind.codex, cwd: app);
            antigravity = await idleChatOf(
              world.chats,
              AgentKind.antigravity,
              cwd: app,
            );
            await _asks(world, claude, 'claude-layout');
            await _asks(world, codex, 'codex-layout');
            await _asks(world, antigravity, 'antigravity-layout');
          });

          test(
            'when you note "Use test on docs/my notes.md" on each, the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final chat in [claude, codex, antigravity]) {
                await endpoints.decisions.note(
                  asOwner(builder),
                  await _questionOf(world, chat),
                  1,
                  'q',
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              final given = [
                await world.nextWatch(claude),
                await world.nextWatch(codex),
                await world.nextWatch(antigravity),
              ];

              expect(given, [
                'claude-layout/p1 note n1 on the question · “Use /test on @"docs/my notes.md"”',
                'codex-layout/p1 note n1 on the question · “Use \$test on docs/my notes.md”',
                'antigravity-layout/p1 note n1 on the question · “Use /test on docs/my notes.md”',
              ]);
            },
          );

          test(
            'when you answer each A with "Use test on docs/my notes.md", the skill and the file picked, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final chat in [claude, codex, antigravity]) {
                await endpoints.decisions.answer(
                  asOwner(builder),
                  await _questionOf(world, chat),
                  1,
                  ['A'],
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
              }
              final given = [
                await world.nextWatch(claude),
                await world.nextWatch(codex),
                await world.nextWatch(antigravity),
              ];

              expect(given, [
                'claude-layout/p1 answer n1: A · “Use /test on @"docs/my notes.md"” · '
                    'ruddr decision settle claude-layout/p1 A',
                'codex-layout/p1 answer n1: A · “Use \$test on docs/my notes.md” · '
                    'ruddr decision settle codex-layout/p1 A',
                'antigravity-layout/p1 answer n1: A · “Use /test on docs/my notes.md” · '
                    'ruddr decision settle antigravity-layout/p1 A',
              ]);
            },
          );

          test(
            'when you note " Use test. " on Claude\'s, the skill picked, '
            'then its thread keeps your words, trimmed, with the skill where it stands in them.',
            () async {
              const words = ' Use test. ';
              final question = await _questionOf(world, claude);
              await endpoints.decisions.note(
                asOwner(builder),
                question,
                1,
                'q',
                words,
                chips: [skillPicked(words, 'test')],
              );
              final kept = (await world.decisions.entriesOf(question)).single;

              expect(
                [kept.text, _picksOf(kept)],
                ['Use test.', '4-8 skill test'],
              );
            },
          );

          test(
            'when you note "compact it" on Claude\'s, the command compact picked, '
            'then it\'s refused, a note taking no command.',
            () async {
              const words = 'compact it';
              final question = await _questionOf(world, claude);
              final refused = await failureOf(
                () => endpoints.decisions.note(
                  asOwner(builder),
                  question,
                  1,
                  'q',
                  words,
                  chips: [commandPicked(words, 'compact')],
                ),
              );

              expect(
                (refused as AgentException?)?.message,
                'a note takes no command: its words reach the agent inside it',
              );
            },
          );

          test(
            'when you answer A with "compact it" on Claude\'s, the command compact picked, '
            'then it\'s refused, an answer taking no command, and stays open.',
            () async {
              const words = 'compact it';
              final question = await _questionOf(world, claude);
              final refused = await failureOf(
                () => endpoints.decisions.answer(
                  asOwner(builder),
                  question,
                  1,
                  ['A'],
                  words,
                  chips: [commandPicked(words, 'compact')],
                ),
              );
              final kept = await world.decisions.entriesOf(question);

              expect(
                [(refused as AgentException?)?.message, kept],
                [
                  'a note takes no command: its words reach the agent inside it',
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when an app that names no picks notes "Use \$test" on Claude\'s, '
            'then Claude gets your words as they are.',
            () async {
              await endpoints.decisions.note(
                asOwner(builder),
                await _questionOf(world, claude),
                1,
                'q',
                r'Use $test',
              );
              final given = await world.nextWatch(claude);

              expect(
                given,
                'claude-layout/p1 note n1 on the question · “Use \$test”',
              );
            },
          );
        },
      );

      group(
        'Given a Claude, a Codex and an Antigravity chat in app, each with a page whose notes go together, and your note "Compact?" waiting on its question,',
        () {
          late DecisionWorld world;
          late Teammate claude;
          late Teammate codex;
          late Teammate antigravity;

          setUp(() async {
            world = await _served(builder);
            final app = await gitRepository(name: 'app');
            claude = await idleChatOf(
              world.chats,
              AgentKind.claude,
              cwd: app,
            );
            codex = await idleChatOf(world.chats, AgentKind.codex, cwd: app);
            antigravity = await idleChatOf(
              world.chats,
              AgentKind.antigravity,
              cwd: app,
            );
            await _drawsAndAsks(world, app, claude, 'claude-layout');
            await _drawsAndAsks(world, app, codex, 'codex-layout');
            await _drawsAndAsks(world, app, antigravity, 'antigravity-layout');
            for (final chat in [claude, codex, antigravity]) {
              await world.decisions.note(
                await _questionOf(world, chat),
                version: 1,
                pin: 'q',
                text: 'Compact?',
              );
            }
          });

          test(
            'when you edit Claude\'s to "compact it", the command compact picked, '
            'then it\'s refused, an edit taking no command, and your note stands as it was.',
            () async {
              const words = 'compact it';
              final question = await _questionOf(world, claude);
              final refused = await failureOf(
                () => endpoints.decisions.edit(
                  asOwner(builder),
                  question,
                  'n1',
                  words,
                  chips: [commandPicked(words, 'compact')],
                ),
              );
              final kept = (await world.decisions.entriesOf(question)).single;

              expect(
                [(refused as AgentException?)?.message, kept.text],
                [
                  'a note takes no command: its words reach the agent inside it',
                  'Compact?',
                ],
              );
            },
          );

          test(
            'when you edit each to "Use test on docs/my notes.md", the skill and the file picked, and send the notes, '
            'then each agent gets them in its own form.',
            () async {
              const words = 'Use test on docs/my notes.md';
              for (final chat in [claude, codex, antigravity]) {
                await endpoints.decisions.edit(
                  asOwner(builder),
                  await _questionOf(world, chat),
                  'n1',
                  words,
                  chips: [
                    skillPicked(words, 'test'),
                    filePicked(words, 'docs/my notes.md'),
                  ],
                );
                await world.pages.sendNotes(await _pageOf(world, chat));
              }
              final given = [
                await world.nextWatch(claude),
                await world.nextWatch(codex),
                await world.nextWatch(antigravity),
              ];

              expect(given, [
                'claude-layout/p1 note n1 on the question · “Use /test on @"docs/my notes.md"”',
                'codex-layout/p1 note n1 on the question · “Use \$test on docs/my notes.md”',
                'antigravity-layout/p1 note n1 on the question · “Use /test on docs/my notes.md”',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A world whose decisions serve the app's calls, typing your notes in
/// (mechanics only).
Future<DecisionWorld> _served(TestSessionBuilder builder) async {
  final world = await DecisionWorld.start(builder, typesNotes: true);
  RuddrServices.decisions = world.decisions;
  addTearDown(() => RuddrServices.decisions = null);
  return world;
}

/// [chat]'s agent asks "Which layout?" on [topic], its options A and B,
/// pinned to [pageAt] of the topic's page when given.
Future<void> _asks(
  DecisionWorld world,
  Teammate chat,
  String topic, {
  String? pageAt,
}) => world.decisions.open(
  chat.token,
  topic: topic,
  kind: DecisionKind.one,
  waits: true,
  markdown: '# Which layout?\n## A. Compact\n## B. Wide',
  pageAt: pageAt,
);

/// [chat]'s agent opens a page on [topic] in repository [app], its notes
/// sent together, and asks "Which layout?" on it.
Future<void> _drawsAndAsks(
  DecisionWorld world,
  String app,
  Teammate chat,
  String topic,
) async {
  await writeIn(
    app,
    'design/$topic.html',
    '<section id="d" data-states="card"><p>Drawn</p></section>',
  );
  await world.pages.open(
    chat.token,
    file: '$app/design/$topic.html',
    topic: topic,
  );
  await world.pages.setNotes(await _pageOf(world, chat), PageNotes.together);
  await _asks(world, chat, topic, pageAt: '#d-card');
}

/// The id of [chat]'s one question.
Future<int> _questionOf(DecisionWorld world, Teammate chat) async =>
    (await world.rowsOf(
      chat,
    )).singleWhere((row) => row.chatId == chat.chatId).id!;

/// The id of [chat]'s one page.
Future<int> _pageOf(DecisionWorld world, Teammate chat) async =>
    (await world.pageRowsOf(
      chat,
    )).singleWhere((page) => page.chatId == chat.chatId).id!;

/// [entry]'s picks, as `start-end kind value` each, in order; none for
/// none.
String _picksOf(DecisionEntry entry) => [
  for (final chip in entry.chips ?? const <MessageChip>[])
    '${chip.start}-${chip.end} ${chip.kind.name} ${chip.value}',
].join(', ');
