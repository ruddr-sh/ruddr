import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';

/// The pictures of a review's Markdown file (S946; review.md, *A Markdown file
/// reads as its page*): each read from git, as it was at an end of the review, or
/// at a commit of its history. They're made up, a few words for bytes.
void main() {
  withServerpod(
    'A picture in a review\'s Markdown',
    (
      sessionBuilder,
      endpoints,
    ) {
      const guide = 'docs/guide.md';

      /// The picture at [address] of the file at [from] in review [pageId], as its
      /// repository was at [at], as `reviews.picture` gives it.
      Future<ReviewPicture?> picture(
        int pageId,
        String address, {
        required String at,
        String from = guide,
        String? has,
      }) => endpoints.reviews.picture(
        asOwner(sessionBuilder),
        pageId,
        from,
        at,
        address,
        has: has,
      );

      /// The words [picture]'s bytes are; null for none.
      String? wordsOf(ReviewPicture? picture) => switch (picture?.bytes) {
        final bytes? => utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
        null => null,
      };

      group(
        'Given the review of a branch that changes docs/pier.png from "old pier" to "new pier", adds docs/buoy.webp and removes docs/mast.jpg, and leaves docs/tide.gif,',
        () {
          late int pageId;
          late String base;
          late String head;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            final repository = await gitRepository(name: 'harbor');
            base = await commitChanges(
              repository,
              'docs: Draw the harbor',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {
                guide: '# Guide\n',
                'docs/pier.png': 'old pier',
                'docs/mast.jpg': 'a mast',
                'docs/tide.gif': 'a tide',
              },
            );
            head = await commitChanges(
              repository,
              'docs: Draw it again',
              branch: 'again',
              at: '2026-11-15T09:00:00Z',
              files: {
                'docs/pier.png': 'new pier',
                'docs/buoy.webp': 'a buoy',
                'docs/mast.jpg': null,
              },
            );
            final chat = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          });

          group('when pier.png is asked at both ends,', () {
            late ReviewPicture? before;
            late ReviewPicture? after;

            setUpAll(() async {
              before = await picture(pageId, 'pier.png', at: base);
              after = await picture(pageId, 'pier.png', at: head);
            });

            test('then each end\'s is its own.', () {
              expect(
                [wordsOf(before), wordsOf(after)],
                ['old pier', 'new pier'],
              );
            });

            test('then each says its path, its type and how big it is.', () {
              expect(
                [
                  for (final each in [before, after])
                    (each?.path, each?.type, each?.size),
                ],
                [
                  ('docs/pier.png', 'image/png', 8),
                  ('docs/pier.png', 'image/png', 8),
                ],
              );
            });

            test('then their blobs tell it changed.', () {
              expect(after?.blob, isNot(before?.blob));
            });
          });

          test(
            'when buoy.webp, which the branch adds, is asked at both ends, '
            'then the head alone has it.',
            () async {
              final before = await picture(
                pageId,
                'buoy.webp',
                at: base,
              );
              final after = await picture(
                pageId,
                'buoy.webp',
                at: head,
              );

              expect([before, wordsOf(after)], [null, 'a buoy']);
            },
          );

          test(
            'when mast.jpg, which the branch removes, is asked at both ends, '
            'then the base alone has it.',
            () async {
              final before = await picture(
                pageId,
                'mast.jpg',
                at: base,
              );
              final after = await picture(
                pageId,
                'mast.jpg',
                at: head,
              );

              expect([wordsOf(before), after], ['a mast', null]);
            },
          );

          test(
            'when tide.gif is asked at the head, then at the base by a caller that has the head\'s, '
            'then the base\'s is the same one, its bytes left out.',
            () async {
              final after = await picture(
                pageId,
                'tide.gif',
                at: head,
              );
              final before = await picture(
                pageId,
                'tide.gif',
                at: base,
                has: after?.blob,
              );

              expect(
                [wordsOf(after), before?.blob, before?.size, before?.bytes],
                ['a tide', after?.blob, 6, null],
              );
            },
          );

          test(
            'when pier.png is asked at the base by a caller that has the head\'s, '
            'then its own bytes come.',
            () async {
              final after = await picture(
                pageId,
                'pier.png',
                at: head,
              );
              final before = await picture(
                pageId,
                'pier.png',
                at: base,
                has: after?.blob,
              );

              expect(wordsOf(before), 'old pier');
            },
          );
        },
      );

      test(
        'Given a review the app shows at the head where docs/pier.png is "first pier", '
        'when a push makes it "second pier", and the page still shown at the first head asks for it once the server has read the push, '
        'then the first one comes.',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'harbor');
          await commitChanges(
            repository,
            'docs: Start the guide',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {guide: '# Guide\n'},
          );
          final first = await commitChanges(
            repository,
            'docs: Draw the pier',
            branch: 'pier',
            at: '2026-11-15T09:00:00Z',
            files: {'docs/pier.png': 'first pier'},
          );
          final chat = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          final told = await world.reviewViewing(pageId);

          final second = await commitChanges(
            repository,
            'docs: Draw it from the water',
            branch: 'pier',
            at: '2026-11-15T10:00:00Z',
            files: {'docs/pier.png': 'second pier'},
          );
          await until(
            () => told.any(
              (event) =>
                  event.kind == ReviewEventKind.head &&
                  event.view?.head == second,
            ),
            what: 'the server to read the push',
          );
          final shown = await picture(pageId, 'pier.png', at: first);

          expect(wordsOf(shown), 'first pier');
        },
      );

      group(
        'Given the review of a commit that moves the guide from old/ to new/, each with a pier.png of its own, "the old pier" and "the new pier",',
        () {
          late int pageId;
          late String base;
          late String head;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            final repository = await gitRepository(name: 'harbor');
            base = await commitChanges(
              repository,
              'docs: Write the guide',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {
                'old/guide.md': '# Guide\n\nMoor at slack water.\n',
                'old/pier.png': 'the old pier',
                'new/pier.png': 'the new pier',
              },
            );
            head = await commitChanges(
              repository,
              'docs: Move the guide',
              branch: 'move',
              at: '2026-11-15T09:00:00Z',
              moves: {'old/guide.md': 'new/guide.md'},
            );
            final chat = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          });

          test(
            'when Code asks for pier.png at each end, by the path its file has there, '
            'then each end\'s is its own folder\'s.',
            () async {
              final view = (await followedThrough(
                endpoints,
                sessionBuilder,
                pageId,
              )).first.view!;
              final moved = view.files.single;

              final before = await picture(
                pageId,
                'pier.png',
                from: moved.from!,
                at: view.base,
              );
              final after = await picture(
                pageId,
                'pier.png',
                from: moved.path,
                at: view.head,
              );

              expect(
                [view.base, wordsOf(before), view.head, wordsOf(after)],
                [base, 'the old pier', head, 'the new pier'],
              );
            },
          );

          test(
            'when History asks for pier.png at each end of the commit, by the path its file has there, '
            'then each end\'s is its own folder\'s.',
            () async {
              final diff = await endpoints.reviews.commitDiff(
                asOwner(sessionBuilder),
                pageId,
                head,
              );
              final moved = diff.files.single;

              final before = await picture(
                pageId,
                'pier.png',
                from: moved.from!,
                at: diff.parent!,
              );
              final after = await picture(
                pageId,
                'pier.png',
                from: moved.path,
                at: diff.sha,
              );

              expect(
                [wordsOf(before), wordsOf(after)],
                ['the old pier', 'the new pier'],
              );
            },
          );
        },
      );

      group(
        'Given the review of a page of a Docusaurus site in site/, whose static folder holds img/pier.png as the repository\'s top does, and the top alone img/old buoy.png,',
        () {
          const mooring = 'site/docs/mooring.md';
          late int pageId;
          late String head;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            final repository = await gitRepository(name: 'harbor');
            await commitChanges(
              repository,
              'docs: Lay the site out',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {
                'img/pier.png': 'the pier at the top',
                'img/old buoy.png': 'the buoy at the top',
                'site/docusaurus.config.js': 'module.exports = {};\n',
                'site/static/img/pier.png': 'the pier of the site',
                mooring: '# Mooring\n',
              },
            );
            head = await commitChanges(
              repository,
              'docs: Moor at slack water',
              branch: 'moor',
              at: '2026-11-15T09:00:00Z',
              files: {mooring: '# Mooring\n\nMoor at slack water.\n'},
            );
            final chat = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(chat.chatId)).id!;
          });

          test(
            'when /img/pier.png is asked, '
            'then the site\'s comes.',
            () async {
              final pier = await picture(
                pageId,
                '/img/pier.png',
                from: mooring,
                at: head,
              );

              expect(
                (pier?.path, wordsOf(pier)),
                ('site/static/img/pier.png', 'the pier of the site'),
              );
            },
          );

          test(
            'when /img/old%20buoy.png is asked, '
            'then the top\'s img/old buoy.png comes.',
            () async {
              final buoy = await picture(
                pageId,
                '/img/old%20buoy.png',
                from: mooring,
                at: head,
              );

              expect(
                (buoy?.path, wordsOf(buoy)),
                ('img/old buoy.png', 'the buoy at the top'),
              );
            },
          );

          test(
            'when one on the web is asked, whose address ends as the site\'s does, '
            'then none comes.',
            () async {
              final pier = await picture(
                pageId,
                'https://harbor.example/img/pier.png',
                from: mooring,
                at: head,
              );

              expect(pier, isNull);
            },
          );
        },
      );

      group(
        'Given the review of a branch that adds docs/chart.png of 4 MB and docs/map.png of a byte more, git\'s calls noted, each object a batch reads among them,',
        () {
          const most = 4 * 1024 * 1024;
          late HeldGit git;
          late int pageId;
          late String head;

          setUpAll(() async {
            git = await HeldGit.make();
            final world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
            );
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            final String repository;
            (:pageId, :repository) = await branchReview(
              world,
              branch: 'charts',
              message: 'docs: Draw the charts',
              base: {guide: '# Guide\n'},
              head: {
                'docs/chart.png': 'c' * most,
                'docs/map.png': 'm' * (most + 1),
              },
            );
            head = await gitIn(repository, ['rev-parse', 'charts']);
          });

          test(
            'when map.png is asked, '
            'then its size comes, and no bytes.',
            () async {
              final map = await picture(
                pageId,
                'map.png',
                at: head,
              );

              expect((map?.size, map?.bytes), (most + 1, null));
            },
          );

          test(
            'when chart.png is asked twice at once, then once more, '
            'then each has its bytes, and git read them once.',
            () async {
              final asked = await Future.wait([
                picture(pageId, 'chart.png', at: head),
                picture(pageId, 'chart.png', at: head),
              ]);
              final again = await picture(
                pageId,
                'chart.png',
                at: head,
              );
              final reads = [
                for (final call in await git.calls())
                  if (call == 'cat-file --batch ${again?.blob}') call,
              ];

              expect(
                [
                  for (final each in [...asked, again])
                    each?.bytes?.lengthInBytes,
                  reads.length,
                ],
                [most, most, most, 1],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
