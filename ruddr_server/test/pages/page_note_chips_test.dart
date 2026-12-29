import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/fleet_shows.dart';
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A page's note, its thread's writes and an edit of either take the
/// skills and files you picked in them (S230; shortcuts.md, Whose lists),
/// kept as you picked them: the agent holding the page gets each in its own
/// form as it's given the note, as a message's in its chat is, a file as
/// its path, whichever agent held the page when you wrote it; and no
/// command, since their words reach the agent inside the note.
void main() {
  withServerpod(
    'A page\'s note with what you picked',
    (sessionBuilder, _) {
      group(
        'Given the page on "design" held by a Claude coordinator, its notes at once,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.atOnce);
          });

          group(
            'when you note "Use review on design/notes.md" on #rules, the skill review and the file design/notes.md picked,',
            () {
              late PageEntry entry;
              late List<String> typed;

              setUp(() async {
                const text = 'Use review on design/notes.md';
                entry = await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: text,
                  chips: [
                    MessageChip(
                      kind: MessageChipKind.skill,
                      start: 4,
                      end: 10,
                      value: 'review',
                    ),
                    MessageChip(
                      kind: MessageChipKind.file,
                      start: 14,
                      end: text.length,
                      value: 'design/notes.md',
                    ),
                  ],
                );
                await until(
                  () => world.typedInto(coordinator.agent.id).isNotEmpty,
                  what: 'the note given to its agent',
                );
                typed = world.typedInto(coordinator.agent.id);
              });

              test(
                'then the note keeps your words, with what you picked in them.',
                () {
                  expect(
                    (entry.text, _picksOf(entry)),
                    (
                      'Use review on design/notes.md',
                      '4-10 skill review, 14-29 file design/notes.md',
                    ),
                  );
                },
              );

              test('then its agent is given them so.', () {
                expect(
                  typed.single,
                  contains('“Use /review on @design/notes.md”'),
                );
              });
            },
          );

          group(
            'when you write "See notes.md" in its note n1, the file design/notes.md picked,',
            () {
              late PageEntry entry;
              late List<String> typed;

              setUp(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: 'Too hard?',
                );
                const text = 'See notes.md';
                entry = await world.pages.write(
                  pageId,
                  'n1',
                  text,
                  chips: [
                    MessageChip(
                      kind: MessageChipKind.file,
                      start: 4,
                      end: text.length,
                      value: 'design/notes.md',
                    ),
                  ],
                );
                await until(
                  () => world
                      .typedInto(coordinator.agent.id)
                      .any((text) => text.contains('page note n2')),
                  what: 'the write given to its agent',
                );
                typed = world.typedInto(coordinator.agent.id);
              });

              test(
                'then the write keeps your words, with the file picked.',
                () {
                  expect(
                    (entry.text, _picksOf(entry)),
                    ('See notes.md', '4-12 file design/notes.md'),
                  );
                },
              );

              test('then its agent is given the file in Claude\'s form.', () {
                expect(
                  typed.where((text) => text.contains('page note n2')).single,
                  contains('“See @design/notes.md”'),
                );
              });
            },
          );

          // The space a chip keeps beside it stays at a note's end, as the
          // box sent it, so the agent reads the file's path apart from the
          // quote that closes the note (A343's answer on its round 2).
          group(
            'when you note "See notes.md " on #rules, the file design/notes.md picked, the box\'s space after it,',
            () {
              late PageEntry entry;
              late List<String> typed;

              setUp(() async {
                const text = 'See notes.md ';
                entry = await world.pages.note(
                  pageId,
                  version: 1,
                  path: '#rules',
                  element: 'Rules',
                  text: text,
                  chips: [
                    MessageChip(
                      kind: MessageChipKind.file,
                      start: 4,
                      end: 12,
                      value: 'design/notes.md',
                    ),
                  ],
                );
                await until(
                  () => world.typedInto(coordinator.agent.id).isNotEmpty,
                  what: 'the note given to its agent',
                );
                typed = world.typedInto(coordinator.agent.id);
              });

              test(
                'then the note keeps your words, the space after the file too.',
                () {
                  expect(
                    (entry.text, _picksOf(entry)),
                    ('See notes.md ', '4-12 file design/notes.md'),
                  );
                },
              );

              test(
                'then its agent is given the file in Claude\'s form, its space after it.',
                () {
                  expect(
                    typed.single,
                    contains('“See @design/notes.md ”'),
                  );
                },
              );
            },
          );

          group(
            'when you note "compact it" on #rules, the command compact picked,',
            () {
              late Object? refused;

              setUp(() async {
                try {
                  await world.pages.note(
                    pageId,
                    version: 1,
                    path: '#rules',
                    element: 'Rules',
                    text: 'compact it',
                    chips: [
                      MessageChip(
                        kind: MessageChipKind.command,
                        start: 0,
                        end: 7,
                        value: 'compact',
                      ),
                    ],
                  );
                  refused = null;
                } on AgentException catch (error) {
                  refused = error;
                }
              });

              test('then it\'s refused, a note taking no command.', () {
                expect(
                  refused,
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        'a note takes no command: its words reach the agent inside it',
                      ),
                );
              });
            },
          );
        },
      );

      group(
        'Given the page on "design" held by a Claude coordinator, its notes together, and your note "Read docs/notes.md" on #rules waiting, the file docs/notes.md picked,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            const text = 'Read docs/notes.md';
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: text,
              chips: [
                MessageChip(
                  kind: MessageChipKind.file,
                  start: 5,
                  end: text.length,
                  value: 'docs/notes.md',
                ),
              ],
            );
          });

          test(
            'when a Codex chat takes the page and you send its notes, '
            'then Codex is given the file as its path.',
            () async {
              final codex = await world.chats.launch(
                kind: AgentKind.codex,
                cwd: repository,
              );
              await statusShown(
                world.chats.agents,
                world.chats.terminals,
                codex.id,
                'idle',
              );
              final taker = (
                agent: codex,
                chatId: codex.chatId,
                token: tokenOf(world.chats.core, codex.chatId),
              );
              await world.pages.open(
                taker.token,
                file: '$repository/design/index.html',
                topic: 'design',
              );
              await world.pages.sendNotes(pageId);
              final given = await world.nextWatch(taker);

              expect(given, contains('“Read docs/notes.md”'));
            },
          );

          test(
            'when you edit it to "Read it twice", nothing picked, and send its notes, '
            'then Claude is given your new words alone.',
            () async {
              await world.pages.edit(pageId, 'n1', 'Read it twice');
              await world.pages.sendNotes(pageId);
              final given = await world.nextWatch(coordinator);

              expect(given, contains('“Read it twice”'));
            },
          );
        },
      );

      group(
        'Given the page on "design" held by a Claude coordinator, its notes together, and your note "Read the notes" on #rules waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Read the notes',
            );
          });

          group(
            'when you edit it to "Read docs/notes.md", the file docs/notes.md picked, and send its notes,',
            () {
              late PageEntry edit;
              late String given;

              setUp(() async {
                const text = 'Read docs/notes.md';
                edit = await world.pages.edit(
                  pageId,
                  'n1',
                  text,
                  chips: [
                    MessageChip(
                      kind: MessageChipKind.file,
                      start: 5,
                      end: text.length,
                      value: 'docs/notes.md',
                    ),
                  ],
                );
                await world.pages.sendNotes(pageId);
                given = await world.nextWatch(coordinator);
              });

              test('then the edit keeps your words, with the file picked.', () {
                expect(
                  (edit.text, _picksOf(edit)),
                  ('Read docs/notes.md', '5-18 file docs/notes.md'),
                );
              });

              test('then Claude is given the file in its form.', () {
                expect(given, contains('“Read @docs/notes.md”'));
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [entry]'s picks, as `start-end kind value` each, in order; none for
/// none.
String _picksOf(PageEntry entry) => [
  for (final chip in entry.chips ?? const <MessageChip>[])
    '${chip.start}-${chip.end} ${chip.kind.name} ${chip.value}',
].join(', ');
