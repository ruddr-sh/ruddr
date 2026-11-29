import 'package:ruddr_client/review_notes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/staged_reads.dart';
import 'support/work_events.dart';

/// A note on the review itself (S206; review.md, Round 4: "Note writes a
/// note on the review itself, for what belongs to no line"): its path
/// [reviewItselfPath], on no lines, a thread of the page as one on lines
/// is, answered and resolved as one; no commit moves it or makes it
/// outdated, and its agent reads it before the notes on lines. Every other
/// page still refuses a note with no element.
void main() {
  withServerpod('A note on the review itself', (sessionBuilder, _) {
    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened on a coordinator\'s chat, its notes going together,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late String draw;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
        });

        group(
          'when you note lines 2 to 3 of lib/picker.dart at its head, "Why two lines?", and after it the review itself, "Is the picker the whole of it?", '
          'and send the notes, its agent waiting for them,',
          () {
            late List<Map<String, Object?>> thread;
            late String given;

            setUpAll(() async {
              await world.pages.note(
                pageId,
                version: 0,
                path: 'lib/picker.dart:2-3',
                element: '',
                address: draw,
                text: 'Why two lines?',
              );
              await world.pages.note(
                pageId,
                version: 0,
                path: reviewItselfPath,
                element: '',
                text: 'Is the picker the whole of it?',
              );
              await world.pages.sendNotes(pageId);
              given = await world.nextWatch(coordinator);
              thread = world.pageThreadOf(coordinator, 'review-picker');
            });

            test(
              'then its thread holds the note on the review itself, n2, on no lines, commit or element.',
              () {
                expect(
                  [
                    for (final entry in thread)
                      if (entry['kind'] == 'note' && entry['id'] == 'n2')
                        (
                          entry['path'],
                          entry['address'],
                          entry['element'],
                          entry['text'],
                        ),
                  ],
                  [
                    (
                      reviewItselfPath,
                      null,
                      null,
                      'Is the picker the whole of it?',
                    ),
                  ],
                );
              },
            );

            test(
              'then its agent is given the note on the review itself first, and the one on lines after it, with their text.',
              () {
                expect(
                  given,
                  'review-picker page note n2 on the review · '
                  '“Is the picker the whole of it?”\n'
                  'review-picker page note n1 on lib/picker.dart:2-3 at '
                  '${draw.substring(0, 7)} · “Why two lines?”\n'
                  '  2 | line 2\n'
                  '  3 | line 3',
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened on a coordinator\'s chat, read by the app, '
      'and your note on the review itself, "Is the picker the whole of it?", n1, given to its agent,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: reviewItselfPath,
            element: '',
            text: 'Is the picker the whole of it?',
          );
          await world.pages.sendNotes(pageId);
          await world.nextWatch(coordinator);
        });

        test(
          'when its agent replies "It is, for now." in n1\'s thread, '
          'then the thread holds that reply to n1.',
          () async {
            await world.pages.reply(
              coordinator.token,
              'review-picker/n1',
              'It is, for now.',
            );

            expect(
              [
                for (final entry in world.pageThreadOf(
                  coordinator,
                  'review-picker',
                ))
                  if (entry['kind'] == 'reply') (entry['note'], entry['text']),
              ],
              [('n1', 'It is, for now.')],
            );
          },
        );

        test(
          'when the app follows the project\'s work and its agent replies in n1\'s thread, '
          'then the chat\'s row waits on you for that answer.',
          () async {
            final events = await followingWork(
              world.reviews.work(world.projectOf(coordinator)),
            );
            await world.pages.reply(
              coordinator.token,
              'review-picker/n1',
              'It is, for now.',
            );
            await until(
              () => rowsHeld(events).values.any(
                (row) => row.chatId == coordinator.chatId && row.waits != null,
              ),
              within: const Duration(seconds: 30),
            );

            expect(
              [
                for (final row in rowsHeld(events).values)
                  if (row.chatId == coordinator.chatId) row.waits,
              ],
              [WorkWaits.answer],
            );
          },
        );

        test(
          'when its agent resolves n1, '
          'then it is resolved.',
          () async {
            final said = await world.pages.resolve(
              coordinator.token,
              'review-picker/n1',
            );

            expect(said, 'review-picker/n1 · resolved');
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, read by the app, '
      'and your notes at its head on the review itself, n1, and on lines 2 to 3, n2,',
      () {
        late DecisionWorld world;
        late String repository;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await world.reviewViewing(pageId);
          for (final path in [reviewItselfPath, 'lib/picker.dart:2-3']) {
            final told = events.length;
            await world.pages.note(
              pageId,
              version: 0,
              path: path,
              element: '',
              text: 'Why?',
            );
            await until(() => events.length > told);
          }
        });

        test(
          'when a commit changes line 3 of lib/picker.dart, '
          'then the review read at its new head says n2 changed since its commit, and n1 not.',
          () async {
            final fix = await commitChanges(
              repository,
              'fix: Name line 3',
              branch: 'picker',
              at: '2026-11-15T10:00:00Z',
              files: {
                'lib/picker.dart': numberedLines(5, replaced: {3: 'named 3'}),
              },
            );
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == fix,
              ),
            );
            final state = await toldOnceRead(
              events,
              (state) => state.changed.isNotEmpty,
              since: events.indexWhere(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == fix,
              ),
            );

            expect(state.changed, ['n2']);
          },
        );
      },
    );

    group(
      'Given the page "design", drawn in design/index.html, opened on a coordinator\'s chat,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          'when you note it "Too small" at v1 with no element\'s path, '
          'then it is refused as invalid: a note needs its element\'s path.',
          () async {
            final refusal = await failureOf(
              () => world.pages.note(
                pageId,
                version: 1,
                path: ' ',
                element: '',
                text: 'Too small',
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'a note needs its element\'s path',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
