import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/staged_reads.dart';

/// Notes on a review's lines (S115; review.md, Built in Ruddr): the page's
/// notes, through `pages.note` and Send notes as on every page, a note's
/// `path` its file and lines and its `address` the commit it was written
/// on. Its agent is given them as a page's notes, with those lines' text
/// at that commit, and answers with `ruddr note reply`; a note whose lines
/// a later head changed says so, and a file or commit with a reply you
/// haven't read waits on you.
void main() {
  withServerpod('Notes on a review\'s lines', (sessionBuilder, _) {
    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened on a coordinator\'s chat, its notes going together,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late String draw;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group(
          'when you note lines 2 to 3 of lib/picker.dart at its head, "Why two lines?", send the notes, and its agent waits for its notes,',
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
              await world.pages.sendNotes(pageId);
              given = await world.nextWatch(first);
              thread = world.pageThreadOf(first, 'review-picker');
            });

            test(
              'then its thread holds the note on those lines at the commit, with their text there.',
              () {
                expect(
                  [
                    for (final entry in thread)
                      if (entry['kind'] == 'note')
                        (
                          entry['id'],
                          entry['path'],
                          entry['address'],
                          entry['element'],
                          entry['text'],
                        ),
                  ],
                  [
                    (
                      'n1',
                      'lib/picker.dart:2-3',
                      draw,
                      'line 2\nline 3',
                      'Why two lines?',
                    ),
                  ],
                );
              },
            );

            test(
              'then its agent is given it as a page\'s note, with those lines\' text at that commit.',
              () {
                expect(
                  given,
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
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, read by the app, and your notes at its head on lines 2 to 3, n1, and on line 5, n2,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late String draw;
        late int pageId;
        late List<ReviewEvent> events;

        /// The review's state the app is told after [action], waited for.
        Future<ReviewState> stateAfter(Future<void> Function() action) async {
          final told = events.length;
          await action();
          await until(() => events.length > told);
          return events.last.state!;
        }

        /// Each file's and commit's group in [state].
        List<(String, ReviewGroup)> groupsOf(ReviewState state) => [
          for (final row in [...state.files, ...state.commits])
            (row.key, row.group),
        ];

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
          for (final path in ['lib/picker.dart:2-3', 'lib/picker.dart:5']) {
            await stateAfter(
              () => world.pages.note(
                pageId,
                version: 0,
                path: path,
                element: '',
                address: draw,
                text: 'Why?',
              ),
            );
          }
        });

        test(
          'when a commit changes line 3 of lib/picker.dart, '
          'then the review read at its new head says n1 changed since its commit, and n2 not.',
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

            expect(state.changed, ['n1']);
          },
        );

        test(
          'when its agent replies in n1\'s thread, '
          'then lib/picker.dart and the commit that wrote those lines wait on you.',
          () async {
            final told = events.length;
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'Two for the frame.',
            );
            final state = await toldOnceRead(
              events,
              (state) => state.commits.any(
                (row) => row.group == ReviewGroup.waitingOnYou,
              ),
              since: told,
            );

            expect(groupsOf(state), [
              ('lib/picker.dart', ReviewGroup.waitingOnYou),
              (draw, ReviewGroup.waitingOnYou),
            ]);
          },
        );

        group('and its agent\'s reply in n1\'s thread,', () {
          setUp(() async {
            final told = events.length;
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'Two for the frame.',
            );
            await toldOnceRead(
              events,
              (state) => state.commits.any(
                (row) => row.group == ReviewGroup.waitingOnYou,
              ),
              since: told,
            );
          });

          test(
            'when you read the reply, '
            'then lib/picker.dart and its commit are to review again.',
            () async {
              final state = await stateAfter(
                () => world.pages.read(pageId, 'n1'),
              );

              expect(groupsOf(state), [
                ('lib/picker.dart', ReviewGroup.toReview),
                (draw, ReviewGroup.toReview),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        test(
          'when you note "lib/picker.dart: 2–3", its lines with spaces and an en dash, as a decision\'s code reference may be written, '
          'then its thread holds the note on lib/picker.dart:2-3, with those lines\' text.',
          () async {
            await world.pages.note(
              pageId,
              version: 0,
              path: 'lib/picker.dart: 2–3',
              element: '',
              text: 'Why two lines?',
            );
            final thread = world.pageThreadOf(first, 'review-picker');

            expect(
              [
                for (final entry in thread)
                  if (entry['kind'] == 'note')
                    (entry['path'], entry['element']),
              ],
              [('lib/picker.dart:2-3', 'line 2\nline 3')],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "trim", whose commit "refactor: Drop line 2" removes line 2 of main\'s three in lib/picker.dart, read by the app, and your note at main on that line,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late String drop;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          final main = await commitChanges(
            repository,
            'chore: Lay the picker out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          drop = await commitChanges(
            repository,
            'refactor: Drop line 2',
            branch: 'trim',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': 'line 1\nline 3\n'},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/picker.dart:2',
            element: '',
            address: main,
            text: 'Why drop it?',
          );
        });

        test(
          'when its agent replies in the note\'s thread, and the app reads the review again, '
          'then lib/picker.dart and the commit that removed the line wait on you.',
          () async {
            await world.pages.reply(
              first.token,
              'review-trim/n1',
              'Nothing reads it.',
            );
            final state = await toldOnceRead(
              await world.reviewViewing(pageId),
              (state) => state.commits.any(
                (row) => row.group == ReviewGroup.waitingOnYou,
              ),
            );

            expect(
              [
                for (final row in [...state.files, ...state.commits])
                  (row.key, row.group),
              ],
              [
                ('lib/picker.dart', ReviewGroup.waitingOnYou),
                (drop, ReviewGroup.waitingOnYou),
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "trim", whose first commit "feat: Draw the list" adds lib/list.dart and second "refactor: Drop line 2" removes line 2 of main\'s three in lib/picker.dart, read by the app, '
      'your note at main on that line, and its agent\'s reply in the note\'s thread,',
      () {
        late DecisionWorld world;
        late String repository;
        late String list;
        late String drop;
        late int pageId;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          final main = await commitChanges(
            repository,
            'chore: Lay the picker out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          list = await commitChanges(
            repository,
            'feat: Draw the list',
            branch: 'trim',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/list.dart': numberedLines(2)},
          );
          drop = await commitChanges(
            repository,
            'refactor: Drop line 2',
            branch: 'trim',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/picker.dart': 'line 1\nline 3\n'},
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/picker.dart:2',
            element: '',
            address: main,
            text: 'Why drop it?',
          );
          await world.pages.reply(
            first.token,
            'review-trim/n1',
            'Nothing reads it.',
          );
        });

        test(
          'when main takes the first commit, the branch\'s head staying, '
          'then the app is told lib/picker.dart and the commit that removed the line wait on you.',
          () async {
            await gitIn(repository, ['branch', '-f', 'main', list]);
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == list,
              ),
            );
            final state = await toldOnceRead(
              events,
              (state) => state.commits.any(
                (row) => row.group == ReviewGroup.waitingOnYou,
              ),
              since: events.indexWhere(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == list,
              ),
            );

            expect(
              [
                for (final row in [...state.files, ...state.commits])
                  (row.key, row.group),
              ],
              [
                ('lib/picker.dart', ReviewGroup.waitingOnYou),
                (drop, ReviewGroup.waitingOnYou),
              ],
            );
          },
        );

        test(
          'when main takes the first commit, the branch\'s head staying, '
          'then the app is told no note\'s lines changed since its commit.',
          () async {
            await gitIn(repository, ['branch', '-f', 'main', list]);
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == list,
              ),
            );
            final state = events
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .state!;

            expect(state.changed, isEmpty);
          },
        );

        test(
          'when main takes the first commit, the branch\'s head staying, and the app reads the review again, '
          'then lib/picker.dart and the commit that removed the line wait on you.',
          () async {
            await gitIn(repository, ['branch', '-f', 'main', list]);
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == list,
              ),
            );
            final state = await toldOnceRead(
              await world.reviewViewing(pageId),
              (state) => state.commits.any(
                (row) => row.group == ReviewGroup.waitingOnYou,
              ),
            );

            expect(
              [
                for (final row in [...state.files, ...state.commits])
                  (row.key, row.group),
              ],
              [
                ('lib/picker.dart', ReviewGroup.waitingOnYou),
                (drop, ReviewGroup.waitingOnYou),
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "trim", whose first commit "refactor: Word line 2" writes line 2 of main\'s three in lib/picker.dart out as "line two" and second "feat: Draw the list" adds lib/list.dart, read by the app, '
      'and your note at main on that line,',
      () {
        late DecisionWorld world;
        late String repository;
        late String word;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          final main = await commitChanges(
            repository,
            'chore: Lay the picker out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          word = await commitChanges(
            repository,
            'refactor: Word line 2',
            branch: 'trim',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/picker.dart': numberedLines(3, replaced: {2: 'line two'}),
            },
          );
          await commitChanges(
            repository,
            'feat: Draw the list',
            branch: 'trim',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/list.dart': numberedLines(2)},
          );
          final first = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/picker.dart:2',
            element: '',
            address: main,
            text: 'Why reword it?',
          );
        });

        test(
          'when main takes the first commit, the branch\'s head staying, '
          'then the app is told the note\'s line changed since its commit.',
          () async {
            await gitIn(repository, ['branch', '-f', 'main', word]);
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == word,
              ),
            );
            final state = await toldOnceRead(
              events,
              (state) => state.changed.isNotEmpty,
              since: events.indexWhere(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == word,
              ),
            );

            expect(state.changed, ['n1']);
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", whose first commit "feat: Draw the picker" adds lib/picker.dart and second "feat: Draw the list" adds lib/list.dart\'s two lines, read by the app, '
      'your note at the second commit on lib/list.dart\'s line 2, and its agent\'s reply in the note\'s thread,',
      () {
        late DecisionWorld world;
        late String repository;
        late String draw;
        late String list;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          list = await commitChanges(
            repository,
            'feat: Draw the list',
            branch: 'picker',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/list.dart': numberedLines(2)},
          );
          final first = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/list.dart:2',
            element: '',
            address: list,
            text: 'Why line 2?',
          );
          await world.pages.reply(
            first.token,
            'review-picker/n1',
            'It ends the list.',
          );
        });

        test(
          'when main takes the first commit, the branch\'s head staying, '
          'then the app is told lib/list.dart and the commit that wrote the line wait on you.',
          () async {
            await gitIn(repository, ['branch', '-f', 'main', draw]);
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == draw,
              ),
            );
            final state = await toldOnceRead(
              events,
              (state) => state.commits.any(
                (row) => row.group == ReviewGroup.waitingOnYou,
              ),
              since: events.indexWhere(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == draw,
              ),
            );

            expect(
              [
                for (final row in [...state.files, ...state.commits])
                  (row.key, row.group),
              ],
              [
                ('lib/list.dart', ReviewGroup.waitingOnYou),
                (list, ReviewGroup.waitingOnYou),
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", whose commit "feat: Draw the picker" adds lib/picker.dart\'s three lines, read by the app, your note at that commit on its line 2, and a second commit "feat: Head the picker" adding five lines above it,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late String draw;
        late String head;
        late int pageId;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/picker.dart:2',
            element: '',
            address: draw,
            text: 'Why line 2?',
          );
          head = await commitChanges(
            repository,
            'feat: Head the picker',
            branch: 'picker',
            at: '2026-11-15T10:00:00Z',
            files: {
              'lib/picker.dart':
                  'head 1\nhead 2\nhead 3\nhead 4\nhead 5\n'
                  '${numberedLines(3)}',
            },
          );
          await until(
            () => events.any(
              (event) =>
                  event.kind == ReviewEventKind.head &&
                  event.view!.head == head,
            ),
          );
        });

        test(
          'when its agent replies in the note\'s thread, and the app reads the review again, '
          'then the commit that wrote line 2 waits on you, and the one that headed it is to review.',
          () async {
            await world.pages.reply(
              first.token,
              'review-picker/n1',
              'It holds the frame.',
            );
            final state = await toldOnceRead(
              await world.reviewViewing(pageId),
              (state) => state.commits.any(
                (row) => row.group == ReviewGroup.waitingOnYou,
              ),
            );

            expect(
              [for (final row in state.commits) (row.key, row.group)],
              [
                (draw, ReviewGroup.waitingOnYou),
                (head, ReviewGroup.toReview),
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
