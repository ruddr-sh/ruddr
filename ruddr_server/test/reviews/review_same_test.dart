import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// The same change in several places (S201; review.md, Round 4): changes
/// whose edits change the same tokens the same way, in files of the same
/// language, are one, as the first design's "same change ×3"; marking one marks
/// them all, however it's marked, and taking a mark back takes it from
/// all. Punctuation alone is never a same change.
void main() {
  withServerpod(
    'The same change in several places',
    (sessionBuilder, _) {
      group(
        'Given the review of the branch "picker", whose commit "refactor: Paint, not draw" writes `drawPicker();` as `paintPicker();` in lib/picker.dart and in lib/sled.dart, '
        'and `drawMenu();` as `paintMenu();` in lib/menu.dart, and `[a, b]` as `[a, b,]` in lib/grid.dart and in lib/list.dart, opened,',
        () {
          late DecisionWorld world;
          late int pageId;
          late List<ReviewEvent> events;

          /// [path]'s one change, as the app was first told the review.
          ReviewChange changeOf(String path) => events.first.view!.files
              .singleWhere((file) => file.path == path)
              .changes
              .single;

          /// The review's state the app is told after [action], waited for.
          Future<ReviewState> stateAfter(Future<void> Function() action) async {
            final told = events.length;
            await action();
            await until(() => events.length > told);
            return events.last.state!;
          }

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'chore: Lay the app out',
              branch: 'main',
              at: '2026-11-25T08:00:00Z',
              files: {
                'lib/picker.dart':
                    'class Picker {\n  void show() {\n    drawPicker();\n  }\n}\n',
                'lib/sled.dart':
                    'class Sled {\n  void steer() {\n    drawPicker();\n  }\n}\n',
                'lib/menu.dart':
                    'class Menu {\n  void open() {\n    drawMenu();\n  }\n}\n',
                'lib/grid.dart': 'const cells = [a, b];\n',
                'lib/list.dart': 'const items = [a, b];\n',
              },
            );
            await commitChanges(
              repository,
              'refactor: Paint, not draw',
              branch: 'picker',
              at: '2026-11-25T09:00:00Z',
              files: {
                'lib/picker.dart':
                    'class Picker {\n  void show() {\n    paintPicker();\n  }\n}\n',
                'lib/sled.dart':
                    'class Sled {\n  void steer() {\n    paintPicker();\n  }\n}\n',
                'lib/menu.dart':
                    'class Menu {\n  void open() {\n    paintMenu();\n  }\n}\n',
                'lib/grid.dart': 'const cells = [a, b,];\n',
                'lib/list.dart': 'const items = [a, b,];\n',
              },
            );
            final coordinator = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          });

          group('when the app reads it,', () {
            setUp(() async {
              events = await world.reviewViewing(pageId);
            });

            test(
              'then lib/picker.dart\'s change and lib/sled.dart\'s are one same change, each keeping its own id.',
              () {
                final picker = changeOf('lib/picker.dart');
                final sled = changeOf('lib/sled.dart');

                expect(
                  [picker.same, sled.same, sled.id == picker.id],
                  [isNotNull, picker.same, false],
                );
              },
            );

            test('then lib/menu.dart\'s change, another edit, is none.', () {
              expect(changeOf('lib/menu.dart').same, isNull);
            });

            test(
              'then lib/grid.dart\'s change and lib/list.dart\'s, a comma alone, are none.',
              () {
                expect(
                  [
                    changeOf('lib/grid.dart').same,
                    changeOf('lib/list.dart').same,
                  ],
                  [isNull, isNull],
                );
              },
            );
          });

          group('and read by the app,', () {
            setUp(() async {
              events = await world.reviewViewing(pageId);
            });

            test(
              'when the app marks lib/picker.dart\'s change, '
              'then lib/sled.dart\'s is marked with it, and no other.',
              () async {
                final state = await stateAfter(
                  () => world.reviews.mark(pageId, [
                    changeOf('lib/picker.dart').id,
                  ], marked: true),
                );

                expect(state.marked.toSet(), {
                  changeOf('lib/picker.dart').id,
                  changeOf('lib/sled.dart').id,
                });
              },
            );

            test(
              'when the app marks the file lib/sled.dart, '
              'then lib/picker.dart\'s change is marked with its own.',
              () async {
                final state = await stateAfter(
                  () => world.reviews.markFile(
                    pageId,
                    'lib/sled.dart',
                    marked: true,
                  ),
                );

                expect(state.marked.toSet(), {
                  changeOf('lib/picker.dart').id,
                  changeOf('lib/sled.dart').id,
                });
              },
            );

            group(
              'and lib/picker.dart\'s change marked, lib/sled.dart\'s with it,',
              () {
                setUp(() async {
                  await stateAfter(
                    () => world.reviews.mark(pageId, [
                      changeOf('lib/picker.dart').id,
                    ], marked: true),
                  );
                });

                test(
                  'when the app takes lib/sled.dart\'s mark back, '
                  'then neither is marked.',
                  () async {
                    final state = await stateAfter(
                      () => world.reviews.mark(pageId, [
                        changeOf('lib/sled.dart').id,
                      ], marked: false),
                    );

                    expect(state.marked, isEmpty);
                  },
                );
              },
            );
          });
        },
      );

      group(
        'Given the review of the branch "render", whose commit "refactor: Render anew" writes `renderOld();` as `renderNew();` once in lib/single.js and in lib/also.js and twice in lib/double.js, '
        'and `from old_table;` as `from new_table;` in db/query.sql, docs/guide.md and docs/notes.md, opened,',
        () {
          late DecisionWorld world;
          late int pageId;
          late List<ReviewEvent> events;

          /// [path]'s one change, as the app was first told the review.
          ReviewChange changeOf(String path) => events.first.view!.files
              .singleWhere((file) => file.path == path)
              .changes
              .single;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'chore: Lay the app out',
              branch: 'main',
              at: '2026-11-25T08:00:00Z',
              files: {
                'lib/single.js': 'function single() {\n  renderOld();\n}\n',
                'lib/also.js': 'function also() {\n  renderOld();\n}\n',
                'lib/double.js':
                    'function double() {\n  renderOld();\n  renderOld();\n}\n',
                'db/query.sql': '-- Rows\nselect * from old_table;\n',
                'docs/guide.md': '# Guide\n\nselect * from old_table;\n',
                'docs/notes.md': '# Notes\n\nselect * from old_table;\n',
              },
            );
            await commitChanges(
              repository,
              'refactor: Render anew',
              branch: 'render',
              at: '2026-11-25T09:00:00Z',
              files: {
                'lib/single.js': 'function single() {\n  renderNew();\n}\n',
                'lib/also.js': 'function also() {\n  renderNew();\n}\n',
                'lib/double.js':
                    'function double() {\n  renderNew();\n  renderNew();\n}\n',
                'db/query.sql': '-- Rows\nselect * from new_table;\n',
                'docs/guide.md': '# Guide\n\nselect * from new_table;\n',
                'docs/notes.md': '# Notes\n\nselect * from new_table;\n',
              },
            );
            final coordinator = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          });

          group('when the app reads it,', () {
            setUp(() async {
              events = await world.reviewViewing(pageId);
            });

            test(
              'then lib/single.js\'s change and lib/also.js\'s are one same change, and lib/double.js\'s, making it twice, none.',
              () {
                expect(
                  [
                    changeOf('lib/single.js').same,
                    changeOf('lib/also.js').same,
                    changeOf('lib/double.js').same,
                  ],
                  [isNotNull, changeOf('lib/single.js').same, isNull],
                );
              },
            );

            test(
              'then docs/guide.md\'s change and docs/notes.md\'s are one same change, and db/query.sql\'s, in another language, none.',
              () {
                expect(
                  [
                    changeOf('docs/guide.md').same,
                    changeOf('docs/notes.md').same,
                    changeOf('db/query.sql').same,
                  ],
                  [isNotNull, changeOf('docs/guide.md').same, isNull],
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
