import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../chats/support/model_world.dart';
import '../chats/support/sends.dart' show answerLost;
import '../decisions/support/asks.dart';
import '../decisions/support/decision_world.dart';
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart' show checkRunShape;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/mooring_review.dart';
import 'support/review_repos.dart' show gitIn;

/// What the gives of a PR's review held by no chat meet beside your note
/// (S567; github-prs/p3 A; github.md, *Pull requests, Collaborators*): its
/// failed checks, a reviewer New reviewer starts, your pictures, its PRs
/// watched, apps of before and since, its servers of a language, and the line
/// its chat keeps once it's taken back; on harbor-dev/harbor's made-up PR #11
/// on a fake GitHub. The gives themselves are review_gives_test.dart's (S939).
void main() {
  withServerpod('A PR\'s review with no chat', (sessionBuilder, _) {
    /// A scratch file for sled's servers to log to, gone after the test.
    Future<String> sledLog() async {
      final scratch = await Directory.systemTemp.createTemp('dock.');
      addTearDown(() => scratch.delete(recursive: true));
      return '${scratch.path}/server.log';
    }

    /// Harbor with its PR [number], [title], by tove, a member, writing
    /// [writes], its code read in sled's servers, which log to [log].
    Future<HarborPulls> harborWithSled(
      String log, {
      required int number,
      required String title,
      required Map<String, String> writes,
    }) async {
      final harbor = await harborPulls(
        sessionBuilder,
        typesNotes: true,
        languages: Languages([sledLanguage(log)]),
      );
      await harbor.put([
        HarborPull(
          number,
          title: title,
          author: 'tove',
          association: 'MEMBER',
          at: mooringOpened,
          writes: writes,
        ),
      ], updated: mooringUpdated);
      return harbor;
    }

    /// PR [number]'s review opened from its row, read as the app reads it,
    /// and its file [path] read by its language's server: its page, and
    /// that server's pid.
    Future<({Page page, int pid})> reviewRead(
      HarborPulls harbor,
      int number,
      String path,
    ) async {
      final reviews = harbor.world.reviews;
      final page = await reviews.openPull(harbor.projectId, number);
      final read = <ReviewEvent>[];
      final viewing = reviews.get(page.id!).listen(read.add);
      addTearDown(viewing.cancel);
      await until(() => read.isNotEmpty, what: 'the review read');
      await reviews.code(page.id!, path);
      return (page: page, pid: reviews.languageServers.keys.single);
    }

    /// [path] of harbor's checkout written with [text] and read in Files,
    /// its code too, as the app reads it: the pid of the server Files
    /// asked, the one no review asked.
    Future<int> filesRead(HarborPulls harbor, String path, String text) async {
      await File('${harbor.checkout}/$path').writeAsString(text);
      final files = await harbor.world.files();
      final file = await files.file(harbor.projectId, harbor.checkout, path);
      await files.code(harbor.projectId, harbor.checkout, path, file.hash!);
      final reviewed = harbor.world.reviews.languageServers;
      return harbor.world.decisions.servers.running.keys
          .where((pid) => !reviewed.containsKey(pid))
          .single;
    }

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its check "App tests" failed, its review opened from its row, '
      'and the review\'s own ask "Look at the moorings", '
      'and harbor\'s coordinator,',
      () {
        const aboutCheck = 'App tests failed on #11: find why.';
        late HarborPulls harbor;
        late Page page;
        late Teammate coordinator;

        /// The review's own ask, as a device that opens it now reads it.
        Future<String?> askNow() async =>
            (await harbor.world.reviewViewing(page.id!)).first.state!.ask;

        setUp(() async {
          harbor = await harborWithMooring(
            sessionBuilder,
            roles: await teamRoles(),
            runs: [checkRunShape('App tests', conclusion: 'failure')],
          );
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          await harbor.lookAt(11);
          await harbor.world.reviews.setAsk(page.id!, 'Look at the moorings');
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
        });

        group(
          'when you ask the coordinator about one of its checks,',
          () {
            late String message;
            late String? ask;

            setUp(() async {
              await harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                aboutCheck,
                keepAsk: false,
              );
              message = await nextAsk(harbor, coordinator);
              ask = await askNow();
            });

            test('then its agent gets that ask, and the PR.', () {
              expect(message, askTyped('', [aboutCheck, mooringUrl]));
            });

            test('then the review\'s own ask stays.', () {
              expect(ask, 'Look at the moorings');
            });
          },
        );

        test(
          'when you ask the coordinator about one of its checks, with "Only the Linux one: " before what its box came with, '
          'then all of that line is your message (S900).',
          () async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Only the Linux one: $aboutCheck',
              keepAsk: false,
            );

            expect(
              await nextAsk(harbor, coordinator),
              askTyped('Only the Linux one: $aboutCheck', [mooringUrl]),
            );
          },
        );

        test(
          'when you ask the coordinator about one of its checks, and take the review back, '
          'then the review\'s own ask is what stood there before.',
          () async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              aboutCheck,
              keepAsk: false,
            );
            await nextAsk(harbor, coordinator);
            await harbor.world.reviews.takeBack(page.id!);
            final ask = await askNow();

            expect(ask, 'Look at the moorings');
          },
        );

        test(
          'when you start a reviewer about one of its checks, '
          'then the review\'s own ask stays.',
          () async {
            await harbor.world.reviews.startReviewer(
              page.id!,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: '',
                model: 'sonnet',
                effort: 'low',
                role: 'reviewer',
                task: aboutCheck,
              ),
              keepAsk: false,
            );
            final ask = await askNow();

            expect(ask, 'Look at the moorings');
          },
        );
      },
    );

    test(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, and harbor being deleted, '
      'when you start an agent on it, '
      'then it\'s refused: harbor has no folder an agent can start in (A806).',
      () async {
        final harbor = await harborWithMooring(sessionBuilder);
        final page = await harbor.world.reviews.openPull(harbor.projectId, 11);
        await harbor.world.projects.leaves(harbor.projectId);

        final refused = await failureOf(
          () => harbor.world.reviews.startReviewer(
            page.id!,
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: '',
              task: 'Look at the moorings',
            ),
          ),
        );

        expect(
          refused,
          agentError(
            AgentErrorKind.invalid,
            'project ${harbor.projectId} has no folder to start an agent in',
            says: 'This project has no folder, so no agent can start in it.',
          ),
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, your note "Why moor here?" on lib/dock.dart line 1, '
      'and the reviewer role on Codex,',
      () {
        late HarborPulls harbor;
        late Page page;

        setUp(() async {
          harbor = await harborWithMooring(
            sessionBuilder,
            roles: await teamRoles(),
          );
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          await noteOnDock(harbor, page.id!, 'Why moor here?');
        });

        group(
          'when you start a reviewer in the reviewer role on Claude, model "sonnet", effort "low", asking "Look at the moorings",',
          () {
            late AgentView started;
            late Teammate reviewer;

            setUp(() async {
              started = await harbor.world.reviews.startReviewer(
                page.id!,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  model: 'sonnet',
                  effort: 'low',
                  role: 'reviewer',
                  task: 'Look at the moorings',
                ),
              );
              reviewer = (
                agent: started,
                chatId: started.chatId,
                token: '',
              );
              await harbor.world.chats.report(started.id, 'idle');
              await nextAsk(harbor, reviewer);
            });

            test(
              'then a chat named "Moor the ferry" stands in harbor\'s folder, in the reviewer role, on Claude, with model "sonnet" and effort "low".',
              () {
                final chat = harbor.world.chats.agents.chat(started.chatId)!;

                expect(
                  (
                    chat.name,
                    chat.cwd,
                    chat.role,
                    chat.agentKind,
                    chat.model,
                    chat.effort,
                  ),
                  (
                    'Moor the ferry',
                    harbor.checkout,
                    'reviewer',
                    AgentKind.claude,
                    'sonnet',
                    'low',
                  ),
                );
              },
            );

            test(
              'then its agent\'s first message is the ask, the PR, your note\'s line, '
              'and the line on changes.',
              () {
                expect(
                  harbor.world.typedInto(started.id).first,
                  askTyped('Look at the moorings', [
                    mooringUrl,
                    mooringLine(harbor, page),
                    changesLine,
                  ]),
                );
              },
            );

            test('then the review is its page.', () async {
              expect(await harbor.world.pages.heldBy(started.chatId), [
                page.id,
              ]);
            });
          },
        );

        group(
          'when you start a reviewer asking "Look at the moorings" twice at once under one id, then again once the server restarted,',
          () {
            late List<AgentView> started;

            setUp(() async {
              Future<AgentView> start() => harbor.world.reviews.startReviewer(
                page.id!,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  role: 'reviewer',
                  task: 'Look at the moorings',
                ),
                // Its own in every run: chats outlive each test here.
                sendId: 'start-${page.id}',
              );
              final atOnce = await Future.wait([start(), start()]);
              await harbor.world.restart();
              started = [...atOnce, await start()];
              // Its first word comes once the server is back (S899).
              await harbor.world.chats.report(started.first.id, 'idle');
            });

            test('then each answers with one chat.', () {
              expect({for (final agent in started) agent.chatId}, hasLength(1));
            });

            test('then its agent was asked once.', () async {
              final reviewer = (
                agent: started.first,
                chatId: started.first.chatId,
                token: '',
              );
              await nextAsk(harbor, reviewer);

              expect(asksIn(harbor, reviewer), hasLength(1));
            });
          },
        );

        group(
          'when you start a reviewer asking "Look at the moorings" under one id, its agent rests, hc types it and loses its connection before it answers, and the same start goes again under that id once hc is back,',
          () {
            late AgentView first;
            late AgentView started;
            late int? holder;

            setUp(() async {
              Future<AgentView> start() => harbor.world.reviews.startReviewer(
                page.id!,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  role: 'reviewer',
                  task: 'Look at the moorings',
                ),
                sendId: 'lost-start-${page.id}',
              );
              first = await start();
              await answerLost(
                harbor.world.chats,
                'Look at the moorings',
                () => harbor.world.chats.report(first.id, 'idle'),
              );
              holder = harbor.world.pages.rowOf(page.id!)!.holder;
              started = await start();
            });

            test(
              'then the second answers with the reviewer the first started, which held the review meanwhile.',
              () {
                expect(
                  (first.chatId, holder),
                  (started.chatId, started.chatId),
                );
              },
            );
          },
        );

        group(
          'when you start a reviewer with the words the box came with, slow to give its first word,',
          () {
            late AgentView started;

            setUp(() async {
              started = await harbor.world.reviews.startReviewer(
                page.id!,
                LaunchRequest(kind: AgentKind.claude, cwd: '', task: asItCame),
              );
            });

            test('then its chat shows nothing of it waiting (S900).', () {
              expect(waitingIn(harbor, started.chatId), isEmpty);
            });

            test('then its chat\'s row says the review.', () {
              expect(
                rowLineOf(harbor, started.chatId),
                'Review · Moor the ferry',
              );
            });

            test(
              'and its agent ends before it, '
              'then its chat shows all it was asked, Not sent.',
              () async {
                harbor.world.chats.terminals.exit(started.id, exitCode: 1);
                await until(
                  () => waitingIn(harbor, started.chatId).isNotEmpty,
                  what: 'the ask shown Not sent',
                );

                expect(waitingIn(harbor, started.chatId), [
                  (
                    [
                      asItCame,
                      mooringUrl,
                      mooringLine(harbor, page),
                      changesLine,
                    ].join('\n\n'),
                    'its agent ended',
                  ),
                ]);
              },
            );
          },
        );

        group(
          'when you start a reviewer asking "Look at the moorings", slow to give its first word,',
          () {
            late AgentView started;

            setUp(() async {
              started = await harbor.world.reviews.startReviewer(
                page.id!,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  task: 'Look at the moorings',
                ),
              );
            });

            test('then those words alone wait in its chat (S900).', () {
              expect(waitingIn(harbor, started.chatId), [
                ('Look at the moorings', null),
              ]);
            });

            test('then its chat\'s row says them.', () {
              expect(
                rowLineOf(harbor, started.chatId),
                'Look at the moorings',
              );
            });
          },
        );

        /// What a reviewer on [kind], started to "Look at the moorings", was
        /// typed before its first word, hc taking all it's asked to type, then
        /// the asks it got once its agent said [words] (mechanics only).
        Future<({List<String> before, List<String> after})> slowReviewer(
          AgentKind kind, {
          required List<String> words,
        }) async {
          final started = await harbor.world.reviews.startReviewer(
            page.id!,
            LaunchRequest(kind: kind, cwd: '', task: 'Look at the moorings'),
          );
          final reviewer = (
            agent: started,
            chatId: started.chatId,
            token: '',
          );
          final before = harbor.world.typedInto(started.id);
          for (final word in words) {
            await harbor.world.chats.report(started.id, word);
          }
          await nextAsk(harbor, reviewer);
          return (before: before, after: asksIn(harbor, reviewer));
        }

        test(
          'when you start a reviewer on Claude, slow to give its first word, '
          'then your ask goes in once it rests, and nothing before (S899).',
          () async {
            final typed = await slowReviewer(
              AgentKind.claude,
              words: ['idle'],
            );

            expect(typed.before, isEmpty);
            expect(typed.after, hasLength(1));
          },
        );

        test(
          'when you start a reviewer on Codex, slow to give its first word, which works first, '
          'then your ask goes in once it rests, and nothing before (S899).',
          () async {
            final typed = await slowReviewer(
              AgentKind.codex,
              words: ['working', 'idle'],
            );

            expect(typed.before, isEmpty);
            expect(typed.after, hasLength(1));
          },
        );

        test(
          'when you start a reviewer on Antigravity, slow to give its first word, '
          'then your ask goes in once it rests, and nothing before (S899).',
          () async {
            final typed = await slowReviewer(
              AgentKind.antigravity,
              words: ['idle'],
            );

            expect(typed.before, isEmpty);
            expect(typed.after, hasLength(1));
          },
        );

        test(
          'when you start a reviewer on Grok, slow to give its first word, '
          'then your ask goes in once it rests, and nothing before (S899).',
          () async {
            final typed = await slowReviewer(
              AgentKind.grok,
              words: ['idle'],
            );

            expect(typed.before, isEmpty);
            expect(typed.after, hasLength(1));
          },
        );

        group('when you start a reviewer and take the review back,', () {
          late AgentView started;

          setUp(() async {
            started = await harbor.world.reviews.startReviewer(
              page.id!,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: '',
                role: 'reviewer',
                task: 'Look at the moorings',
              ),
            );
            await harbor.world.reviews.takeBack(page.id!);
          });

          test('then its chat is deleted.', () async {
            final row = await Chat.db.findById(
              sessionBuilder.build(),
              started.chatId,
            );

            expect(row!.deletedAt, isNotNull);
          });

          test(
            'then its agent stops: hc killed its program and removed its terminal.',
            () {
              expect(
                [
                  for (final (method, params) in harbor.world.chats.core.calls)
                    if ((method == 'terminal.kill' ||
                            method == 'terminal.rm') &&
                        params['terminal'] == started.id)
                      method,
                ],
                ['terminal.kill', 'terminal.rm'],
              );
            },
          );

          test('then no chat holds the review.', () {
            expect(harbor.world.pages.rowOf(page.id!)!.chatId, noChat);
          });

          test('then the review\'s thread takes no move.', () {
            expect(
              [
                for (final entry in threadOf(harbor, page))
                  if (entry['kind'] == 'move') entry,
              ],
              [],
            );
          });
        });
      },
    );

    test(
      'Given harbor\'s PR #11 "Moor the `ferry` first", its review opened from its row, '
      'when you start a reviewer, '
      'then its chat is named "Moor the ferry first", without the backticks.',
      () async {
        final harbor = await harborWithMooring(
          sessionBuilder,
          title: 'Moor the `ferry` first',
        );
        final page = await harbor.world.reviews.openPull(harbor.projectId, 11);

        final started = await harbor.world.reviews.startReviewer(
          page.id!,
          LaunchRequest(
            kind: AgentKind.claude,
            cwd: '',
            task: 'Look at the moorings',
          ),
        );

        expect(
          harbor.world.chats.agents.chat(started.chatId)!.name,
          'Moor the ferry first',
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, your note "See the cleat" with the image cleat.png on lib/dock.dart line 1, '
      'and harbor\'s coordinator,',
      () {
        late HarborPulls harbor;
        late Page page;
        late String image;
        late Teammate coordinator;

        setUp(() async {
          harbor = await harborWithMooring(sessionBuilder);
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          final note = await noteOnDock(
            harbor,
            page.id!,
            'See the cleat',
            images: [pngImage('cleat.png')],
          );
          image = note.images!.single;
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
        });

        /// The bytes the page's note's image reads as.
        Future<List<int>> pageImage() async => Uint8List.sublistView(
          await harbor.world.pages.image(page.id!, image),
        );

        /// The path on the line of [message] that names an image of the
        /// note's.
        String pathIn(String message) =>
            message.split('\n').singleWhere((line) => line.endsWith('/$image'));

        test(
          'when the note\'s image is read from its page, '
          'then it\'s cleat.png\'s bytes.',
          () async {
            expect(await pageImage(), pngBytes('cleat.png'));
          },
        );

        group('when you ask the coordinator,', () {
          late String message;

          setUp(() async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the cleat',
            );
            message = await nextAsk(harbor, coordinator);
          });

          test('then the page\'s image still reads as cleat.png.', () async {
            expect(await pageImage(), pngBytes('cleat.png'));
          });

          test(
            'then the message names its path in the coordinator\'s images, which holds cleat.png.',
            () {
              final path = pathIn(message);

              expect(
                path,
                harbor.world.images.pathOf(coordinator.chatId, image),
              );
              expect(File(path).readAsBytesSync(), pngBytes('cleat.png'));
            },
          );
        });

        group('when you ask the coordinator and take the review back,', () {
          late String message;

          setUp(() async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the cleat',
            );
            message = await nextAsk(harbor, coordinator);
            await harbor.world.reviews.takeBack(page.id!);
          });

          test('then the page\'s image still reads as cleat.png.', () async {
            expect(await pageImage(), pngBytes('cleat.png'));
          });

          test(
            'then the path the message named still holds cleat.png.',
            () {
              expect(
                File(pathIn(message)).readAsBytesSync(),
                pngBytes('cleat.png'),
              );
            },
          );
        });
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its PRs watched, '
      'and its review opened from its row, held by no chat,',
      () {
        late HarborPulls harbor;
        late List<PullRequestEvent> events;
        late Page page;

        setUp(() async {
          harbor = await harborWithMooring(sessionBuilder);
          events = await harbor.watch();
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
        });

        /// How many times [events] told #11's row.
        int told() => events.where((event) => event.row?.number == 11).length;

        test(
          'when you draft a comment "Moor it at the pier" on lib/dock.dart line 1, '
          'then #11\'s row is told again, your review pending.',
          () async {
            final before = told();
            await harbor.world.reviews.commentOnLines(
              page.id!,
              'lib/dock.dart:1',
              harbor.heads[11],
              'Moor it at the pier',
            );
            await until(() => told() > before, what: '#11 told again');

            expect(rowsHeld(events)[11]!.reviewPending, isTrue);
          },
        );

        test(
          'when you draft a comment and discard it, '
          'then #11\'s row is told again, no review pending.',
          () async {
            final draft = await harbor.world.reviews.commentOnLines(
              page.id!,
              'lib/dock.dart:1',
              harbor.heads[11],
              'Moor it at the pier',
            );
            await until(
              () => rowsHeld(events)[11]!.reviewPending,
              what: '#11 pending',
            );
            final before = told();
            await harbor.world.reviews.discardDraft(page.id!, draft.note!);
            await until(() => told() > before, what: '#11 told again');

            expect(rowsHeld(events)[11]!.reviewPending, isFalse);
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, your note "Why moor here?" on lib/dock.dart line 1, given to harbor\'s coordinator, '
      'and the chats\' models and the pages watched by an app before S567 and by one since,',
      () {
        late HarborPulls harbor;
        late Page page;
        late Teammate coordinator;
        late ModelStream modelsBefore;
        late ModelStream modelsSince;
        final pagesBefore = <PageEvent>[];
        final pagesSince = <PageEvent>[];

        /// The rows of the review that [stream] told, whole or moved, in
        /// order.
        List<Page> rowsTold(ModelStream stream) => [
          for (final event in stream.events)
            ?switch (event) {
              ChatModelEvent(page: ChatPageState(page: final row))
                  when row.id == page.id =>
                row,
              ChatModelEvent(pageMove: ChatPageMove(page: final row?))
                  when row.id == page.id =>
                row,
              _ => null,
            },
        ];

        /// The rows of the review that [events] told, in order.
        List<Page> pagesTold(List<PageEvent> events) => [
          for (final event in events) ...[
            for (final row in event.pages ?? const <Page>[])
              if (row.id == page.id) row,
            if (event.page case final row? when row.id == page.id) row,
          ],
        ];

        /// Collects what [stream] tells into [into] until the group ends.
        void collect(Stream<PageEvent> stream, List<PageEvent> into) {
          final subscription = stream.listen(into.add);
          addTearDown(subscription.cancel);
        }

        setUpAll(() async {
          harbor = await harborWithMooring(sessionBuilder, models: true);
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          await noteOnDock(harbor, page.id!, 'Why moor here?');
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.reviews.giveTo(
            page.id!,
            coordinator.chatId,
            'Look at the moorings',
          );
          await nextAsk(harbor, coordinator);
          modelsBefore = harbor.models!.watch(cards: true);
          modelsSince = harbor.models!.watch(cards: true, holdsNone: true);
          collect(harbor.world.pages.watch(), pagesBefore);
          collect(harbor.world.pages.watch(holdsNone: true), pagesSince);
          await until(
            () =>
                rowsTold(modelsBefore).isNotEmpty &&
                rowsTold(modelsSince).isNotEmpty &&
                pagesTold(pagesBefore).isNotEmpty &&
                pagesTold(pagesSince).isNotEmpty,
            what: 'the review told to both apps',
          );
        });

        group(
          'when you take the review back, '
          'and give it to the coordinator again,',
          () {
            setUpAll(() async {
              await harbor.world.reviews.takeBack(page.id!);
              await until(
                () =>
                    rowsTold(
                      modelsSince,
                    ).any((row) => row.chatId == noChat) &&
                    pagesTold(pagesSince).any((row) => row.chatId == noChat),
                what: 'the review told as no chat\'s to the app since S567',
              );
              final modelsHad = rowsTold(modelsBefore).length;
              final pagesHad = pagesTold(pagesBefore).length;
              await harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                'Look at the moorings',
              );
              await nextAsk(harbor, coordinator, had: 1);
              // Each stream tells in order: the give told after it means
              // the take back before it was told already, or held back.
              await until(
                () =>
                    rowsTold(modelsBefore).length > modelsHad &&
                    pagesTold(pagesBefore).length > pagesHad,
                what: 'the give again told to the app before S567',
              );
            });

            test(
              'then the chats\' models of the app before S567 tell the review as the coordinator\'s alone.',
              () {
                expect(
                  {for (final row in rowsTold(modelsBefore)) row.chatId},
                  {coordinator.chatId},
                );
              },
            );

            test(
              'then the pages watch of the app before S567 tells the review as the coordinator\'s alone.',
              () {
                expect(
                  {for (final row in pagesTold(pagesBefore)) row.chatId},
                  {coordinator.chatId},
                );
              },
            );

            test(
              'then the chats\' models of the app since S567 tell the review as no chat\'s, '
              'and then as the coordinator\'s.',
              () {
                expect(
                  [for (final row in rowsTold(modelsSince)) row.chatId],
                  containsAllInOrder([noChat, coordinator.chatId]),
                );
              },
            );

            test(
              'then the pages watch of the app since S567 tells the review as no chat\'s, '
              'and then as the coordinator\'s.',
              () {
                expect(
                  [for (final row in pagesTold(pagesSince)) row.chatId],
                  containsAllInOrder([noChat, coordinator.chatId]),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, your note "Why moor here?" on lib/dock.dart line 1, '
      'and harbor\'s coordinator,',
      () {
        late HarborPulls harbor;
        late Page page;
        late Teammate coordinator;

        setUp(() async {
          harbor = await harborWithMooring(sessionBuilder);
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          await noteOnDock(harbor, page.id!, 'Why moor here?');
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
        });

        test(
          'when two copies of the same ask give the review to the coordinator at once, and you take it back, '
          'then your note is owed again, where it stood before the first.',
          () async {
            final before = harbor.world.pages.rowOf(page.id!)!.watchedUpTo;
            await Future.wait([
              harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                'Look at the moorings',
              ),
              harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                'Look at the moorings',
              ),
            ]);
            final back = await harbor.world.reviews.takeBack(page.id!);

            expect(back.watchedUpTo, before);
          },
        );
      },
    );

    test(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened by harbor\'s coordinator, '
      'and harbor\'s remote naming its repository Harbor-Dev/Harbor since, '
      'when its row opens its review, '
      'then it opens the coordinator\'s.',
      () async {
        final harbor = await harborWithMooring(sessionBuilder);
        final coordinator = await harbor.world.coordinatorInRepository(
          harbor.checkout,
        );
        await harbor.world.reviews.openFor(coordinator.token, mooringUrl);
        await gitIn(harbor.checkout, [
          'remote',
          'set-url',
          'origin',
          'https://github.com/Harbor-Dev/Harbor.git',
        ]);

        final page = await harbor.world.reviews.openPull(harbor.projectId, 11);

        expect((page.chatId, page.topic), (coordinator.chatId, 'pr-harbor-11'));
      },
    );

    test(
      'Given harbor\'s PR #11 "Moor the ferry", your review of it begun on GitHub and pending, '
      'and its review opened from its row with your summary "Good to go." drafted, '
      'and its PRs watched, read again only in an hour, '
      'when you Post it as Approve, '
      'then #11\'s row is told your review no longer pending, its PRs read no more.',
      () async {
        final harbor = await harborPulls(sessionBuilder, typesNotes: true);
        final pending = {
          'id': 41,
          'state': 'PENDING',
          'user': {'login': 'sam'},
          'commit_id': '',
          'body': '',
        };
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferry',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: mooringOpened,
            reviews: [pending],
          ),
        ], updated: mooringUpdated);
        harbor.github
          ..putList('${HarborPulls.api}/pulls/11/reviews', [
            {...pending, 'commit_id': harbor.heads[11]},
          ], modified: mooringUpdated)
          ..putList(
            '${HarborPulls.api}/pulls/11/reviews/41/comments',
            [],
            modified: mooringUpdated,
          );
        final review = await harbor.world.reviews.openPull(
          harbor.projectId,
          11,
        );
        final summary = await harbor.world.reviews.askSummary(review.id!, '');
        await harbor.world.reviews.editDraft(
          review.id!,
          summary.id!,
          'Good to go.',
        );
        final events = await harbor.watch();
        final lists = harbor.github.questions('StandingPulls').length;
        final was = rowsHeld(events)[11]!.reviewPending;
        final sheet = await harbor.world.reviews.postSheet(review.id!);
        await harbor.world.reviews.post(
          review.id!,
          ReviewVerdict.approve,
          'Good to go.',
          sheet.stamp,
        );
        await until(
          () => !rowsHeld(events)[11]!.reviewPending,
          what: '#11 told no review pending',
        );

        expect(
          [
            was,
            rowsHeld(events)[11]!.reviewPending,
            harbor.github.questions('StandingPulls').length,
          ],
          [true, false, lists],
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry" writing lib/dock.sled, its review opened from its row, '
      'and its lib/dock.sled read by sled\'s server while no chat held it, and given to harbor\'s coordinator,',
      () {
        late HarborPulls harbor;
        late String log;
        late Page page;
        late int pid;
        late Teammate coordinator;

        setUp(() async {
          log = await sledLog();
          harbor = await harborWithSled(
            log,
            number: 11,
            title: 'Moor the ferry',
            writes: const {'lib/dock.sled': 'fn moor(rope) {\n  return 1\n}\n'},
          );
          (page: page, pid: pid) = await reviewRead(
            harbor,
            11,
            'lib/dock.sled',
          );
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.reviews.giveTo(
            page.id!,
            coordinator.chatId,
            'Look at the moorings',
          );
        });

        test(
          'when the coordinator pauses, '
          'then the server is told to exit, by its pid, and ends.',
          () async {
            await harbor.world.pause(coordinator, session: 's567-given-paused');
            await until(
              () => !runs(pid),
              what: 'sled\'s server to end',
              within: const Duration(seconds: 30),
            );

            expect(serverLines(log), contains('exit $pid'));
          },
        );

        group('and taken back,', () {
          setUp(() async {
            await harbor.world.reviews.takeBack(page.id!);
          });

          test(
            'when the coordinator pauses, '
            'then the server runs on, as the review\'s.',
            () async {
              await harbor.world.pause(
                coordinator,
                session: 's567-back-paused',
              );

              expect(
                [
                  serverLines(log).contains('exit $pid'),
                  harbor.world.reviews.languageServers[pid],
                ],
                [
                  false,
                  ['pr-harbor-11'],
                ],
              );
            },
          );

          group('and given to another of harbor\'s chats,', () {
            late Teammate next;

            setUp(() async {
              next = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              await harbor.world.reviews.giveTo(
                page.id!,
                next.chatId,
                'Look at the moorings',
              );
            });

            test(
              'when that chat pauses, '
              'then the server is told to exit, by its pid, and ends.',
              () async {
                await harbor.world.pause(next, session: 's567-next-paused');
                await until(
                  () => !runs(pid),
                  what: 'sled\'s server to end',
                  within: const Duration(seconds: 30),
                );

                expect(serverLines(log), contains('exit $pid'));
              },
            );

            test(
              'when the coordinator pauses, '
              'then the server runs on, as the review\'s.',
              () async {
                await harbor.world.pause(
                  coordinator,
                  session: 's567-first-paused',
                );

                expect(
                  [
                    serverLines(log).contains('exit $pid'),
                    harbor.world.reviews.languageServers[pid],
                  ],
                  [
                    false,
                    ['pr-harbor-11'],
                  ],
                );
              },
            );
          });
        });
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry" writing lib/dock.sled, its review opened from its row, '
      'and its lib/dock.sled read by sled\'s server while no chat held it, '
      'and harbor\'s lib/pier.sled read by another of sled\'s servers in Files, in harbor\'s checkout, where harbor\'s coordinator works, '
      'and the review given to harbor\'s coordinator,',
      () {
        late HarborPulls harbor;
        late String log;
        late Page page;
        late int pid;
        late int files;
        late Teammate coordinator;

        setUp(() async {
          log = await sledLog();
          harbor = await harborWithSled(
            log,
            number: 11,
            title: 'Moor the ferry',
            writes: const {'lib/dock.sled': 'fn moor(rope) {\n  return 1\n}\n'},
          );
          (page: page, pid: pid) = await reviewRead(
            harbor,
            11,
            'lib/dock.sled',
          );
          files = await filesRead(
            harbor,
            'lib/pier.sled',
            'fn light(lamp) {\n  return 2\n}\n',
          );
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.reviews.giveTo(
            page.id!,
            coordinator.chatId,
            'Look at the moorings',
          );
        });

        test(
          'when the coordinator pauses, '
          'then the review\'s server ends, and Files\' runs on.',
          () async {
            await harbor.world.pause(coordinator, session: 's567-files-given');
            await until(
              () => !runs(pid),
              what: 'the review\'s server to end',
              within: const Duration(seconds: 30),
            );

            expect(
              [
                serverLines(log).contains('exit $pid'),
                serverLines(log).contains('exit $files'),
                runs(files),
              ],
              [true, false, true],
            );
          },
        );

        group('and taken back,', () {
          setUp(() async {
            await harbor.world.reviews.takeBack(page.id!);
          });

          test(
            'when the coordinator pauses, '
            'then the review\'s server and Files\' run on.',
            () async {
              await harbor.world.pause(coordinator, session: 's567-files-back');

              expect(
                [
                  harbor.world.reviews.languageServers[pid],
                  harbor.world.decisions.servers.running.containsKey(files),
                ],
                [
                  ['pr-harbor-11'],
                  true,
                ],
              );
            },
          );

          group('and given to another of harbor\'s chats,', () {
            late Teammate next;

            setUp(() async {
              next = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              await harbor.world.reviews.giveTo(
                page.id!,
                next.chatId,
                'Look at the moorings',
              );
            });

            test(
              'when that chat pauses, '
              'then the review\'s server ends, and Files\' runs on.',
              () async {
                await harbor.world.pause(next, session: 's567-files-next');
                await until(
                  () => !runs(pid),
                  what: 'the review\'s server to end',
                  within: const Duration(seconds: 30),
                );

                expect(
                  [
                    serverLines(log).contains('exit $pid'),
                    serverLines(log).contains('exit $files'),
                    runs(files),
                  ],
                  [true, false, true],
                );
              },
            );

            test(
              'when the coordinator pauses, '
              'then the review\'s server and Files\' run on.',
              () async {
                await harbor.world.pause(
                  coordinator,
                  session: 's567-files-first',
                );

                expect(
                  [
                    harbor.world.reviews.languageServers[pid],
                    harbor.world.decisions.servers.running.containsKey(files),
                  ],
                  [
                    ['pr-harbor-11'],
                    true,
                  ],
                );
              },
            );
          });
        });
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, '
      'and harbor\'s coordinator, whose record holds your "Look at it." and its reply "Looked.", '
      'and who was given the review and had it taken back, its chat keeping a line where the review\'s card stood,',
      () {
        late HarborPulls harbor;
        late Page page;
        late Teammate coordinator;

        setUpAll(() async {
          harbor = await harborWithMooring(sessionBuilder, models: true);
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          final at = DateTime.now().toUtc().subtract(const Duration(hours: 1));
          await harbor.world.recordFor(coordinator, [
            claudePrompt('p1', 'Look at it.', at),
            claudeReply(
              'r1',
              'Looked.',
              at.add(const Duration(seconds: 30)),
              tokens: 1000,
            ),
          ], session: 's567-lines');
          await harbor.world.reviews.giveTo(
            page.id!,
            coordinator.chatId,
            'Look at the moorings',
          );
          await harbor.world.reviews.takeBack(page.id!);
        });

        /// The reviews [model]'s turn's lines name.
        List<int> linesOf(ChatModel model) => [
          for (final item in model.turn.items)
            if (item.kind == ChatItemKind.pageLine) ?item.pageId,
        ];

        /// The chats of the pages [model] holds of the review.
        List<int> chatsOf(ChatModel model) => [
          for (final held in model.pages)
            if (held.page.id == page.id) held.page.chatId,
        ];

        test(
          'when an app before S567 reads the coordinator\'s chat whole, '
          'then it holds the review\'s line, and its pages no review.',
          () async {
            final model = await harbor.models!.models.model(
              coordinator.chatId,
            );

            expect(linesOf(model), [page.id]);
            expect(chatsOf(model), isEmpty);
          },
        );

        test(
          'when an app since S567 reads the coordinator\'s chat whole, '
          'then it holds the review\'s line, and its pages the review, as no chat\'s.',
          () async {
            final model = await harbor.models!.models.model(
              coordinator.chatId,
              holdsNone: true,
            );

            expect(linesOf(model), [page.id]);
            expect(chatsOf(model), [noChat]);
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, '
      'and harbor\'s coordinator, its pages two items each, whose record holds your "Look at it." and its reply "Looked.", '
      'and who was given the review and had it taken back, its chat keeping a line where the review\'s card stood, '
      'and your "Step 2." and its reply since,',
      () {
        late HarborPulls harbor;
        late Page page;
        late Teammate coordinator;
        late String? before;

        setUpAll(() async {
          harbor = await harborWithMooring(
            sessionBuilder,
            models: true,
            pager: (adapter) => TranscriptPager(
              adapter: adapter,
              minItems: 2,
              // Shorter than a line: its newest page may begin at any.
              window: 64,
              firstWindow: 64,
            ),
          );
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          final at = DateTime.now().toUtc().subtract(const Duration(hours: 1));
          final record = await harbor.world.recordFor(coordinator, [
            claudePrompt('p1', 'Look at it.', at),
            claudeReply(
              'r1',
              'Looked.',
              at.add(const Duration(seconds: 30)),
              tokens: 1000,
            ),
          ], session: 's567-history');
          await harbor.world.reviews.giveTo(
            page.id!,
            coordinator.chatId,
            'Look at the moorings',
          );
          await harbor.world.reviews.takeBack(page.id!);
          final since = DateTime.now().toUtc().add(const Duration(minutes: 1));
          await appendLines(record, [
            claudePrompt('p2', 'Step 2.', since),
            claudeReply(
              'r2',
              'Done 2.',
              since.add(const Duration(seconds: 30)),
              tokens: 1000,
            ),
          ]);
          await until(
            () =>
                harbor.models!.chats.list
                    .rowOf(coordinator.chatId)
                    ?.latestMessage ==
                'Done 2.',
            what: 'the coordinator\'s row to read "Done 2."',
          );
          before = (await harbor.models!.models.model(
            coordinator.chatId,
          )).turn.before;
        });

        /// The coordinator's history above its turn, as an app reads it
        /// back, with [holdsNone] as one since S567: the reviews its lines
        /// name, and the chats of the pages it holds of the review.
        Future<({List<int> lines, List<int> chats})> historyRead({
          required bool holdsNone,
        }) async {
          final lines = <int>[];
          final chats = <int>[];
          var cursor = before;
          while (cursor != null) {
            final history = await harbor.models!.models.historyBefore(
              coordinator.chatId,
              cursor,
              holdsNone: holdsNone,
            );
            lines.addAll([
              for (final item in history.items)
                if (item.kind == ChatItemKind.pageLine) ?item.pageId,
            ]);
            chats.addAll([
              for (final held in history.pages)
                if (held.page.id == page.id) held.page.chatId,
            ]);
            cursor = history.before;
          }
          return (lines: lines, chats: chats);
        }

        test(
          'when an app before S567 reads the coordinator\'s history back, '
          'then it holds the review\'s line, and its pages no review.',
          () async {
            final read = await historyRead(holdsNone: false);

            expect(read.lines, [page.id]);
            expect(read.chats, isEmpty);
          },
        );

        test(
          'when an app since S567 reads the coordinator\'s history back, '
          'then it holds the review\'s line, and its pages the review, as no chat\'s.',
          () async {
            final read = await historyRead(holdsNone: true);

            expect(read.lines, [page.id]);
            expect(read.chats, [noChat]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
