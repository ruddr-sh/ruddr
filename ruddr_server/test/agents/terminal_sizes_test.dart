import 'dart:convert';

import 'package:ruddr_server/src/agents/live_terminal.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/scratch_terminals.dart';
import 'support/terminal_watch.dart';

/// A program that prints "before", then the lines "line 1" to "line 60",
/// then "ready": 63 rows, which a screen of 40 rows shows the last of,
/// "before" above it. Then it prints each line it reads, as `read:[…]`.
const beforeSixtyLines =
    r'''printf 'before\n'; '''
    r'''i=1; while [ $i -le 60 ]; do printf 'line %s\n' $i; i=$((i+1)); done; '''
    r'''printf 'ready\n'; '''
    r'''while read -r line; do printf 'read:[%s]\n' "$line"; done''';

/// A line the program read, as it prints it.
final readLine = RegExp(r'read:\[(.*)\]');

/// An agent's terminal sized by the views open on it (S228; terminal.md,
/// *Its size*, terminal/p1 C), on a real hc core of the test's own: at the
/// narrowest view's size, whole; at the narrowest left's once a view
/// closes, and hc's own, 200 × 120, with none; again at the narrowest once
/// hc's connection dropped and the views opened again. Each view gets hc's
/// history before its first paint, and each size says whether the
/// terminal is narrower than its readers need. What the view that holds
/// the keys types reaches the program in order, through the terminal's one
/// sizer, so the narrowest view keeps the size (terminal/p2 A).
void main() {
  late ScratchTerminals terminals;

  setUpAll(() async {
    terminals = await ScratchTerminals.start();
    addTearDown(terminals.stop);
  });

  /// A view of the terminal at [address], sized through [sizes], which
  /// tells nothing until its size is told, and drew nothing until it says
  /// so, held back once [window] bytes behind; closed at the teardown.
  TerminalWatch viewOf(
    String address,
    TerminalSizes sizes, {
    int window = terminalWindow,
  }) {
    final watch = TerminalWatch.sized(
      (view) => watchTerminal(
        terminals.gateway,
        address,
        view: view,
        sizes: sizes,
        window: window,
      ),
    );
    addTearDown(watch.close);
    return watch;
  }

  group(
    'Given a terminal of 200 × 120 whose program printed "before" and 60 lines after it,',
    () {
      late String address;
      late TerminalSizes sizes;

      setUpAll(() async {
        address = await terminals.run(beforeSixtyLines, ready: 'ready');
        sizes = TerminalSizes(terminals.gateway);
      });

      group('when a view of 120 × 40 opens on it,', () {
        late TerminalWatch watch;
        late (int, int) size;
        late String screen;

        setUpAll(() async {
          watch = viewOf(address, sizes)..size(120, 40);
          await watch.untilOutputHas('ready');
          size = await terminals.sizeOf(address);
          screen = (await terminals.gateway.read(address, lines: 0)).text;
        });

        test('then the terminal is 120 × 40.', () {
          expect(size, (120, 40));
        });

        test('then the view\'s first event is that size, 120 × 40.', () {
          expect(
            [
              watch.events.first.kind,
              watch.events.first.cols,
              watch.events.first.rows,
            ],
            [TerminalEventKind.size, 120, 40],
          );
        });

        test(
          'then "before", above the terminal\'s screen, reaches the view from hc\'s history.',
          () {
            expect(
              [screen.contains('before'), watch.text.contains('before')],
              [false, true],
            );
          },
        );
      });
    },
  );

  group('Given a terminal a view of 120 × 40 sizes,', () {
    late String address;
    late TerminalSizes sizes;
    late TerminalWatch first;

    setUp(() async {
      address = await terminals.run(beforeSixtyLines, ready: 'ready');
      sizes = TerminalSizes(terminals.gateway);
      first = viewOf(address, sizes)..size(120, 40);
      await first.untilOutputHas('ready');
    });

    group('when a second view of 56 × 30 opens,', () {
      late (int, int) size;

      setUp(() async {
        viewOf(address, sizes).size(56, 30);
        await until(() => first.sizes.last == (56, 30), what: '56 × 30');
        size = await terminals.sizeOf(address);
      });

      test('then the terminal is 56 × 30.', () {
        expect(size, (56, 30));
      });
    });

    group('when a second view of 120 × 30, as wide, opens,', () {
      late (int, int) size;

      setUp(() async {
        viewOf(address, sizes).size(120, 30);
        await until(() => first.sizes.last == (120, 30), what: '120 × 30');
        size = await terminals.sizeOf(address);
      });

      test('then the terminal is 120 × 30, the view of fewer rows.', () {
        expect(size, (120, 30));
      });
    });

    group('when a second view of 56 × 30 opens and closes again,', () {
      late (int, int) size;

      setUp(() async {
        final second = viewOf(address, sizes)..size(56, 30);
        await until(() => first.sizes.last == (56, 30), what: '56 × 30');
        await second.close();
        await until(() => first.sizes.last == (120, 40), what: '120 × 40');
        size = await terminals.sizeOf(address);
      });

      test('then the terminal is 120 × 40 again, the first view\'s.', () {
        expect(size, (120, 40));
      });
    });

    group('when the view resizes to 80 × 24,', () {
      late (int, int) size;

      setUp(() async {
        first.size(80, 24);
        await until(() => first.sizes.last == (80, 24), what: '80 × 24');
        size = await terminals.sizeOf(address);
      });

      test('then the terminal is 80 × 24.', () {
        expect(size, (80, 24));
      });
    });

    group('when the view types "?€", then Enter,', () {
      late String screen;

      setUp(() async {
        first
          ..type(utf8.encode('?€'))
          ..type([13]);
        screen = await terminals.screenShows(address, readLine);
      });

      test('then the program reads "?€".', () {
        expect(readLine.firstMatch(screen)!.group(1), '?€');
      });
    });

    group(
      'when the view types "a", "b", Backspace, "c" and Enter, one at a time,',
      () {
        late String screen;

        setUp(() async {
          first
            ..type(utf8.encode('a'))
            ..type(utf8.encode('b'))
            ..type([0x7f])
            ..type(utf8.encode('c'))
            ..type([13]);
          screen = await terminals.screenShows(address, readLine);
        });

        test('then the program reads "ac", each in its order.', () {
          expect(readLine.firstMatch(screen)!.group(1), 'ac');
        });
      },
    );

    group('when its view closes,', () {
      late (int, int) size;

      setUp(() async {
        await first.close();
        size = await terminals.sizeBecomes(address, (200, 120));
      });

      test('then the terminal is 200 × 120, hc\'s own for no view.', () {
        expect(size, (200, 120));
      });
    });
  });

  group('Given a terminal of 200 × 120,', () {
    late String address;
    late TerminalSizes sizes;

    setUp(() async {
      address = await terminals.run(beforeSixtyLines, ready: 'ready');
      sizes = TerminalSizes(terminals.gateway);
    });

    group('when a view of 56 × 30 opens, then a second view of 120 × 40,', () {
      late (int, int) size;

      setUp(() async {
        final narrow = viewOf(address, sizes)..size(56, 30);
        await until(() => narrow.sizes.isNotEmpty, what: 'its first size');
        final wide = viewOf(address, sizes)..size(120, 40);
        await until(() => wide.sizes.isNotEmpty, what: 'its first size');
        size = await terminals.sizeOf(address);
      });

      test(
        'then the terminal stays 56 × 30, the narrower view\'s, though it opened first.',
        () {
          expect(size, (56, 30));
        },
      );
    });

    group(
      'when a view of 120 × 30 opens, then a second view of 120 × 40, as wide,',
      () {
        late (int, int) size;

        setUp(() async {
          final short = viewOf(address, sizes)..size(120, 30);
          await until(() => short.sizes.isNotEmpty, what: 'its first size');
          final tall = viewOf(address, sizes)..size(120, 40);
          await until(() => tall.sizes.isNotEmpty, what: 'its first size');
          size = await terminals.sizeOf(address);
        });

        test(
          'then the terminal stays 120 × 30, the view of fewer rows, though it opened first.',
          () {
            expect(size, (120, 30));
          },
        );
      },
    );

    group(
      'when a view of 56 × 30 opens and falls behind on its output by more than its window of one byte, '
      'and hc\'s connection drops, and a view of 120 × 40 opens once hc is back,',
      () {
        late (int, int) firstSize;
        late (int, int) size;
        late int coreBefore;
        late int coreAfter;

        setUp(() async {
          final behind = viewOf(address, sizes, window: 1)..size(56, 30);
          await until(() => behind.outputs.isNotEmpty, what: 'its output');
          coreBefore = await terminals.corePid();
          terminals.drop();
          await untilDone(behind.ended, 'the view behind to end');
          await until(() => terminals.gateway.connected, what: 'hc again');
          final again = viewOf(address, sizes)..size(120, 40);
          await again.untilOutputHas('ready');
          firstSize = again.sizes.first;
          size = await terminals.sizeOf(address);
          coreAfter = await terminals.corePid();
        });

        test(
          'then the new view\'s first size and the terminal are 120 × 40, the view behind gone with the connection.',
          () {
            expect((firstSize, size), ((120, 40), (120, 40)));
          },
        );

        test(
          'then hc\'s core ran on through the drop, the same process before and after it (S434).',
          () {
            expect(coreAfter, coreBefore);
          },
        );
      },
    );

    group('when a view of 99 × 30 opens on it,', () {
      late TerminalWatch watch;

      setUp(() async {
        watch = viewOf(address, sizes)..size(99, 30);
        await until(() => watch.sizes.isNotEmpty, what: 'its size');
      });

      test('then its size, 99 columns, says the terminal is narrow.', () {
        expect(
          [watch.events.first.cols, watch.events.first.narrow],
          [99, true],
        );
      });
    });

    group('when a view of 100 × 30 opens on it,', () {
      late TerminalWatch watch;

      setUp(() async {
        watch = viewOf(address, sizes)..size(100, 30);
        await until(() => watch.sizes.isNotEmpty, what: 'its size');
      });

      test(
        'then its size, 100 columns, says the terminal isn\'t narrow.',
        () {
          expect(
            [watch.events.first.cols, watch.events.first.narrow],
            [100, false],
          );
        },
      );
    });
  });

  group(
    'Given a terminal two views size, one of 120 × 40 and one of 56 × 30,',
    () {
      late String address;
      late TerminalSizes sizes;
      late TerminalWatch first;
      late TerminalWatch second;

      setUp(() async {
        address = await terminals.run(beforeSixtyLines, ready: 'ready');
        sizes = TerminalSizes(terminals.gateway);
        first = viewOf(address, sizes)..size(120, 40);
        await first.untilOutputHas('ready');
        second = viewOf(address, sizes)..size(56, 30);
        await until(() => first.sizes.last == (56, 30), what: '56 × 30');
      });

      group('when the narrower view widens to 140 × 50,', () {
        late (int, int) size;

        setUp(() async {
          second.size(140, 50);
          await until(() => first.sizes.last == (120, 40), what: '120 × 40');
          size = await terminals.sizeOf(address);
        });

        test('then the terminal is 120 × 40, the view now narrowest.', () {
          expect(size, (120, 40));
        });
      });

      group('when the wider view types "hi", then Enter,', () {
        late (int, int) size;

        setUp(() async {
          first
            ..type(utf8.encode('hi'))
            ..type([13]);
          await terminals.screenShows(address, readLine);
          size = await terminals.sizeOf(address);
        });

        test('then the terminal stays 56 × 30, the narrower view\'s.', () {
          expect(size, (56, 30));
        });
      });

      group(
        'when hc\'s connection drops, and both views open again,',
        () {
          late (int, int) size;
          late int coreBefore;
          late int coreAfter;

          setUp(() async {
            coreBefore = await terminals.corePid();
            terminals.drop();
            await untilDone(first.ended, 'the first view to end');
            await untilDone(second.ended, 'the second view to end');
            await until(
              () => terminals.gateway.connected,
              what: 'hc again',
            );
            final again = viewOf(address, sizes)..size(120, 40);
            await again.untilOutputHas('ready');
            viewOf(address, sizes).size(56, 30);
            await until(() => again.sizes.last == (56, 30), what: '56 × 30');
            size = await terminals.sizeOf(address);
            coreAfter = await terminals.corePid();
          });

          test('then the terminal is 56 × 30 again, the narrower\'s.', () {
            expect(size, (56, 30));
          });

          test(
            'then hc\'s core ran on through the drop, the same process before and after it (S434).',
            () {
              expect(coreAfter, coreBefore);
            },
          );
        },
      );
    },
  );
}
