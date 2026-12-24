@Timeout(Duration(minutes: 6))
library;

import 'package:ruddr_client/standing.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/terminals/chat_terminals.dart';
import 'package:test/test.dart';

import '../agents/support/terminal_watch.dart';
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_events.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/rail_numbers_world.dart';

/// A project's numbers, as its views show them in the rail (S621; shell.md,
/// *A Projects view*): its pages, its decisions and its work's rows that
/// wait on you, and whether one of its terminals printed, through
/// `projects.watchNumbers`, at once and then as what each counts moves, with
/// none of the lists. Each is what its view's list counts. The projects,
/// the pages and their words are made up.
void main() {
  withServerpod('A project\'s numbers', (sessionBuilder, endpoints) {
    /// [numbers], as one value to compare.
    (int, int, int?, bool?) of(ProjectNumbers numbers) =>
        (numbers.pages, numbers.decisions, numbers.work, numbers.printed);

    group(
      'Given project atlas with 110 pages, 9 of them waiting on you: 4 its agent answered your note on, 3 with a note of yours to send, 1 with a question for you, and an archived chat\'s its agent answered your note on, '
      'and among the others a page whose note waits on its agent, one whose question does and one its agent dropped, '
      'and with 335 decisions, 15 of them waiting on you, a review its agent asked you to check and a terminal that printed, '
      'and project harbor with a page and a decision waiting on you,',
      () {
        late DecisionWorld world;
        late ChatTerminals terminals;
        late int atlas;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          RuddrServices.chatList = world.chats.list;
          addTearDown(() => RuddrServices.chatList = null);
          terminals = serveNumbers(world);
          final repository = await gitRepository(name: 'atlas');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final chat = await world.coordinatorInRepository(repository);
          final old = await world.coordinatorInRepository(repository);
          atlas = world.projectOf(chat);

          Future<void> answered(Teammate of, String topic) async {
            final page = await openPage(world, of, repository, topic);
            await noteOn(world, page, 'Fewer?');
            await world.pages.sendNotes(page);
            await world.pages.reply(of.token, '$topic/n1', 'Fewer now.');
          }

          for (var n = 1; n <= 4; n++) {
            await answered(chat, 'answered-$n');
          }
          for (var n = 1; n <= 3; n++) {
            final page = await openPage(world, chat, repository, 'unsent-$n');
            await noteOn(world, page, 'Bigger?');
          }
          await openPage(world, chat, repository, 'asked');
          await ask(world, chat, 'asked', onPage: true);
          final sent = await openPage(world, chat, repository, 'sent');
          await noteOn(world, sent, 'Later?');
          await world.pages.sendNotes(sent);
          await openPage(world, chat, repository, 'given');
          await world.decisions.answer(
            await ask(world, chat, 'given', onPage: true),
            version: 1,
            options: ['A'],
          );
          await answered(chat, 'dropped');
          await world.pages.drop(chat.token, topic: 'dropped');
          await answered(old, 'archived');
          await world.chats.agents.ask(old.chatId, const m.Archive());
          for (var n = 1; n <= 98; n++) {
            await openPage(world, chat, repository, 'quiet-$n');
          }

          // 15 wait: the page's question and 14 more; the answered one and
          // 319 settled ones don't.
          for (var n = 1; n <= 14; n++) {
            await ask(world, chat, 'open-$n', onPage: false);
          }
          for (var n = 1; n <= 319; n++) {
            await ask(world, chat, 'settled-$n', onPage: false);
            await world.decisions.settle(chat.token, 'settled-$n/p1', ['A']);
          }

          await world.reviews.openFor(chat.token, null);
          final address = (await terminals.open(chat.chatId)).address;
          (await world.chats.terminals.waits.next(address)).answer('output');

          final other = await gitRepository(name: 'harbor');
          final harbor = await world.coordinatorInRepository(other);
          await openPage(world, harbor, other, 'elsewhere');
          await ask(world, harbor, 'elsewhere', onPage: true);
        });

        group('when a device watches atlas\'s numbers,', () {
          late ProjectNumbers numbers;

          setUpAll(() async {
            final seen = await watchingNumbers(
              endpoints,
              sessionBuilder,
              atlas,
            );
            await seen.untilNow(
              (now) => now.work == 1 && now.printed != null,
              what: 'its work and its terminals known',
            );
            numbers = seen.now;
          });

          test(
            'then 9 pages, 15 decisions and 1 row of its work wait on you, and a terminal printed.',
            () {
              expect(of(numbers), (9, 15, 1, true));
            },
          );
        });

        group(
          'when a device watches atlas\'s numbers and each list they count,',
          () {
            late ProjectNumbers numbers;
            late ArtifactsEvent kept;
            late List<Decision> decisions;
            late Map<String, WorkRow> work;
            late List<ChatTerminal> printing;

            setUpAll(() async {
              final owner = asOwner(sessionBuilder);
              final seen = await watchingNumbers(
                endpoints,
                sessionBuilder,
                atlas,
              );
              kept = await untilDone(
                endpoints.projects
                    .watchArtifacts(owner, atlas, cards: true)
                    .first,
                'atlas\'s kept list',
              );
              final everyDecision = await untilDone(
                world.decisions.watch().first,
                'the decisions',
              );
              decisions = [
                for (final decision in everyDecision.decisions!)
                  if (decision.projectId == atlas) decision,
              ];
              work = rowsHeld(await followingWork(world.reviews.work(atlas)));
              printing = (await untilDone(
                terminals.watchProject(atlas).first,
                'atlas\'s terminals',
              )).terminals!;
              await seen.untilNow(
                (now) => now.work == 1 && now.printed != null,
                what: 'its work and its terminals known',
              );
              numbers = seen.now;
            });

            test('then the lists hold 110 pages and 335 decisions.', () {
              expect([kept.pages!.length, decisions.length], [110, 335]);
            });

            test('then each number is how many of its list wait on you.', () {
              expect(of(numbers), (
                pagesWaitingIn(kept),
                decisions
                    .where(
                      (row) => DecisionService.turnOf(row) == DecisionTurn.you,
                    )
                    .length,
                work.values
                    .where((row) => row.group == ReviewGroup.waitingOnYou)
                    .length,
                printing.any((terminal) => terminal.unseen!),
              ));
            });
          },
        );
      },
    );

    group(
      'Given project atlas\'s chat holding pages "plan" and "map", its notes going together and nothing waiting on you, '
      'and a device watching atlas\'s numbers, told none,',
      () {
        late DecisionWorld world;
        late Teammate chat;
        late String repository;
        late int plan;
        late NumbersSeen seen;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          serveNumbers(world);
          repository = await gitRepository(name: 'atlas');
          chat = await world.coordinatorInRepository(repository);
          plan = await openPage(world, chat, repository, 'plan');
          await openPage(world, chat, repository, 'map');
          seen = await watchingNumbers(
            endpoints,
            sessionBuilder,
            world.projectOf(chat),
          );
          await seen.untilNow(
            (now) => of(now) == (0, 0, 0, false),
            what: 'nothing waiting',
          );
        });

        test(
          'when you write a note on plan, '
          'then 1 page waits on you, for you to send it.',
          () async {
            await noteOn(world, plan, 'Fewer?');
            await seen.untilNow((now) => now.pages > 0, what: 'a page');

            expect(of(seen.now), (1, 0, 0, false));
          },
        );

        test(
          'when its agent asks "Which way?" on plan, '
          'then the page and the question wait on you.',
          () async {
            await ask(world, chat, 'plan', onPage: true);
            await seen.untilNow(
              (now) => now.pages > 0 && now.decisions > 0,
              what: 'a page and a decision',
            );

            expect(of(seen.now), (1, 1, 0, false));
          },
        );

        test(
          'when its agent asks "Which way?" on no page, '
          'then 1 decision waits on you, and no page.',
          () async {
            await ask(world, chat, 'layout', onPage: false);
            await seen.untilNow((now) => now.decisions > 0, what: 'a decision');

            expect(of(seen.now), (0, 1, 0, false));
          },
        );

        test(
          'when its agent asks you to check its work, '
          'then 1 row of its work waits on you.',
          () async {
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            await world.reviews.openFor(chat.token, null);
            await seen.untilNow((now) => now.work == 1, what: 'a row');

            expect(of(seen.now), (0, 0, 1, false));
          },
        );
      },
    );

    group(
      'Given project atlas\'s chat holding page "plan" with your note "Fewer?", waiting for you to send it, '
      'and a device watching atlas\'s numbers, told the page waits on you,',
      () {
        late DecisionWorld world;
        late int plan;
        late NumbersSeen seen;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          serveNumbers(world);
          final repository = await gitRepository(name: 'atlas');
          final chat = await world.coordinatorInRepository(repository);
          plan = await openPage(world, chat, repository, 'plan');
          await noteOn(world, plan, 'Fewer?');
          seen = await watchingNumbers(
            endpoints,
            sessionBuilder,
            world.projectOf(chat),
          );
          await seen.untilNow((now) => now.pages == 1, what: 'the page');
        });

        test(
          'when you send the page\'s notes, '
          'then no page waits on you.',
          () async {
            await world.pages.sendNotes(plan);
            await seen.untilNow((now) => now.pages != 1, what: 'a move');

            expect(seen.now.pages, 0);
          },
        );

        test(
          'when you have the page\'s notes go at once, '
          'then no page waits on you.',
          () async {
            await world.pages.setNotes(plan, PageNotes.atOnce);
            await seen.untilNow((now) => now.pages != 1, what: 'a move');

            expect(seen.now.pages, 0);
          },
        );

        test(
          'when you delete the note, '
          'then no page waits on you.',
          () async {
            await world.pages.delete(plan, 'n1');
            await seen.untilNow((now) => now.pages != 1, what: 'a move');

            expect(seen.now.pages, 0);
          },
        );
      },
    );

    group(
      'Given project atlas\'s chat holding page "plan" with your note "Fewer?" sent, '
      'and a device watching atlas\'s numbers, told no page waits on you,',
      () {
        late DecisionWorld world;
        late Teammate chat;
        late String repository;
        late int plan;
        late NumbersSeen seen;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          serveNumbers(world);
          repository = await gitRepository(name: 'atlas');
          chat = await world.coordinatorInRepository(repository);
          plan = await openPage(world, chat, repository, 'plan');
          await noteOn(world, plan, 'Fewer?');
          await world.pages.sendNotes(plan);
          seen = await watchingNumbers(
            endpoints,
            sessionBuilder,
            world.projectOf(chat),
          );
        });

        group('when its agent answers it, then you resolve it,', () {
          late List<int> pages;

          setUp(() async {
            await world.pages.reply(chat.token, 'plan/n1', 'Fewer now.');
            await seen.untilNow((now) => now.pages == 1, what: 'the answer');
            await world.pages.resolveYours(plan, 'n1');
            await seen.untilNow((now) => now.pages == 0, what: 'the resolve');
            pages = seen.each((now) => now.pages);
          });

          test('then the page waits on you, then no longer does.', () {
            expect(pages, [0, 1, 0]);
          });
        });

        group(
          'when its agent answers it, then publishes a version that answers it,',
          () {
            late List<int> pages;

            setUp(() async {
              await world.pages.reply(chat.token, 'plan/n1', 'Fewer now.');
              await seen.untilNow((now) => now.pages == 1, what: 'the answer');
              await writeIn(repository, 'plan/index.html', '<p>Fewer.</p>');
              await world.pages.publish(
                chat.token,
                topic: 'plan',
                answers: ['n1'],
              );
              await seen.untilNow((now) => now.pages == 0, what: 'the version');
              pages = seen.each((now) => now.pages);
            });

            test('then the page waits on you, then no longer does.', () {
              expect(pages, [0, 1, 0]);
            });
          },
        );

        group(
          'when you resolve it, write "Still many." in it and send that, '
          'and its agent replies,',
          () {
            late List<int> pages;

            setUp(() async {
              await world.pages.resolveYours(plan, 'n1');
              await world.pages.write(plan, 'n1', 'Still many.');
              await seen.untilNow((now) => now.pages == 1, what: 'the write');
              await world.pages.sendNotes(plan);
              await seen.untilNow((now) => now.pages == 0, what: 'the send');
              await world.pages.reply(chat.token, 'plan/n1', 'Fewer now.');
              await seen.untilNow((now) => now.pages == 1, what: 'the reply');
              pages = seen.each((now) => now.pages);
            });

            test(
              'then the page waits for you to send it, then on its agent, then on you.',
              () {
                expect(pages, [0, 1, 0, 1]);
              },
            );
          },
        );

        group(
          'when its agent answers it, then drops the page and opens it again,',
          () {
            late List<int> pages;

            setUp(() async {
              await world.pages.reply(chat.token, 'plan/n1', 'Fewer now.');
              await seen.untilNow((now) => now.pages == 1, what: 'the answer');
              await world.pages.drop(chat.token, topic: 'plan');
              await seen.untilNow((now) => now.pages == 0, what: 'the drop');
              await world.pages.open(
                chat.token,
                file: '${chat.agent.cwd}/plan/index.html',
                topic: 'plan',
              );
              await seen.untilNow(
                (now) => now.pages == 1,
                what: 'the page back',
              );
              pages = seen.each((now) => now.pages);
            });

            test('then the page waits on you while its chat holds it.', () {
              expect(pages, [0, 1, 0, 1]);
            });
          },
        );
      },
    );

    group(
      'Given project atlas\'s chat holding page "plan" with its question "Which way?", its notes going together, '
      'and a device watching atlas\'s numbers, told both wait on you,',
      () {
        late DecisionWorld world;
        late Teammate chat;
        late int plan;
        late int question;
        late NumbersSeen seen;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          serveNumbers(world);
          final repository = await gitRepository(name: 'atlas');
          chat = await world.coordinatorInRepository(repository);
          plan = await openPage(world, chat, repository, 'plan');
          question = await ask(world, chat, 'plan', onPage: true);
          seen = await watchingNumbers(
            endpoints,
            sessionBuilder,
            world.projectOf(chat),
          );
          await seen.untilNow(
            (now) => (now.pages, now.decisions) == (1, 1),
            what: 'both waiting',
          );
        });

        group(
          'when you answer it with the page\'s notes, send them, '
          'and its agent replies,',
          () {
            late List<(int, int)> counts;

            setUp(() async {
              await world.decisions.answer(
                question,
                version: 1,
                options: ['A'],
                withNotes: true,
              );
              await seen.untilNow(
                (now) => now.decisions == 0,
                what: 'the answer',
              );
              await world.pages.sendNotes(plan);
              await seen.untilNow((now) => now.pages == 0, what: 'the send');
              await world.decisions.reply(
                chat.token,
                'plan/p1',
                'n1',
                'Left it is, but how far?',
              );
              await seen.untilNow(
                (now) => (now.pages, now.decisions) == (1, 1),
                what: 'the reply',
              );
              counts = seen.each((now) => (now.pages, now.decisions));
            });

            test(
              'then the page alone waits, for you to send your answer, then neither does, then both do.',
              () {
                expect(counts, [(1, 1), (1, 0), (0, 0), (1, 1)]);
              },
            );
          },
        );

        test(
          'when its agent settles it, '
          'then neither waits on you.',
          () async {
            await world.decisions.settle(chat.token, 'plan/p1', ['A']);
            await seen.untilNow(
              (now) => now.decisions == 0 && now.pages == 0,
              what: 'the settle',
            );

            expect((seen.now.pages, seen.now.decisions), (0, 0));
          },
        );

        test(
          'when its agent drops the page, '
          'then neither waits on you, its question withdrawn with it.',
          () async {
            await world.pages.drop(chat.token, topic: 'plan');
            await seen.untilNow(
              (now) => now.decisions == 0 && now.pages == 0,
              what: 'the drop',
            );

            expect((seen.now.pages, seen.now.decisions), (0, 0));
          },
        );
      },
    );

    group(
      'Given project atlas\'s archived chat holding page "plan", and project harbor\'s chat holding page "elsewhere", '
      'and a device watching atlas\'s numbers, told no page waits on you,',
      () {
        late DecisionWorld world;
        late int plan;
        late int elsewhere;
        late NumbersSeen seen;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          serveNumbers(world);
          final repository = await gitRepository(name: 'atlas');
          final old = await world.coordinatorInRepository(repository);
          plan = await openPage(world, old, repository, 'plan');
          await world.chats.agents.ask(old.chatId, const m.Archive());
          final other = await gitRepository(name: 'harbor');
          final harbor = await world.coordinatorInRepository(other);
          elsewhere = await openPage(world, harbor, other, 'elsewhere');
          seen = await watchingNumbers(
            endpoints,
            sessionBuilder,
            world.projectOf(old),
          );
          await seen.untilNow(
            (now) => now.work != null && now.printed != null,
            what: 'its work and its terminals known',
          );
        });

        test(
          'when you write a note on elsewhere, then two on plan, and send plan\'s, '
          'then the archived chat\'s page alone counts, told once as it waits and once as you send it.',
          () async {
            final before = seen.told.length;
            await noteOn(world, elsewhere, 'Away?');
            await noteOn(world, plan, 'Later?');
            await noteOn(world, plan, 'And after?');
            await seen.untilNow((now) => now.pages > 0, what: 'plan');
            await world.pages.sendNotes(plan);
            await seen.untilNow((now) => now.pages == 0, what: 'the send');

            expect(
              [
                for (final event in seen.told.skip(before))
                  event.numbers!.pages,
              ],
              [1, 0],
            );
          },
        );
      },
    );

    group(
      'Given project atlas\'s chat whose agent asked you to check its work, '
      'and a device watching atlas\'s numbers, told a row of its work waits on you,',
      () {
        late DecisionWorld world;
        late int review;
        late NumbersSeen seen;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          serveNumbers(world);
          final repository = await gitRepository(name: 'atlas');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final chat = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(chat.token, null);
          review = (await world.pageRowsOf(chat)).single.id!;
          seen = await watchingNumbers(
            endpoints,
            sessionBuilder,
            world.projectOf(chat),
          );
          await seen.untilNow((now) => now.work == 1, what: 'the row');
        });

        test(
          'when you open its review, '
          'then no row of its work waits on you, and no page ever did.',
          () async {
            await world.reviews.opened(review);
            await seen.untilNow((now) => now.work == 0, what: 'the open');

            expect(
              [seen.now.work, seen.each((now) => now.pages).toSet()],
              [
                0,
                {0},
              ],
            );
          },
        );
      },
    );

    group(
      'Given project atlas\'s chat with a terminal of yours that hasn\'t printed, '
      'and a device watching atlas\'s numbers, told none printed and no row of its work waiting on you,',
      () {
        late DecisionWorld world;
        late ChatTerminals terminals;
        late String address;
        late NumbersSeen seen;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          terminals = serveNumbers(world);
          final chat = await world.coordinatorInRepository(
            await gitRepository(name: 'atlas'),
          );
          address = (await terminals.open(chat.chatId)).address;
          seen = await watchingNumbers(
            endpoints,
            sessionBuilder,
            world.projectOf(chat),
          );
          // Its work may be counted after its terminals, and telling that
          // would tell once more that none printed (L560).
          await seen.untilNow(
            (now) => (now.work, now.printed) == (0, false),
            what: 'its work counted and none printed',
          );
        });

        group('when it prints, then you look at it,', () {
          late List<bool?> printed;

          setUp(() async {
            final from = seen.told.length - 1;
            (await world.chats.terminals.waits.next(address)).answer('output');
            await seen.untilNow(
              (now) => now.printed == true,
              what: 'the print',
            );
            final view = TerminalWatch.sized(
              (view) => terminals.view(address, view),
            )..size(80, 24);
            addTearDown(view.close);
            await seen.untilNow(
              (now) => now.printed == false,
              what: 'the look',
            );
            printed = [
              for (final told in seen.told.skip(from)) told.numbers!.printed,
            ];
          });

          test('then one printed, then none you haven\'t looked at.', () {
            expect(printed, [false, true, false]);
          });
        });
      },
    );

    group(
      'Given project atlas, its chat with no page, no decision, no work and no terminal,',
      () {
        late int atlas;

        setUpAll(() async {
          final world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          serveNumbers(world);
          atlas = world.projectOf(
            await world.coordinatorInRepository(
              await gitRepository(name: 'atlas'),
            ),
          );
        });

        group('when a device watches its numbers,', () {
          late NumbersSeen seen;

          setUpAll(() async {
            seen = await watchingNumbers(endpoints, sessionBuilder, atlas);
            await seen.untilNow(
              (now) => now.work != null && now.printed != null,
              what: 'its work and its terminals known',
            );
          });

          test('then nothing waits on you, and none printed.', () {
            expect(of(seen.now), (0, 0, 0, false));
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
