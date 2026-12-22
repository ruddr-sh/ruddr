import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../support/sessions.dart';

/// docs/features/decisions.md: its heading, a paragraph, a list of two
/// items and a last paragraph, eight lines.
const decisionsMarkdown = '''# Decisions

A decision opens from its chat's card.

- Needs you is what blocks.
- One side panel.

Calm is the point.
''';

/// docs/features/decisions.md's Depends on, as design page 73 v2's #doc-b
/// draws it, in short: its heading, a list two levels deep, its item "The
/// shell" holding two items, and a last paragraph, seven lines.
const dependsOnMarkdown = '''## Depends on

- **The shell**, `docs/features/shell.md`:
  - **The card opens the decision**: a decision opens from its chat's card.
  - **Needs you is what blocks**: waiting decisions sit there.

Calm is the point.
''';

/// A change of lines [from] to [to] of the version you edited, [lines] in
/// their place, as the app sends it.
MarkdownChange change(int from, int to, List<String> lines) =>
    MarkdownChange(from: from, to: to, lines: lines);

/// [changes] as the app reads them, to compare whole.
List<Map<String, dynamic>> asRead(List<MarkdownChange> changes) => [
  for (final change in changes) change.toJson(),
];

/// A Markdown page saves the blocks you edited where you read it, as its
/// next version (S408; docs.md, Read, Edit, Markdown; docs-edit/p1 A): the
/// file in its chat's folder written once, the lines you didn't change as
/// it stands, so what its agent wrote elsewhere since stays; a block whose
/// lines its agent changed since doesn't save, and the rest do (docs.md,
/// Build notes); its chat's agent told the file, the version and each
/// change's lines, old and new, typed in as a wake's line is (the
/// coordinator's answers on S408).
void main() {
  withServerpod('A Markdown page\'s save', (sessionBuilder, endpoints) {
    /// [repository]'s docs/features/decisions.md as it stands.
    Future<String> fileIn(String repository) =>
        File('$repository/docs/features/decisions.md').readAsString();

    group(
      'Given docs/features/decisions.md opened by its coordinator as its page on "decisions", at v1, its coordinator at rest,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.resting(coordinator, session: 's408-decisions');
        });

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", '
          'then it is saved as v2, the file holding your line 3 and every other line as it stood.',
          () async {
            final saved = await endpoints.pages.save(
              asOwner(sessionBuilder),
              pageId,
              1,
              [
                change(3, 3, ['A decision opens from its card.']),
              ],
            );

            expect(
              (saved.version, await fileIn(repository)),
              (
                2,
                decisionsMarkdown.replaceFirst(
                  'A decision opens from its chat\'s card.',
                  'A decision opens from its card.',
                ),
              ),
            );
          },
        );

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", '
          'then its coordinator is told, in a <ruddr-watch> message, the file, v2 and line 3, old and new.',
          () async {
            await endpoints.pages.save(
              asOwner(sessionBuilder),
              pageId,
              1,
              [
                change(3, 3, ['A decision opens from its card.']),
              ],
            );

            expect(
              await world.nextWatch(coordinator),
              'decisions page v2 · the owner saved docs/features/decisions.md '
              'where they read it:\n'
              '  line 3 of v1, now line 3:\n'
              '  - A decision opens from its chat\'s card.\n'
              '  + A decision opens from its card.',
            );
          },
        );

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", and its coordinator is told, '
          'then its line is kept as told, so it goes once.',
          () async {
            await endpoints.pages.save(asOwner(sessionBuilder), pageId, 1, [
              change(3, 3, ['A decision opens from its card.']),
            ]);
            await world.nextWatch(coordinator);

            expect(
              [
                for (final row in await SaveLine.db.find(
                  sessionBuilder.build(),
                  where: (t) => t.chatId.equals(coordinator.chatId),
                ))
                  row.toldAt != null,
              ],
              [true],
            );
          },
        );

        test(
          'when you save two hunks of v1, line 3 as "A decision opens from its card." and "A page too." added after line 6, '
          'then the file holds both.',
          () async {
            await endpoints.pages.save(
              asOwner(sessionBuilder),
              pageId,
              1,
              [
                change(3, 3, ['A decision opens from its card.']),
                change(7, 6, ['- A page too.']),
              ],
            );

            expect(
              await fileIn(repository),
              '# Decisions\n'
              '\n'
              'A decision opens from its card.\n'
              '\n'
              '- Needs you is what blocks.\n'
              '- One side panel.\n'
              '- A page too.\n'
              '\n'
              'Calm is the point.\n',
            );
          },
        );

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", '
          'then v2\'s entry is marked yours, with line 3, the line it took the place of, and where it stands.',
          () async {
            await endpoints.pages.save(
              asOwner(sessionBuilder),
              pageId,
              1,
              [
                change(3, 3, ['A decision opens from its card.']),
              ],
            );
            final entry = (await world.pages.get(pageId).first).thread!
                .lastWhere((entry) => entry.kind == PageEntryKind.version);

            expect(
              [entry.version, entry.yours, asRead(entry.changes!)],
              [
                2,
                true,
                asRead([
                  MarkdownChange(
                    from: 3,
                    to: 3,
                    lines: ['A decision opens from its card.'],
                    was: ['A decision opens from its chat\'s card.'],
                    at: 3,
                  ),
                ]),
              ],
            );
          },
        );
      },
    );

    group(
      'Given docs/features/decisions.md opened by its coordinator as its page on "decisions", at v1, its coordinator at work on "Check the pages.",',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;
        late String transcript;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          transcript = await world.resting(
            coordinator,
            session: 's408-working',
          );
          await world.working(coordinator, transcript, 'Check the pages.');
        });

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", '
          'then its chat is owed no line while its agent works, the line kept for its rest.',
          () async {
            await endpoints.pages.save(asOwner(sessionBuilder), pageId, 1, [
              change(3, 3, ['A decision opens from its card.']),
            ]);

            expect(
              [
                world.saves.owes(coordinator.chatId),
                (await SaveLine.db.find(
                  sessionBuilder.build(),
                  where: (t) => t.chatId.equals(coordinator.chatId),
                )).length,
              ],
              [false, 1],
            );
          },
        );

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", and its coordinator\'s turn then ends, '
          'then it is told, in a <ruddr-watch> message, the file, v2 and line 3, old and new.',
          () async {
            await endpoints.pages.save(asOwner(sessionBuilder), pageId, 1, [
              change(3, 3, ['A decision opens from its card.']),
            ]);
            await world.turnEnds(coordinator, transcript);

            expect(
              await world.nextWatch(coordinator),
              'decisions page v2 · the owner saved docs/features/decisions.md '
              'where they read it:\n'
              '  line 3 of v1, now line 3:\n'
              '  - A decision opens from its chat\'s card.\n'
              '  + A decision opens from its card.',
            );
          },
        );

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", its coordinator\'s turn then ends, its transcript read before hc says it\'s idle, and the line starts its next turn before the wait for its rest looks, '
          'then it is told, in a <ruddr-watch> message, the file, v2 and line 3, old and new (S561).',
          () async {
            await endpoints.pages.save(asOwner(sessionBuilder), pageId, 1, [
              change(3, 3, ['A decision opens from its card.']),
            ]);
            final rested = world.restsFrom(coordinator);
            await world.transcriptEnds(coordinator, transcript);
            await world.chats.report(coordinator.agent.id, 'idle');
            await world.noteStartsTurn(coordinator);
            await rested();

            expect(
              await world.nextWatch(coordinator),
              'decisions page v2 · the owner saved docs/features/decisions.md '
              'where they read it:\n'
              '  line 3 of v1, now line 3:\n'
              '  - A decision opens from its chat\'s card.\n'
              '  + A decision opens from its card.',
            );
          },
        );
      },
    );

    group(
      'Given docs/features/decisions.md opened by its coordinator as its page on "decisions", at v1, its coordinator at rest, and nothing typed into it by the decisions,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.resting(coordinator, session: 's408-given');
        });

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", and its one line owed is kept as given, '
          'then its chat is owed nothing more.',
          () async {
            await endpoints.pages.save(asOwner(sessionBuilder), pageId, 1, [
              change(3, 3, ['A decision opens from its card.']),
            ]);
            final owed = world.saves.owedTo(coordinator.chatId);
            await world.saves.given([for (final line in owed) line.id]);

            expect(
              [owed.length, world.saves.owedTo(coordinator.chatId)],
              [1, isEmpty],
            );
          },
        );
      },
    );

    group(
      'Given docs/features/decisions.md opened as its page on "decisions", at v1, the page its v1 keeps drawn as before its blocks named their lines,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          final row = (await world.pageRowsOf(coordinator)).single;
          pageId = row.id!;
          final drawn = File(
            '${world.directory}/${row.folder}/v1/files/'
            'docs/features/decisions.md.html',
          );
          await drawn.writeAsString(
            (await drawn.readAsString()).replaceAll(
              RegExp(r' data-lines="[0-9]+-[0-9]+"'),
              '',
            ),
          );
        });

        test(
          'when the app opens v1\'s drawn page, '
          'then its heading names line 1, and its list\'s items lines 5 and 6.',
          () async {
            final drawn = utf8.decode(
              (await world.pages.file(
                pageId,
                1,
                'docs/features/decisions.md.html',
              )).buffer.asUint8List(),
            );

            expect(
              [
                for (final match in RegExp(
                  r'<(h1|li) data-lines="([0-9]+-[0-9]+)"',
                ).allMatches(drawn))
                  '${match[1]} ${match[2]}',
              ],
              ['h1 1-1', 'li 5-5', 'li 6-6'],
            );
          },
        );
      },
    );

    group(
      'Given docs/features/decisions.md opened as its page on "decisions", at v1, its agent having since rewritten line 8 as "Calm is the whole point.",',
      () {
        late DecisionWorld world;
        late String repository;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown.replaceFirst(
              'Calm is the point.',
              'Calm is the whole point.',
            ),
          );
        });

        test(
          'when you save v1\'s line 3 as "A decision opens from its card.", '
          'then the file holds your line 3 and its agent\'s line 8.',
          () async {
            await endpoints.pages.save(
              asOwner(sessionBuilder),
              pageId,
              1,
              [
                change(3, 3, ['A decision opens from its card.']),
              ],
            );

            expect(
              await fileIn(repository),
              decisionsMarkdown
                  .replaceFirst(
                    'A decision opens from its chat\'s card.',
                    'A decision opens from its card.',
                  )
                  .replaceFirst(
                    'Calm is the point.',
                    'Calm is the whole point.',
                  ),
            );
          },
        );
      },
    );

    group(
      'Given docs/features/decisions.md opened as its page on "decisions", at v1, its agent having since rewritten line 3 as "A decision opens from its row.",',
      () {
        late DecisionWorld world;
        late String repository;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown.replaceFirst(
              'A decision opens from its chat\'s card.',
              'A decision opens from its row.',
            ),
          );
        });

        group(
          'when you save v1\'s line 3 as "A decision opens from its card." and its line 6 as "- Two side panels.",',
          () {
            late MarkdownSaved saved;

            setUpAll(() async {
              saved = await endpoints.pages.save(
                asOwner(sessionBuilder),
                pageId,
                1,
                [
                  change(3, 3, ['A decision opens from its card.']),
                  change(6, 6, ['- Two side panels.']),
                ],
              );
            });

            test(
              'then the reply names line 3 as not saved, with the line it would have taken the place of.',
              () {
                expect(
                  asRead(saved.refused),
                  asRead([
                    MarkdownChange(
                      from: 3,
                      to: 3,
                      lines: ['A decision opens from its card.'],
                      was: ['A decision opens from its chat\'s card.'],
                    ),
                  ]),
                );
              },
            );

            test('then the reply saved line 6 as v2.', () {
              expect(
                [
                  saved.version,
                  [for (final change in saved.saved) (change.from, change.at)],
                ],
                [
                  2,
                  [(6, 6)],
                ],
              );
            });

            test(
              'then the file keeps its agent\'s line 3 and holds your line 6.',
              () async {
                expect(
                  await fileIn(repository),
                  decisionsMarkdown
                      .replaceFirst(
                        'A decision opens from its chat\'s card.',
                        'A decision opens from its row.',
                      )
                      .replaceFirst('- One side panel.', '- Two side panels.'),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given docs/features/decisions.md opened by its coordinator as its page on "decisions", at v1, with decisions/p1 "Where does Try it open?" on its "#rules", and v1\'s line 3 saved by you as v2 since,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            decisionsMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          await world.decisions.open(
            coordinator.token,
            topic: 'decisions',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
            pageOn: '#rules',
          );
          await endpoints.pages.save(
            asOwner(sessionBuilder),
            (await world.pageRowsOf(coordinator)).single.id!,
            1,
            [
              change(3, 3, ['A decision opens from its card.']),
            ],
          );
        });

        test(
          'when its coordinator publishes it, '
          'then it prints v3, which opened p1, as its own last version didn\'t.',
          () async {
            final line = await world.pages.publish(
              coordinator.token,
              topic: 'decisions',
            );

            expect(line, 'decisions · v3 · opened p1');
          },
        );
      },
    );

    group(
      'Given docs/features/decisions.md, its Depends on a list two levels deep, opened as its page on "decisions", at v1, its agent having since rewritten line 7 as "Calm is the whole point.",',
      () {
        late DecisionWorld world;
        late String repository;
        late int pageId;
        final agents = dependsOnMarkdown.replaceFirst(
          'Calm is the point.',
          'Calm is the whole point.',
        );

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'docs/features/decisions.md',
            dependsOnMarkdown,
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/docs/features/decisions.md',
            topic: 'decisions',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await writeIn(repository, 'docs/features/decisions.md', agents);
        });

        test(
          'when you save its nested item "The card opens the decision", at the lines v1\'s drawn page names for it, as ending "or from its row in Needs you.", '
          'then the file holds your line 4, the other lines of its item "The shell" as written, and its agent\'s line 7.',
          () async {
            final drawn = utf8.decode(
              (await world.pages.file(
                pageId,
                1,
                'docs/features/decisions.md.html',
              )).buffer.asUint8List(),
            );
            final [
              from,
              to,
            ] = RegExp(
                  r'<li data-lines="([0-9]+)-([0-9]+)"><strong>The card opens',
                )
                .firstMatch(drawn)!
                .groups([1, 2])
                .map((line) => int.parse(line!))
                .toList();
            await endpoints.pages.save(asOwner(sessionBuilder), pageId, 1, [
              change(from, to, [
                '  - **The card opens the decision**: a decision opens from '
                    'its chat\'s card, or from its row in Needs you.',
              ]),
            ]);

            expect(
              await fileIn(repository),
              '## Depends on\n'
              '\n'
              '- **The shell**, `docs/features/shell.md`:\n'
              '  - **The card opens the decision**: a decision opens from '
              'its chat\'s card, or from its row in Needs you.\n'
              '  - **Needs you is what blocks**: waiting decisions sit there.\n'
              '\n'
              'Calm is the whole point.\n',
            );
          },
        );

        test(
          'when you save its item "The shell"\'s lines 3-5 and its nested item\'s line 4 together, '
          'then the save is refused as invalid, and the file stands as its agent left it.',
          () async {
            final refusal = await endpoints.pages
                .save(asOwner(sessionBuilder), pageId, 1, [
                  change(3, 5, ['- **The shell**:']),
                  change(4, 4, ['  - **The card opens it**.']),
                ])
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (
                (refusal as AgentException?)?.kind,
                await fileIn(repository),
              ),
              (AgentErrorKind.invalid, agents),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
