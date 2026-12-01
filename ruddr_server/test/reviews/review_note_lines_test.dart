import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/staged_reads.dart';

/// Where a note on a review's lines stands now (S284; review.md, A GitHub
/// thread: "A file's outdated threads pile at the margin's foot"): one
/// written at the head or on the base stands on its lines as written; one
/// written on an older commit is carried to the head while its lines' text
/// stands as it was, their numbers moved by what changed above them and a
/// rename git finds followed, else it's outdated, its lines' text kept as
/// it was. One at an older base is carried to the base (L147). The app
/// reads it in `ReviewState.lines`.
void main() {
  withServerpod(
    'Where a note on a review\'s lines stands now',
    (
      sessionBuilder,
      _,
    ) {
      group(
        'Given the review of the branch "picker", whose commit "feat: Draw the picker" adds lib/picker.dart\'s six lines, read by the app, and your note at that commit, its head, on lines 2 to 3, n1,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate first;
          late int pageId;
          late List<ReviewEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final draw = await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(6)},
            );
            first = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(first.chatId)).id!;
            events = await world.reviewViewing(pageId);
            await world.pages.note(
              pageId,
              version: 0,
              path: 'lib/picker.dart:2-3',
              element: '',
              address: draw,
              text: 'Why two lines?',
            );
          });

          test(
            'when the app reads the review again, '
            'then it is told n1 stands on lines 2 to 3 of lib/picker.dart at the head, as written.',
            () async {
              final state = (await world.reviewViewing(pageId)).first.state!;

              expect(placesIn(state), [
                ('n1', 'lib/picker.dart:2-3', ReviewSide.head),
              ]);
            },
          );

          test(
            'when a commit "feat: Head the picker" adds three lines above them, '
            'then the app is told n1 stands on lines 5 to 6 of lib/picker.dart at the new head.',
            () async {
              final head = await commitChanges(
                repository,
                'feat: Head the picker',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/picker.dart':
                      'head 1\nhead 2\nhead 3\n${numberedLines(6)}',
                },
              );
              final state = await placedOnceRead(events, 'n1', head: head);

              expect(placesIn(state), [
                ('n1', 'lib/picker.dart:5-6', ReviewSide.head),
              ]);
            },
          );

          group(
            'when a commit "fix: Name line 3" changes line 3 of lib/picker.dart,',
            () {
              late ReviewState state;

              setUp(() async {
                final fix = await commitChanges(
                  repository,
                  'fix: Name line 3',
                  branch: 'picker',
                  at: '2026-11-15T10:00:00Z',
                  files: {
                    'lib/picker.dart': numberedLines(
                      6,
                      replaced: {3: 'named 3'},
                    ),
                  },
                );
                state = await placedOnceRead(events, 'n1', head: fix);
              });

              test('then the app is told n1 is outdated, on no lines.', () {
                expect(placesIn(state), [('n1', null, ReviewSide.head)]);
              });

              test(
                'then n1\'s thread keeps its lines\' text as it was written.',
                () {
                  expect(
                    [
                      for (final entry in world.pageThreadOf(
                        first,
                        'review-picker',
                      ))
                        if (entry['kind'] == 'note')
                          (entry['id'], entry['path'], entry['element']),
                    ],
                    [('n1', 'lib/picker.dart:2-3', 'line 2\nline 3')],
                  );
                },
              );
            },
          );

          test(
            'when a commit "chore: Drop the picker" deletes lib/picker.dart and adds lib/list.dart, '
            'then the app is told n1 is outdated, on no lines.',
            () async {
              final drop = await commitChanges(
                repository,
                'chore: Drop the picker',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/picker.dart': null,
                  'lib/list.dart': numberedLines(2),
                },
              );
              final state = await placedOnceRead(events, 'n1', head: drop);

              expect(placesIn(state), [('n1', null, ReviewSide.head)]);
            },
          );

          test(
            'when a commit "refactor: Split the picker" moves lib/picker.dart\'s lines into four files, none half of it, n1\'s two kept whole in lib/picker/middle.dart, '
            'then the app is told n1 is outdated, on no lines.',
            () async {
              final split = await commitChanges(
                repository,
                'refactor: Split the picker',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/picker.dart': null,
                  'lib/picker/top.dart': 'line 1\n',
                  'lib/picker/middle.dart': 'line 2\nline 3\n',
                  'lib/picker/bottom.dart': 'line 4\nline 5\n',
                  'lib/picker/end.dart': 'line 6\n',
                },
              );
              final state = await placedOnceRead(events, 'n1', head: split);

              expect(placesIn(state), [('n1', null, ReviewSide.head)]);
            },
          );

          test(
            'when a commit "chore: Pack the picker" writes binary data over lib/picker.dart, '
            'then the app is told n1 is outdated, on no lines.',
            () async {
              final pack = await commitChanges(
                repository,
                'chore: Pack the picker',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {'lib/picker.dart': '\u0000packed'},
              );
              final state = await placedOnceRead(events, 'n1', head: pack);

              expect(placesIn(state), [('n1', null, ReviewSide.head)]);
            },
          );

          group(
            'when a commit "refactor: Move the picker" renames lib/picker.dart to lib/ui/picker.dart and adds a line at its top,',
            () {
              late ReviewState state;

              setUp(() async {
                final move = await commitChanges(
                  repository,
                  'refactor: Move the picker',
                  branch: 'picker',
                  at: '2026-11-15T10:00:00Z',
                  moves: {'lib/picker.dart': 'lib/ui/picker.dart'},
                  files: {'lib/ui/picker.dart': 'head\n${numberedLines(6)}'},
                );
                state = await placedOnceRead(events, 'n1', head: move);
              });

              test(
                'then the app is told n1 stands on lines 3 to 4 of lib/ui/picker.dart at the new head.',
                () {
                  expect(placesIn(state), [
                    ('n1', 'lib/ui/picker.dart:3-4', ReviewSide.head),
                  ]);
                },
              );

              test(
                'then n1 is still among the notes changed since their commits, which an app before S284 reads.',
                () {
                  expect(state.changed, ['n1']);
                },
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "picker", whose commit "feat: Draw the picker" adds lib/picker.dart\'s six lines, and your note at that commit, its head, on lines 2 to 3, n1, with no device following the review,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate first;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final draw = await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(6)},
            );
            first = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(first.chatId)).id!;
            await world.pages.note(
              pageId,
              version: 0,
              path: 'lib/picker.dart:2-3',
              element: '',
              address: draw,
              text: 'Why two lines?',
            );
          });

          test(
            'when a commit "feat: Head the picker" adds three lines above them, the review takes it, and the app opens the review then, '
            'then the app is told n1 stands on lines 5 to 6 of lib/picker.dart at the new head.',
            () async {
              final head = await commitChanges(
                repository,
                'feat: Head the picker',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/picker.dart':
                      'head 1\nhead 2\nhead 3\n${numberedLines(6)}',
                },
              );
              await until(
                () => world
                    .pageThreadOf(first, 'review-picker')
                    .any(
                      (entry) =>
                          entry['kind'] == 'commit' && entry['address'] == head,
                    ),
              );
              final state = await placedOnceRead(
                await world.reviewViewing(pageId),
                'n1',
                head: head,
              );

              expect(placesIn(state), [
                ('n1', 'lib/picker.dart:5-6', ReviewSide.head),
              ]);
            },
          );
        },
      );

      group(
        'Given the review of the branch "settings", whose commit "feat: Add the default configuration" adds config\'s two lines, read by the app, and your note at that commit, its head, on line 2, n1,',
        () {
          late String repository;
          late List<ReviewEvent> events;

          setUp(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final add = await commitChanges(
              repository,
              'feat: Add the default configuration',
              branch: 'settings',
              at: '2026-11-15T09:00:00Z',
              files: {'config': 'color=blue\nshape=square\n'},
            );
            final first = await world.coordinatorInRepository(repository);
            final pageId = (await world.reviews.openForChat(first.chatId)).id!;
            events = await world.reviewViewing(pageId);
            await world.pages.note(
              pageId,
              version: 0,
              path: 'config:2',
              element: '',
              address: add,
              text: 'Why square?',
            );
          });

          test(
            'when a commit "refactor: Make room for configurations" moves config to config/default, its text kept, '
            'then the app is told n1 stands on line 2 of config/default at the new head.',
            () async {
              final move = await commitChanges(
                repository,
                'refactor: Make room for configurations',
                branch: 'settings',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'config': null,
                  'config/default': 'color=blue\nshape=square\n',
                },
              );
              final state = await placedOnceRead(events, 'n1', head: move);

              expect(placesIn(state), [
                ('n1', 'config/default:2', ReviewSide.head),
              ]);
            },
          );
        },
      );

      group(
        'Given the review of the branch "picker", whose commit "feat: Word the picker" rewrites line 4 of main\'s six in lib/picker.dart and adds lib/list.dart, read by the app, and your note at that commit, its head, on line 2, n1,',
        () {
          late String repository;
          late List<ReviewEvent> events;

          setUp(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'chore: Lay the picker out',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {'lib/picker.dart': numberedLines(6)},
            );
            final word = await commitChanges(
              repository,
              'feat: Word the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {
                'lib/picker.dart': numberedLines(6, replaced: {4: 'line four'}),
                'lib/list.dart': numberedLines(2),
              },
            );
            final first = await world.coordinatorInRepository(repository);
            final pageId = (await world.reviews.openForChat(first.chatId)).id!;
            events = await world.reviewViewing(pageId);
            await world.pages.note(
              pageId,
              version: 0,
              path: 'lib/picker.dart:2',
              element: '',
              address: word,
              text: 'Why keep it?',
            );
          });

          test(
            'when a commit "revert: Word the picker as before" takes line 4 back, so that the review no longer changes lib/picker.dart, '
            'then the app is told n1 stands on line 2 of lib/picker.dart at the new head, its file still there.',
            () async {
              final revert = await commitChanges(
                repository,
                'revert: Word the picker as before',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {'lib/picker.dart': numberedLines(6)},
              );
              final state = await placedOnceRead(events, 'n1', head: revert);

              expect(placesIn(state), [
                ('n1', 'lib/picker.dart:2', ReviewSide.head),
              ]);
            },
          );
        },
      );

      group(
        'Given the review of the branch "trim", whose commit "refactor: Drop line 2" removes line 2 of main\'s three in lib/picker.dart, read by the app, and your note at main on that line, n1,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            final main = await commitChanges(
              repository,
              'chore: Lay the picker out',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            await commitChanges(
              repository,
              'refactor: Drop line 2',
              branch: 'trim',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': 'line 1\nline 3\n'},
            );
            final first = await world.coordinatorInRepository(repository);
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
            'when the app reads the review again, '
            'then it is told n1 stands on line 2 of lib/picker.dart at the base, as written.',
            () async {
              final state = (await world.reviewViewing(pageId)).first.state!;

              expect(placesIn(state), [
                ('n1', 'lib/picker.dart:2', ReviewSide.base),
              ]);
            },
          );
        },
      );

      group(
        'Given the review of the branch "trim", whose first commit "feat: Head the picker" adds a line above main\'s three in lib/picker.dart and second "refactor: Drop line 3" removes main\'s line 3, read by the app, and your note at main on that line, n1,',
        () {
          late DecisionWorld world;
          late String repository;
          late String head;
          late List<ReviewEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final main = await commitChanges(
              repository,
              'chore: Lay the picker out',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            head = await commitChanges(
              repository,
              'feat: Head the picker',
              branch: 'trim',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': 'head\n${numberedLines(3)}'},
            );
            await commitChanges(
              repository,
              'refactor: Drop line 3',
              branch: 'trim',
              at: '2026-11-15T09:30:00Z',
              files: {'lib/picker.dart': 'head\nline 1\nline 2\n'},
            );
            final first = await world.coordinatorInRepository(repository);
            final pageId = (await world.reviews.openForChat(first.chatId)).id!;
            events = await world.reviewViewing(pageId);
            await world.pages.note(
              pageId,
              version: 0,
              path: 'lib/picker.dart:3',
              element: '',
              address: main,
              text: 'Why drop it?',
            );
          });

          test(
            'when main takes the first commit, the branch\'s head staying, '
            'then the app is told n1 stands on line 4 of lib/picker.dart at the base.',
            () async {
              await gitIn(repository, ['branch', '-f', 'main', head]);
              final state = await placedOnceRead(events, 'n1', base: head);

              expect(placesIn(state), [
                ('n1', 'lib/picker.dart:4', ReviewSide.base),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Each note's place in [state] ([ReviewState.lines]): its id, its file
/// and lines, null when outdated, and its end.
List<(String, String?, ReviewSide)> placesIn(ReviewState state) => [
  for (final lines in state.lines ?? const <ReviewNoteLines>[])
    (lines.note, lines.path, lines.side),
];

/// The first state the app is told in [events] once the review reads at
/// [head], or at [base], as it opens or as it moves there, that places
/// [note], once one does: a note written on an older commit is placed
/// once its read lands, after the state that first holds the head or base
/// it's read for (S224).
Future<ReviewState> placedOnceRead(
  List<ReviewEvent> events,
  String note, {
  String? head,
  String? base,
}) async {
  bool moved(ReviewEvent event) =>
      (event.kind == ReviewEventKind.head ||
          event.kind == ReviewEventKind.snapshot) &&
      (head == null || event.view!.head == head) &&
      (base == null || event.view!.base == base);
  await until(() => events.any(moved));
  return toldOnceRead(
    events,
    (state) => state.lines?.any((lines) => lines.note == note) ?? false,
    since: events.indexWhere(moved),
  );
}
