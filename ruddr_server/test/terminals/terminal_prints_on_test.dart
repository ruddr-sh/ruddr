import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/terminal_watch.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/terminals_world.dart';

/// The dot of a terminal of yours that keeps printing (L621; terminal.md,
/// *A chat's own terminals*: "a dot when one printed while hidden",
/// terminal/p5 D, p8 A): what it printed last counts, against when you last
/// looked, though its printing began before. The lists are told it once,
/// however much it prints on. Each test runs on a fake hc that prints as
/// the test has it, but the last, on a real one.
void main() {
  withServerpod('A terminal of yours that keeps printing', (
    sessionBuilder,
    _,
  ) {
    /// How long a terminal prints nothing before it's no longer printing,
    /// short for the tests' sake: they have hc print themselves.
    const quiet = Duration(milliseconds: 50);

    /// Has the terminal at [address] print [times] times, each once the
    /// server asked hc for the print after the last, as a command that
    /// prints on does (mechanics only).
    Future<void> printsOn(
      TerminalsWorld world,
      String address, {
      required int times,
    }) async {
      for (var print = 0; print < times; print++) {
        await until(
          () => world.fake.waits
              .holding(address)
              .any((wait) => wait.heldFor == quiet),
          what: 'hc asked for the next print',
        );
        world.fake.waits.print(address);
      }
    }

    /// Has the terminal at [address], printing until now, print nothing for
    /// the quiet time (mechanics only).
    Future<void> turnsQuiet(TerminalsWorld world, String address) async {
      bool asked(PrintWait wait) => wait.heldFor == quiet;
      await until(
        () => world.fake.waits.holding(address).any(asked),
        what: 'hc asked for a print in the quiet time',
      );
      world.fake.waits.holding(address).firstWhere(asked).answer('timeout');
    }

    /// Opens a view on the terminal at [address], once it's drawn at a size
    /// (mechanics only).
    Future<TerminalWatch> looksAt(TerminalsWorld world, String address) async {
      world.now = DateTime.now().toUtc();
      final view = TerminalWatch.sized(
        (view) => world.terminals.view(address, view),
      )..size(80, 24);
      addTearDown(view.close);
      await until(() => view.sizes.isNotEmpty, what: 'its view sized');
      return view;
    }

    /// Closes [view], and waits until hc has all the server asked it as it
    /// closed (mechanics only).
    Future<void> leaves(TerminalsWorld world, TerminalWatch view) async {
      world.now = DateTime.now().toUtc();
      await view.close();
      await world.hcCaughtUp();
    }

    /// Whether [list] listed its one terminal unseen, in each event it
    /// brought from its [from]th on.
    List<bool?> unseenIn(TerminalsSeen list, {required int from}) => [
      for (final event in list.events.skip(from))
        event.terminals!.single.unseen,
    ];

    group(
      'Given a chat with a terminal of yours printing since before you opened its view, the view still open, '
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
          chat = world.watching(world.terminals.watch(coordinator.id!));
          project = world.watching(world.terminals.watchProject(app.id!));
          (await world.fake.waits.next(address)).answer('output');
          for (final list in [chat, project]) {
            await list.until(
              (listed) => listed.single.printing ?? false,
              what: 'the terminal listed printing',
            );
          }
          view = await looksAt(world, address);
        });

        group('when you close its view and it prints on, ten times,', () {
          late List<bool?> chatTold;
          late List<bool?> projectTold;

          setUp(() async {
            final from = (
              chat: chat.events.length,
              project: project.events.length,
            );
            await leaves(world, view);
            await printsOn(world, address, times: 10);
            await world.hcCaughtUp();
            chatTold = unseenIn(chat, from: from.chat);
            projectTold = unseenIn(project, from: from.project);
          });

          test(
            'then the chat lists it printing and unseen (terminal/p5 D).',
            () {
              final terminal = chat.listed.single;
              expect([terminal.printing, terminal.unseen], [true, true]);
            },
          );

          test(
            'then the project lists it printing and unseen (terminal/p8 A).',
            () {
              final terminal = project.listed.single;
              expect([terminal.printing, terminal.unseen], [true, true]);
            },
          );

          test(
            'then each list is told twice in all: seen as you left, and unseen, once.',
            () {
              expect(
                [chatTold, projectTold],
                [
                  [false, true],
                  [false, true],
                ],
              );
            },
          );
        });

        test(
          'when you close its view and it prints nothing more, '
          'then the chat lists it no longer printing, and not unseen.',
          () async {
            await leaves(world, view);
            await turnsQuiet(world, address);
            await chat.until(
              (listed) => listed.single.printing == false,
              what: 'the terminal listed no longer printing',
            );

            expect(chat.listed.single.unseen, isFalse);
          },
        );

        test(
          'when you close its view, it prints once more, and then nothing, '
          'then the chat lists it no longer printing, unseen, last printed after you left.',
          () async {
            await leaves(world, view);
            final left = chat.listed.single.seenAt!;
            world.fake.waits.print(address);
            await turnsQuiet(world, address);
            await chat.until(
              (listed) => listed.single.printing == false,
              what: 'the terminal listed no longer printing',
            );

            final terminal = chat.listed.single;
            expect(
              [terminal.unseen, terminal.printedAt!.isAfter(left)],
              [true, true],
            );
          },
        );

        test(
          'when you close its view, it prints on, you look at it again, and it prints on after you leave, '
          'then the chat tells it unseen, seen as you look, and unseen again, each once.',
          () async {
            await leaves(world, view);
            await printsOn(world, address, times: 3);
            await chat.until(
              (listed) => listed.single.unseen ?? false,
              what: 'the terminal listed unseen',
            );
            final from = chat.events.length - 1;
            final again = await looksAt(world, address);
            await printsOn(world, address, times: 3);
            await leaves(world, again);
            await printsOn(world, address, times: 3);
            await chat.until(
              (listed) => listed.single.unseen ?? false,
              what: 'the terminal listed unseen again',
            );

            // Seen as its view opened, and as it closed.
            expect(unseenIn(chat, from: from), [true, false, false, true]);
          },
        );

        test(
          'when your phone opens it too, your desktop\'s view closes, and it prints on, '
          'then the chat never lists it unseen, as you\'re looking at it on the phone.',
          () async {
            await looksAt(world, address);
            final from = chat.events.length;
            await leaves(world, view);
            await printsOn(world, address, times: 3);
            await world.hcCaughtUp();

            expect(
              unseenIn(chat, from: from),
              allOf(isNotEmpty, everyElement(isFalse)),
            );
          },
        );

        test(
          'when your phone opens it too, your desktop\'s view closes, then your phone\'s, and it prints on, '
          'then the chat lists it unseen.',
          () async {
            final phone = await looksAt(world, address);
            await leaves(world, view);
            await leaves(world, phone);
            await printsOn(world, address, times: 3);
            await world.hcCaughtUp();

            expect(chat.listed.single.unseen, isTrue);
          },
        );
      },
    );

    group(
      'Given a chat with a terminal of yours, quiet, whose view you closed, and the app watching its terminals,',
      () {
        late TerminalsWorld world;
        late String address;
        late TerminalsSeen chat;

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
          await leaves(world, await looksAt(world, address));
          await chat.until(
            (listed) => listed.single.seenAt != null,
            what: 'the terminal listed seen',
          );
        });

        test(
          'when it starts printing and prints on, ten times, '
          'then the chat is told once that it\'s unseen, and nothing more.',
          () async {
            final from = chat.events.length;
            world.fake.waits.print(address);
            await printsOn(world, address, times: 9);
            await world.hcCaughtUp();

            expect(unseenIn(chat, from: from), [true]);
          },
        );
      },
    );

    group(
      'Given a chat with two terminals of yours that keep printing, both unseen, and the app watching its terminals,',
      () {
        late TerminalsWorld world;
        late String looked;
        late String other;
        late TerminalsSeen chat;

        setUp(() async {
          world = await TerminalsWorld.onFake(sessionBuilder);
          final folder = await world.folder('app');
          final coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts(quiet: quiet);
          looked = (await world.terminals.open(coordinator.id!)).address;
          other = (await world.terminals.open(coordinator.id!)).address;
          chat = world.watching(world.terminals.watch(coordinator.id!));
          for (final address in [looked, other]) {
            (await world.fake.waits.next(address)).answer('output');
          }
          await chat.until(
            (listed) => listed.every((terminal) => terminal.unseen ?? false),
            what: 'both terminals listed unseen',
          );
        });

        test(
          'when you open the tab of one and both print on, '
          'then the chat lists that one seen, and the other unseen still.',
          () async {
            await looksAt(world, looked);
            await printsOn(world, looked, times: 3);
            await printsOn(world, other, times: 3);
            await world.hcCaughtUp();

            expect(
              [chat.at(looked)!.unseen, chat.at(other)!.unseen],
              [false, true],
            );
          },
        );
      },
    );

    group(
      'Given a chat with a terminal of yours in a real hc, whose shell prints a number a hundred times a second, its view open, and the app watching its terminals,',
      () {
        late TerminalsWorld world;
        late String address;
        late TerminalWatch view;
        late TerminalsSeen chat;

        /// The last number on the terminal's screen, as hc keeps it.
        Future<int> count() async {
          final screen = await world.agents.gateway.read(address, lines: 50);
          final numbers = RegExp(
            r'^n(\d+)$',
            multiLine: true,
          ).allMatches(screen.text);
          return numbers.isEmpty ? 0 : int.parse(numbers.last[1]!);
        }

        setUp(() async {
          world = await TerminalsWorld.make(sessionBuilder);
          final folder = await world.folder('app');
          final coordinator = await world.chat(
            folder,
            project: await world.project('app', folder),
          );
          await world.serverStarts(quiet: const Duration(milliseconds: 300));
          address = (await world.terminals.open(coordinator.id!)).address;
          chat = world.watching(world.terminals.watch(coordinator.id!));
          view = await looksAt(world, address);
          await world.types(
            address,
            r'i=0; while :; do i=$((i+1)); echo n$i; sleep 0.01; done',
          );
          await until(() async => await count() > 0, what: 'its first number');
          await chat.until(
            (listed) => listed.single.printing ?? false,
            what: 'the terminal listed printing',
          );
        });

        test(
          'when you close its view and it prints two hundred numbers more, '
          'then the chat is told once that it\'s unseen, after seen as you left.',
          () async {
            final from = chat.events.length;
            final printed = await count();
            await leaves(world, view);
            await until(
              () async => await count() > printed + 200,
              what: 'two hundred numbers more',
            );

            expect(unseenIn(chat, from: from), [false, true]);
          },
        );
      },
    );
  });
}
