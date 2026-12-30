import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// Ignore for a PR (S876; github.md, *Pull requests, Collaborators*;
/// prs-open/p2 A): one you ignore stays aside on every device until your
/// review is asked for again, by GitHub's own time of the request, read from
/// harbor-dev/harbor on a fake GitHub with made-up PRs. You are sam there.
void main() {
  withServerpod('An ignored PR', (sessionBuilder, _) {
    final opened = DateTime.utc(2026, 12, 10, 8);
    final ten = DateTime.utc(2026, 12, 10, 10);
    final fivePast = DateTime.utc(2026, 12, 10, 10, 5);
    final tenPast = DateTime.utc(2026, 12, 10, 10, 10);

    /// PR #12 by tove, a CONTRIBUTOR, with what a scenario gives it.
    HarborPull pier({
      String title = 'Light the pier',
      Map<String, String> writes = const {'lib/pier.dart': 'light\n'},
      List<String> requested = const [],
      List<String> teams = const [],
      List<Map<String, Object?>> timeline = const [],
      List<Map<String, Object?>> runs = const [],
    }) => HarborPull(
      12,
      title: title,
      author: 'tove',
      association: 'CONTRIBUTOR',
      at: opened,
      writes: writes,
      requested: requested,
      teams: teams,
      timeline: timeline,
      runs: runs,
    );

    Future<void> ignore(HarborPulls harbor, int number) => harbor.world.reviews
        .ignorePullRequest(harbor.projectId, number, ignored: true);

    Future<void> bringBack(HarborPulls harbor, int number) => harbor
        .world
        .reviews
        .ignorePullRequest(harbor.projectId, number, ignored: false);

    /// Once [events]' row of #12 is no longer ignored.
    Future<void> back(List<PullRequestEvent> events) => until(
      () => rowsHeld(events)[12]?.ignored == false,
      what: '#12 back',
    );

    Future<void> pin(HarborPulls harbor, int number) => harbor.world.reviews
        .pinPullRequest(harbor.projectId, number, pinned: true);

    group(
      'Given harbor\'s open PRs #11 by mira, a MEMBER, pinned, '
      'and #12 by tove, a CONTRIBUTOR, '
      'and both watched on two devices,',
      () {
        late HarborPulls harbor;
        late List<List<PullRequestEvent>> devices;

        /// Once both devices were told [rows] more rows than [told] each.
        Future<void> toldBoth(List<int> told, {required int rows}) => until(
          () => [
            for (final (at, events) in devices.indexed)
              events.length >= told[at] + rows,
          ].every((heard) => heard),
          what: 'both devices told $rows rows',
        );

        List<int> toldNow() => [for (final events in devices) events.length];

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            HarborPull(
              11,
              title: 'Moor the ferries',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
            ),
            pier(),
          ], updated: opened);
          devices = [await harbor.watch(), await harbor.watch()];
          final told = toldNow();
          await pin(harbor, 11);
          await toldBoth(told, rows: 1);
        });

        test('when you ignore #12, '
            'then its row says so on both.', () async {
          final told = toldNow();
          await ignore(harbor, 12);
          await toldBoth(told, rows: 1);

          expect(
            [for (final events in devices) rowsHeld(events)[12]!.ignored],
            [true, true],
          );
        });

        test(
          'when you ignore both, '
          'then each is ignored in its own lane, and #11 is no longer pinned.',
          () async {
            final told = toldNow();
            await ignore(harbor, 11);
            await ignore(harbor, 12);
            await toldBoth(told, rows: 2);

            final rows = rowsHeld(devices.first);
            expect(
              [
                for (final number in [11, 12])
                  (
                    rows[number]!.lane,
                    rows[number]!.ignored,
                    rows[number]!.pin,
                  ),
              ],
              [
                (PullRequestLane.collaborators, true, null),
                (PullRequestLane.community, true, null),
              ],
            );
          },
        );

        test('when you ignore #12 and bring it back, '
            'then its row is as it was.', () async {
          final told = toldNow();
          await ignore(harbor, 12);
          await bringBack(harbor, 12);
          await toldBoth(told, rows: 2);

          expect(
            [
              for (final event in devices.first.skip(told.first))
                event.row!.ignored,
            ],
            [true, false],
          );
        });

        test('when you ignore #12 and pin it, '
            'then it\'s pinned after #11, and not ignored.', () async {
          final told = toldNow();
          await ignore(harbor, 12);
          await pin(harbor, 12);
          await toldBoth(told, rows: 2);

          final row = rowsHeld(devices.first)[12]!;
          expect((row.ignored, row.pin), (false, 2));
        });

        test(
          'when you ignore #13, which harbor has no open PR of, '
          'then it\'s refused, as one no longer open.',
          () async {
            final refused = await ignore(
              harbor,
              13,
            ).then<Object>((_) => 'ignored', onError: (Object error) => error);

            expect(
              refused,
              isA<AgentException>()
                  .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                  .having(
                    (e) => e.says,
                    'says',
                    '#13 is no longer an open pull request.',
                  ),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #12 by tove, which you ignored at 10:00, '
      'and you in harbor-dev\'s team framework, under its team platform,',
      () {
        late HarborPulls harbor;
        late DateTime now;

        setUp(() async {
          now = ten;
          harbor = await harborPulls(sessionBuilder, now: () => now);
          harbor.github.teams['harbor-dev'] = {
            'framework': ['platform'],
          };
          await harbor.put([pier()], updated: opened);
          await harbor.readOnce();
          await ignore(harbor, 12);
        });

        test('when your review is asked for at 10:05, '
            'then it comes back, reading Review requested.', () async {
          await harbor.put([
            pier(
              requested: ['sam'],
              timeline: [
                requestedEvent(login: 'sam', by: 'tove', at: fivePast),
              ],
            ),
          ], updated: fivePast);
          final events = await harbor.readOnce();

          final row = rowsHeld(events)[12]!;
          expect((row.ignored, row.move), (false, 'Review requested'));
        });

        test('when framework\'s review is asked for at 10:05, '
            'then it comes back.', () async {
          await harbor.put([
            pier(
              teams: ['framework'],
              timeline: [
                requestedEvent(team: 'framework', by: 'tove', at: fivePast),
              ],
            ),
          ], updated: fivePast);
          final events = await harbor.watch();
          await back(events);

          expect(rowsHeld(events)[12]!.ignored, isFalse);
        });

        test('when platform\'s review is asked for at 10:05, '
            'then it comes back, as your team is under it.', () async {
          await harbor.put([
            pier(
              teams: ['platform'],
              timeline: [
                requestedEvent(team: 'platform', by: 'tove', at: fivePast),
              ],
            ),
          ], updated: fivePast);
          final events = await harbor.watch();
          await back(events);

          expect(rowsHeld(events)[12]!.ignored, isFalse);
        });

        test(
          'when framework\'s review is asked for at 10:05, and once it\'s back you leave framework and its title changes, '
          'then it isn\'t put aside again.',
          () async {
            final asked = [
              requestedEvent(team: 'framework', by: 'tove', at: fivePast),
            ];
            await harbor.put([
              pier(teams: ['framework'], timeline: asked),
            ], updated: fivePast);
            // The second reading starts once the first asked your teams.
            await harbor.readOnce();
            final came = rowsHeld(await harbor.readOnce())[12]!.ignored;
            harbor.github.teams['harbor-dev'] = {};
            await harbor.put([
              pier(
                title: 'Light the whole pier',
                teams: ['framework'],
                timeline: asked,
              ),
            ], updated: tenPast);
            final row = rowsHeld(await harbor.readOnce())[12]!;

            expect(
              (came, row.title, row.ignored),
              (false, 'Light the whole pier', false),
            );
          },
        );

        test(
          'when the reviews of mira and of the team docs, which you aren\'t in, are asked for at 10:05, and it\'s read three times, '
          'then it stays ignored, and GitHub was asked your teams once.',
          () async {
            await harbor.put([
              pier(
                requested: ['mira'],
                teams: ['docs'],
                timeline: [
                  requestedEvent(login: 'mira', by: 'tove', at: fivePast),
                  requestedEvent(team: 'docs', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            await harbor.readOnce();
            await harbor.readOnce();
            final events = await harbor.readOnce();

            final row = rowsHeld(events)[12]!;
            expect(
              (
                row.ignored,
                row.move,
                harbor.github.questions('YourTeams').length,
              ),
              (true, 'Waiting on mira', 1),
            );
          },
        );

        test(
          'when framework\'s review is asked for at 10:05, and you bring it back and ignore it again at 10:10 while GitHub is slow to say your teams, '
          'then it stays ignored.',
          () async {
            final teams = Completer<void>();
            addTearDown(() {
              if (!teams.isCompleted) teams.complete();
            });
            harbor.github
              ..holdsAnswers = teams.future
              ..holdsOnly = (path) => path == '/graphql#YourTeams';
            await harbor.put([
              pier(
                teams: ['framework'],
                timeline: [
                  requestedEvent(team: 'framework', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            await harbor.readOnce();
            await until(
              () => harbor.github.questions('YourTeams').isNotEmpty,
              what: 'your teams asked',
            );
            now = tenPast;
            await bringBack(harbor, 12);
            await ignore(harbor, 12);
            teams.complete();
            await harbor.readOnce();
            final events = await harbor.readOnce();

            expect(rowsHeld(events)[12]!.ignored, isTrue);
          },
        );

        test(
          'when framework\'s review is asked for and its title changes at 10:05, and GitHub fails to give your teams the first time, '
          'then its new title is there at once, and it comes back with the next reading.',
          () async {
            harbor.github.answerNext(
              502,
              path: '/graphql#YourTeams',
              body: {'message': 'Bad gateway'},
            );
            await harbor.put([
              pier(
                title: 'Light the whole pier',
                teams: ['framework'],
                timeline: [
                  requestedEvent(team: 'framework', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            final first = rowsHeld(await harbor.readOnce())[12]!;
            final events = await harbor.watch();
            await back(events);

            expect(
              [first.title, first.ignored, rowsHeld(events)[12]!.ignored],
              ['Light the whole pier', true, false],
            );
          },
        );

        test(
          'when framework\'s review is asked for at 10:05, and GitHub doesn\'t find harbor-dev the first time it\'s asked your teams, '
          'then it comes back with the next reading.',
          () async {
            final yours = harbor.github.teams.remove('harbor-dev')!;
            await harbor.put([
              pier(
                teams: ['framework'],
                timeline: [
                  requestedEvent(team: 'framework', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            await harbor.readOnce();
            await until(
              () => harbor.github.questions('YourTeams').isNotEmpty,
              what: 'your teams asked',
            );
            final first = rowsHeld(await harbor.readOnce())[12]!.ignored;
            harbor.github.teams['harbor-dev'] = yours;
            final events = await harbor.watch();
            await back(events);

            expect([first, rowsHeld(events)[12]!.ignored], [true, false]);
          },
        );

        test(
          'when docs\' review, a team you aren\'t in, is asked for at 10:05 and read, and framework\'s, at that same second, is read later, '
          'then it comes back.',
          () async {
            final docs = requestedEvent(team: 'docs', by: 'tove', at: fivePast);
            await harbor.put([
              pier(teams: ['docs'], timeline: [docs]),
            ], updated: fivePast);
            // The second reading starts once the first asked your teams.
            await harbor.readOnce();
            final docsAlone = rowsHeld(await harbor.readOnce())[12]!.ignored;
            await harbor.put([
              pier(
                teams: ['docs', 'framework'],
                timeline: [
                  docs,
                  requestedEvent(team: 'framework', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: tenPast);
            final events = await harbor.watch();
            await back(events);

            expect([docsAlone, rowsHeld(events)[12]!.ignored], [true, false]);
          },
        );

        test(
          'when framework\'s review is asked for at 10:05, and while GitHub is slow to say your teams the project moves to sam/harbor and back and you ignore it anew at 10:10, '
          'then it\'s still ignored once the server restarts.',
          () async {
            final teams = Completer<void>();
            addTearDown(() {
              if (!teams.isCompleted) teams.complete();
            });
            harbor.github
              ..holdsAnswers = teams.future
              ..holdsOnly = (path) => path == '/graphql#YourTeams';
            await harbor.put(
              [pier(title: 'Sand the deck')],
              updated: opened,
              repository: HarborPulls.other,
            );
            await harbor.put([
              pier(
                teams: ['framework'],
                timeline: [
                  requestedEvent(team: 'framework', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            await harbor.readOnce();
            await until(
              () => harbor.github.questions('YourTeams').isNotEmpty,
              what: 'your teams asked',
            );
            await harbor.remoteNames(HarborPulls.other);
            await harbor.watchShown();
            await harbor.remoteNames(HarborPulls.repository);
            final shown = await harbor.watchShown();
            now = tenPast;
            await bringBack(harbor, 12);
            await ignore(harbor, 12);
            teams.complete();
            await until(() => readHeld(shown), what: 'harbor read anew');
            await harbor.restart();
            final events = await harbor.readOnce();

            expect(rowsHeld(events)[12]!.ignored, isTrue);
          },
        );

        test(
          'when it\'s pushed to, commented on, fails its check test and takes the title "Light the whole pier" at 10:05, '
          'then it stays ignored, its row as GitHub has it.',
          () async {
            await harbor.put([
              pier(
                title: 'Light the whole pier',
                writes: {'lib/pier.dart': 'light\nlight\n'},
                timeline: [
                  committedEvent(
                    'c2',
                    author: 'tove',
                    at: fivePast,
                    message: 'feat: Light the end',
                  ),
                  commentedEvent(
                    id: 1,
                    who: 'mira',
                    at: fivePast,
                    body: 'Bright.',
                    repository: HarborPulls.repository,
                    number: 12,
                  ),
                ],
                runs: [
                  checkRunShape(
                    'test',
                    conclusion: 'failure',
                    completed: fivePast,
                  ),
                ],
              ),
            ], updated: fivePast);
            final events = await harbor.readOnce();

            final row = rowsHeld(events)[12]!;
            expect(
              (row.ignored, row.title, row.lines, row.failingCheck),
              (true, 'Light the whole pier', 2, 'test'),
            );
          },
        );

        test(
          'when your review is asked for at 10:05, and you ignore it again at 10:10 with that not read yet, '
          'then it comes back as that is read.',
          () async {
            await harbor.put([
              pier(
                requested: ['sam'],
                timeline: [
                  requestedEvent(login: 'sam', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            now = tenPast;
            await ignore(harbor, 12);
            final events = await harbor.readOnce();

            expect(rowsHeld(events)[12]!.ignored, isFalse);
          },
        );

        test(
          'when it came back as your review was asked for at 10:05, and you ignore it at 10:10, '
          'then it\'s ignored again.',
          () async {
            await harbor.put([
              pier(
                requested: ['sam'],
                timeline: [
                  requestedEvent(login: 'sam', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            final back = rowsHeld(await harbor.readOnce())[12]!.ignored;
            now = tenPast;
            await ignore(harbor, 12);
            final again = rowsHeld(await harbor.readOnce())[12]!.ignored;

            expect([back, again], [false, true]);
          },
        );

        test(
          'when the server restarts, your review asked for at 10:05 meanwhile, '
          'then it opens still ignored, and comes back as that is read.',
          () async {
            await harbor.put([
              pier(
                requested: ['sam'],
                timeline: [
                  requestedEvent(login: 'sam', by: 'tove', at: fivePast),
                ],
              ),
            ], updated: fivePast);
            await harbor.restart();
            final events = await harbor.readOnce();

            expect(
              [
                for (final held in [events.take(1), events])
                  rowsHeld(held)[12]!.ignored,
              ],
              [true, false],
            );
          },
        );

        test(
          'when it closes on GitHub and opens again at 10:05, with nobody looking at harbor\'s PRs meanwhile, '
          'then it\'s a PR as any.',
          () async {
            await harbor.put([
              pier(
                timeline: [reopenedEvent(by: 'tove', at: fivePast)],
              ),
            ], updated: fivePast);
            final events = await harbor.readOnce();

            expect(rowsHeld(events)[12]!.ignored, isFalse);
          },
        );

        test('when it\'s read closed on GitHub, and opens again, '
            'then it\'s a PR as any.', () async {
          harbor.close(12, updated: fivePast);
          final closed = rowsHeld(await harbor.readOnce());
          await harbor.put([pier()], updated: tenPast);
          final open = rowsHeld(await harbor.readOnce());

          expect([closed[12]?.ignored, open[12]?.ignored], [null, false]);
        });
      },
    );

    test(
      'Given harbor\'s open PR #12, your review of it asked for at 9:58, with that not read yet, '
      'when you ignore it at 10:00 and that is read, '
      'then it stays ignored, reading Review requested.',
      () async {
        final harbor = await harborPulls(sessionBuilder, now: () => ten);
        await harbor.put([pier()], updated: opened);
        await harbor.readOnce();
        final asked = DateTime.utc(2026, 12, 10, 9, 58);
        await harbor.put([
          pier(
            requested: ['sam'],
            timeline: [requestedEvent(login: 'sam', by: 'tove', at: asked)],
          ),
        ], updated: asked);

        await ignore(harbor, 12);
        final events = await harbor.readOnce();

        final row = rowsHeld(events)[12]!;
        expect((row.ignored, row.move), (true, 'Review requested'));
      },
    );

    test(
      'Given harbor\'s open PR #12, your review of it asked for at 10:05 by GitHub\'s clock and read, '
      'and this computer\'s clock behind, at 10:00, '
      'when you ignore it, '
      'then it\'s ignored, as one already asked for is.',
      () async {
        final harbor = await harborPulls(sessionBuilder, now: () => ten);
        await harbor.put([
          pier(
            requested: ['sam'],
            timeline: [requestedEvent(login: 'sam', by: 'tove', at: fivePast)],
          ),
        ], updated: fivePast);
        await harbor.readOnce();

        await ignore(harbor, 12);
        final events = await harbor.readOnce();

        expect(rowsHeld(events)[12]!.ignored, isTrue);
      },
    );

    test(
      'Given harbor\'s open PRs #11, pinned and then ignored, and #12, ignored and then pinned, '
      'when the server restarts and the view opens while GitHub is slow to answer, '
      'then #11 is ignored alone, and #12 pinned alone.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferries',
            author: 'mira',
            association: 'MEMBER',
            at: opened,
          ),
          pier(),
        ], updated: opened);
        await harbor.readOnce();
        await pin(harbor, 11);
        await ignore(harbor, 11);
        await ignore(harbor, 12);
        await pin(harbor, 12);

        await harbor.restart();
        harbor.holdGitHub();
        final events = await harbor.watchShown();

        final rows = rowsHeld(events);
        expect(
          [
            for (final number in [11, 12])
              (rows[number]!.ignored, rows[number]!.pin),
          ],
          [(true, null), (false, 1)],
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
