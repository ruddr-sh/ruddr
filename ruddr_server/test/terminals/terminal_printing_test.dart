import 'package:hc_client/hc_client.dart' show HcResync;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/terminals/chat_terminals.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/terminal_watch.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/terminals_world.dart';

/// When a chat's own terminals print (S393; terminal.md, *A chat's own
/// terminals*, terminal/p5 D, p8 A): each that runs has its output watched
/// with hc's `terminal.wait`, never an agent's, until it ends; each lists
/// whether it's printing and when it last printed, kept across a restart,
/// and is unseen once it printed since you last looked at it. Each test
/// runs on a fake hc whose waits it answers, as hc_client's own tests of
/// its output watch do.
void main() {
  withServerpod('When a chat\'s own terminals print', (sessionBuilder, _) {
    /// How long a terminal prints nothing before it's no longer printing,
    /// short for the tests' sake: they answer hc's waits themselves.
    const quiet = Duration(milliseconds: 50);

    group(
      'Given a coordinator\'s chat with a terminal of yours that you last looked at an hour ago, '
      'and the app watching its project\'s terminals,',
      () {
        late TerminalsWorld world;
        late String address;
        late PrintWait first;
        late TerminalsSeen project;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          final app = await world.project('app', folder);
          final coordinator = await world.chat(folder, project: app);
          await world.serverStarts(quiet: quiet);
          address = (await world.terminals.open(coordinator.id!)).address;
          first = await world.fake.waits.next(address);
          final hourAgo = DateTime.now().toUtc().subtract(
            const Duration(hours: 1),
          );
          world.fake.label(address, {
            ChatTerminals.seenLabel: '${hourAgo.millisecondsSinceEpoch}',
          });
          project = world.watching(world.terminals.watchProject(app.id!));
          await project.until(
            (listed) =>
                listed.single.seenAt?.millisecondsSinceEpoch ==
                hourAgo.millisecondsSinceEpoch,
            what: 'the terminal listed, seen an hour ago',
          );
        });

        group('when it prints,', () {
          late DateTime answered;
          late PrintWait following;

          setUp(() async {
            answered = DateTime.now();
            first.answer('output');
            following = await world.fake.waits.next(address);
            await project.until(
              (listed) => listed.single.printing ?? false,
              what: 'the terminal listed printing',
            );
          });

          test(
            'then the project lists it printing, unseen, last printed as hc answered (terminal/p8 A).',
            () {
              final terminal = project.listed.single;
              expect([terminal.printing, terminal.unseen], [true, true]);
              expect(
                terminal.printedAt?.millisecondsSinceEpoch,
                inInclusiveRange(
                  answered.millisecondsSinceEpoch,
                  following.arrivedAt.millisecondsSinceEpoch,
                ),
              );
            },
          );
        });

        group(
          'when it prints, prints again, and prints nothing for the quiet time after,',
          () {
            late DateTime firstPrint;
            late DateTime printedAgain;
            late DateTime askedAgain;

            setUp(() async {
              first.answer('output');
              final printing = await world.fake.waits.next(address);
              await project.until(
                (listed) => listed.single.printing ?? false,
                what: 'the terminal listed printing',
              );
              firstPrint = project.listed.single.printedAt!;
              printedAgain = DateTime.now();
              printing.answer('output');
              final quietTime = await world.fake.waits.next(address);
              askedAgain = quietTime.arrivedAt;
              quietTime.answer('timeout');
              await project.until(
                (listed) => listed.single.printing == false,
                what: 'the terminal listed no longer printing',
              );
            });

            test(
              'then the project lists it no longer printing, still unseen, last printed at its second print (terminal/p8 A).',
              () {
                final terminal = project.listed.single;
                expect([terminal.printing, terminal.unseen], [false, true]);
                expect(
                  terminal.printedAt?.millisecondsSinceEpoch,
                  allOf(
                    greaterThan(firstPrint.millisecondsSinceEpoch),
                    inInclusiveRange(
                      printedAgain.millisecondsSinceEpoch,
                      askedAgain.millisecondsSinceEpoch,
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator\'s chat with a terminal of yours that printed since you last looked at it an hour ago, '
      'and the app watching the chat\'s and the project\'s terminals, which list it unseen,',
      () {
        late TerminalsWorld world;
        late String address;
        late TerminalsSeen chat;
        late TerminalsSeen project;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          final app = await world.project('app', folder);
          final coordinator = await world.chat(folder, project: app);
          await world.serverStarts(quiet: quiet);
          address = (await world.terminals.open(coordinator.id!)).address;
          final hourAgo = DateTime.now().toUtc().subtract(
            const Duration(hours: 1),
          );
          world.fake.label(address, {
            ChatTerminals.seenLabel: '${hourAgo.millisecondsSinceEpoch}',
          });
          (await world.fake.waits.next(address)).answer('output');
          (await world.fake.waits.next(address)).answer('timeout');
          chat = world.watching(world.terminals.watch(coordinator.id!));
          project = world.watching(world.terminals.watchProject(app.id!));
          for (final list in [chat, project]) {
            await list.until(
              (listed) =>
                  listed.single.printing == false &&
                  (listed.single.unseen ?? false),
              what: 'the terminal listed unseen, no longer printing',
            );
          }
        });

        group('when you open its view and close it a minute later,', () {
          late DateTime closed;
          late List<bool?> chatSaw;
          late List<bool?> projectSaw;

          setUp(() async {
            final opened = inMs(DateTime.now());
            closed = opened.add(const Duration(minutes: 1));
            final from = (
              chat: chat.events.length,
              project: project.events.length,
            );
            world.now = opened;
            final view = TerminalWatch.sized(
              (view) => world.terminals.view(address, view),
            )..size(80, 24);
            addTearDown(view.close);
            await project.until(
              (listed) => listed.single.seenAt == opened,
              what: 'the terminal seen as its view opened',
            );
            world.now = closed;
            await view.close();
            for (final list in [chat, project]) {
              await list.until(
                (listed) => listed.single.seenAt == closed,
                what: 'the terminal seen as its view closed',
              );
            }
            chatSaw = unseenIn(chat, from: from.chat);
            projectSaw = unseenIn(project, from: from.project);
          });

          test(
            'then the chat lists it seen as its view closed, never unseen from its opening on (terminal/p5 D).',
            () {
              expect(
                [chat.listed.single.seenAt, chatSaw],
                [closed, everyElement(isFalse)],
              );
            },
          );

          test(
            'then the project lists it seen as its view closed, never unseen from its opening on (terminal/p8 A).',
            () {
              expect(
                [project.listed.single.seenAt, projectSaw],
                [closed, everyElement(isFalse)],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator\'s chat with a terminal of yours whose only view, open since a minute ago, saw it print and go quiet, '
      'and the app watching the chat\'s and the project\'s terminals,',
      () {
        late TerminalsWorld world;
        late String address;
        late TerminalWatch view;
        late TerminalsSeen chat;
        late TerminalsSeen project;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          final app = await world.project('app', folder);
          final coordinator = await world.chat(folder, project: app);
          await world.serverStarts(quiet: quiet);
          address = (await world.terminals.open(coordinator.id!)).address;
          world.now = inMs(
            DateTime.now().subtract(const Duration(minutes: 1)),
          );
          chat = world.watching(world.terminals.watch(coordinator.id!));
          project = world.watching(world.terminals.watchProject(app.id!));
          view = TerminalWatch.sized(
            (view) => world.terminals.view(address, view),
          )..size(80, 24);
          addTearDown(view.close);
          await until(() => view.sizes.isNotEmpty, what: 'its view sized');
          (await world.fake.waits.next(address)).answer('output');
          (await world.fake.waits.next(address)).answer('timeout');
          for (final list in [chat, project]) {
            await list.until(
              (listed) =>
                  listed.single.printing == false &&
                  listed.single.printedAt != null,
              what: 'the terminal listed quiet, having printed',
            );
          }
        });

        group('when its view closes a minute later, nothing printed since,', () {
          late DateTime closed;
          late List<bool?> chatSaw;
          late List<bool?> projectSaw;

          setUp(() async {
            closed = inMs(DateTime.now().add(const Duration(minutes: 1)));
            final from = (
              chat: chat.events.length,
              project: project.events.length,
            );
            world.now = closed;
            await view.close();
            for (final list in [chat, project]) {
              await list.until(
                (listed) => listed.single.seenAt == closed,
                what: 'the terminal seen as its view closed',
              );
            }
            chatSaw = unseenIn(chat, from: from.chat);
            projectSaw = unseenIn(project, from: from.project);
          });

          test(
            'then the chat lists it seen as its view closed, never unseen meanwhile (terminal/p5 D).',
            () {
              expect(
                [chat.listed.single.seenAt, chatSaw],
                [closed, everyElement(isFalse)],
              );
            },
          );

          test(
            'then the project lists it seen as its view closed, never unseen meanwhile (terminal/p8 A).',
            () {
              expect(
                [project.listed.single.seenAt, projectSaw],
                [closed, everyElement(isFalse)],
              );
            },
          );
        });

        group(
          'when hc goes away a minute later, its view closing with it, and comes back, nothing printed since,',
          () {
            late DateTime closed;
            late String? kept;

            setUp(() async {
              closed = inMs(DateTime.now().add(const Duration(minutes: 1)));
              world.now = closed;
              final resynced = next<HcResync>(world.agents.gateway);
              await world.fake.core.down();
              await untilDone(view.ended, 'its view to close');
              await world.fake.core.listen();
              await resynced;
              await world.hcCaughtUp();
              kept =
                  (world.fake.records[address]!['labels']
                      as Map)[ChatTerminals.seenLabel];
            });

            test(
              'then the chat and the project list it seen as its view closed, not unseen (terminal/p5 D, p8 A).',
              () {
                expect(
                  [
                    for (final list in [chat, project])
                      (list.listed.single.seenAt, list.listed.single.unseen),
                  ],
                  [(closed, false), (closed, false)],
                );
              },
            );

            test('then hc keeps it seen as its view closed.', () {
              expect(kept, '${closed.millisecondsSinceEpoch}');
            });
          },
        );
      },
    );

    group(
      'Given a coordinator\'s chat with a terminal of yours that you last looked at an hour ago, '
      'and its view open on the desktop since,',
      () {
        late TerminalsWorld world;
        late String address;
        late TerminalsSeen project;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          final app = await world.project('app', folder);
          final coordinator = await world.chat(folder, project: app);
          await world.serverStarts(quiet: quiet);
          address = (await world.terminals.open(coordinator.id!)).address;
          world.now = inMs(
            DateTime.now().subtract(const Duration(hours: 1)),
          );
          final view = TerminalWatch.sized(
            (view) => world.terminals.view(address, view),
          )..size(80, 24);
          addTearDown(view.close);
          project = world.watching(world.terminals.watchProject(app.id!));
          await project.until(
            (listed) => listed.single.seenAt == world.now,
            what: 'the terminal seen as its view opened',
          );
        });

        test(
          'when it prints, '
          'then the project lists it printing, never unseen, as you\'re looking at it (terminal/p8 A).',
          () async {
            (await world.fake.waits.next(address)).answer('output');
            await project.until(
              (listed) => listed.single.printing ?? false,
              what: 'the terminal listed printing',
            );

            expect(project.listed.single.unseen, isFalse);
          },
        );
      },
    );

    group(
      'Given a coordinator\'s chat whose agent runs in hc, as after a restart,',
      () {
        late TerminalsWorld world;
        late Chat coordinator;
        late String agent;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
            paused: false,
          );
          agent = await world.agentRuns(coordinator);
        });

        test(
          'when the server starts and the chat starts a terminal of yours, '
          'then hc is asked to wait for your terminal\'s prints alone, never its agent\'s (hc-client/p3 A).',
          () async {
            await world.serverStarts(quiet: quiet);
            final own = (await world.terminals.open(coordinator.id!)).address;
            await world.fake.waits.next(own);
            await world.hcCaughtUp();

            expect(
              [for (final wait in world.fake.waits.asked) wait.terminal],
              allOf(equals([own]), isNot(contains(agent))),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator\'s chat with a terminal of yours that printed, and printed nothing for the quiet time after, '
      'and the server stopped since,',
      () {
        late TerminalsWorld world;
        late Chat coordinator;
        late String address;
        late DateTime printedAt;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts(quiet: quiet);
          address = (await world.terminals.open(coordinator.id!)).address;
          final before = world.watching(
            world.terminals.watch(coordinator.id!),
          );
          (await world.fake.waits.next(address)).answer('output');
          (await world.fake.waits.next(address)).answer('timeout');
          await before.until(
            (listed) => listed.single.printing == false,
            what: 'the terminal listed no longer printing',
          );
          printedAt = before.listed.single.printedAt!;
          await world.fake.waits.next(address);
          await world.hcCaughtUp();
          await world.serverStops();
        });

        test(
          'when the server starts again, '
          'then its chat lists it last printed when it printed before, not printing (terminal/p8 A).',
          () async {
            await world.serverStarts(quiet: quiet);
            final after = world.watching(
              world.terminals.watch(coordinator.id!),
            );
            await world.fake.waits.next(address);
            await after.until(
              (listed) => listed.isNotEmpty,
              what: 'the terminal listed',
            );

            final terminal = after.listed.single;
            expect([terminal.printedAt, terminal.printing], [printedAt, false]);
          },
        );

        test(
          'when the server starts again and the terminal prints, '
          'then its chat lists it printing, last printed as it printed now (terminal/p8 A).',
          () async {
            await world.serverStarts(quiet: quiet);
            final after = world.watching(
              world.terminals.watch(coordinator.id!),
            );
            final printedNow = DateTime.now();
            (await world.fake.waits.next(address)).answer('output');
            await after.until(
              (listed) =>
                  listed.isNotEmpty && (listed.single.printing ?? false),
              what: 'the terminal listed printing',
            );

            final terminal = after.listed.single;
            expect(
              terminal.printedAt?.millisecondsSinceEpoch,
              allOf(
                greaterThan(printedAt.millisecondsSinceEpoch),
                greaterThanOrEqualTo(printedNow.millisecondsSinceEpoch),
              ),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator\'s chat with a terminal of yours that printed, and printed again since, printing still, '
      'and the app watching its terminals,',
      () {
        late TerminalsWorld world;
        late String address;
        late PrintWait held;
        late TerminalsSeen chat;
        late DateTime printedAgain;
        late List<PrintWait> askedBefore;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          final coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts(quiet: quiet);
          address = (await world.terminals.open(coordinator.id!)).address;
          chat = world.watching(world.terminals.watch(coordinator.id!));
          (await world.fake.waits.next(address)).answer('output');
          final printing = await world.fake.waits.next(address);
          await chat.until(
            (listed) => listed.single.printing ?? false,
            what: 'the terminal listed printing',
          );
          printedAgain = DateTime.now();
          printing.answer('output');
          held = await world.fake.waits.next(address);
        });

        group(
          'when its shell exits, hc telling it ended before it answers the wait it held,',
          () {
            setUp(() async {
              askedBefore = [...world.fake.waits.of(address)];
              world.fake.exit(address, exitCode: 0);
              await chat.until(
                (listed) => !listed.single.running,
                what: 'the terminal listed ended',
              );
              held.answer('exit');
              await world.hcCaughtUp();
            });

            test('then hc is asked to wait for none of its prints since.', () {
              expect(world.fake.waits.of(address), askedBefore);
            });

            test(
              'then its chat lists it ended, no longer printing, last printed at its second print (terminal/p8 A).',
              () {
                final terminal = chat.listed.single;
                expect([terminal.running, terminal.printing], [false, false]);
                expect(
                  terminal.printedAt?.millisecondsSinceEpoch,
                  inInclusiveRange(
                    printedAgain.millisecondsSinceEpoch,
                    held.arrivedAt.millisecondsSinceEpoch,
                  ),
                );
              },
            );
          },
        );

        group('when its shell exits and the server restarts,', () {
          late TerminalsSeen after;

          setUp(() async {
            world.fake.exit(address, exitCode: 0);
            held.answer('exit');
            await chat.until(
              (listed) => !listed.single.running,
              what: 'the terminal listed ended',
            );
            await world.hcCaughtUp();
            await world.serverStops();
            askedBefore = [...world.fake.waits.of(address)];
            await world.serverStarts(quiet: quiet);
            after = world.watching(
              world.terminals.watch(chat.listed.single.chatId),
            );
            await after.until(
              (listed) => listed.isNotEmpty,
              what: 'the terminal listed',
            );
            await world.hcCaughtUp();
          });

          test('then hc is asked to wait for none of its prints.', () {
            expect(world.fake.waits.of(address), askedBefore);
          });

          test(
            'then its chat lists it ended, not printing, last printed at its second print (terminal/p8 A).',
            () {
              final terminal = after.listed.single;
              expect([terminal.running, terminal.printing], [false, false]);
              expect(
                terminal.printedAt?.millisecondsSinceEpoch,
                inInclusiveRange(
                  printedAgain.millisecondsSinceEpoch,
                  held.arrivedAt.millisecondsSinceEpoch,
                ),
              );
            },
          );
        });
      },
    );
  });
}

/// Whether [list] listed its one terminal unseen, in each event it brought
/// from its [from]th on.
List<bool?> unseenIn(TerminalsSeen list, {required int from}) => [
  for (final event in list.events.skip(from)) event.terminals!.single.unseen,
];

/// [at] to the millisecond, as hc keeps a time in a label, in UTC.
DateTime inMs(DateTime at) =>
    DateTime.fromMillisecondsSinceEpoch(at.millisecondsSinceEpoch, isUtc: true);
