import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/dart_here.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A file's lines at either end of a review (S117; review.md, Built in
/// Ruddr; SPEC §27): those folded between two changes as they open, or
/// those around a definition for its peek, as git holds them at that end,
/// with their tokens from the file's language's server.
void main() {
  final noDartHere = noDart();

  withServerpod('A review\'s lines', (sessionBuilder, _) {
    /// lib/recorder_context.dart at the base, 23 lines: its doc comment on
    /// line 1, its name's getter on line 22.
    const atBase =
        '/// What a recording runs under.\n'
        'class RecorderContext {\n'
        '  RecorderContext(this.clock);\n'
        '\n'
        '  final DateTime Function() clock;\n'
        '\n'
        '  /// The clock, held for the user.\n'
        '  DateTime lockUserClock() {\n'
        '    return clock();\n'
        '  }\n'
        '\n'
        '  /// Now, as the user\'s clock says.\n'
        '  DateTime now() => lockUserClock();\n'
        '\n'
        '  /// Today, as the user\'s clock says.\n'
        '  DateTime today() {\n'
        '    final at = now();\n'
        '    return DateTime(at.year, at.month, at.day);\n'
        '  }\n'
        '\n'
        '  /// The recording\'s name.\n'
        '  String get name => \'recorder\';\n'
        '}\n';

    /// The base's lines [first] to [last], from 1.
    List<String> baseLines(int first, int last) =>
        atBase.split('\n').sublist(first - 1, last);

    group(
      'Given the review of the branch "utc" of the package "recorder", with an empty NOTES.md, whose commit adds a line under lib/recorder_context.dart\'s doc comment and renames its name\'s getter\'s value 21 lines below, and adds lib/utc.dart, read by Dart\'s server,',
      () {
        late String repository;
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: const Languages([Languages.dart]),
          );
          repository = await gitRepository(name: 'recorder');
          await commitChanges(
            repository,
            'chore: Lay the recorder out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'pubspec.yaml':
                  'name: recorder\n'
                  'environment:\n'
                  '  sdk: ^3.0.0\n',
              'README.md': '# Recorder\n\nIt records.\n',
              'NOTES.md': '',
              'lib/recorder_context.dart': atBase,
            },
          );
          await commitChanges(
            repository,
            'feat: Hold the recorder in UTC',
            branch: 'utc',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/recorder_context.dart': atBase
                  .replaceFirst(
                    'under.\n',
                    'under.\n/// Its clock is the user\'s, in UTC.\n',
                  )
                  .replaceFirst('\'recorder\'', '\'utc recorder\''),
              'lib/utc.dart': 'const utc = true;\n',
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group(
          'when the app asks for the head\'s lines between the file\'s two changes, as its view numbers them,',
          () {
            late ({int first, int last}) between;
            late ReviewLines lines;

            setUp(() async {
              final events = await world.reviewViewing(pageId);
              final changes = events.first.view!.files
                  .singleWhere(
                    (file) => file.path == 'lib/recorder_context.dart',
                  )
                  .changes;
              // By each change's hunk at the head, as the list gives none of
              // their lines (S224).
              between = (
                first: changes.first.newStart + changes.first.newCount,
                last: changes.last.newStart - 1,
              );
              lines = await world.reviews.lines(
                pageId,
                'lib/recorder_context.dart',
                ReviewSide.head,
                between.first,
                between.last,
              );
            });

            test(
              'then they are lines 6 to 19, the base\'s 5 to 18, numbered from 6.',
              () {
                expect(
                  [between, lines.first, lines.lines],
                  [(first: 6, last: 19), 6, baseLines(5, 18)],
                );
              },
            );

            test(
              'then line 14, now\'s, has DateTime\'s type and the methods now and lockUserClock.',
              () {
                expect(
                  [
                    for (final token in lines.tokens)
                      if (token.line == 14 &&
                          (token.kind == ReviewTokenKind.type ||
                              token.kind == ReviewTokenKind.method))
                        (token.start, token.length, token.kind),
                  ],
                  [
                    (2, 8, ReviewTokenKind.type),
                    (11, 3, ReviewTokenKind.method),
                    (20, 13, ReviewTokenKind.method),
                  ],
                );
              },
              skip: noDartHere,
            );

            test('then every token is of lines 6 to 19.', () {
              expect(
                lines.tokens.map((token) => token.line).toSet(),
                everyElement(inInclusiveRange(6, 19)),
              );
            });
          },
        );

        test(
          'when the app asks for the base\'s lines 5 to 18, between the changes, '
          'then they are numbered from 5, with no tokens, the base\'s folder not written by any ask there.',
          () async {
            final lines = await world.reviews.lines(
              pageId,
              'lib/recorder_context.dart',
              ReviewSide.base,
              5,
              18,
            );

            expect(
              [lines.first, lines.lines, lines.tokens],
              [
                5,
                baseLines(5, 18),
                isEmpty,
              ],
            );
          },
          skip: noDartHere,
        );

        test(
          'when a hover on lockUserClock is asked at the base, which writes its folder, and the app asks for the base\'s lines 5 to 18, '
          'then they are numbered from 5, now\'s line 13 holding the methods now and lockUserClock.',
          () async {
            await world.reviews.hover(
              pageId,
              'lib/recorder_context.dart',
              ReviewSide.base,
              13,
              20,
            );
            final lines = await world.reviews.lines(
              pageId,
              'lib/recorder_context.dart',
              ReviewSide.base,
              5,
              18,
            );

            expect(
              [
                lines.first,
                lines.lines,
                [
                  for (final token in lines.tokens)
                    if (token.line == 13 &&
                        token.kind == ReviewTokenKind.method)
                      (token.start, token.length),
                ],
              ],
              [
                5,
                baseLines(5, 18),
                [(11, 3), (20, 13)],
              ],
            );
          },
          skip: noDartHere,
        );

        test(
          'when the app asks for README.md\'s lines 1 to 3 at the head, '
          'then they come with no tokens, Markdown having no server.',
          () async {
            final lines = await world.reviews.lines(
              pageId,
              'README.md',
              ReviewSide.head,
              1,
              3,
            );

            expect(
              [lines.lines, lines.tokens],
              [
                ['# Recorder', '', 'It records.'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when the app asks for the head\'s lines 1 to 10 of NOTES.md, an empty file, '
          'then none come: it has no line.',
          () async {
            final lines = await world.reviews.lines(
              pageId,
              'NOTES.md',
              ReviewSide.head,
              1,
              10,
            );

            expect([lines.first, lines.lines], [1, isEmpty]);
          },
        );

        test(
          'when the app asks for the head\'s lines 20 to 40 of the file\'s 24, '
          'then they are cut at its end: lines 20 to 24.',
          () async {
            final lines = await world.reviews.lines(
              pageId,
              'lib/recorder_context.dart',
              ReviewSide.head,
              20,
              40,
            );

            expect(
              [lines.first, lines.lines],
              [
                20,
                [
                  '  }',
                  '',
                  '  /// The recording\'s name.',
                  '  String get name => \'utc recorder\';',
                  '}',
                ],
              ],
            );
          },
        );

        test(
          'when the app asks for the head\'s lines of lib/../../outside.dart, '
          'then it is refused: the path leaves the repository.',
          () async {
            final refused = await failureOf(
              () => world.reviews.lines(
                pageId,
                'lib/../../outside.dart',
                ReviewSide.head,
                1,
                3,
              ),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                '"lib/../../outside.dart" isn\'t a path in the review\'s '
                'repository: a file is named from its top, as lib/main.dart, '
                'never absolute or through ..',
              ),
            );
          },
        );

        test(
          'when the app asks for the head\'s lines of the SDK\'s lib/core/date_time.dart by its full path, '
          'then it is refused: a file outside the repository has no lines.',
          () async {
            final sdk = File(Platform.resolvedExecutable).parent.parent.path;

            final refused = await failureOf(
              () => world.reviews.lines(
                pageId,
                '$sdk/lib/core/date_time.dart',
                ReviewSide.head,
                1,
                3,
              ),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                '"$sdk/lib/core/date_time.dart" isn\'t a path in the review\'s '
                'repository: a file is named from its top, as lib/main.dart, '
                'never absolute or through ..',
              ),
            );
          },
        );

        test(
          'when the app asks for the base\'s lines of lib/utc.dart, which the head added, '
          'then it is refused: the base doesn\'t hold it.',
          () async {
            final base = await gitIn(repository, ['rev-parse', 'main']);

            final refused = await failureOf(
              () => world.reviews.lines(
                pageId,
                'lib/utc.dart',
                ReviewSide.base,
                1,
                1,
              ),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'lib/utc.dart isn\'t a file at the review\'s base, '
                '${base.substring(0, 7)}',
              ),
            );
          },
        );

        test(
          'when the app asks for the head\'s lines of lib, a folder, '
          'then it is refused: a folder isn\'t a file.',
          () async {
            final head = await gitIn(repository, ['rev-parse', 'utc']);

            final refused = await failureOf(
              () => world.reviews.lines(pageId, 'lib', ReviewSide.head, 1, 3),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'lib isn\'t a file at the review\'s head, ${head.substring(0, 7)}',
              ),
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", whose commit adds lib/picker.dart\'s three lines, opened on a coordinator\'s chat and read by the app,',
      () {
        late String repository;
        late DecisionWorld world;
        late int pageId;
        late List<ReviewEvent> told;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'picker');
          await commitChanges(
            repository,
            'chore: Start',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'README.md': 'Picker\n'},
          );
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          told = await world.reviewViewing(pageId);
        });

        test(
          'when a commit "fix: Name the picker" renames its line 2 and the review reads it, '
          'then the head\'s lines 1 to 3 name that commit as the head they were read at, with its line 2.',
          () async {
            final fix = await commitChanges(
              repository,
              'fix: Name the picker',
              branch: 'picker',
              at: '2026-11-15T10:00:00Z',
              files: {
                'lib/picker.dart': numberedLines(3, replaced: {2: 'named 2'}),
              },
            );
            final main = await gitIn(repository, ['rev-parse', 'main']);
            await until(
              () => told.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == fix,
              ),
            );

            final lines = await world.reviews.lines(
              pageId,
              'lib/picker.dart',
              ReviewSide.head,
              1,
              3,
            );

            expect(
              [lines.base, lines.head, lines.lines],
              [
                main,
                fix,
                ['line 1', 'named 2', 'line 3'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "hill", whose commit adds sleds.csv, 20,000 lines of accented words,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'hill');
          await commitChanges(
            repository,
            'chore: Start',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'README.md': 'Hill\n'},
          );
          await commitChanges(
            repository,
            'feat: List the sleds',
            branch: 'hill',
            at: '2026-11-15T09:00:00Z',
            files: {
              'sleds.csv': [
                for (var line = 1; line <= 20000; line++)
                  '$line, trenó à noite\n',
              ].join(),
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        test(
          'when the app asks for its head\'s lines 19,998 to 20,100, '
          'then they are its last three, numbered from 19,998 (S835).',
          () async {
            final lines = await world.reviews.lines(
              pageId,
              'sleds.csv',
              ReviewSide.head,
              19998,
              20100,
            );

            expect(
              [lines.first, lines.lines],
              [
                19998,
                [
                  '19998, trenó à noite',
                  '19999, trenó à noite',
                  '20000, trenó à noite',
                ],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
