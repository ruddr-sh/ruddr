import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/standing.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show commitChanges, numberedLines;
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/kept_list.dart';
import 'support/rail_numbers_world.dart' show ask, noteOn, openPage;

/// A project's kept list as Pages reads it (S1007): each page comes with when
/// its latest version did and the threads that count, never those resolved,
/// however many its team wrote; no review, which no list of pages shows; and
/// the questions that wait, each settled one read as it's opened. Its counts
/// are those of an app that's sent each page whole. The pages, the questions
/// and their words are made up.
void main() {
  withServerpod(
    'A project\'s pages as Pages reads them',
    (sessionBuilder, endpoints) {
      /// What `projects.watchArtifacts` tells of [chat]'s project from
      /// [world], naming cards with [cards], watched until the test or group
      /// ends, its snapshot waited for.
      Future<List<ArtifactsEvent>> watching(
        DecisionWorld world,
        Teammate chat, {
        required bool cards,
      }) async {
        RuddrServices.chatList = world.chats.list;
        addTearDown(() => RuddrServices.chatList = null);
        final told = <ArtifactsEvent>[];
        final watch = endpoints.projects
            .watchArtifacts(
              asOwner(sessionBuilder),
              world.projectOf(chat),
              cards: cards ? true : null,
            )
            .listen(told.add);
        addTearDown(watch.cancel);
        await until(() => told.isNotEmpty, what: 'the kept list\'s snapshot');
        return told;
      }

      /// The kinds of [entries], each with the note it's in, or its own id.
      List<String> kindsOf(Iterable<PageEntry> entries) => [
        for (final entry in entries)
          '${entry.kind.name} ${entry.note ?? entry.id}',
      ];

      /// Page [pageId] whole, counted as the app counts it.
      Future<PageStanding> wholeCounts(
        DecisionWorld world,
        int pageId, [
        List<int> questions = const [],
      ]) async => pageCounts((await world.pages.standing(pageId))!.whole!, [
        for (final id in questions) (await world.decisions.standing(id))!,
      ]);

      group(
        'Given page design with 600 notes of its agent\'s, each resolved, then its v2, '
        'and three open since: n601 "Fewer?", which its agent answered, n602 "Wider?", which it was given, and n604 "Later?", waiting to be sent, '
        'and a review of its chat\'s work,',
        () {
          late DecisionWorld world;
          late Teammate chat;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'atlas');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-30T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            chat = await world.coordinatorInRepository(repository);
            final design = await openPage(world, chat, repository, 'design');
            await File(
              '${world.pageFolderOf(chat, 'design')}/thread.jsonl',
            ).writeAsString(
              [
                for (var n = 1; n <= 600; n++) ...[
                  {'kind': 'agentNote', 'id': 'n$n', 'text': 'Line $n drifts.'},
                  {'kind': 'resolve', 'note': 'n$n', 'version': 1, 'upTo': n},
                ],
              ].map((line) {
                final entry = {'at': '2026-12-30T09:00:00.000Z', ...line};
                return '${jsonEncode(entry)}\n';
              }).join(),
            );
            await world.restart();
            await writeIn(repository, 'design/index.html', '<p>v2</p>');
            await world.pages.publish(chat.token, topic: 'design');
            await noteOn(world, design, 'Fewer?');
            await noteOn(world, design, 'Wider?');
            await world.pages.sendNotes(design);
            await world.nextWatch(chat);
            await world.pages.reply(chat.token, 'design/n601', 'Fewer now.');
            await noteOn(world, design, 'Later?');
            await world.reviews.openFor(chat.token, null);
          });

          group('when its project\'s Pages opens, and an old app\'s does,', () {
            late List<ArtifactsEvent> pages;
            late List<ArtifactsEvent> old;

            setUpAll(() async {
              pages = await watching(world, chat, cards: true);
              old = await watching(world, chat, cards: false);
            });

            test(
              'then Pages holds design with its v2 and the three open, none of the resolved.',
              () {
                expect(kindsOf(KeptList.of(pages).page('design')!.thread), [
                  'version null',
                  'note n601',
                  'note n602',
                  'reply n601',
                  'note n604',
                ]);
              },
            );

            test(
              'then design counts a note to send, a thread on you and two on its agent, as in the old app\'s.',
              () {
                const counts = PageStanding(
                  toSend: 1,
                  threads: 1,
                  threadsOnAgent: 2,
                );
                expect(
                  [
                    for (final told in [pages, old])
                      KeptList.of(told).countsOf('design'),
                  ],
                  [counts, counts],
                );
              },
            );

            test('then Pages holds no review.', () {
              expect(
                [for (final page in pages.first.pages!) page.page.topic],
                ['design'],
              );
            });

            test(
              'then the old app\'s holds the review, and design\'s thread whole.',
              () {
                expect(
                  {
                    for (final page in old.first.pages!)
                      page.page.kind: page.thread.length,
                  },
                  {
                    PageKind.file: greaterThan(1200),
                    PageKind.review: anything,
                  },
                );
              },
            );
          });

          test(
            'when its project\'s Pages opens twice, '
            'then the second is sent what the first was.',
            () async {
              final first = await watching(world, chat, cards: true);
              final second = await watching(world, chat, cards: true);

              expect(jsonEncode(second.first), jsonEncode(first.first));
            },
          );
        },
      );

      group(
        'Given page design with your note "Fewer?", page plan with its question plan/p1, waiting on you, and their server started again,',
        () {
          late DecisionWorld world;
          late Teammate chat;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'atlas');
            chat = await world.coordinatorInRepository(repository);
            final design = await openPage(world, chat, repository, 'design');
            await noteOn(world, design, 'Fewer?');
            await openPage(world, chat, repository, 'plan');
            await ask(world, chat, 'plan', onPage: true);
            await world.restart();
          });

          test(
            'when its project\'s Pages opens, then opens again (S1008), '
            'then both openings are told the same: design with its note, and plan with its question.',
            () async {
              final first = await watching(world, chat, cards: true);
              final second = await watching(world, chat, cards: true);

              final held = KeptList.of(first);
              expect(
                [
                  jsonEncode(second.first),
                  held.countsOf('design'),
                  held.countsOf('plan'),
                ],
                [
                  jsonEncode(first.first),
                  const PageStanding(toSend: 1, threadsOnAgent: 1),
                  const PageStanding(questions: 1),
                ],
              );
            },
          );
        },
      );

      group(
        'Given pages design and plan, a note you deleted on design kept with a time that can\'t be read,',
        () {
          late DecisionWorld world;
          late Teammate chat;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'atlas');
            chat = await world.coordinatorInRepository(repository);
            await openPage(world, chat, repository, 'design');
            await openPage(world, chat, repository, 'plan');
            await File(
              '${world.pageFolderOf(chat, 'design')}/thread.jsonl',
            ).writeAsString(
              '{"kind":"note","at":"yesterday","id":"n1","text":"Fewer?"}\n'
              '{"kind":"delete","at":"2026-12-30T09:00:00.000Z","note":"n1","deletes":"n1"}\n',
              mode: FileMode.append,
            );
            await world.restart();
          });

          group('when its project\'s Pages opens, and an old app\'s does,', () {
            late KeptList pages;
            late KeptList old;

            setUpAll(() async {
              pages = KeptList.of(await watching(world, chat, cards: true));
              old = KeptList.of(await watching(world, chat, cards: false));
            });

            test('then Pages holds both, as neither\'s card shows it.', () {
              expect(
                [
                  pages.page('design')?.page.topic,
                  pages.page('plan')?.page.topic,
                ],
                ['design', 'plan'],
              );
            });

            test('then the old app\'s holds plan, without design alone.', () {
              expect(
                [old.page('design')?.page.topic, old.page('plan')?.page.topic],
                [null, 'plan'],
              );
            });
          });
        },
      );

      group(
        'Given page design whose note n1 "Fewer?" its agent answered and whose note n2 "Wider?" it resolved, and its project\'s Pages open,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late int design;
          late List<ArtifactsEvent> told;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            final repository = await gitRepository(name: 'atlas');
            chat = await world.coordinatorInRepository(repository);
            design = await openPage(world, chat, repository, 'design');
            await noteOn(world, design, 'Fewer?');
            await noteOn(world, design, 'Wider?');
            await world.pages.sendNotes(design);
            await world.nextWatch(chat);
            await world.pages.reply(chat.token, 'design/n1', 'Fewer now.');
            await world.pages.resolve(chat.token, 'design/n2');
            told = await watching(world, chat, cards: true);
          });

          /// The entries told of design since Pages opened, by a move, and how
          /// often design was told anew.
          ({List<String> entries, int anew}) since() => (
            entries: kindsOf([
              for (final event in told.skip(1)) ...?event.pageMove?.entries,
            ]),
            anew: told.skip(1).where((event) => event.page != null).length,
          );

          test(
            'when you resolve n1, '
            'then Pages is told the resolve alone, and design counts nothing.',
            () async {
              await world.pages.resolveYours(design, 'n1');
              await until(
                () => since().entries.isNotEmpty,
                what: 'the resolve told',
              );

              expect(
                [
                  since().entries,
                  since().anew,
                  KeptList.of(told).countsOf('design'),
                ],
                [
                  ['resolve n1'],
                  0,
                  const PageStanding(),
                ],
              );
            },
          );

          test(
            'when you write "Still?" in n2, resolved before Pages opened, '
            'then Pages holds n2\'s thread again, and counts your words to send.',
            () async {
              await world.pages.write(design, 'n2', 'Still?');
              await until(() => since().anew > 0, what: 'design told anew');

              final kept = KeptList.of(told);
              expect(
                [
                  kindsOf(kept.page('design')!.thread),
                  kept.countsOf('design'),
                ],
                [
                  [
                    'note n1',
                    'note n2',
                    'reply n1',
                    'resolve n2',
                    'write n2',
                  ],
                  await wholeCounts(world, design),
                ],
              );
            },
          );

          test(
            'when you write "Still?" in n2 and delete it before it\'s sent, '
            'then design counts n1 alone, as before.',
            () async {
              final before = KeptList.of(told).countsOf('design');
              final write = await world.pages.write(design, 'n2', 'Still?');
              await until(() => since().anew > 0, what: 'design told anew');
              await world.pages.delete(design, write.id!);
              await until(
                () => since().entries.contains('delete n2'),
                what: 'your delete told',
              );

              expect(
                [
                  KeptList.of(told).countsOf('design'),
                  await wholeCounts(world, design),
                ],
                [before, before],
              );
            },
          );

          test(
            'when its agent answers n2 once more, then replies "And here." in n1, '
            'then Pages is told of n1\'s reply alone.',
            () async {
              await world.pages.reply(chat.token, 'design/n2', 'Wider now.');
              await world.pages.reply(chat.token, 'design/n1', 'And here.');
              await until(
                () => since().entries.isNotEmpty,
                what: 'the reply in n1 told',
              );

              expect(
                [since().entries, since().anew],
                [
                  ['reply n1'],
                  0,
                ],
              );
            },
          );
        },
      );

      group(
        'Given page design with its question design/p1, waiting on you, and design/p2, settled, and its project\'s Pages open,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late int design;
          late int waits;
          late int settled;
          late List<ArtifactsEvent> told;

          /// The questions of [events], a watch's, as its snapshot has them.
          List<int?> questionsIn(List<ArtifactsEvent> events) => [
            for (final question in events.first.questions!)
              question.decision.id,
          ];

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'atlas');
            chat = await world.coordinatorInRepository(repository);
            design = await openPage(world, chat, repository, 'design');
            waits = await ask(world, chat, 'design', onPage: true);
            settled = await ask(world, chat, 'design', onPage: true);
            await world.decisions.settle(chat.token, 'design/p2', ['A']);
            told = await watching(world, chat, cards: true);
          });

          test(
            'when it opened, '
            'then it was sent design/p1 alone, and design counts it as an app that holds both.',
            () async {
              expect(
                [questionsIn(told), KeptList.of(told).countsOf('design')],
                [
                  [waits],
                  await wholeCounts(world, design, [waits, settled]),
                ],
              );
            },
          );

          test(
            'when design/p1 settles too and Pages opens again, '
            'then the first was told it settled, and the second is sent neither.',
            () async {
              await world.decisions.settle(chat.token, 'design/p1', ['B']);
              await until(
                () => told.any(
                  (event) =>
                      event.questionMove?.decision?.state ==
                      DecisionState.settled,
                ),
                what: 'design/p1 told settled',
              );
              final again = await watching(world, chat, cards: true);

              expect(
                [
                  KeptList.of(told).countsOf('design'),
                  questionsIn(again),
                  KeptList.of(again).countsOf('design'),
                ],
                [const PageStanding(), <int>[], const PageStanding()],
              );
            },
          );

          test(
            'when you note "Why left?" on design/p2, settled before Pages opened, '
            'then Pages is sent design/p2 as its card, and counts your note to send.',
            () async {
              await world.decisions.note(
                settled,
                version: 1,
                pin: 'q',
                text: 'Why left?',
              );
              await until(
                () => told.any(
                  (event) => event.question?.decision.id == settled,
                ),
                what: 'design/p2 told',
              );

              expect(
                KeptList.of(told).countsOf('design'),
                await untilDone(
                  wholeCounts(world, design, [waits, settled]),
                  'design whole',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
