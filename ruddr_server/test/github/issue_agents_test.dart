import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart'
    show FirstNote;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/landed_units.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_events.dart';
import '../reviews/support/work_records.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart' hide rowsHeld;
import 'support/pull_shapes.dart';

/// The chats on an open issue, as its row shows them (S1020; github.md,
/// *Issues*, *The list*; issue-agents/p1 A; design page 157, *With your
/// agents*): the one it was started in, those that hold the review of an open
/// pull request that closes it, and those that wrote one of yours, by the branch
/// their folders are on in Code's Work. An archived chat is on none, and lets go
/// of its issue as it's started anew. GitHub is a stand-in signed in as sam,
/// you, with made-up issues and pull requests of harbor-dev/harbor.
void main() {
  withServerpod('The chats on an open issue', (sessionBuilder, _) {
    /// Noon of [day], December 2026.
    DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

    /// Puts issue [number] of harbor, [title], opened by mira, a MEMBER, on
    /// December 1, on GitHub (mechanics only).
    void putIssue(HarborPulls harbor, int number, String title) =>
        harbor.putIssueWhole(
          issueShape(
            repository: HarborPulls.repository,
            number: number,
            title: title,
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
          ),
        );

    /// Harbor's coordinator, at rest on [session] (mechanics only).
    Future<Teammate> coordinatorOf(HarborPulls harbor, String session) async {
      final coordinator = await harbor.world.coordinatorInRepository(
        harbor.checkout,
      );
      await harbor.world.recordFor(coordinator, const [], session: session);
      return coordinator;
    }

    /// Archive and Reopen over [harbor]'s chats, as `run` wires them (mechanics
    /// only).
    Pauses pausesOf(HarborPulls harbor) {
      final chats = harbor.world.chats;
      final compactor = Compactor(
        agents: chats.agents,
        transcripts: chats.transcripts,
        list: chats.list,
        log: CompactionLog(withSession: chats.withSession),
      );
      addTearDown(compactor.close);
      final pauses = Pauses(
        agents: chats.agents,
        list: chats.list,
        compactor: compactor,
        team: chats.team,
      );
      addTearDown(pauses.close);
      return pauses;
    }

    /// Ends the turn that what was typed into [chat] began: its archive waits
    /// for that, and bringing it back for its archive (mechanics only).
    Future<void> endTurnOf(HarborPulls harbor, Teammate chat) async {
      final world = harbor.world;
      await until(
        () => world.typedInto(chat.agent.id).isNotEmpty,
        what: 'something typed into chat ${chat.chatId}',
      );
      final record = await world.chats.transcripts.transcriptsOf(chat.chatId);
      final path = record.single.path;
      await world.working(chat, path, world.typedInto(chat.agent.id).last);
      await world.turnEnds(chat, path);
    }

    /// What a device watching harbor's issues is told, once #5's row names
    /// pull request [pull] (mechanics only).
    Future<List<IssuesEvent>> watchFive(
      HarborPulls harbor, {
      required int pull,
    }) async {
      final events = await harbor.watchIssues();
      await until(
        () => issueRowsHeld(events)[5]?.pulls.contains(pull) ?? false,
        what: '#5\'s row naming #$pull',
      );
      return events;
    }

    /// The chats on issue [number], as the rows [events] hold: each with how,
    /// and its pull request.
    List<(int, IssueAgentHow, int?)> agentsOn(
      List<IssuesEvent> events,
      int number,
    ) => [
      for (final agent in issueRowsHeld(events)[number]!.agents!)
        (agent.chatId, agent.how, agent.pull),
    ];

    /// Reads harbor's Code's Work, [coordinator]'s folder on [branch] there, and
    /// follows it until the test ends (mechanics only).
    Future<void> worksOn(
      HarborPulls harbor,
      Teammate coordinator, {
      required String branch,
    }) async {
      final work = await followingWork(
        harbor.world.reviews.work(harbor.projectId),
      );
      await until(
        () =>
            rowsHeld(
              work,
            )['chat:${coordinator.chatId}']?.folders.single.branch ==
            branch,
        what: 'the coordinator\'s work on $branch',
      );
    }

    group(
      'Given harbor\'s open issues #5 "Dredge the channel" and #6 "Paint the hull", tove\'s open PR #11, which closes #5, harbor\'s coordinator, and a device on the project\'s issues,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;
        late List<IssuesEvent> events;
        late Page review;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          putIssue(harbor, 5, 'Dredge the channel');
          putIssue(harbor, 6, 'Paint the hull');
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'tove',
              association: 'CONTRIBUTOR',
              body: 'Closes #5.',
              at: december(2),
            ),
          ], updated: december(2));
          coordinator = await coordinatorOf(harbor, 's1020-reviews');
          events = await watchFive(harbor, pull: 11);
          review = await harbor.world.reviews.openPull(harbor.projectId, 11);
        });

        group('when you give it #11\'s review,', () {
          late int told;

          setUp(() async {
            told = events.length;
            await harbor.world.reviews.giveTo(
              review.id!,
              coordinator.chatId,
              'Review #11.',
            );
            await until(
              () => agentsOn(events, 5).isNotEmpty,
              what: 'the coordinator on #5',
            );
          });

          test('then #5\'s row shows it, as #11\'s reviewer.', () {
            expect(agentsOn(events, 5), [
              (coordinator.chatId, IssueAgentHow.reviews, 11),
            ]);
          });

          test('then #5\'s row alone is told, and once.', () {
            expect(
              [
                for (final event in events.skip(told))
                  if (event.kind == IssuesEventKind.changed) event.row!.number,
              ],
              [5],
            );
          });
        });

        group('when you give it #11\'s review and undo it,', () {
          setUp(() async {
            await harbor.world.reviews.giveTo(
              review.id!,
              coordinator.chatId,
              'Review #11.',
            );
            await until(
              () => agentsOn(events, 5).isNotEmpty,
              what: 'the coordinator on #5',
            );
            await harbor.world.reviews.takeBack(review.id!);
            await until(
              () => agentsOn(events, 5).isEmpty,
              what: 'nobody on #5',
            );
          });

          test('then #5\'s row still names #11, with nobody on it.', () {
            expect(
              [issueRowsHeld(events)[5]!.pulls, agentsOn(events, 5)],
              [
                [11],
                isEmpty,
              ],
            );
          });
        });

        group(
          'when you give it #11\'s review, #11 merges, and its PRs are read again,',
          () {
            setUp(() async {
              await harbor.world.reviews.giveTo(
                review.id!,
                coordinator.chatId,
                'Review #11.',
              );
              await until(
                () => agentsOn(events, 5).isNotEmpty,
                what: 'the coordinator on #5',
              );
              harbor.closeWhole(11, at: december(3), merged: true);
              await harbor.readOnce();
              await until(
                () => issueRowsHeld(events)[5]!.pulls.isEmpty,
                what: '#11 gone from #5\'s row',
              );
            });

            test('then nobody is on #5.', () {
              expect(agentsOn(events, 5), isEmpty);
            });
          },
        );

        group('when you give it #11\'s review and archive it,', () {
          setUp(() async {
            await harbor.world.reviews.giveTo(
              review.id!,
              coordinator.chatId,
              'Review #11.',
            );
            await until(
              () => agentsOn(events, 5).isNotEmpty,
              what: 'the coordinator on #5',
            );
            await pausesOf(harbor).archive(coordinator.chatId);
            await until(
              () => agentsOn(events, 5).isEmpty,
              what: 'nobody on #5',
            );
          });

          test('then nobody is on #5.', () {
            expect(agentsOn(events, 5), isEmpty);
          });
        });

        group(
          'when you give it #11\'s review, archive it, and bring it back,',
          () {
            setUp(() async {
              await harbor.world.reviews.giveTo(
                review.id!,
                coordinator.chatId,
                'Review #11.',
              );
              await until(
                () => agentsOn(events, 5).isNotEmpty,
                what: 'the coordinator on #5',
              );
              await endTurnOf(harbor, coordinator);
              final pauses = pausesOf(harbor);
              await pauses.archive(coordinator.chatId);
              await until(
                () => agentsOn(events, 5).isEmpty,
                what: 'nobody on #5',
              );
              await pauses.reopen(coordinator.chatId);
              await until(
                () => agentsOn(events, 5).isNotEmpty,
                what: 'somebody on #5 again',
              );
            });

            test('then it\'s on #5 again, as #11\'s reviewer.', () {
              expect(agentsOn(events, 5), [
                (coordinator.chatId, IssueAgentHow.reviews, 11),
              ]);
            });
          },
        );

        group('when you give it #11\'s review and delete it,', () {
          setUp(() async {
            await harbor.world.reviews.giveTo(
              review.id!,
              coordinator.chatId,
              'Review #11.',
            );
            await until(
              () => agentsOn(events, 5).isNotEmpty,
              what: 'the coordinator on #5',
            );
            await harbor.world.decisions.deleteChat!(coordinator.chatId);
            await until(
              () => agentsOn(events, 5).isEmpty,
              what: 'nobody on #5',
            );
          });

          test('then nobody is on #5.', () {
            expect(agentsOn(events, 5), isEmpty);
          });
        });

        group('when you give it #11\'s review, and its agent exits,', () {
          setUp(() async {
            await harbor.world.reviews.giveTo(
              review.id!,
              coordinator.chatId,
              'Review #11.',
            );
            await until(
              () => agentsOn(events, 5).isNotEmpty,
              what: 'the coordinator on #5',
            );
            harbor.world.chats.terminals.exit(
              coordinator.agent.id,
              exitCode: 0,
            );
            await until(
              () =>
                  harbor.world.chats.agents.recordOf(coordinator.chatId)?.stand
                      is m.Ended,
              what: 'its agent ended',
            );
          });

          test('then it\'s on #5 still, as #11\'s reviewer.', () {
            expect(agentsOn(events, 5), [
              (coordinator.chatId, IssueAgentHow.reviews, 11),
            ]);
          });
        });

        group(
          'when you give it #11\'s review, the server restarts, and a device opens the issues,',
          () {
            late List<IssuesEvent> first;

            setUp(() async {
              await harbor.world.reviews.giveTo(
                review.id!,
                coordinator.chatId,
                'Review #11.',
              );
              await until(
                () => agentsOn(events, 5).isNotEmpty,
                what: 'the coordinator on #5',
              );
              await harbor.restart();
              first = [(await harbor.watchIssuesShown()).first];
            });

            test('then its first rows show the coordinator on #5.', () {
              expect(agentsOn(first, 5), [
                (coordinator.chatId, IssueAgentHow.reviews, 11),
              ]);
            });
          },
        );

        group(
          'when you give it #11\'s review, and start #5 in a second coordinator,',
          () {
            late Teammate second;

            setUp(() async {
              await harbor.world.reviews.giveTo(
                review.id!,
                coordinator.chatId,
                'Review #11.',
              );
              await until(
                () => agentsOn(events, 5).isNotEmpty,
                what: 'the coordinator on #5',
              );
              second = await coordinatorOf(harbor, 's1020-started');
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                5,
                second.chatId,
                'Work on #5.',
              );
              await until(
                () => agentsOn(events, 5).length == 2,
                what: 'both on #5',
              );
            });

            test(
              'then #5\'s row shows both, the chat made last first, each with how it\'s on it.',
              () {
                expect(agentsOn(events, 5), [
                  (second.chatId, IssueAgentHow.started, null),
                  (coordinator.chatId, IssueAgentHow.reviews, 11),
                ]);
              },
            );
          },
        );

        group(
          'when you give it #11\'s review, and start #5 on a new coordinator,',
          () {
            late AgentView started;

            setUp(() async {
              await harbor.world.reviews.giveTo(
                review.id!,
                coordinator.chatId,
                'Review #11.',
              );
              await until(
                () => agentsOn(events, 5).isNotEmpty,
                what: 'the coordinator on #5',
              );
              started = await harbor.world.reviews.startIssueCoordinator(
                harbor.projectId,
                5,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  task: 'Work on #5.',
                ),
              );
              await until(
                () => agentsOn(events, 5).length == 2,
                what: 'both on #5',
              );
            });

            test('then #5\'s row shows the new one beside its reviewer.', () {
              expect(agentsOn(events, 5), [
                (started.chatId, IssueAgentHow.started, null),
                (coordinator.chatId, IssueAgentHow.reviews, 11),
              ]);
            });
          },
        );

        group(
          'when you give it #11\'s review, and write #5\'s first note "How deep?" to a second coordinator,',
          () {
            late Teammate second;

            setUp(() async {
              await harbor.world.reviews.giveTo(
                review.id!,
                coordinator.chatId,
                'Review #11.',
              );
              await until(
                () => agentsOn(events, 5).isNotEmpty,
                what: 'the coordinator on #5',
              );
              second = await coordinatorOf(harbor, 's1020-asked');
              await harbor.world.reviews.noteIssueTo(
                harbor.projectId,
                5,
                second.chatId,
                FirstNote(element: 'issue', text: 'How deep?'),
              );
              await until(
                () => agentsOn(events, 5).length == 2,
                what: 'both on #5',
              );
            });

            test('then #5\'s row shows the second beside its reviewer.', () {
              expect(agentsOn(events, 5), [
                (second.chatId, IssueAgentHow.started, null),
                (coordinator.chatId, IssueAgentHow.reviews, 11),
              ]);
            });
          },
        );

        group(
          'when you start #5 in it, and give it #11\'s review too,',
          () {
            setUp(() async {
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                5,
                coordinator.chatId,
                'Work on #5.',
              );
              await harbor.world.reviews.giveTo(
                review.id!,
                coordinator.chatId,
                'Review #11.',
              );
              await until(
                () => agentsOn(events, 5).any((agent) => agent.$3 == 11),
                what: 'the coordinator on #5 with #11',
              );
            });

            test(
              'then #5\'s row shows it once, as the chat it was started in, with #11.',
              () {
                expect(agentsOn(events, 5), [
                  (coordinator.chatId, IssueAgentHow.started, 11),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5, and its open PR #11, which closes it, from the branch pr-11, that harbor\'s coordinator works on,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;

        /// Puts #11, by [author], standing in harbor as [association]
        /// (mechanics only).
        Future<void> putEleven({
          required String author,
          required String association,
        }) => harbor.put([
          HarborPull(
            11,
            title: 'Dredge it',
            author: author,
            association: association,
            body: 'Closes #5.',
            at: december(2),
            writes: const {'lib/dredger.dart': 'dredge\n'},
          ),
        ], updated: december(2));

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          putIssue(harbor, 5, 'Dredge the channel');
        });

        test(
          'when #11 is yours, and Code\'s Work reads the coordinator\'s folder as a device is on the issues, '
          'then #5\'s row shows it, as the one that wrote #11.',
          () async {
            await putEleven(author: 'sam', association: 'OWNER');
            coordinator = await coordinatorOf(harbor, 's1020-wrote');
            final events = await watchFive(harbor, pull: 11);

            await followingWork(harbor.world.reviews.work(harbor.projectId));
            await until(
              () => agentsOn(events, 5).isNotEmpty,
              what: 'the coordinator on #5',
            );

            expect(agentsOn(events, 5), [
              (coordinator.chatId, IssueAgentHow.wrote, 11),
            ]);
          },
        );

        test(
          'when #11 is yours, and a device opens the issues after Code\'s Work read the coordinator\'s folder and nobody looks at it any more, '
          'then #5\'s row shows it, as the one that wrote #11.',
          () async {
            await putEleven(author: 'sam', association: 'OWNER');
            coordinator = await coordinatorOf(harbor, 's1020-kept');
            await untilDone(
              harbor.world.reviews
                  .work(harbor.projectId)
                  .firstWhere((event) => event.kind == WorkEventKind.read),
              'Code\'s Work read',
            );

            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), [
              (coordinator.chatId, IssueAgentHow.wrote, 11),
            ]);
          },
        );

        test(
          'when #11 is tove\'s, and Code\'s Work reads the coordinator\'s folder, '
          'then nobody is on #5, as it\'s somebody else\'s.',
          () async {
            await putEleven(author: 'tove', association: 'CONTRIBUTOR');
            coordinator = await coordinatorOf(harbor, 's1020-theirs');
            await worksOn(harbor, coordinator, branch: 'pr-11');

            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), isEmpty);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5, and sam/harbor, your fork,',
      () {
        late HarborPulls harbor;

        /// Puts your open PR #11 on harbor's branch [into], which closes #5, from
        /// the fork's [branch] (mechanics only).
        Future<void> putEleven({
          required String branch,
          required String into,
        }) => harbor.put([
          HarborPull(
            11,
            title: 'Dredge it',
            author: 'sam',
            association: 'OWNER',
            fork: 'sam/harbor',
            branch: branch,
            into: into,
            body: 'Closes #5.',
            // By hand too: GitHub reads that of one into the default branch alone.
            linked: const ['harbor-dev/harbor#5'],
            at: december(2),
            writes: const {'lib/dredger.dart': 'dredge\n'},
          ),
        ], updated: december(2));

        /// The project's folder takes the fork as its remote `fork`, beside
        /// harbor's own (mechanics only).
        Future<void> forkIsRemote() => harbor.addFork(
          'sam/harbor',
          remote: 'fork',
          updated: december(1),
        );

        /// The project's folder moves to [branch], made there if it's new, with
        /// a file of its own not committed yet (mechanics only).
        Future<void> changesOn(String branch) async {
          await gitIn(harbor.checkout, ['checkout', '-q', 'main']);
          if (branch != 'main') {
            await gitIn(harbor.checkout, ['checkout', '-q', '-b', branch]);
          }
          await File(
            '${harbor.checkout}/lib/pier.dart',
          ).writeAsString('pier\n');
        }

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          putIssue(harbor, 5, 'Dredge the channel');
        });

        test(
          'when #11 closes #5 from the fork\'s branch pr-11, the fork is a remote of the folder where the coordinator works on its own pr-11, and a device opens the issues, '
          'then #5\'s row shows it, as the one that wrote #11.',
          () async {
            await forkIsRemote();
            await putEleven(branch: 'pr-11', into: 'main');
            final coordinator = await coordinatorOf(harbor, 's1020-fork');
            await worksOn(harbor, coordinator, branch: 'pr-11');

            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), [
              (coordinator.chatId, IssueAgentHow.wrote, 11),
            ]);
          },
        );

        test(
          'when #11 closes #5 from the fork\'s branch pr-11, the fork is no remote of the folder where the coordinator works on a pr-11, and a device opens the issues, '
          'then nobody is on #5, as that pr-11 is another.',
          () async {
            await putEleven(branch: 'pr-11', into: 'main');
            final coordinator = await coordinatorOf(harbor, 's1020-another');
            await worksOn(harbor, coordinator, branch: 'pr-11');

            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), isEmpty);
          },
        );

        test(
          'when #11 closes #5 from the fork\'s branch pr-11, the coordinator works on a pr-11 that follows harbor\'s own, the fork a remote beside it, and a device opens the issues, '
          'then nobody is on #5, as that pr-11 is another.',
          () async {
            await forkIsRemote();
            await putEleven(branch: 'pr-11', into: 'main');
            for (final (key, value) in [
              ('remote', 'origin'),
              ('merge', 'refs/heads/pr-11'),
            ]) {
              await gitIn(harbor.checkout, [
                'config',
                'branch.pr-11.$key',
                value,
              ]);
            }
            final coordinator = await coordinatorOf(harbor, 's1020-follows');
            await worksOn(harbor, coordinator, branch: 'pr-11');

            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), isEmpty);
          },
        );

        test(
          'when #11 closes #5 from the fork\'s main into harbor\'s release, the coordinator works on main, the fork a remote there, and a device opens the issues, '
          'then nobody is on #5, as every folder on main would have written it.',
          () async {
            await forkIsRemote();
            await putEleven(branch: 'main', into: 'release');
            await changesOn('main');
            final coordinator = await coordinatorOf(harbor, 's1020-main');
            await worksOn(harbor, coordinator, branch: 'main');

            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), isEmpty);
          },
        );

        test(
          'when #11 closes #5 from the fork\'s release into harbor\'s release, the coordinator works on release, the fork a remote there, and a device opens the issues, '
          'then nobody is on #5, as every folder on release would have written it.',
          () async {
            await forkIsRemote();
            await putEleven(branch: 'release', into: 'release');
            await changesOn('release');
            final coordinator = await coordinatorOf(harbor, 's1020-release');
            await worksOn(harbor, coordinator, branch: 'release');

            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), isEmpty);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5, your open PR #11, which closes it, from the branch pr-11, '
      'and harbor\'s coordinator, whose team is placed in pier, another repository, where it wrote on a branch pr-11 of its own,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          final units = LandedUnits(const {});
          harbor = await harborPulls(
            sessionBuilder,
            typesNotes: true,
            teamUnits: units,
          );
          putIssue(harbor, 5, 'Dredge the channel');
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'sam',
              association: 'OWNER',
              body: 'Closes #5.',
              at: december(2),
            ),
          ], updated: december(2));
          final pier = await gitRepository(name: 'pier');
          await commitChanges(
            pier,
            'feat: Lay the planks',
            branch: 'pr-11',
            at: '2026-12-02T12:00:00Z',
            files: {'lib/plank.dart': 'plank\n'},
          );
          final coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          units.teamFolders[coordinator.chatId] = pier;
          await harbor.world.recordFor(coordinator, [
            claudeWrite(
              '$pier/lib/plank.dart',
              cwd: pier,
              at: DateTime.utc(2026, 12, 2, 11),
            ),
          ], session: 's1020-pier');
          final work = await followingWork(
            harbor.world.reviews.work(harbor.projectId),
          );
          await until(
            () => switch (rowsHeld(work)['chat:${coordinator.chatId}']) {
              WorkRow(folders: [final folder]) =>
                (folder.name, folder.branch) == ('pier', 'pr-11'),
              _ => false,
            },
            what: 'the coordinator\'s work in pier',
          );
        });

        test(
          'when a device opens the issues, '
          'then nobody is on #5, as pier\'s pr-11 isn\'t harbor\'s.',
          () async {
            final events = await watchFive(harbor, pull: 11);

            expect(agentsOn(events, 5), isEmpty);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #6 "Paint the hull", started in its coordinator, a second coordinator, and a device on the project\'s issues,',
      () {
        late HarborPulls harbor;
        late Teammate first;
        late Teammate second;
        late List<IssuesEvent> events;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          putIssue(harbor, 6, 'Paint the hull');
          first = await coordinatorOf(harbor, 's1020-first');
          second = await coordinatorOf(harbor, 's1020-second');
          events = await harbor.watchIssues();
          await harbor.world.reviews.giveIssueTo(
            harbor.projectId,
            6,
            first.chatId,
            'Work on #6.',
          );
          await until(
            () => agentsOn(events, 6).isNotEmpty,
            what: 'the first coordinator on #6',
          );
          await endTurnOf(harbor, first);
        });

        /// The first coordinator archived, its row told (mechanics only).
        Future<Pauses> archiveFirst() async {
          final pauses = pausesOf(harbor);
          await pauses.archive(first.chatId);
          await until(
            () => agentsOn(events, 6).isEmpty,
            what: 'nobody on #6',
          );
          return pauses;
        }

        group('when you start #6 in the second,', () {
          AgentException? refusal;

          setUp(() async {
            refusal = null;
            try {
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                second.chatId,
                'Work on #6.',
              );
            } on AgentException catch (error) {
              refusal = error;
            }
          });

          test(
            'then its row shows the first on it, and Start says that one works on it.',
            () {
              expect(
                [agentsOn(events, 6), refusal?.message],
                [
                  [(first.chatId, IssueAgentHow.started, null)],
                  '#6 was started in chat ${first.chatId}: Undo it there first',
                ],
              );
            },
          );
        });

        group('when you archive the first,', () {
          setUp(archiveFirst);

          test(
            'then its row shows nobody on it, and still names its chat to an app built before.',
            () {
              final row = issueRowsHeld(events)[6]!;

              expect([row.agents, row.chatId], [isEmpty, first.chatId]);
            },
          );
        });

        group('when a device has #6 open, and you archive the first,', () {
          late List<IssueGlance> glances;
          late int? before;

          setUp(() async {
            glances = await harbor.watchIssue(6);
            before = glances.last.chatId;
            await archiveFirst();
            await until(
              () => glances.last.chatId != first.chatId,
              what: 'the open issue told',
            );
          });

          test('then #6 there names no chat, where it named the first.', () {
            expect((before, glances.last.chatId), (first.chatId, null));
          });
        });

        group(
          'when you archive the first, a device opens #6, and you bring the first back,',
          () {
            late List<IssueGlance> glances;
            late int? before;

            setUp(() async {
              final pauses = await archiveFirst();
              glances = await harbor.watchIssue(6);
              before = glances.last.chatId;
              await pauses.reopen(first.chatId);
              await until(
                () => glances.last.chatId != null,
                what: 'the open issue told',
              );
            });

            test('then #6 there names the first, where it named none.', () {
              expect((before, glances.last.chatId), (null, first.chatId));
            });
          },
        );

        group('when you archive the first, and start #6 in the second,', () {
          setUp(() async {
            await archiveFirst();
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              6,
              second.chatId,
              'Work on #6.',
            );
            await until(
              () => agentsOn(events, 6).isNotEmpty,
              what: 'somebody on #6',
            );
          });

          test('then its row shows the second, for every app.', () {
            expect(
              [agentsOn(events, 6), issueRowsHeld(events)[6]!.chatId],
              [
                [(second.chatId, IssueAgentHow.started, null)],
                second.chatId,
              ],
            );
          });
        });

        group(
          'when you archive the first, start #6 in the second, and bring the first back,',
          () {
            setUp(() async {
              final pauses = await archiveFirst();
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                second.chatId,
                'Work on #6.',
              );
              await pauses.reopen(first.chatId);
              await until(
                () =>
                    harbor.world.chats.agents.rowOf(first.chatId)?.archivedAt ==
                    null,
                what: 'the first back',
              );
            });

            test('then the second alone is on #6.', () {
              expect(agentsOn(events, 6), [
                (second.chatId, IssueAgentHow.started, null),
              ]);
            });

            test('then the first\'s row names no issue.', () {
              expect(
                harbor.world.chats.list.rowOf(first.chatId)!.issues,
                isNull,
              );
            });
          },
        );

        group(
          'when you archive the first, and start #6 on a new coordinator,',
          () {
            late AgentView started;

            setUp(() async {
              await archiveFirst();
              started = await harbor.world.reviews.startIssueCoordinator(
                harbor.projectId,
                6,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  task: 'Work on #6.',
                ),
              );
              await until(
                () => agentsOn(events, 6).isNotEmpty,
                what: 'somebody on #6',
              );
            });

            test('then its row shows the new one.', () {
              expect(agentsOn(events, 6), [
                (started.chatId, IssueAgentHow.started, null),
              ]);
            });
          },
        );

        group(
          'when you open its page, archive the first, and write its first note "Which red?" to the second,',
          () {
            late Page page;

            setUp(() async {
              page = await harbor.world.reviews.openIssue(harbor.projectId, 6);
              await archiveFirst();
              await harbor.world.reviews.noteIssueTo(
                harbor.projectId,
                6,
                second.chatId,
                FirstNote(element: 'issue', text: 'Which red?'),
              );
              await until(
                () => agentsOn(events, 6).isNotEmpty,
                what: 'somebody on #6',
              );
            });

            test('then the second is on #6, and holds its page.', () {
              expect(
                [
                  agentsOn(events, 6),
                  harbor.world.pages.rowOf(page.id!)!.chatId,
                ],
                [
                  [(second.chatId, IssueAgentHow.started, null)],
                  second.chatId,
                ],
              );
            });
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #6, which you started on a new coordinator with your first note "Which red?", since archived,',
      () {
        late HarborPulls harbor;
        late Page page;
        late Teammate second;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          putIssue(harbor, 6, 'Paint the hull');
          final events = await harbor.watchIssues();
          final started = await harbor.world.reviews.startIssueCoordinator(
            harbor.projectId,
            6,
            LaunchRequest(kind: AgentKind.claude, cwd: '', task: 'Work on #6.'),
            note: FirstNote(element: 'issue', text: 'Which red?'),
          );
          // One still starting isn't archived.
          await harbor.world.chats.report(started.id, 'idle');
          await harbor.world.chats.recordFor(
            started,
            const [],
            session: 's1020-noted',
          );
          page = await harbor.world.reviews.openIssue(harbor.projectId, 6);
          await pausesOf(harbor).archive(started.chatId);
          await until(
            () => agentsOn(events, 6).isEmpty,
            what: 'nobody on #6',
          );
          second = await coordinatorOf(harbor, 's1020-again');
        });

        group('when you start it in another chat,', () {
          late List<String> typed;
          late List<PageEntry> thread;

          setUp(() async {
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              6,
              second.chatId,
              'Work on #6.',
            );
            await until(
              () => harbor.world
                  .typedInto(second.agent.id)
                  .any((text) => text.contains('/issues/6')),
              what: '#6 typed into the second',
            );
            typed = harbor.world.typedInto(second.agent.id);
            thread = (await harbor.world.pageViewing(page.id!)).first.thread!;
          });

          test('then your note is still on its page.', () {
            expect(
              [
                for (final entry in thread)
                  if (entry.kind == PageEntryKind.note) entry.text,
              ],
              ['Which red?'],
            );
          });

          test('then that chat gets your note with the issue.', () {
            expect(
              typed.where((text) => text.contains('Which red?')),
              hasLength(1),
            );
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
