import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../chats/support/model_world.dart';
import '../chats/support/sends.dart' show answerLost, stoppedBeforeTyped;
import '../decisions/support/asks.dart';
import '../decisions/support/decision_world.dart';
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart' show checkRunShape;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/review_repos.dart' show gitIn;

/// A PR's review held by no chat, and its gives (S567; github-prs/p3 A;
/// github.md, *Pull requests, Collaborators*): opened from its row, yours
/// alone until Ask an agent gives it to one of the project's chats, or to
/// a reviewer New reviewer starts, and Undo gives it back; on
/// harbor-dev/harbor's made-up PR #11 on a fake GitHub.
void main() {
  withServerpod('A PR\'s review with no chat', (sessionBuilder, _) {
    final opened = DateTime.utc(2026, 12, 9, 9);
    final updated = DateTime.utc(2026, 12, 10, 8);

    /// A scratch file for sled's servers to log to, gone after the test.
    Future<String> sledLog() async {
      final scratch = await Directory.systemTemp.createTemp('dock.');
      addTearDown(() => scratch.delete(recursive: true));
      return '${scratch.path}/server.log';
    }

    /// Harbor with its PR [number], [title], by tove, writing [writes],
    /// its code read in sled's servers, which log to [log].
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
          association: 'CONTRIBUTOR',
          at: opened,
          writes: writes,
        ),
      ], updated: updated);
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

    const url = 'https://github.com/harbor-dev/harbor/pull/11';
    const changesLine =
        'Where a note explicitly asks for a change, make it. Otherwise, '
        'discuss it with me before changing anything.';

    /// harbor with its open PR #11, titled [title], by tove, a
    /// CONTRIBUTOR, whose one commit writes lib/dock.dart "moor", its
    /// chats starting in [roles] when given, and what a give sends typed
    /// into their agents, the chats' models over them with [models]
    /// (mechanics only).
    Future<HarborPulls> harborWithMooring({
      Roles? roles,
      bool models = false,
      TranscriptPager Function(TranscriptAdapter adapter)? pager,
      String title = 'Moor the ferry',
      List<Map<String, Object?>> runs = const [],
    }) async {
      final harbor = await harborPulls(
        sessionBuilder,
        roles: roles,
        typesNotes: true,
        models: models,
        pager: pager,
      );
      await harbor.put([
        HarborPull(
          11,
          title: title,
          author: 'tove',
          association: 'CONTRIBUTOR',
          at: opened,
          writes: const {'lib/dock.dart': 'moor\n'},
          runs: runs,
        ),
      ], updated: updated);
      return harbor;
    }

    /// Your note [text] on lib/dock.dart's line 1 of review [pageId], at
    /// PR #11's head, with [images] (mechanics only).
    Future<PageEntry> noteOnDock(
      HarborPulls harbor,
      int pageId,
      String text, {
      List<ChatImage> images = const [],
    }) => harbor.world.pages.note(
      pageId,
      version: 0,
      path: 'lib/dock.dart:1',
      element: '',
      address: harbor.heads[11],
      text: text,
      images: images,
    );

    /// The messages typed into [chat]'s agent that name PR #11.
    List<String> asksIn(HarborPulls harbor, Teammate chat) => [
      for (final text in harbor.world.typedInto(chat.agent.id))
        if (text.contains(url)) text,
    ];

    /// Once one message naming PR #11 was typed into [chat]'s agent past
    /// the [had] it had, that message.
    Future<String> nextAsk(
      HarborPulls harbor,
      Teammate chat, {
      int had = 0,
    }) async {
      await until(
        () => asksIn(harbor, chat).length > had,
        what: 'the ask typed into chat ${chat.chatId}',
      );
      return asksIn(harbor, chat)[had];
    }

    /// The lines of review [page]'s thread, each decoded.
    List<Map<String, Object?>> threadOf(HarborPulls harbor, Page page) =>
        harbor.world.threadAt(page.folder);

    /// The words Ask an agent's box comes with for PR #11's review.
    const asItCame =
        'Review #11: read its change, then leave your notes on its lines.';

    /// What waits for chat [chatId]'s agent, as its chat shows it: its words,
    /// and why one couldn't be sent.
    List<(String?, String?)> waitingIn(HarborPulls harbor, int chatId) => [
      for (final item in harbor.world.chats.agents.heldOf(chatId))
        (item.text, item.notSent),
    ];

    /// What chat [chatId]'s row in the list says.
    String? rowLineOf(HarborPulls harbor, int chatId) =>
        harbor.world.chats.list.rowOf(chatId)?.line?.text;

    /// The watch line review [page]'s note n1 "Why moor here?" on
    /// lib/dock.dart:1 reads as, at PR #11's head.
    String mooringLine(HarborPulls harbor, Page page) =>
        '${page.topic} page note n1 on lib/dock.dart:1 at '
        '${harbor.heads[11]!.substring(0, 7)} · “Why moor here?”\n'
        '  1 | moor';

    group(
      'Given harbor\'s PR #11 "Moor the ferry" by tove, a CONTRIBUTOR,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborWithMooring();
        });

        test(
          'when its row opens its review, '
          'then the review is project harbor\'s, held by no chat, on topic pr-harbor-11.',
          () async {
            final page = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );

            expect(
              (page.projectId, page.chatId, page.topic, page.kind),
              (harbor.projectId, noChat, 'pr-harbor-11', PageKind.review),
            );
          },
        );

        test(
          'when its row opens its review, '
          'then its row has the server\'s own line after your notes (A675).',
          () async {
            final page = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );

            expect(page.notesLine, changesLine);
          },
        );

        test(
          'when you leave "Fix what each note says." after your notes on its review and the server restarts, '
          'then its row still has your line (A675).',
          () async {
            final page = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );
            await harbor.world.pages.setNotesLine(
              page.id!,
              'Fix what each note says.',
            );
            await harbor.world.restart();

            expect(
              harbor.world.pages.rowOf(page.id!)!.notesLine,
              'Fix what each note says.',
            );
          },
        );

        test(
          'when you empty the line after your notes on its review while a device watches the pages, '
          'then the device is told it\'s empty (A675).',
          () async {
            final page = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );
            final told = <String?>[];
            final watching = harbor.world.pages
                .watch(holdsNone: true)
                .listen((event) => told.add(event.page?.notesLine));
            addTearDown(watching.cancel);
            await until(() => told.isNotEmpty, what: 'the pages listed');

            await harbor.world.pages.setNotesLine(page.id!, '');
            await until(() => told.length > 1, what: 'the page told');

            expect(told.last, '');
          },
        );

        test(
          'when its row opens its review twice, then both open the same page.',
          () async {
            final first = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );
            final second = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );

            expect(second.id, first.id);
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row,',
      () {
        late HarborPulls harbor;
        late Page page;

        setUpAll(() async {
          harbor = await harborWithMooring();
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
        });

        test(
          'when a pages watch starts, '
          'then its snapshot leaves the review out.',
          () async {
            final snapshot = await untilDone(
              harbor.world.pages.watch().first,
              'the pages snapshot',
            );

            expect(
              [for (final row in snapshot.pages!) row.id],
              isNot(contains(page.id)),
            );
          },
        );

        test(
          'when an app reopens it, '
          'then it\'s refused, as its PR\'s row opens it.',
          () async {
            await expectLater(
              harbor.world.reviews.reopen(page.id!),
              throwsA(
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      'review pr-harbor-11 is no chat\'s: its PR\'s row opens it',
                    ),
              ),
            );
          },
        );

        test(
          'when a pages watch that holds pages no chat holds starts, '
          'then its snapshot holds the review, held by no chat.',
          () async {
            final snapshot = await untilDone(
              harbor.world.pages.watch(holdsNone: true).first,
              'the pages snapshot',
            );

            expect(
              [for (final row in snapshot.pages!) (row.id, row.chatId)],
              contains((page.id, noChat)),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, your note "Why moor here?" on lib/dock.dart line 1, its change marked reviewed, '
      'and its ask "Look at the moorings",',
      () {
        late HarborPulls harbor;
        late Page page;
        late String change;

        setUpAll(() async {
          harbor = await harborWithMooring();
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          await noteOnDock(harbor, page.id!, 'Why moor here?');
          final events = await harbor.world.reviewViewing(page.id!);
          change = events.first.view!.files.single.changes.single.id;
          await harbor.world.reviews.mark(page.id!, [change], marked: true);
          await harbor.world.reviews.setAsk(page.id!, 'Look at the moorings');
        });

        group('when the server restarts,', () {
          late ReviewState state;

          setUpAll(() async {
            await harbor.world.restart();
            final events = await harbor.world.reviewViewing(page.id!);
            await until(
              () => events.any((event) => event.state != null),
              what: 'the review\'s state',
            );
            state = events.firstWhere((event) => event.state != null).state!;
          });

          test('then no chat holds its review.', () {
            expect(harbor.world.pages.rowOf(page.id!)!.chatId, noChat);
          });

          test('then its review keeps your note.', () {
            expect(
              [
                for (final entry in threadOf(harbor, page))
                  if (entry['kind'] == 'note') (entry['id'], entry['text']),
              ],
              [('n1', 'Why moor here?')],
            );
          });

          test('then its review keeps its mark.', () {
            expect(state.marked, [change]);
          });

          test('then its review keeps its ask.', () {
            expect(state.ask, 'Look at the moorings');
          });
        });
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
          harbor = await harborWithMooring();
          page = await harbor.world.reviews.openPull(harbor.projectId, 11);
          await noteOnDock(harbor, page.id!, 'Why moor here?');
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
        });

        group('when you ask the coordinator with "Look at the moorings",', () {
          late String message;

          setUp(() async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );
            message = await nextAsk(harbor, coordinator);
          });

          test(
            'then its agent gets one message: the ask, the PR, your note\'s line, '
            'and the line on changes.',
            () {
              expect(
                (asksIn(harbor, coordinator).length, message),
                (
                  1,
                  askTyped('Look at the moorings', [
                    url,
                    mooringLine(harbor, page),
                    changesLine,
                  ]),
                ),
              );
            },
          );

          test('then the review is the coordinator\'s page.', () async {
            expect(await harbor.world.pages.heldBy(coordinator.chatId), [
              page.id,
            ]);
          });

          test('then your note stays where it was.', () {
            expect(
              [
                for (final entry in threadOf(harbor, page))
                  if (entry['kind'] == 'note') (entry['id'], entry['path']),
              ],
              [('n1', 'lib/dock.dart:1')],
            );
          });
        });

        test(
          'when you leave "Fix what each note says." after your notes and ask the coordinator, '
          'then your line goes in your words, after your ask, and none goes after your notes (A675).',
          () async {
            await harbor.world.pages.setNotesLine(
              page.id!,
              'Fix what each note says.',
            );
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );

            expect(
              await nextAsk(harbor, coordinator),
              askTyped(
                'Look at the moorings${typedBlank}Fix what each note says.',
                [url, mooringLine(harbor, page)],
              ),
            );
          },
        );

        test(
          'when you leave "Fix what each note says." after your notes and ask the coordinator with the words the box came with, '
          'then your line alone is yours (A675).',
          () async {
            await harbor.world.pages.setNotesLine(
              page.id!,
              'Fix what each note says.',
            );
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              asItCame,
            );

            expect(
              await nextAsk(harbor, coordinator),
              askTyped('Fix what each note says.', [
                asItCame,
                url,
                mooringLine(harbor, page),
              ]),
            );
          },
        );

        test(
          'when you empty the line after your notes and ask the coordinator, '
          'then your note\'s line is the message\'s last (A675).',
          () async {
            await harbor.world.pages.setNotesLine(page.id!, '');
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );

            expect(
              await nextAsk(harbor, coordinator),
              askTyped('Look at the moorings', [
                url,
                mooringLine(harbor, page),
              ]),
            );
          },
        );

        test(
          'when you leave "Fix what each note says." after your notes, ask the coordinator, take the review back and ask a second coordinator, '
          'then your line goes to the second too (A675).',
          () async {
            await harbor.world.pages.setNotesLine(
              page.id!,
              'Fix what each note says.',
            );
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );
            await nextAsk(harbor, coordinator);
            await harbor.world.reviews.takeBack(page.id!);
            final second = await harbor.world.coordinatorBeside(coordinator);
            await harbor.world.reviews.giveTo(
              page.id!,
              second.chatId,
              'Look at the moorings',
            );

            expect(
              await nextAsk(harbor, second),
              askTyped(
                'Look at the moorings${typedBlank}Fix what each note says.',
                [url, mooringLine(harbor, page)],
              ),
            );
          },
        );

        group(
          'when you ask the coordinator with the words the box came with,',
          () {
            late String message;

            setUp(() async {
              await harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                asItCame,
              );
              message = await nextAsk(harbor, coordinator);
            });

            test(
              'then its agent gets one message, none of it yours: the ask, the PR, your note\'s line, and the line on changes (S900).',
              () {
                expect(
                  (asksIn(harbor, coordinator).length, message),
                  (
                    1,
                    askTyped('', [
                      asItCame,
                      url,
                      mooringLine(harbor, page),
                      changesLine,
                    ]),
                  ),
                );
              },
            );

            test('then its chat\'s row says the review.', () {
              expect(
                rowLineOf(harbor, coordinator.chatId),
                'Review · Moor the ferry',
              );
            });
          },
        );

        test(
          'when you ask the coordinator with the box emptied, '
          'then its agent gets one message, none of it yours: the PR, your note\'s line, and the line on changes (S900).',
          () async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              '',
            );

            expect(
              await nextAsk(harbor, coordinator),
              askTyped('', [url, mooringLine(harbor, page), changesLine]),
            );
          },
        );

        test(
          'when you ask the coordinator with the words the box came with, and take the review back, '
          'then its chat\'s row says the review no more.',
          () async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              asItCame,
            );
            await nextAsk(harbor, coordinator);
            final given = rowLineOf(harbor, coordinator.chatId);
            await harbor.world.reviews.takeBack(page.id!);

            expect(
              (given, rowLineOf(harbor, coordinator.chatId)),
              ('Review · Moor the ferry', null),
            );
          },
        );

        test(
          'when you ask the coordinator with the words the box came with twice under one id, and note "And the buoys?" on that line, '
          'then its agent is asked once.',
          () async {
            for (var pressed = 0; pressed < 2; pressed++) {
              await harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                asItCame,
                // Its own in every run: chats outlive each test here.
                sendId: 'pressed-${page.id}',
              );
            }
            await noteOnDock(harbor, page.id!, 'And the buoys?');
            await harbor.world.pages.sendNotes(page.id!);
            // Typed after what the second press would have typed.
            await until(
              () => harbor.world
                  .typedInto(coordinator.agent.id)
                  .any((text) => text.contains('And the buoys?')),
              what: 'the note typed after it',
            );

            expect(asksIn(harbor, coordinator), hasLength(1));
          },
        );

        group(
          'when you ask the coordinator under one id, hc types it and loses its connection before it answers, and the same ask goes again under that id once hc is back,',
          () {
            late AgentErrorKind? lost;
            late List<String> asks;
            late List<int> held;

            setUp(() async {
              Future<Page> ask() => harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                'Look at the moorings',
                sendId: 'lost-${page.id}',
              );
              lost = await answerLost(
                harbor.world.chats,
                'Look at the moorings',
                ask,
              );
              await ask();
              asks = asksIn(harbor, coordinator);
              held = await harbor.world.pages.heldBy(coordinator.chatId);
            });

            test('then the first ask fails, hc out of reach.', () {
              expect(lost, AgentErrorKind.unavailable);
            });

            test('then its agent is asked once.', () {
              expect(asks, hasLength(1));
            });

            test('then the review is the coordinator\'s page.', () {
              expect(held, [page.id]);
            });
          },
        );

        test(
          'when you ask the coordinator under one id, and the server stops before hc types it, '
          'then the review is still the coordinator\'s page, for the ask its next start types.',
          () async {
            await stoppedBeforeTyped(
              harbor.world.chats,
              coordinator.agent,
              () => harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                'Look at the moorings',
                sendId: 'stopped-${page.id}',
              ),
            );

            expect(
              harbor.world.pages.rowOf(page.id!)!.holder,
              coordinator.chatId,
            );
          },
        );

        group(
          'when you ask the coordinator under one id, note "And the buoys?" on that line, and the same ask goes again under that id once the server restarted,',
          () {
            late List<String> asks;
            late String owed;

            setUp(() async {
              Future<Page> ask() => harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                'Look at the moorings',
                // Its own in every run: chats outlive each test here.
                sendId: 'ask-${page.id}',
              );
              await ask();
              await nextAsk(harbor, coordinator);
              await noteOnDock(harbor, page.id!, 'And the buoys?');
              await harbor.world.restart();
              await ask();
              await harbor.world.pages.sendNotes(page.id!);
              // Typed after what the second ask would have typed.
              owed = await harbor.world.nextWatch(coordinator);
              asks = asksIn(harbor, coordinator);
            });

            test('then its agent is asked once.', () {
              expect(asks, hasLength(1));
            });

            test('then its agent gets the note, as any note of yours.', () {
              expect(owed, contains('“And the buoys?”'));
            });
          },
        );

        test(
          'when you ask the coordinator under one id, then again under another, '
          'then its agent is asked twice.',
          () async {
            for (final which in ['first', 'second']) {
              await harbor.world.reviews.giveTo(
                page.id!,
                coordinator.chatId,
                'Look at the moorings',
                sendId: '$which-${page.id}',
              );
            }

            expect(
              await nextAsk(harbor, coordinator, had: 1),
              startsWith('Look at the moorings'),
            );
          },
        );

        group('when you ask the coordinator and take the review back,', () {
          setUp(() async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );
            await nextAsk(harbor, coordinator);
            await harbor.world.reviews.takeBack(page.id!);
          });

          test('then no chat holds the review.', () {
            expect(harbor.world.pages.rowOf(page.id!)!.chatId, noChat);
          });

          test('then the coordinator holds no page.', () async {
            expect(await harbor.world.pages.heldBy(coordinator.chatId), []);
          });

          test('then your note stays.', () {
            expect(
              [
                for (final entry in threadOf(harbor, page))
                  if (entry['kind'] == 'note') entry['id'],
              ],
              ['n1'],
            );
          });

          test(
            'then the review\'s thread says it left the coordinator for no chat.',
            () {
              expect(
                [
                  for (final entry in threadOf(harbor, page))
                    if (entry['kind'] == 'move')
                      (entry['fromChatId'], entry['toChatId']),
                ],
                [(coordinator.chatId, null)],
              );
            },
          );
        });

        test(
          'when you ask the coordinator, take the review back and ask a second coordinator, '
          'then the second\'s message holds your note again.',
          () async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );
            await nextAsk(harbor, coordinator);
            await harbor.world.reviews.takeBack(page.id!);
            final second = await harbor.world.coordinatorBeside(coordinator);
            await harbor.world.reviews.giveTo(
              page.id!,
              second.chatId,
              'Look at the moorings',
            );

            expect(
              await nextAsk(harbor, second),
              askTyped('Look at the moorings', [
                url,
                mooringLine(harbor, page),
                changesLine,
              ]),
            );
          },
        );

        test(
          'when you ask the coordinator and open the PR\'s row again, '
          'then its page names the coordinator.',
          () async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );
            final again = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );

            expect((again.id, again.chatId), (page.id, coordinator.chatId));
          },
        );

        test(
          'when you ask the coordinator and a second one after it, '
          'then the second is refused, naming the coordinator\'s chat.',
          () async {
            await harbor.world.reviews.giveTo(
              page.id!,
              coordinator.chatId,
              'Look at the moorings',
            );
            final second = await harbor.world.coordinatorBeside(coordinator);

            await expectLater(
              harbor.world.reviews.giveTo(
                page.id!,
                second.chatId,
                'Look at the moorings',
              ),
              throwsA(
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      'chat ${coordinator.chatId} holds review pr-harbor-11: '
                          'one review a PR, given to the chat that holds it',
                    ),
              ),
            );
          },
        );
      },
    );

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
              expect(message, askTyped('', [aboutCheck, url]));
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
              askTyped('Only the Linux one: $aboutCheck', [url]),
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

    group(
      'Given harbor\'s PR #11 "Moor the ferry", its review opened from its row, your note "Why moor here?" on lib/dock.dart line 1, '
      'and the reviewer role on Codex,',
      () {
        late HarborPulls harbor;
        late Page page;

        setUp(() async {
          harbor = await harborWithMooring(roles: await teamRoles());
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
                    url,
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
                      url,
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
        final harbor = await harborWithMooring(title: 'Moor the `ferry` first');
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
          harbor = await harborWithMooring();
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
          harbor = await harborWithMooring();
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
          harbor = await harborWithMooring(models: true);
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
          harbor = await harborWithMooring();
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
        final harbor = await harborWithMooring();
        final coordinator = await harbor.world.coordinatorInRepository(
          harbor.checkout,
        );
        await harbor.world.reviews.openFor(coordinator.token, url);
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
            at: opened,
            reviews: [pending],
          ),
        ], updated: updated);
        harbor.github
          ..putList('${HarborPulls.api}/pulls/11/reviews', [
            {...pending, 'commit_id': harbor.heads[11]},
          ], modified: updated)
          ..putList(
            '${HarborPulls.api}/pulls/11/reviews/41/comments',
            [],
            modified: updated,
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
          harbor = await harborWithMooring(models: true);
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
