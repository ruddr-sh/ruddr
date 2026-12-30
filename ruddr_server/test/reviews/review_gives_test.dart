import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/sends.dart' show answerLost, stoppedBeforeTyped;
import '../decisions/support/asks.dart';
import '../github/support/harbor_pulls.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/mooring_review.dart';

/// A PR's review held by no chat, and its gives (S567; github-prs/p3 A;
/// github.md, *Pull requests, Collaborators*): opened from its row, yours
/// alone until Ask an agent gives it to one of the project's chats, and Undo
/// gives it back; on harbor-dev/harbor's made-up PR #11 on a fake GitHub.
/// What a give meets beside your note, a reviewer New reviewer starts too, is
/// review_gives_beside_test.dart's (S939).
void main() {
  withServerpod('A PR\'s review with no chat', (sessionBuilder, _) {
    group(
      'Given harbor\'s PR #11 "Moor the ferry" by tove, a CONTRIBUTOR,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborWithMooring(sessionBuilder);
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
          harbor = await harborWithMooring(sessionBuilder);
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
          harbor = await harborWithMooring(sessionBuilder);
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
          harbor = await harborWithMooring(sessionBuilder);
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
                    mooringUrl,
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
                [mooringUrl, mooringLine(harbor, page)],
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
                mooringUrl,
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
                mooringUrl,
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
                [mooringUrl, mooringLine(harbor, page)],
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
                      mooringUrl,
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
              askTyped('', [
                mooringUrl,
                mooringLine(harbor, page),
                changesLine,
              ]),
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
                mooringUrl,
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
  }, rollbackDatabase: RollbackDatabase.disabled);
}
