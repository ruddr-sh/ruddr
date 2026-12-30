import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// Generated code in a review (S160; review-speed/p1, the first design's
/// adapters): set apart by the adapters its repository's files switch on,
/// what every repository sets apart, its `.review.yaml` and the header
/// its generator wrote; its rows apart, a commit's count without it; and
/// its language's server never asked about it, its lines read as text
/// alone. Here the language is sled, served by the tests' fake server.
void main() {
  withServerpod('Generated code in a review', (sessionBuilder, _) {
    /// Each of [view]'s files, by its path, and whether it's generated.
    List<(String, bool)> generatedOf(ReviewView view) => [
      for (final file in view.files) (file.path, file.generated),
    ];

    /// Each file's or commit's row of [rows]: its key, its group and how
    /// many of its changes are marked of how many it counts.
    List<(String, ReviewGroup, int?, int?)> rowsOf(List<ReviewRow> rows) => [
      for (final row in rows) (row.key, row.group, row.marked, row.changes),
    ];

    group(
      'Given the review of the branch "regen", in a repository holding the model ruddr_server/lib/src/brake.spy.yaml, whose commit "feat: Regenerate the client" makes "slow" in lib/sled.sled return "bled", and adds ruddr_client/lib/src/protocol/brake.sled, headed "AUTOMATICALLY GENERATED CODE", ruddr_server/lib/src/generated/brake.sled, the migration ruddr_server/migrations/20261121/migration.sql and ruddr_server/pubspec.lock, sled served by the fake server, which logs each call on a document,',
      () {
        const client = 'ruddr_client/lib/src/protocol/brake.sled';
        const generated = [
          client,
          'ruddr_server/lib/src/generated/brake.sled',
          'ruddr_server/migrations/20261121/migration.sql',
          'ruddr_server/pubspec.lock',
        ];
        late Directory scratch;
        late DecisionWorld world;
        late int pageId;
        late String log;
        late File trace;

        /// The git commands the server ran, as git traced them, from the
        /// trace's line [from] on.
        List<String> gitFrom(int from) => [
          for (final line in trace.readAsLinesSync().skip(from))
            if (line.contains('trace: built-in: git ')) line,
        ];

        /// Whether git [call] printed a diff, with its lines, of the file
        /// at [path]: a diff not of its files alone nor of their counts,
        /// over all of them or [path]'s, that doesn't leave it out.
        bool printed(String call, String path) =>
            call.contains(' git diff ') &&
            !call.contains('--raw') &&
            !call.contains('--numstat') &&
            !call.contains(':(exclude,top,literal)$path') &&
            (!call.contains(' -- ') ||
                call.contains(':(top,literal)$path') ||
                call.contains(" ':/'") ||
                call.contains(' :/'));

        /// Whether git [call] blamed the file at [path].
        bool blamed(String call, String path) =>
            call.contains(' git blame ') && call.contains(path);

        /// The documents the server was asked about, each by its path in
        /// the review, from the log's line [from] on.
        List<String> askedFrom(int from) => [
          for (final line in serverLines(log).skip(from))
            if (line.startsWith('asked '))
              if (line.split(' ').last case final uri)
                [
                      'lib/sled.sled',
                      client,
                      'ruddr_server/lib/src/generated/brake.sled',
                    ].where((path) => uri.endsWith('/$path')).firstOrNull ??
                    uri,
        ];

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('regen.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          trace = File('${scratch.path}/git.trace');
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log, logAsks: true)]),
            gitEnvironment: {'GIT_TRACE': trace.path},
          );
          final repository = await gitRepository(name: 'regen');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {
              'lib/sled.sled': 'fn slow(grip) {\n  return 1\n}\n',
              'ruddr_server/lib/src/brake.spy.yaml': 'class: Brake\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Regenerate the client',
            branch: 'regen',
            at: '2026-11-21T09:00:00Z',
            files: {
              'lib/sled.sled': 'fn slow(grip) {\n  return "bled"\n}\n',
              client:
                  '// AUTOMATICALLY GENERATED CODE DO NOT MODIFY\n'
                  'fn brake(speed) {\n'
                  '  return slow(speed)\n'
                  '}\n',
              'ruddr_server/lib/src/generated/brake.sled':
                  'fn brake(speed) {\n  return speed\n}\n',
              'ruddr_server/migrations/20261121/migration.sql':
                  'CREATE TABLE "brake" ("id" bigserial);\n',
              'ruddr_server/pubspec.lock': 'packages: {}\n',
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group(
          'when the app reads it, shows each of its files, its changes those of each file not folded, and shows its commit\'s row,',
          () {
            late ReviewView view;
            late ReviewState state;
            late List<ReviewCode> codes;
            late List<String> calls;

            setUpAll(() async {
              final events = await world.reviewViewing(pageId);
              view = events.first.view!;
              for (final file in view.files) {
                if (!file.folded) {
                  await world.reviews.changes(pageId, file.path);
                }
              }
              codes = [
                for (final file in view.files)
                  ?await world.reviews.code(pageId, file.path),
              ];
              await world.reviews.commitChanges(pageId, [
                view.commits.single.sha,
              ]);
              await until(
                () => events.any(
                  (event) => event.state?.commits.single.changes != null,
                ),
              );
              state = events.lastWhere((event) => event.state != null).state!;
              calls = gitFrom(0);
            });

            test(
              'then each generated file has one change and none of its lines, counting the lines it removes and adds.',
              () {
                expect(
                  [
                    for (final file in view.files)
                      if (file.generated)
                        [
                          file.path,
                          for (final change in file.changes)
                            [change.oldCount, change.newCount, change.lines],
                        ],
                  ],
                  [
                    [
                      client,
                      [0, 4, <ReviewLine>[]],
                    ],
                    [
                      'ruddr_server/lib/src/generated/brake.sled',
                      [0, 3, <ReviewLine>[]],
                    ],
                    [
                      'ruddr_server/migrations/20261121/migration.sql',
                      [0, 1, <ReviewLine>[]],
                    ],
                    [
                      'ruddr_server/pubspec.lock',
                      [0, 1, <ReviewLine>[]],
                    ],
                  ],
                );
              },
            );

            test(
              'then git printed lib/sled.sled\'s diff and no generated file\'s, and blamed none of them, as its one commit wrote every line (S625).',
              () {
                expect(
                  [
                    for (final path in ['lib/sled.sled', ...generated])
                      [
                        path,
                        calls.any((call) => printed(call, path)),
                        calls.any((call) => blamed(call, path)),
                      ],
                  ],
                  [
                    ['lib/sled.sled', true, false],
                    for (final path in generated) [path, false, false],
                  ],
                );
              },
            );

            test(
              'then the client\'s protocol, by its header, the server\'s generated code, its migration and its pubspec.lock are generated, and lib/sled.sled isn\'t.',
              () {
                expect(generatedOf(view), [
                  ('lib/sled.sled', false),
                  (client, true),
                  ('ruddr_server/lib/src/generated/brake.sled', true),
                  ('ruddr_server/migrations/20261121/migration.sql', true),
                  ('ruddr_server/pubspec.lock', true),
                ]);
              },
            );

            test(
              'then the generated files\' rows stand Generated, and its commit counts lib/sled.sled\'s change alone.',
              () {
                expect(
                  [rowsOf(state.files), rowsOf(state.commits)],
                  [
                    [
                      ('lib/sled.sled', ReviewGroup.toReview, 0, 1),
                      (client, ReviewGroup.generated, 0, 1),
                      (
                        'ruddr_server/lib/src/generated/brake.sled',
                        ReviewGroup.generated,
                        0,
                        1,
                      ),
                      (
                        'ruddr_server/migrations/20261121/migration.sql',
                        ReviewGroup.generated,
                        0,
                        1,
                      ),
                      (
                        'ruddr_server/pubspec.lock',
                        ReviewGroup.generated,
                        0,
                        1,
                      ),
                    ],
                    [(view.commits.single.sha, ReviewGroup.toReview, 0, 1)],
                  ],
                );
              },
            );

            test(
              'then its code comes of lib/sled.sled alone, and the language server is asked about no other document.',
              () {
                expect(
                  [
                    [for (final code in codes) code.path],
                    askedFrom(0).toSet(),
                  ],
                  [
                    ['lib/sled.sled'],
                    {'lib/sled.sled'},
                  ],
                );
              },
            );
          },
        );

        group('when the app opens the client\'s protocol\'s fold,', () {
          late ReviewChange change;
          late String id;
          late List<String> calls;
          late List<String> asked;

          setUpAll(() async {
            final events = await world.reviewViewing(pageId);
            id = events.first.view!.files
                .singleWhere((file) => file.path == client)
                .changes
                .single
                .id;
            final (lines: from, called: since) = (
              lines: serverLines(log).length,
              called: gitFrom(0).length,
            );
            change = (await world.reviews.changes(
              pageId,
              client,
            ))!.changes.single;
            calls = gitFrom(since);
            asked = askedFrom(from);
          });

          test(
            'then its one change comes with its 4 added lines, each written by no commit, under the id the view gave it.',
            () {
              expect(
                [
                  change.id,
                  [change.oldCount, change.newCount],
                  for (final line in change.lines)
                    [
                      line.kind,
                      line.oldLine,
                      line.newLine,
                      line.text,
                      line.commit,
                    ],
                ],
                [
                  id,
                  [0, 4],
                  [
                    ReviewLineKind.added,
                    null,
                    1,
                    '// AUTOMATICALLY GENERATED CODE DO NOT MODIFY',
                    null,
                  ],
                  [ReviewLineKind.added, null, 2, 'fn brake(speed) {', null],
                  [ReviewLineKind.added, null, 3, '  return slow(speed)', null],
                  [ReviewLineKind.added, null, 4, '}', null],
                ],
              );
            },
          );

          test(
            'then git printed its diff alone, blaming nothing, and the language server is asked nothing of it.',
            () {
              expect(
                [
                  for (final path in ['lib/sled.sled', ...generated])
                    calls.any((call) => printed(call, path)),
                  calls.any((call) => call.contains(' git blame ')),
                  asked,
                ],
                [false, true, false, false, false, false, <String>[]],
              );
            },
          );
        });

        group(
          'when the app reads the client\'s protocol\'s lines 1 to 4 at its head, as its fold opens,',
          () {
            late ReviewLines read;
            late List<String> asked;

            setUpAll(() async {
              final from = serverLines(log).length;
              read = await world.reviews.lines(
                pageId,
                client,
                ReviewSide.head,
                1,
                4,
              );
              asked = askedFrom(from);
            });

            test(
              'then its text comes with no tokens, and the language server is asked nothing of it.',
              () {
                expect(
                  [read.lines, read.tokens, asked],
                  [
                    [
                      '// AUTOMATICALLY GENERATED CODE DO NOT MODIFY',
                      'fn brake(speed) {',
                      '  return slow(speed)',
                      '}',
                    ],
                    <ReviewToken>[],
                    <String>[],
                  ],
                );
              },
            );
          },
        );

        group(
          'when the app asks for the hover and the definition of "slow" on line 3 of the client\'s protocol at its head,',
          () {
            late String? hover;
            late List<ReviewPlace> definition;
            late List<String> asked;

            setUpAll(() async {
              final from = serverLines(log).length;
              hover = await world.reviews.hover(
                pageId,
                client,
                ReviewSide.head,
                3,
                9,
              );
              definition = await world.reviews.definition(
                pageId,
                client,
                ReviewSide.head,
                3,
                9,
              );
              asked = askedFrom(from);
            });

            test(
              'then neither comes, and the language server is asked nothing of it.',
              () {
                expect(
                  [hover, definition, asked],
                  [null, <ReviewPlace>[], <String>[]],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "api", in a repository holding protocol/brake.proto and no model, whose .review.yaml sets lib/api/** apart and turns protobuf off, and whose commit "feat: Call the brake" adds lib/api/brake.dart, lib/brake.pb.dart, lib/brake.g.dart, migrations/1.sql and lib/app.dart,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'api');
          await commitChanges(
            repository,
            'chore: Lay the app out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {
              'protocol/brake.proto': 'message Brake {}\n',
              '.review.yaml':
                  'generated:\n'
                  '  - lib/api/**\n'
                  'adapters:\n'
                  '  protobuf: false\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Call the brake',
            branch: 'api',
            at: '2026-11-21T09:00:00Z',
            files: {
              'lib/api/brake.dart': 'class BrakeApi {}\n',
              'lib/brake.pb.dart': 'class Brake {}\n',
              'lib/brake.g.dart': 'part of brake;\n',
              'migrations/1.sql': 'CREATE TABLE brake (id int);\n',
              'lib/app.dart': 'void main() {}\n',
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group('when the app reads it,', () {
          late ReviewView view;

          setUpAll(() async {
            view = (await world.reviewViewing(pageId)).first.view!;
          });

          test(
            'then lib/api/brake.dart is generated by its pattern, and lib/brake.g.dart as in every repository, but neither lib/brake.pb.dart, protobuf being off, nor migrations/1.sql, with no model.',
            () {
              expect(generatedOf(view), [
                ('lib/api/brake.dart', true),
                ('lib/app.dart', false),
                ('lib/brake.g.dart', true),
                ('lib/brake.pb.dart', false),
                ('migrations/1.sql', false),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "charts", whose commit "feat: Chart the tides" adds lib/tide.json, lib/tide.dart and lib/buoys.json, and a .gitattributes marking lib/tide.json linguist-generated and lib/buoys.json linguist-generated=false,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'charts');
          await commitChanges(
            repository,
            'feat: Chart the tides',
            branch: 'charts',
            at: '2026-12-10T09:00:00Z',
            files: {
              '.gitattributes':
                  'lib/tide.json linguist-generated\n'
                  'lib/buoys.json linguist-generated=false\n',
              'lib/tide.json': '{"low": 1}\n',
              'lib/tide.dart': 'const low = 1;\n',
              'lib/buoys.json': '{"red": 2}\n',
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group('when the app reads it,', () {
          late ReviewView view;

          setUpAll(() async {
            view = (await world.reviewViewing(pageId)).first.view!;
          });

          test(
            'then lib/tide.json is generated by its .gitattributes, as GitHub sets it apart, and none of the others (S556).',
            () {
              expect(generatedOf(view), [
                ('.gitattributes', false),
                ('lib/buoys.json', false),
                ('lib/tide.dart', false),
                ('lib/tide.json', true),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "tools", whose commit "chore: Write the tools" adds tool/out.dart, headed "// GENERATED CODE - DO NOT MODIFY BY HAND", and tool/notes.dart, which says "AUTOMATICALLY GENERATED CODE" on its ninth line, and removes lib/old.dart, headed "/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */" on main,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'tools');
          await commitChanges(
            repository,
            'chore: Lay the tools out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {
              'lib/old.dart':
                  '/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */\n'
                  'class Old {}\n',
            },
          );
          await commitChanges(
            repository,
            'chore: Write the tools',
            branch: 'tools',
            at: '2026-11-21T09:00:00Z',
            files: {
              'tool/out.dart':
                  '// GENERATED CODE - DO NOT MODIFY BY HAND\n'
                  'class Out {}\n',
              'tool/notes.dart': numberedLines(
                10,
                replaced: {9: '// AUTOMATICALLY GENERATED CODE stands apart'},
              ),
              'lib/old.dart': null,
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group('when the app reads it,', () {
          late ReviewView view;

          setUpAll(() async {
            view = (await world.reviewViewing(pageId)).first.view!;
          });

          test(
            'then tool/out.dart and the removed lib/old.dart are generated by their headers alone, and tool/notes.dart, its words past its first lines, isn\'t.',
            () {
              expect(generatedOf(view), [
                ('lib/old.dart', true),
                ('tool/notes.dart', false),
                ('tool/out.dart', true),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "signs", whose commit "feat: Write the signs" adds tool/out.dart, headed "// GENERATED CODE - DO NOT MODIFY BY HAND", and tool/notes.dart, with no header, read by the app, git\'s commands traced,',
      () {
        const header = '// GENERATED CODE - DO NOT MODIFY BY HAND';
        late DecisionWorld world;
        late String repository;
        late List<ReviewEvent> events;
        late File trace;

        /// The files git looked for a header in, as its trace tells from its
        /// line [from] on.
        List<String> searchedFrom(int from) => [
          for (final line in trace.readAsLinesSync().skip(from))
            if (line.contains('trace: built-in: git grep '))
              for (final path in RegExp(
                r":\(top,literal\)([^' ]+)",
              ).allMatches(line))
                path[1]!,
        ];

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('signs.');
          addTearDown(() => scratch.delete(recursive: true));
          trace = File('${scratch.path}/git.trace');
          world = await DecisionWorld.start(
            sessionBuilder,
            gitEnvironment: {'GIT_TRACE': trace.path},
          );
          repository = await gitRepository(name: 'signs');
          await commitChanges(
            repository,
            'chore: Lay the signs out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {'README.md': 'The signs.\n'},
          );
          await commitChanges(
            repository,
            'feat: Write the signs',
            branch: 'signs',
            at: '2026-11-21T09:00:00Z',
            files: {
              'tool/out.dart': '$header\nconst out = 1;\n',
              'tool/notes.dart': 'const notes = 1;\n',
            },
          );
          final first = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        group(
          'when another commit adds tool/more.dart, so headed, and tool/app.dart, with none, and changes tool/notes.dart to one so headed,',
          () {
            late List<String> searched;

            setUpAll(() async {
              final from = trace.readAsLinesSync().length;
              await commitChanges(
                repository,
                'feat: Write more signs',
                branch: 'signs',
                at: '2026-11-21T09:30:00Z',
                files: {
                  'tool/more.dart': '$header\nconst more = 1;\n',
                  'tool/app.dart': 'const app = 1;\n',
                  'tool/notes.dart': '$header\nconst notes = 1;\n',
                },
              );
              await until(
                () => events.any((event) => event.view?.files.length == 4),
                what: 'its four files',
              );
              searched = searchedFrom(from);
            });

            test(
              'then all but tool/app.dart are generated, by their headers.',
              () {
                expect(
                  generatedOf(
                    events.lastWhere((event) => event.view != null).view!,
                  ),
                  [
                    ('tool/app.dart', false),
                    ('tool/more.dart', true),
                    ('tool/notes.dart', true),
                    ('tool/out.dart', true),
                  ],
                );
              },
            );

            test(
              'then git looked for a header in the three files it wrote alone, once each, never in tool/out.dart again (S868).',
              () {
                expect(searched, [
                  'tool/app.dart',
                  'tool/more.dart',
                  'tool/notes.dart',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", two commits beyond main: "feat: Draw the picker", which changes line 2 of lib/picker.dart, then "chore: Regenerate the protocol", which changes line 2 of lib/src/generated/protocol.dart alone, read by the app,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String draw;
        late String regenerate;
        late List<ReviewEvent> events;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'picker');
          await commitChanges(
            repository,
            'chore: Lay the picker out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {
              'lib/picker.dart': numberedLines(3),
              'lib/src/generated/protocol.dart': numberedLines(3),
            },
          );
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-21T09:00:00Z',
            files: {
              'lib/picker.dart': numberedLines(3, replaced: {2: 'drawn 2'}),
            },
          );
          regenerate = await commitChanges(
            repository,
            'chore: Regenerate the protocol',
            branch: 'picker',
            at: '2026-11-21T09:30:00Z',
            files: {
              'lib/src/generated/protocol.dart': numberedLines(
                3,
                replaced: {2: 'regenerated 2'},
              ),
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        group('when its state comes,', () {
          late ReviewState state;

          setUpAll(() {
            state = events.first.state!;
          });

          test(
            'then "feat: Draw the picker" stands To review, and "chore: Regenerate the protocol", of generated files alone, Generated, neither counted before its lens is read.',
            () {
              expect(rowsOf(state.commits), [
                (draw, ReviewGroup.toReview, null, null),
                (regenerate, ReviewGroup.generated, null, null),
              ]);
            },
          );
        });

        group('when the app reads its commits\' lenses as their rows show,', () {
          late ReviewState state;

          setUpAll(() async {
            await world.reviews.commitChanges(pageId, [draw, regenerate]);
            await until(
              () => events.any(
                (event) =>
                    event.state?.commits.every((row) => row.changes != null) ??
                    false,
              ),
            );
            state = events.lastWhere((event) => event.state != null).state!;
          });

          test(
            'then "feat: Draw the picker" stands To review with its one change, and "chore: Regenerate the protocol" Generated, counting none.',
            () {
              expect(rowsOf(state.commits), [
                (draw, ReviewGroup.toReview, 0, 1),
                (regenerate, ReviewGroup.generated, 0, 0),
              ]);
            },
          );
        });

        group('when the app marks "chore: Regenerate the protocol",', () {
          late ReviewState state;

          setUpAll(() async {
            final told = events.length;
            await world.reviews.markCommit(pageId, regenerate, marked: true);
            await until(() => events.length > told);
            state = events.last.state!;
          });

          test(
            'then it stands Reviewed, and lib/src/generated/protocol.dart Generated still, its change marked.',
            () {
              expect(
                [
                  rowsOf(state.commits).last,
                  rowsOf(state.files).last,
                ],
                [
                  (regenerate, ReviewGroup.reviewed, 0, 0),
                  (
                    'lib/src/generated/protocol.dart',
                    ReviewGroup.generated,
                    1,
                    1,
                  ),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "brakes", whose commit "feat: Brake harder" changes line 2 of lib/brake.dart and line 2 of the generated lib/brake.g.dart, read by the app,',
      () {
        late DecisionWorld world;
        late int pageId;
        late List<ReviewEvent> events;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-11-21T08:00:00Z',
            files: {
              'lib/brake.dart': numberedLines(3),
              'lib/brake.g.dart': numberedLines(3),
            },
          );
          await commitChanges(
            repository,
            'feat: Brake harder',
            branch: 'brakes',
            at: '2026-11-21T09:00:00Z',
            files: {
              'lib/brake.dart': numberedLines(3, replaced: {2: 'harder 2'}),
              'lib/brake.g.dart': numberedLines(
                3,
                replaced: {2: 'regenerated 2'},
              ),
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        group(
          'when the app marks lib/brake.g.dart\'s one change, and reads its commit\'s lens as its row shows,',
          () {
            late ReviewState state;

            setUpAll(() async {
              final view = events.first.view!;
              final id = view.files
                  .singleWhere((file) => file.path == 'lib/brake.g.dart')
                  .changes
                  .single
                  .id;
              await world.reviews.mark(pageId, [id], marked: true);
              await world.reviews.commitChanges(pageId, [
                view.commits.single.sha,
              ]);
              await until(
                () => events.any(
                  (event) =>
                      (event.state?.marked.contains(id) ?? false) &&
                      event.state!.commits.single.changes != null,
                ),
              );
              state = events.lastWhere((event) => event.state != null).state!;
            });

            test(
              'then its row stands Generated still, its one change marked, and "feat: Brake harder" counts lib/brake.dart\'s change alone, unmarked.',
              () {
                expect(
                  [
                    rowsOf(state.files),
                    [
                      for (final row in rowsOf(state.commits))
                        (row.$2, row.$3, row.$4),
                    ],
                  ],
                  [
                    [
                      ('lib/brake.dart', ReviewGroup.toReview, 0, 1),
                      ('lib/brake.g.dart', ReviewGroup.generated, 1, 1),
                    ],
                    [(ReviewGroup.toReview, 0, 1)],
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
