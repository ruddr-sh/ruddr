import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show failureOf;
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';

/// A comment on a renamed file's lines goes by the name the file has where it
/// lands, on its removed lines too, as GitHub names it, and is found again by
/// that name (A730; review.md, *What Post review sends*).
void main() {
  withServerpod('A comment on a renamed file', (sessionBuilder, endpoints) {
    const api = PullOnGitHub.api;
    const comments = '$api/pulls/7/comments';

    /// PR acme/rocket-sled#7, whose commit changes line 10 of lib/sled.dart,
    /// 40 lines long, its review not open yet.
    Future<PullOnGitHub> brakes() => pullOnGitHub(
      sessionBuilder,
      author: 'sled-maker',
      description: 'Softer brakes for the hill.',
      commits: [
        (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
      ],
      long: 40,
    );

    /// Pushes a commit over [over], the last of [pull]'s that GitHub lists, [at]
    /// that hour, which renames [from] to [to], its text [text] when given: its
    /// id.
    Future<String> rename(
      PullOnGitHub pull,
      String from,
      String to, {
      required List<String> over,
      required int at,
      String? text,
    }) async {
      final hour = DateTime.utc(2026, 11, 29, at);
      final sha = await commitChanges(
        pull.checkout,
        'refactor: Call it $to',
        branch: 'brakes',
        at: hour.toIso8601String(),
        moves: {from: to},
        files: {to: ?text},
      );
      await pushTo(pull.checkout, pull.bare, sha, 'refs/pull/7/head');
      final shas = [...over, sha];
      final commits = [
        for (final (index, each) in shas.indexed)
          pullCommitShape(
            each,
            parent: index == 0 ? pull.main : shas[index - 1],
            message: 'commit $index',
            author: 'sled-maker',
            at: DateTime.utc(2026, 11, 29, 9 + index),
          ),
      ];
      pull.github
        ..put('$api/pulls/7', {
          ...pull.shape,
          'head': {...pull.shape['head']! as Map<String, Object?>, 'sha': sha},
          'commits': shas.length,
        }, modified: hour)
        ..putList('$api/pulls/7/commits', commits, modified: hour)
        ..putCompare('$api/compare/${over.last}...$sha', {
          ...compareShape(
            base: over.last,
            head: sha,
            behind: 0,
            commits: [commits.last],
          ),
          'files': [
            {'filename': to, 'previous_filename': from, 'status': 'renamed'},
          ],
        }, modified: hour);
      return sha;
    }

    /// Your comment [text] drafted on [lines] at [address].
    Future<void> commentOn(
      PullOnGitHub pull,
      String lines,
      String text, {
      required String address,
    }) => pull.world.reviews.commentOnLines(pull.pageId, lines, address, text);

    /// Posts [pull]'s review with Comment, as its sheet shows it now.
    Future<void> post(PullOnGitHub pull) async {
      final sheet = await pull.world.reviews.postSheet(pull.pageId);
      await pull.world.reviews.post(
        pull.pageId,
        ReviewVerdict.comment,
        '',
        sheet.stamp,
      );
    }

    /// The comments [pull]'s Post sent in its review: their file, line and
    /// side.
    List<String> sentIn(PullOnGitHub pull) => [
      for (final write in pull.github.writes)
        if (write.path == '$api/pulls/7/reviews')
          for (final comment in write.body['comments']! as List<Object?>)
            if (comment case {
              'path': final String path,
              'line': final int line,
              'side': final String side,
            })
              '$path:$line $side',
    ];

    /// What each comment posted from [pull]'s review is on GitHub, by its id
    /// there, once each has one.
    Future<List<int?>> namedIn(PullOnGitHub pull) async {
      late List<PageEntry> posted;
      await until(() async {
        final thread = (await pull.world.pageViewing(
          pull.pageId,
        )).first.thread!;
        posted = [
          for (final entry in thread)
            if (entry.kind == PageEntryKind.posted) entry,
        ];
        return posted.isNotEmpty &&
            posted.every((entry) => entry.github != null);
      }, what: 'each comment posted named');
      return [for (final entry in posted) entry.github];
    }

    group(
      'Given a PR that changes line 10 of lib/sled.dart and renames it to lib/glide.dart, and "Why drop it?" drafted on its removed line 10, by its name at the base,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakes();
          await rename(
            pull,
            'lib/sled.dart',
            'lib/glide.dart',
            over: [pull.head],
            at: 10,
          );
          await pull.open();
          await pull.readByDevice();
          await commentOn(
            pull,
            'lib/sled.dart:10',
            'Why drop it?',
            address: pull.main,
          );
        });

        group('when you Post it with Comment,', () {
          late List<int?> named;

          setUpAll(() async {
            await post(pull);
            named = await namedIn(pull);
          });

          test(
            'then GitHub gets it on line 10 of lib/glide.dart, on the base\'s side (A730).',
            () {
              expect(sentIn(pull), ['lib/glide.dart:10 LEFT']);
            },
          );

          test(
            'then it is found on GitHub as the comment it is (A730).',
            () {
              expect(named, [isNotNull]);
            },
          );
        });
      },
    );

    group(
      'Given a PR that renames lib/sled.dart to lib/glide.dart and changes nothing in it, and "Why move it?" drafted on its line 10 at the base,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakes();
          await rename(
            pull,
            'lib/sled.dart',
            'lib/glide.dart',
            over: [pull.head],
            at: 10,
            text: numberedLines(40),
          );
          await pull.open();
          await pull.readByDevice();
          await commentOn(
            pull,
            'lib/sled.dart:10',
            'Why move it?',
            address: pull.main,
          );
        });

        test(
          'when Post\'s sheet opens, '
          'then it names it in lib/glide.dart, as one GitHub shows no line of (A730).',
          () async {
            final sheet = await pull.world.reviews.postSheet(pull.pageId);

            expect(
              [
                for (final comment in sheet.review.comments)
                  '${comment.path}:${comment.line} ${comment.outside}',
              ],
              ['lib/glide.dart:10 true'],
            );
          },
        );
      },
    );

    group(
      'Given a PR that changes line 10 of lib/sled.dart and renames it to lib/glide.dart, "Why drop it?" drafted on its removed line 10 and "Name it." on line 10 of lib/glide.dart,',
      () {
        late PullOnGitHub pull;
        late String glide;

        setUp(() async {
          pull = await brakes();
          glide = await rename(
            pull,
            'lib/sled.dart',
            'lib/glide.dart',
            over: [pull.head],
            at: 10,
          );
          await pull.open();
          await pull.readByDevice();
          await commentOn(
            pull,
            'lib/sled.dart:10',
            'Why drop it?',
            address: pull.main,
          );
          await commentOn(
            pull,
            'lib/glide.dart:10',
            'Name it.',
            address: glide,
          );
        });

        test(
          'when a push renames it again, to lib/runner.dart, and you Post them on the commit they were written on, '
          'then GitHub gets both in lib/glide.dart, its name there (A730).',
          () async {
            await rename(
              pull,
              'lib/glide.dart',
              'lib/runner.dart',
              over: [pull.head, glide],
              at: 11,
            );

            await post(pull);

            expect(
              (
                on: pull.github.writes.single.body['commit_id'],
                sent: (sentIn(pull)..sort()).join(', '),
              ),
              (
                on: glide,
                sent: 'lib/glide.dart:10 LEFT, lib/glide.dart:10 RIGHT',
              ),
            );
          },
        );

        test(
          'when a push renames it again, to lib/runner.dart, "And here." is drafted on line 11 of that, and you Post them, '
          'then GitHub gets all three in lib/runner.dart (A730).',
          () async {
            final runner = await rename(
              pull,
              'lib/glide.dart',
              'lib/runner.dart',
              over: [pull.head, glide],
              at: 11,
            );
            // The review takes the push as Post's sheet opens.
            await pull.world.reviews.postSheet(pull.pageId);
            await commentOn(
              pull,
              'lib/runner.dart:11',
              'And here.',
              address: runner,
            );

            await post(pull);

            expect(
              sentIn(pull),
              unorderedEquals([
                'lib/runner.dart:10 LEFT',
                'lib/runner.dart:10 RIGHT',
                'lib/runner.dart:11 RIGHT',
              ]),
            );
          },
        );
      },
    );

    group(
      'Given a PR that changes line 10 of lib/sled.dart and renames it to lib/glide.dart, and your single comment "Why drop it?" on its removed line 10, whose answer was lost, and which GitHub holds as 311 on lib/sled.dart, its name at the base,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakes();
          final glide = await rename(
            pull,
            'lib/sled.dart',
            'lib/glide.dart',
            over: [pull.head],
            at: 10,
          );
          await pull.open();
          await pull.readByDevice();
          pull.github.loseNextAnswer(comments, taken: true);
          await failureOf(
            () => pull.world.reviews.commentOnLinesNow(
              pull.pageId,
              'lib/sled.dart:10',
              pull.main,
              'Why drop it?',
              sendId: 's1',
            ),
          );
          pull.github.putList(comments, [
            reviewCommentShape(
              id: 311,
              review: 9001,
              who: 'you',
              at: DateTime.utc(2026, 11, 29, 12),
              body: 'Why drop it?',
              path: 'lib/sled.dart',
              line: 10,
              side: 'LEFT',
              commit: glide,
              repository: PullOnGitHub.repository,
              number: PullOnGitHub.number,
            ),
          ], modified: DateTime.utc(2026, 11, 29, 13));
        });

        group('when Post\'s sheet opens,', () {
          late ReviewPostSheet sheet;
          late List<int?> named;

          setUpAll(() async {
            sheet = await pull.world.reviews.postSheet(pull.pageId);
            named = await namedIn(pull);
          });

          test(
            'then it is found on GitHub once, as 311, and no draft waits (A730).',
            () {
              expect(
                (drafts: sheet.review.comments.length, named: named.join(', ')),
                (drafts: 0, named: '311'),
              );
            },
          );
        });
      },
    );

    group(
      'Given a PR that changes line 10 of lib/sled.dart, renames it to lib/glide.dart and then to lib/runner.dart, and rider\'s threads on GitHub on its line 10, written at the first rename: 501 on the removed line and 502 on the added one, by lib/glide.dart, and 503 on the removed line, by lib/sled.dart,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakes();
          final glide = await rename(
            pull,
            'lib/sled.dart',
            'lib/glide.dart',
            over: [pull.head],
            at: 10,
          );
          await rename(
            pull,
            'lib/glide.dart',
            'lib/runner.dart',
            over: [pull.head, glide],
            at: 11,
          );
          Map<String, Object?> riders(
            int id, {
            required String path,
            required String side,
          }) => reviewCommentShape(
            id: id,
            review: 9002,
            who: 'rider',
            at: DateTime.utc(2026, 11, 29, 10),
            body: 'Why drop it?',
            path: path,
            line: 10,
            side: side,
            commit: glide,
            repository: PullOnGitHub.repository,
            number: PullOnGitHub.number,
          );
          pull.github.putList(comments, [
            riders(501, path: 'lib/glide.dart', side: 'LEFT'),
            riders(502, path: 'lib/glide.dart', side: 'RIGHT'),
            riders(503, path: 'lib/sled.dart', side: 'LEFT'),
          ], modified: DateTime.utc(2026, 11, 29, 12));
          await pull.open();
        });

        test(
          'when a device reads the review, '
          'then each thread is on line 10 of lib/runner.dart, its name today, on its own side (A730).',
          () async {
            final events = await pull.readByDevice();

            final threads = events
                .lastWhere((event) => event.kind == ReviewEventKind.github)
                .github!
                .threads;
            expect(
              [
                for (final thread in threads)
                  '${thread.id} ${thread.path}:${thread.line} ${thread.side.name}',
              ],
              unorderedEquals([
                '501 lib/runner.dart:10 base',
                '502 lib/runner.dart:10 head',
                '503 lib/runner.dart:10 base',
              ]),
            );
          },
        );
      },
    );

    group(
      'Given a PR that changes line 10 of lib/sled.dart and renames it to lib/glide.dart, whose thread keeps "Why drop it?" posted before on its removed line 10, by the review it went in, 9001, and GitHub holding it on lib/glide.dart,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakes();
          final glide = await rename(
            pull,
            'lib/sled.dart',
            'lib/glide.dart',
            over: [pull.head],
            at: 10,
          );
          await pull.open();
          await pull.readByDevice();
          await commentOn(
            pull,
            'lib/sled.dart:10',
            'Why drop it?',
            address: pull.main,
          );
          final file = File(
            '${pull.world.pageFolderOf(pull.first, PullOnGitHub.topic)}/thread.jsonl',
          );
          await file.writeAsString(
            '${jsonEncode({'kind': 'posted', 'at': '2026-11-29T12:00:00.000Z', 'note': 'n1', 'sent': 'n2', 'github': 9001, 'url': '${PullOnGitHub.url}#pullrequestreview-9001'})}\n',
            mode: FileMode.append,
          );
          pull.github.putList(comments, [
            reviewCommentShape(
              id: 311,
              review: 9001,
              who: 'you',
              at: DateTime.utc(2026, 11, 29, 12),
              body: 'Why drop it?',
              path: 'lib/glide.dart',
              line: 10,
              side: 'LEFT',
              commit: glide,
              repository: PullOnGitHub.repository,
              number: PullOnGitHub.number,
            ),
          ], modified: DateTime.utc(2026, 11, 29, 13));
        });

        test(
          'when the server starts on this version and a device reads the review, '
          'then the comment is that one (A730).',
          () async {
            await pull.world.restart();
            await pull.readByDevice();

            expect(await namedIn(pull), [311]);
          },
        );
      },
    );

    group(
      'Given a PR that changes line 10 of lib/sled.dart and renames it to lib/glide.dart, no note on it,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await brakes();
          await rename(
            pull,
            'lib/sled.dart',
            'lib/glide.dart',
            over: [pull.head],
            at: 10,
          );
          await pull.open();
          await pull.readByDevice();
        });

        /// Its agent's note on [on] at the base, and its draft there for
        /// GitHub: the file and the line Post's sheet sends it to.
        Future<String> draftedBy(String on) async {
          await pull.world.pages.openNote(
            pull.first.token,
            PullOnGitHub.topic,
            on: on,
            at: pull.main,
            markdown: 'Was it used?',
          );
          await pull.world.pages.draft(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'Was it used?',
          );
          final sheet = await pull.world.reviews.postSheet(pull.pageId);
          final comment = sheet.review.comments.single;
          return '${comment.path}:${comment.line} ${comment.side.name}';
        }

        test(
          'when its agent drafts a comment on the removed line 10 by lib/sled.dart, its name at the base, '
          'then the sheet has it on line 10 of lib/glide.dart, on the base\'s side (A730).',
          () async {
            final drafted = await draftedBy('lib/sled.dart:10');

            expect(drafted, 'lib/glide.dart:10 base');
          },
        );

        test(
          'when its agent drafts a comment on the removed line 10 by lib/glide.dart, its name at the head, '
          'then the sheet has it there too (A730).',
          () async {
            final drafted = await draftedBy('lib/glide.dart:10');

            expect(drafted, 'lib/glide.dart:10 base');
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
