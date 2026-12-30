import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/harbor_pulls.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/review_repos.dart';

/// A PR you open shows the code the server's clone holds of it, which the PRs
/// view's readings bring, and waits for no fetch (S911); what moved since
/// comes in place. One whose code isn't there goes before the view's own
/// reading.
void main() {
  withServerpod(
    'A PR you open whose code is there already',
    (sessionBuilder, _) {
      final at = DateTime.utc(2026, 12, 9, 9);
      final read = DateTime.utc(2026, 12, 10, 8);
      final since = DateTime.utc(2026, 12, 10, 9);

      /// The last word of git's fetch of PR [number]'s code as it goes [into]
      /// a branch, by which a [HeldGit] holds or fails it.
      String fetchOf(int number, {String into = 'main'}) =>
          '+refs/heads/$into:refs/ruddr/pull/$number/base';

      /// The paths of the files [view] shows.
      List<String> filesOf(ReviewView? view) => [
        for (final file in view?.files ?? const <ReviewFile>[]) file.path,
      ];

      /// The files the review shows by the last of [events] that gives them.
      List<String> shownIn(List<ReviewEvent> events) =>
          filesOf([for (final event in events) ?event.view].last);

      /// PR #11 by mira, whose one commit writes [writes].
      HarborPull ferries({
        Map<String, String> writes = const {'lib/dock.dart': 'moor\n'},
      }) => HarborPull(
        11,
        title: 'Moor the ferries',
        author: 'mira',
        association: 'MEMBER',
        at: at,
        writes: writes,
      );

      /// PR #12 by mira, stacked on #11, whose one commit writes [writes],
      /// going [into] a branch.
      HarborPull pier({
        String into = 'main',
        Map<String, String> writes = const {'lib/pier.dart': 'lit\n'},
      }) => HarborPull(
        12,
        title: 'Light the pier',
        author: 'mira',
        association: 'MEMBER',
        at: at,
        writes: writes,
        over: 11,
        into: into,
      );

      /// PR #13 by mira, whose one commit writes lib/buoy.dart.
      HarborPull buoys() => HarborPull(
        13,
        title: 'Paint the buoys',
        author: 'mira',
        association: 'MEMBER',
        at: at,
        writes: const {'lib/buoy.dart': 'red\n'},
      );

      /// Which of [calls], each by its last word, [git] was given first past
      /// its first [past].
      Future<String> nextOf(
        List<String> calls,
        HeldGit git, {
        required int past,
      }) async => (await git.calls())
          .skip(past)
          .map((call) => call.split(' ').last)
          .firstWhere(calls.contains);

      /// Harbor's review of PR [number], as you click its row, told to a
      /// device until the test ends, from its first files.
      Future<List<ReviewEvent>> click(HarborPulls harbor, int number) async {
        final page = await harbor.world.reviews.openPull(
          harbor.projectId,
          number,
        );
        return harbor.world.reviewViewing(page.id!);
      }

      group(
        'Given harbor\'s PR #11, which writes lib/dock.dart, its code brought by the PRs view, and git\'s next fetch of it held,',
        () {
          late HeldGit git;
          late HarborPulls harbor;

          setUp(() async {
            git = await HeldGit.make();
            harbor = await harborPulls(sessionBuilder, git: git);
            await harbor.put([ferries()], updated: read);
            await harbor.readOnce();
            await git.holdEach(fetchOf(11));
          });

          test(
            'when you click its row, '
            'then its review holds that file while the fetch waits.',
            () async {
              final events = await click(harbor, 11);
              await until(() => git.held, what: 'git\'s fetch held');

              expect(filesOf(events.first.view), ['lib/dock.dart']);
            },
          );

          test(
            'when the server starts again, and you click its row, '
            'then its review holds that file while the fetch waits.',
            () async {
              await harbor.world.restart();
              final events = await click(harbor, 11);
              await until(() => git.held, what: 'git\'s fetch held');

              expect(filesOf(events.first.view), ['lib/dock.dart']);
            },
          );

          test(
            'when you click its row, a push has it write lib/buoy.dart in its place, and the fetch goes on, the last that git can make, '
            'then its review comes to hold lib/buoy.dart.',
            () async {
              final events = await click(harbor, 11);
              await until(() => git.held, what: 'git\'s fetch held');
              await harbor.put([
                ferries(writes: const {'lib/buoy.dart': 'afloat\n'}),
              ], updated: since);
              harbor.github.put('${HarborPulls.api}/git/ref/heads/main', {
                'object': {'sha': harbor.main},
              }, modified: read);
              await git.fail(fetchOf(11));
              await git.release();
              await until(
                () => shownIn(events).contains('lib/buoy.dart'),
                what: 'the push told',
              );

              expect(shownIn(events), ['lib/buoy.dart']);
            },
          );
        },
      );

      test(
        'Given harbor\'s PR #11, which writes lib/dock.dart, its code brought by the PRs view, and GitHub out of git\'s reach since, '
        'when you click its row, '
        'then its review holds that file.',
        () async {
          final git = await HeldGit.make();
          final harbor = await harborPulls(sessionBuilder, git: git);
          await harbor.put([ferries()], updated: read);
          await harbor.readOnce();
          await git.failToConnect(fetchOf(11));

          final events = await click(harbor, 11);

          expect(filesOf(events.first.view), ['lib/dock.dart']);
        },
      );

      test(
        'Given harbor\'s PR #11, its code brought by the PRs view as it wrote lib/dock.dart, and a push since that has it write lib/buoy.dart in its place, '
        'when you click its row, '
        'then its review holds lib/buoy.dart from its first word.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([ferries()], updated: read);
          await harbor.readOnce();
          await harbor.put([
            ferries(writes: const {'lib/buoy.dart': 'afloat\n'}),
          ], updated: since);

          final events = await click(harbor, 11);

          expect(filesOf(events.first.view), ['lib/buoy.dart']);
        },
      );

      group(
        'Given harbor\'s PRs #11, which writes lib/dock.dart, and #12, stacked on it, which writes lib/pier.dart, their code brought by the PRs view as both went into main,',
        () {
          late HarborPulls harbor;

          setUp(() async {
            harbor = await harborPulls(sessionBuilder);
            await harbor.put([ferries(), pier()], updated: read);
            await harbor.readOnce();
          });

          test(
            'when #11 merges, and you click #12\'s row, '
            'then its review comes to hold lib/pier.dart alone.',
            () async {
              await pushTo(
                harbor.checkout,
                harbor.bare,
                harbor.heads[11]!,
                'refs/heads/main',
              );
              final events = await click(harbor, 12);
              await until(
                () => shownIn(events).length == 1,
                what: '#12\'s base moved',
              );

              expect(shownIn(events), ['lib/pier.dart']);
            },
          );

          test(
            'when #12 is sent into #11\'s branch, and you click its row, '
            'then its review holds lib/pier.dart alone from its first word.',
            () async {
              await harbor.put([pier(into: 'pr-11')], updated: since);
              final events = await click(harbor, 12);

              expect(filesOf(events.first.view), ['lib/pier.dart']);
            },
          );
        },
      );

      test(
        'Given harbor\'s PRs #11, which writes lib/dock.dart, and #12, stacked on it, which writes lib/pier.dart, their code brought by the PRs view as #12 went into #11\'s branch, '
        'when #12 is sent into main, and you click its row, '
        'then its review holds both files from its first word.',
        () async {
          final harbor = await harborPulls(sessionBuilder);
          await harbor.put([ferries(), pier(into: 'pr-11')], updated: read);
          await harbor.readOnce();
          await harbor.put([pier()], updated: since);

          final events = await click(harbor, 12);

          expect(filesOf(events.first.view), [
            'lib/dock.dart',
            'lib/pier.dart',
          ]);
        },
      );

      test(
        'Given harbor\'s PRs #11, which writes lib/dock.dart, and #12, stacked on it, their code brought by the PRs view as #12 went into #11\'s branch, and git\'s next fetch of #12\'s held, '
        'when you click #12\'s row, a push has it write lib/lamp.dart as it\'s sent into main, and the fetch goes on, '
        'then its review holds the push against main from the push\'s first word, #11\'s file with it.',
        () async {
          final git = await HeldGit.make();
          final harbor = await harborPulls(sessionBuilder, git: git);
          await harbor.put([ferries(), pier(into: 'pr-11')], updated: read);
          await harbor.readOnce();
          await git.holdEach(fetchOf(12, into: 'pr-11'));

          final events = await click(harbor, 12);
          await until(() => git.held, what: 'git\'s fetch held');
          await harbor.put([
            pier(writes: const {'lib/lamp.dart': 'lit\n'}),
          ], updated: since);
          await git.release();
          ReviewView? pushed() => [
            for (final event in events)
              if (event.view case final view?
                  when view.head == harbor.heads[12])
                view,
          ].firstOrNull;
          await until(() => pushed() != null, what: 'the push told');

          expect(
            [pushed()!.baseBranch, ...filesOf(pushed())],
            ['main', 'lib/dock.dart', 'lib/lamp.dart'],
          );
        },
      );

      group(
        'Given harbor\'s PR #11, which writes lib/dock.dart, and the PRs view\'s fetch of its code held,',
        () {
          late HeldGit git;
          late HarborPulls harbor;

          setUp(() async {
            git = await HeldGit.make();
            harbor = await harborPulls(sessionBuilder, git: git);
            await harbor.put([ferries()], updated: read);
            await git.holdEach(fetchOf(11));
            await harbor.follow();
            await until(() => git.held, what: 'the view\'s fetch held');
          });

          group('when you click its row, and the fetch goes on,', () {
            late List<ReviewEvent> events;

            setUp(() async {
              final opened = click(harbor, 11);
              await until(
                () => git.ran('refs/ruddr/pull/11/head^{commit}'),
                what: 'the opening to look for its code',
              );
              await git.release();
              events = await opened;
            });

            test('then its review holds that file.', () {
              expect(filesOf(events.first.view), ['lib/dock.dart']);
            });

            test('then its code was fetched once.', () async {
              expect(
                (await git.calls()).where((it) => it.endsWith(fetchOf(11))),
                hasLength(1),
              );
            });
          });
        },
      );

      test(
        'Given the PRs view counting harbor\'s PRs #11 and #12 in its clone, held at the first it counts, and #13 come to GitHub since, '
        'when you click #13\'s row, and the count goes on, '
        'then #13\'s code is fetched before the other is counted.',
        () async {
          String countOf(int number) => 'refs/ruddr/pull/$number/base^{commit}';
          final git = await HeldGit.make();
          final harbor = await harborPulls(sessionBuilder, git: git);
          await harbor.put([ferries(), pier()], updated: read);
          await git.holdEach(countOf(11));
          await git.holdLast(countOf(12));
          await harbor.follow();
          await until(() => git.held, what: 'the first count held');
          final counted = (await git.calls()).length;
          await harbor.put([buoys()], updated: since);

          final opened = click(harbor, 13);
          await until(
            () => git.ran('refs/ruddr/pull/13/head^{commit}'),
            what: 'the opening to look for its code',
          );
          await git.release();
          await opened;
          final next = await nextOf(
            [fetchOf(13), countOf(11), countOf(12)],
            git,
            past: counted,
          );

          expect(next, fetchOf(13));
        },
      );

      test(
        'Given harbor\'s PR #11, its code brought by the PRs view, the view\'s fetch of #12\'s held since, and #13 come to GitHub after it, '
        'when you click #11\'s row, then #13\'s, and the fetch goes on, '
        'then #13\'s code is fetched before #11\'s is again.',
        () async {
          final git = await HeldGit.make();
          final harbor = await harborPulls(sessionBuilder, git: git);
          await harbor.put([ferries()], updated: read);
          await harbor.readOnce();
          await git.holdEach(fetchOf(12));
          await harbor.put([pier()], updated: since);
          await harbor.follow();
          await until(() => git.held, what: 'the view\'s fetch held');
          await harbor.put([buoys()], updated: since);
          final fetched = (await git.calls()).length;

          await click(harbor, 11);
          final opened = click(harbor, 13);
          await until(
            () => git.ran('refs/ruddr/pull/13/head^{commit}'),
            what: 'the opening to look for its code',
          );
          await git.release();
          await opened;
          final next = await nextOf(
            [fetchOf(11), fetchOf(13)],
            git,
            past: fetched,
          );

          expect(next, fetchOf(13));
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
