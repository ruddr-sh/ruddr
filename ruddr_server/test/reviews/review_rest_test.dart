import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../github/support/fake_github.dart';
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's language servers rest with its chat (S116, S161; review.md,
/// Built in Ruddr; SPEC §27, D15): stopped, by their pids, as its chat
/// pauses, and started again at the next need; warm for their quiet as the
/// app closes it or its agent drops it. Here the language is sled, served
/// by the tests' fake server, which logs its starts and exits.
void main() {
  withServerpod('A review\'s servers at rest', (sessionBuilder, _) {
    late Directory scratch;
    late String log;
    late DecisionWorld world;
    late Teammate first;
    late int pageId;
    late StreamSubscription<ReviewEvent> viewing;
    late int pid;
    late String repository;

    /// The world, its decisions following the chats as the server's do,
    /// and the review of the branch "bleed", whose commit makes "slow" in
    /// lib/sled.sled return "bled" rather than 1, the app [viewing] it and
    /// showing lib/sled.sled, its code read by the server whose pid is
    /// [pid].
    Future<void> reviewRead({
      required String branch,
      required String before,
      required String after,
    }) async {
      scratch = await Directory.systemTemp.createTemp('sled.');
      addTearDown(() => scratch.delete(recursive: true));
      log = '${scratch.path}/server.log';
      world = await DecisionWorld.start(
        sessionBuilder,
        typesNotes: true,
        languages: Languages([sledLanguage(log)]),
      );
      repository = await gitRepository(name: 'sled');
      await commitChanges(
        repository,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-15T08:00:00Z',
        files: {'lib/sled.sled': before},
      );
      await commitChanges(
        repository,
        'feat: Bleed the brakes',
        branch: branch,
        at: '2026-11-15T09:00:00Z',
        files: {'lib/sled.sled': after},
      );
      first = await world.coordinatorInRepository(repository);
      pageId = (await world.reviews.openForChat(first.chatId)).id!;
      final events = <ReviewEvent>[];
      viewing = world.reviews.get(pageId).listen(events.add);
      addTearDown(() => viewing.cancel());
      await until(() => events.isNotEmpty, within: const Duration(seconds: 30));
      await world.reviews.code(pageId, 'lib/sled.sled');
      pid = int.parse(
        serverLines(
          log,
        ).firstWhere((line) => line.startsWith('start ')).split(' ')[1],
      );
    }

    /// The documents review [pageId]'s server holds open, and the folders
    /// its workspace holds, under its bases' folder.
    (List<String>, List<String>) inBases() {
      final bases = '${world.directory}/reviews/bases/$pageId/';
      final server =
          world.decisions.servers.serving(repository).single
              as LspLanguageServer;
      return (
        [
          for (final uri in server.opened)
            if (Uri.parse(uri).toFilePath().startsWith(bases)) uri,
        ],
        [
          for (final folder in server.folders)
            if (folder.startsWith(bases)) folder,
        ],
      );
    }

    /// The servers the fake logged starting, by their pids, in order.
    List<String> started() => [
      for (final line in serverLines(log))
        if (line.startsWith('start ')) line.split(' ')[1],
    ];

    group(
      'Given the review of the branch of a chat, its lib/sled.sled shown, its code read by sled\'s server,',
      () {
        setUp(
          () => reviewRead(
            branch: 'bleed',
            before: 'fn slow(grip) {\n  return 1\n}\n',
            after: 'fn slow(grip) {\n  return "bled"\n}\n',
          ),
        );

        test(
          'when Machine asks the reviews for their language servers, '
          'then sled\'s is the review review-bleed\'s, by its pid.',
          () {
            expect(world.reviews.languageServers, {
              pid: ['review-bleed'],
            });
          },
        );

        test(
          'when its chat pauses, '
          'then its server is told to exit, by its pid, and ends.',
          () async {
            await world.pause(first, session: 's116-paused');
            await until(() => !runs(pid), within: const Duration(seconds: 30));

            expect(serverLines(log).last, 'exit $pid');
          },
        );

        test(
          'when the app asks for a hover on "slow" at the head, '
          'then no folder of its base is written, a head\'s ask needing none.',
          () async {
            await world.reviews.hover(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              1,
              4,
            );

            expect(
              Directory(
                '${world.directory}/reviews/bases/$pageId',
              ).existsSync(),
              isFalse,
            );
          },
        );

        test(
          'when the app closes it, opens it again and asks for a hover on "slow" at the head, '
          'then the same server answers, warm, none started again.',
          () async {
            await viewing.cancel();
            final again = world.reviews.get(pageId).listen((_) {});
            addTearDown(again.cancel);
            final hover = await world.reviews.hover(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              1,
              4,
            );

            expect(
              [hover, started()],
              [
                '```sled\nfn slow\n```',
                ['$pid'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch of a chat, its lib/sled.sled shown, its code read by sled\'s server, and a hover on "slow" asked at its base, which wrote its base\'s folder,',
      () {
        late Directory bases;
        late bool written;
        late (List<String>, List<String>) served;

        setUp(() async {
          await reviewRead(
            branch: 'bleed',
            before: 'fn slow(grip) {\n  return 1\n}\n',
            after: 'fn slow(grip) {\n  return "bled"\n}\n',
          );
          await world.reviews.hover(
            pageId,
            'lib/sled.sled',
            ReviewSide.base,
            1,
            4,
          );
          bases = Directory('${world.directory}/reviews/bases/$pageId');
          written = bases.existsSync();
          served = inBases();
        });

        group('when its agent drops it,', () {
          setUp(() async {
            await world.pages.drop(first.token, topic: 'review-bleed');
            await until(
              () => !bases.existsSync(),
              within: const Duration(seconds: 30),
            );
          });

          test(
            'then the folder its base was read from, in the server\'s data directory, goes.',
            () {
              expect((written, bases.existsSync()), (true, false));
            },
          );

          test(
            'then its base\'s document, open in its server, closes, and its folder leaves the server\'s workspace.',
            () {
              final (documents, folders) = inBases();

              expect(
                [served.$1.length, served.$2.length, documents, folders],
                [1, 1, isEmpty, isEmpty],
              );
            },
          );

          test('then its server runs on, warm for its quiet.', () {
            expect(
              [runs(pid), started()],
              [
                true,
                ['$pid'],
              ],
            );
          });
        });
      },
    );

    group(
      'Given the review of the branch "work", two commits beyond main making "slow" in lib/sled.sled return 2, then 3, a device following it, and a hover on "slow" asked at its base, which wrote its base\'s folder and opened its document in sled\'s server,',
      () {
        late List<ReviewEvent> following;
        late String firstCommit;
        late (List<String>, List<String>) served;

        setUp(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage('${scratch.path}/server.log')]),
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': 'fn slow(grip) {\n  return 1\n}\n'},
          );
          firstCommit = await commitChanges(
            repository,
            'feat: Return 2',
            branch: 'work',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': 'fn slow(grip) {\n  return 2\n}\n'},
          );
          await commitChanges(
            repository,
            'feat: Return 3',
            branch: 'work',
            at: '2026-11-15T10:00:00Z',
            files: {'lib/sled.sled': 'fn slow(grip) {\n  return 3\n}\n'},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          following = await world.reviewViewing(pageId);
          await world.reviews.hover(
            pageId,
            'lib/sled.sled',
            ReviewSide.base,
            1,
            4,
          );
          served = inBases();
        });

        group(
          'when main takes "feat: Return 2", the device is told the new base, and a hover on "slow" is asked at it,',
          () {
            late List<String> documents;
            late List<String> folders;
            late String newBase;

            setUp(() async {
              await gitIn(repository, ['branch', '-f', 'main', firstCommit]);
              await until(
                () => following.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view?.base == firstCommit,
                ),
                within: const Duration(seconds: 30),
              );
              await world.reviews.hover(
                pageId,
                'lib/sled.sled',
                ReviewSide.base,
                1,
                4,
              );
              (documents, folders) = inBases();
              newBase = '${world.directory}/reviews/bases/$pageId/$firstCommit';
            });

            test(
              'then the old base\'s document closes and its folder leaves the server\'s workspace, the new base\'s alone held.',
              () {
                expect(
                  [
                    served.$2.single == newBase,
                    documents,
                    folders,
                  ],
                  [
                    false,
                    [Uri.file('$newBase/lib/sled.sled').toString()],
                    [newBase],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch of a chat, its lib/sled.sled shown, its code read by sled\'s server, its chat paused since and its server ended,',
      () {
        setUpAll(() async {
          await reviewRead(
            branch: 'bleed',
            before: 'fn slow(grip) {\n  return 1\n}\n',
            after: 'fn slow(grip) {\n  return "bled"\n}\n',
          );
          await world.pause(first, session: 's116-paused');
          await until(() => !runs(pid), within: const Duration(seconds: 30));
        });

        group('when the app asks for a hover on "slow" at the head,', () {
          late String? hover;

          setUpAll(() async {
            hover = await world.reviews.hover(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              1,
              4,
            );
          });

          test('then it is the server\'s Markdown.', () {
            expect(hover, '```sled\nfn slow\n```');
          });

          test('then a server of its own started again for it.', () {
            expect(started(), ['$pid', isNot('$pid')]);
          });
        });
      },
    );

    group(
      'Given the review of the branch "bleed" of a chat, followed by a device, its map read and none of its code, and sled\'s server started for Files in the same worktree,',
      () {
        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log)]),
          );
          repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': 'fn slow(grip) {\n  return 1\n}\n'},
          );
          await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': 'fn slow(grip) {\n  return "bled"\n}\n'},
          );
          first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          await world.reviewViewing(pageId);
          // As Files asks the pool for a hover in its worktree.
          await world.decisions.servers.asking<void>(
            repository,
            'lib/sled.sled',
            holder: 'files:$repository',
            (server) => server.reading(
              Uri.file('$repository/lib/sled.sled').toString(),
              'fn slow(grip) {\n  return "bled"\n}\n',
              () async {},
            ),
          );
          pid = int.parse(started().single);
        });

        test(
          'when Machine asks the reviews for their language servers, '
          'then sled\'s, still running, is none of theirs.',
          () {
            expect(runs(pid), isTrue);
            expect(world.reviews.languageServers, isEmpty);
          },
        );
      },
    );

    group(
      'Given your PR acme/sled#7, whose commit makes "slow" in lib/sled.sled return "bled" rather than 1, its review opened by chat desk, followed by a device, its code read by sled\'s server, and a second chat beside desk,',
      () {
        late Teammate second;

        setUpAll(() async {
          scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          repository = await gitRepository(name: 'sled');
          final main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.sled': 'fn slow(grip) {\n  return 1\n}\n'},
          );
          final bled = await commitChanges(
            repository,
            'feat: Bleed the brakes',
            branch: 'bleed',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/sled.sled': 'fn slow(grip) {\n  return "bled"\n}\n'},
          );
          final bare = await bareRepository();
          await pushTo(repository, bare, main, 'refs/heads/main');
          await pushTo(repository, bare, bled, 'refs/pull/7/head');
          final gh = await FakeGh.make(token: 'gho_reviews');
          final github = await FakeGitHub.start(
            token: 'gho_reviews',
            login: 'you',
          );
          github
            ..put('/repos/acme/sled/pulls/7', {
              'number': 7,
              'title': 'Bleed the brakes',
              'user': gitHubUser('you'),
              'head': {
                'sha': bled,
                'ref': 'bleed',
                'repo': {'clone_url': bare},
              },
              'base': {
                'sha': main,
                'ref': 'main',
                'repo': {'clone_url': bare},
              },
            }, modified: DateTime.utc(2026, 11, 15, 9))
            ..putList(
              '/repos/acme/sled/pulls/7/commits',
              [],
              modified: DateTime.utc(2026, 11, 15, 9),
            );
          world = await DecisionWorld.start(
            sessionBuilder,
            github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
            languages: Languages([sledLanguage(log)]),
          );
          first = await world.coordinatorOf('desk');
          second = await world.coordinatorBeside(first);
          await world.reviews.openFor(
            first.token,
            'https://github.com/acme/sled/pull/7',
          );
          pageId = (await world.pageRowsOf(first)).single.id!;
          await world.reviewViewing(pageId);
          await world.reviews.code(pageId, 'lib/sled.sled');
          pid = int.parse(started().single);
        });

        group(
          'when the second chat opens the same PR\'s review, which moves to it,',
          () {
            late String line;
            late Map<int, List<String>> named;

            setUpAll(() async {
              line = await world.reviews.openFor(
                second.token,
                'https://github.com/acme/sled/pull/7',
              );
              named = world.reviews.languageServers;
            });

            test('then its open says it moved here.', () {
              expect(line, 'pr-sled-7 · review · moved here');
            });

            test(
              'then Machine still names sled\'s server, still running, by the review it serves, whichever chat holds it.',
              () {
                expect(named, {
                  pid: ['pr-sled-7'],
                });
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
