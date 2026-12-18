import 'dart:async';
import 'dart:convert';

import 'package:pool/pool.dart';
import 'package:ruddr_server/src/files_at_once.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/noting_git.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/files_read.dart';
import '../state/support/held_folders.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// A decision or a page as a chat's model holds it, read in its own time
/// (S352): taken between two writes, it reads its files as the first left
/// them, the next write waiting for it, never its row as one write left it
/// with its thread or its version as the next did; decisions read together
/// are each given once they're read, whatever the others wait for
/// (chat-open/p1 A), git reading their commits in few runs; and a chat's
/// lines read their threads within the server's bound on the files read at once,
/// as the models' reads do. The pages and questions are made up.
void main() {
  withServerpod(
    'A decision\'s or a page\'s read for a chat',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in the git repository "app" whose page plan is at v1, '
        'and a read of plan as its chat\'s model holds it, waiting at its thread,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late ChatPageState? before;
          late HeldFiles held;
          late Future<ChatPageState?> reading;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'plan.html', '<p>Plan</p>');
            await world.decisions.pages.open(
              chat.token,
              file: '$repository/plan.html',
              topic: 'plan',
            );
            final plan = (await world.pageRowsOf(chat)).single;
            before = await world.decisions.pages.standing(plan.id!);
            await writeIn(repository, 'plan.html', '<p>Plan, v2</p>');
            held = HeldFiles(
              (path) => path.endsWith('/${plan.folder}/thread.jsonl'),
            );
            reading = held.run(
              () => world.decisions.pages.standing(plan.id!),
            );
            await untilDone(held.reached, 'plan\'s read held at its thread');
            addTearDown(held.open);
          });

          group(
            'when its agent publishes plan\'s v2, '
            'and the read goes on once the publish waits for it or has published,',
            () {
              late ChatPageState? read;
              late String published;

              setUpAll(() async {
                var done = false;
                final publishing = world.decisions.pages
                    .publish(chat.token, topic: 'plan')
                    .whenComplete(() => done = true);
                await until(
                  () =>
                      done ||
                      world.logLines.contains(
                        'a write waits for the read of decisions and pages '
                        'under way',
                      ),
                  what: 'the publish to wait for the read or to publish',
                );
                held.open();
                read = await reading;
                published = await publishing;
              });

              test(
                'then the read holds plan as v1 left it, as the read before it did.',
                () {
                  expect(
                    jsonEncode(read?.toJson()),
                    jsonEncode(before?.toJson()),
                  );
                },
              );

              test('then the publish comes after it, at v2.', () {
                expect(published, 'plan · v2');
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose question "Which way?" is at v1, '
        'and a read of it as its chat\'s model holds it, waiting at its thread,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late ChatDecision? before;
          late HeldFiles held;
          late Future<ChatDecision?> reading;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            chat = await world.coordinatorOf('app');
            await world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
            );
            final way = (await world.rowsOf(chat)).single;
            before = await world.decisions.standing(way.id!);
            held = HeldFiles(
              (path) => path.endsWith('/${way.folder}/thread.jsonl'),
            );
            reading = held.run(() => world.decisions.standing(way.id!));
            await untilDone(held.reached, 'the read held at its thread');
            addTearDown(held.open);
          });

          group(
            'when its agent patches its option B, '
            'and the read goes on once the patch waits for it or has patched,',
            () {
              late ChatDecision? read;
              late String patched;

              setUpAll(() async {
                var done = false;
                final patching = world.decisions
                    .patch(
                      chat.token,
                      'shell/p1',
                      'B',
                      '## B. Right, docked\nIn the side panel.\n',
                    )
                    .whenComplete(() => done = true);
                await until(
                  () =>
                      done ||
                      world.logLines.contains(
                        'a write waits for the read of decisions and pages '
                        'under way',
                      ),
                  what: 'the patch to wait for the read or to patch',
                );
                held.open();
                read = await reading;
                patched = await patching;
              });

              test(
                'then the read holds "Which way?" as v1 left it, as the read before it did.',
                () {
                  expect(
                    jsonEncode(read?.toJson()),
                    jsonEncode(before?.toJson()),
                  );
                },
              );

              test('then the patch comes after it, at v2.', () {
                expect(patched, 'shell/p1 · v2 · block B');
              });
            },
          );
        },
      );

      group(
        'Given a coordinator in the git repository "app" whose question "Which way?" is linked to the commit "Speed the parser", and "Which size?" to "Trim the lines", '
        'and both being read together as its chat\'s model holds them, "Which way?" waiting at its thread,',
        () {
          late HeldFiles held;
          late Future<ChatDecision?> way;
          late Future<ChatDecision?> size;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            final chat = await world.coordinatorInRepository(repository);
            for (final (code, markdown, subject) in [
              ('p1', '# Which way?\n## A. Left {rec}', 'Speed the parser'),
              ('p2', '# Which size?\n## A. Small {rec}', 'Trim the lines'),
            ]) {
              await world.decisions.open(
                chat.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: markdown,
              );
              await world.decisions.link(chat.token, 'shell/$code', [
                await commitIn(repository, subject, branch: 'main'),
              ]);
            }
            final rows = {
              for (final row in await world.rowsOf(chat)) row.code: row,
            };
            held = HeldFiles(
              (path) => path.endsWith('/${rows['p1']!.folder}/thread.jsonl'),
            );
            addTearDown(held.open);
            held.run(() {
              final read = world.decisions.standingsTogether();
              way = read(rows['p1']!.id!);
              size = read(rows['p2']!.id!);
            });
            await untilDone(held.reached, '"Which way?" held at its thread');
          });

          group('when "Which way?" goes on once "Which size?" is given,', () {
            late List<String> given;

            setUpAll(() async {
              given = [];
              Future<void> note(Future<ChatDecision?> read) async {
                final decision = await read;
                given.add(
                  '${decision?.decision.question} '
                  '${decision?.version.commits?.single.subject}',
                );
              }

              final wayGiven = note(way);
              await untilDone(note(size), '"Which size?" given');
              held.open();
              await untilDone(wayGiven, '"Which way?" given');
            });

            test(
              'then "Which size?" came first, with "Trim the lines", then "Which way?", with "Speed the parser" (chat-open/p1 A).',
              () {
                expect(given, [
                  'Which size? Trim the lines',
                  'Which way? Speed the parser',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in the git repository "app" with six questions, "Question 1?" to "Question 6?", each linked to a commit of its own, "Commit 1" to "Commit 6", '
        'and a server whose git waits while held as it reads their commits,',
        () {
          late NotingGit git;
          late DecisionWorld world;
          late List<Decision> rows;
          late List<String> commits;

          setUpAll(() async {
            git = await NotingGit.make();
            addTearDown(git.open);
            world = await DecisionWorld.start(sessionBuilder, git: git.path);
            final repository = await gitRepository(name: 'app');
            final chat = await world.coordinatorInRepository(repository);
            commits = [];
            for (var number = 1; number <= 6; number++) {
              await world.decisions.open(
                chat.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: '# Question $number?\n## A. Yes {rec}',
              );
              final commit = await commitIn(
                repository,
                'Commit $number',
                branch: 'main',
              );
              await world.decisions.link(chat.token, 'shell/p$number', [
                commit,
              ]);
              commits.add(commit);
            }
            rows = await world.rowsOf(chat);
            await git.hold('--no-walk=unsorted');
          });

          group(
            'when the six are read together as its chat\'s model holds them, '
            'and git goes on once the files of each are read,',
            () {
              late List<String> runs;
              late List<ChatDecision?> read;

              setUpAll(() async {
                final before = git.noted.length;
                final reads = world.decisions.standingsTogether();
                final reading = Future.wait([
                  for (final row in rows) reads(row.id!),
                ]);
                await until(
                  () => git.noted.length > before,
                  what: 'git held at their commits',
                );
                // A write waits for the files read before it (S352).
                await untilDone(
                  world.decisions.note(
                    rows.first.id!,
                    version: 1,
                    pin: 'q',
                    text: 'Sure?',
                  ),
                  'a write after the files of each',
                );
                await git.open();
                read = await untilDone(reading, 'the six read');
                runs = [
                  for (final call in git.noted.skip(before))
                    if (call.contains('--no-walk=unsorted')) call,
                ];
              });

              test(
                'then git read each commit once, in fewer runs than questions (S352).',
                () {
                  expect(
                    [
                      for (final run in runs)
                        for (final commit in commits)
                          if (run.contains(commit)) commit,
                    ],
                    unorderedEquals(commits),
                  );
                  expect(runs.length, lessThan(rows.length));
                },
              );

              test('then each question holds its own commit.', () {
                expect(
                  {
                    for (final decision in read)
                      decision!.decision.question: [
                        for (final commit in decision.version.commits!)
                          commit.subject,
                      ],
                  },
                  {
                    'Question 1?': ['Commit 1'],
                    'Question 2?': ['Commit 2'],
                    'Question 3?': ['Commit 3'],
                    'Question 4?': ['Commit 4'],
                    'Question 5?': ['Commit 5'],
                    'Question 6?': ['Commit 6'],
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose questions "Which way?" and "Which color?" are open, '
        'and a server whose bound on the files read at once counts the places it gives,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late _CountedBound bound;

          setUpAll(() async {
            bound = _CountedBound();
            world = await DecisionWorld.start(sessionBuilder, files: bound);
            chat = await world.coordinatorOf('app');
            for (final markdown in [
              '# Which way?\n## A. Left {rec}\n## B. Right',
              '# Which color?\n## A. Blue {rec}\n## B. Green',
            ]) {
              await world.decisions.open(
                chat.token,
                topic: 'shell',
                kind: DecisionKind.one,
                waits: true,
                markdown: markdown,
              );
            }
          });

          group('when its chat\'s lines are read,', () {
            late FilesRead read;

            setUpAll(() async {
              read = FilesRead(noting: () => bound.given);
              await read.run(() => world.decisions.chatLinesOf(chat.chatId));
            });

            test(
              'then each question\'s thread is read in a place the bound gave.',
              () {
                expect(
                  read.notedAt((path) => path.endsWith('/thread.jsonl')),
                  [greaterThan(0), greaterThan(0)],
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

/// The server's bound on the files read at once ([filesBound]), counting
/// the places it has given that are still taken.
final class _CountedBound extends Pool {
  _CountedBound() : super(filesAtOnce);

  /// The places given and not given back yet.
  var given = 0;

  @override
  Future<T> withResource<T>(FutureOr<T> Function() callback) =>
      super.withResource(() async {
        given++;
        try {
          return await callback();
        } finally {
          given--;
        }
      });
}
