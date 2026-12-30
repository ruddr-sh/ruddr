import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart'
    show serverReachProvider;
import 'package:ruddr_flutter/src/shell/sent_once.dart' show sendOnce;

import 'reconnecting_test.dart' show Failing, Server;

// The app's one reach of its server (A132; loading.md, *Out of reach*), as
// the streams [reconnecting] opens tell it: lost once a stream that dropped
// is refused as it opens again, since the drop, unless another heard the
// server since (A597); reached as soon as one hears it, the others opening
// again at once; and Try now opens every stream waiting, at once, as the
// phone's return does, which begins their waits anew (A566). A stop the
// server said it makes, as it restarts, is no loss for 60 s (S301).

/// The app's streams through [reconnecting] with [reach], one on each of
/// [servers], the waits as the app's; [close] ends them, as the window does
/// as it closes.
class Streams {
  Streams(List<Server> servers, Reach reach)
    : _listening = [
        for (final server in servers)
          reconnecting(server.open, reach: reach).listen((_) {}),
      ];

  final List<StreamSubscription<int>> _listening;

  /// Ends every stream, and lets their ends land.
  Future<void> close(WidgetTester tester) async {
    for (final listening in _listening) {
      unawaited(listening.cancel());
    }
    await tester.pump();
  }
}

/// Takes [server] away.
void goAway(Server server) => server.goAway();

void main() {
  group("Given two of the app's streams open, each on a server of its own,", () {
    testWidgets('when the server goes away and 400 ms pass, '
        'then the server stands reached.', (tester) async {
      final servers = [
        Server(tester.binding.clock),
        Server(tester.binding.clock),
      ];
      final reach = Reach(clock: tester.binding.clock);
      final streams = Streams(servers, reach);
      await tester.pump();

      servers.forEach(goAway);
      await tester.pump(const Duration(milliseconds: 400));
      final lost = reach.value.lost;
      await streams.close(tester);

      expect(lost, false);
    });

    testWidgets(
      'when the server goes away and 600 ms pass, '
      'then the server is lost since it went, its next try a second wait after its first try failed.',
      (tester) async {
        final servers = [
          Server(tester.binding.clock),
          Server(tester.binding.clock),
        ];
        final reach = Reach(clock: tester.binding.clock);
        final streams = Streams(servers, reach);
        await tester.pump();
        final went = tester.binding.clock.now();

        servers.forEach(goAway);
        await tester.pump(const Duration(milliseconds: 600));
        final told = reach.value;
        await streams.close(tester);

        expect(
          (since: told.since, nextTry: told.nextTry),
          (since: went, nextTry: went.add(backoff(0) + backoff(1))),
        );
      },
    );
  });

  testWidgets(
    "Given two of the app's streams, each on a server of its own, both gone a second ago, "
    'when Try now is asked, '
    'then each stream opens again at once.',
    (tester) async {
      final servers = [
        Server(tester.binding.clock),
        Server(tester.binding.clock),
      ];
      final reach = Reach(clock: tester.binding.clock);
      final streams = Streams(servers, reach);
      await tester.pump();
      servers.forEach(goAway);
      await tester.pump(const Duration(seconds: 1));
      int tried() => servers.fold(0, (sum, each) => sum + each.tries.length);
      final before = tried();

      reach.tryNow();
      await tester.pump();
      final tries = tried() - before;
      await streams.close(tester);

      expect(tries, 2);
    },
  );

  testWidgets(
    "Given two of the app's streams, each on a server of its own, both gone 20 s ago, "
    'when the phone comes back in sight, the servers still away, '
    'then the next try the window names is a first wait away, not the longest.',
    (tester) async {
      final servers = [
        Server(tester.binding.clock),
        Server(tester.binding.clock),
      ];
      final reach = Reach(clock: tester.binding.clock);
      final streams = Streams(servers, reach);
      await tester.pump();
      servers.forEach(goAway);
      await tester.pump(const Duration(seconds: 20));

      reach.tryAnew();
      final back = tester.binding.clock.now();
      await tester.pump();
      final next = reach.value.nextTry;
      await streams.close(tester);

      expect(next, back.add(backoff(0)));
    },
  );

  testWidgets(
    "Given two of the app's streams, each on a server of its own, both gone a second ago, "
    'when the first listens again and its stream hears it as it opens, '
    'then the server is reached, and the other stream tries again at once.',
    (tester) async {
      final first = Server(tester.binding.clock);
      final second = Server(tester.binding.clock);
      final reach = Reach(clock: tester.binding.clock);
      final streams = Streams([first, second], reach);
      await tester.pump();
      first.goAway();
      second.goAway();
      await tester.pump(const Duration(seconds: 1));
      first.listening = true;
      // Both try 1.5 s after they went: the first opens, the second fails
      // and waits 2 s more.
      await tester.pump(const Duration(milliseconds: 500));
      final tried = second.tries.length;

      first.say(1);
      await tester.pump();
      final (lost, tries) = (reach.value.lost, second.tries.length - tried);
      await streams.close(tester);

      expect((lost: lost, tried: tries), (lost: false, tried: 1));
    },
  );

  testWidgets(
    "Given two of the app's streams, each on a server of its own, the first dropped 400 ms before the second, never lost, "
    'when the first opens again and hears its server, '
    'then the second opens again at once.',
    (tester) async {
      final first = Server(tester.binding.clock);
      final second = Server(tester.binding.clock);
      final reach = Reach(clock: tester.binding.clock);
      final streams = Streams([first, second], reach);
      await tester.pump();
      first.goAway();
      first.listening = true;
      await tester.pump(const Duration(milliseconds: 400));
      second.goAway();
      second.listening = true;
      await tester.pump(const Duration(milliseconds: 100));
      final tried = second.tries.length;

      first.say(1);
      await tester.pump();
      final tries = second.tries.length - tried;
      await streams.close(tester);

      expect(tries, 1);
    },
  );

  testWidgets(
    "Given one of the app's streams on a server that drops it each time it opens, and another on a server that answers, "
    'when the first drops, the second hears its server, and the first fails again, '
    'then the server stands reached.',
    (tester) async {
      final failing = Server(tester.binding.clock);
      final answering = Server(tester.binding.clock);
      final reach = Reach(clock: tester.binding.clock);
      final streams = Streams([failing, answering], reach);
      await tester.pump();

      failing.goAway();
      await tester.pump(const Duration(milliseconds: 100));
      answering.say(1);
      await tester.pump(const Duration(seconds: 1));
      final lost = reach.value.lost;
      await streams.close(tester);

      expect(lost, false);
    },
  );

  group(
    "Given two of the app's streams open, each on a server of its own, and the gaps in reaching it that ended counted,",
    () {
      /// Ends each gap at the streams' own next try, 500 ms after a drop.
      const firstTry = Duration(milliseconds: 500);

      testWidgets(
        'when the server goes away and is back by their first try, both hearing it, '
        'then one gap ended, and it was never lost.',
        (tester) async {
          final first = Server(tester.binding.clock);
          final second = Server(tester.binding.clock);
          final reach = Reach(clock: tester.binding.clock);
          final streams = Streams([first, second], reach);
          await tester.pump();
          final told = <bool>[];
          reach.addListener(() => told.add(reach.value.lost));

          await tester.pump(const Duration(milliseconds: 10));
          first.goAway();
          second.goAway();
          first.listening = second.listening = true;
          await tester.pump(firstTry);
          first.say(1);
          await tester.pump(const Duration(milliseconds: 10));
          second.say(1);
          await tester.pump(const Duration(milliseconds: 10));
          await streams.close(tester);

          expect(
            (gaps: reach.gaps.value, lost: told.contains(true)),
            (gaps: 1, lost: false),
          );
        },
      );

      testWidgets(
        'when the server goes away, a third stream, opened since, hears it first, and both hear it at their first try, '
        'then one gap ended.',
        (tester) async {
          final first = Server(tester.binding.clock);
          final second = Server(tester.binding.clock);
          final opened = Server(tester.binding.clock);
          final reach = Reach(clock: tester.binding.clock);
          final streams = Streams([first, second], reach);
          await tester.pump();
          first.say(1);
          second.say(1);

          await tester.pump(const Duration(milliseconds: 10));
          first.goAway();
          second.goAway();
          first.listening = second.listening = true;
          await tester.pump(const Duration(milliseconds: 100));
          final since = Streams([opened], reach);
          await tester.pump();
          opened.say(1);
          await tester.pump(firstTry);
          first.say(1);
          second.say(1);
          await tester.pump();
          await streams.close(tester);
          await since.close(tester);

          expect(reach.gaps.value, 1);
        },
      );

      testWidgets(
        'when one drops and is heard again, the other hearing the server meanwhile, '
        'then no gap ended.',
        (tester) async {
          final dropping = Server(tester.binding.clock);
          final answering = Server(tester.binding.clock);
          final reach = Reach(clock: tester.binding.clock);
          final streams = Streams([dropping, answering], reach);
          await tester.pump();
          dropping.say(1);
          answering.say(1);

          await tester.pump(const Duration(milliseconds: 10));
          dropping.goAway();
          dropping.listening = true;
          await tester.pump(const Duration(milliseconds: 100));
          answering.say(1);
          await tester.pump(firstTry);
          dropping.say(1);
          await tester.pump();
          await streams.close(tester);

          expect(reach.gaps.value, 0);
        },
      );

      testWidgets('when the server is lost, then heard again by both, '
          'then one gap ended.', (tester) async {
        final first = Server(tester.binding.clock);
        final second = Server(tester.binding.clock);
        final reach = Reach(clock: tester.binding.clock);
        final streams = Streams([first, second], reach);
        await tester.pump();
        first.goAway();
        second.goAway();
        await tester.pump(const Duration(seconds: 10));
        final lost = reach.value.lost;

        first.listening = second.listening = true;
        reach.tryNow();
        await tester.pump();
        first.say(1);
        await tester.pump(const Duration(milliseconds: 10));
        second.say(1);
        await tester.pump();
        await streams.close(tester);

        expect((lost: lost, gaps: reach.gaps.value), (lost: true, gaps: 1));
      });
    },
  );

  group(
    "Given two of the app's streams open, each on a server of its own, and the server saying it's restarting,",
    () {
      testWidgets(
        'when the server goes away, and comes back 10 s later, its stream hearing it, '
        'then the server never stood lost.',
        (tester) async {
          final first = Server(tester.binding.clock);
          final second = Server(tester.binding.clock);
          final reach = Reach(clock: tester.binding.clock);
          final streams = Streams([first, second], reach);
          await tester.pump();
          reach.restarting();
          final told = <bool>[];
          reach.addListener(() => told.add(reach.value.lost));

          first.goAway();
          second.goAway();
          await tester.pump(const Duration(seconds: 10));
          first.listening = true;
          second.listening = true;
          reach.tryNow();
          await tester.pump();
          first.say(1);
          await tester.pump();
          await streams.close(tester);

          expect(told, isNot(contains(true)));
        },
      );

      testWidgets('when the server goes away and 60 s pass with it still away, '
          'then the server is lost since it went.', (tester) async {
        final servers = [
          Server(tester.binding.clock),
          Server(tester.binding.clock),
        ];
        final reach = Reach(clock: tester.binding.clock);
        final streams = Streams(servers, reach);
        await tester.pump();
        reach.restarting();
        final went = tester.binding.clock.now();

        servers.forEach(goAway);
        await tester.pump(Reach.restartWithin);
        final since = reach.value.since;
        await streams.close(tester);

        expect(since, went);
      });
    },
  );

  testWidgets(
    "Given the server out of reach for 10 s, the window saying so, and a screen opened since, its stream the next to try again, "
    'when the screen closes, '
    "then nothing fails, and the window names its own stream's next try.",
    (tester) async {
      final backend = FakeBackend();
      final server = Server(tester.binding.clock);
      final screen = Provider.autoDispose<void>((ref) {
        final watch = reconnecting(
          server.open,
          reach: backend.reach,
        ).listen((_) {});
        ref.onDispose(watch.cancel);
      });
      final open = ValueNotifier(false);
      addTearDown(open.dispose);
      late ServerReach said;
      final window = Streams([server], backend.reach);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [backendProvider.overrideWithValue(backend)],
          child: Consumer(
            builder: (context, ref, _) {
              said = ref.watch(serverReachProvider);
              return ValueListenableBuilder(
                valueListenable: open,
                builder: (context, open, _) => open
                    ? Consumer(
                        builder: (context, ref, _) {
                          ref.watch(screen);
                          return const SizedBox();
                        },
                      )
                    : const SizedBox(),
              );
            },
          ),
        ),
      );
      goAway(server);
      await tester.pump(const Duration(seconds: 10));
      final windowTries = said.nextTry;
      open.value = true;
      await tester.pump();
      await tester.pump();
      final screenTries = said.nextTry;

      open.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      final error = tester.takeException();
      final after = said;
      await window.close(tester);

      expect(
        (
          screenSooner: screenTries?.isBefore(windowTries!),
          lost: after.lost,
          tries: after.nextTry,
          error: error,
        ),
        (screenSooner: true, lost: true, tries: windowTries, error: null),
      );
    },
  );

  group("Given one of the app's streams open and heard, at rest,", () {
    testWidgets('when the phone is left with no network, '
        'then the server is lost since that moment.', (tester) async {
      final server = Server(tester.binding.clock);
      final reach = Reach(clock: tester.binding.clock);
      final streams = Streams([server], reach);
      server.say(1);
      await tester.pump(const Duration(seconds: 3));
      final went = tester.binding.clock.now();

      reach.offline();
      final since = reach.value.since;
      await streams.close(tester);

      expect(since, went);
    });

    testWidgets(
      'when the phone is left with no network and its stream hears the server still, '
      'then the server is reached.',
      (tester) async {
        final server = Server(tester.binding.clock);
        final reach = Reach(clock: tester.binding.clock);
        final streams = Streams([server], reach);
        await tester.pump();

        reach.offline();
        server.say(1);
        await tester.pump();
        final lost = reach.value.lost;
        await streams.close(tester);

        expect(lost, false);
      },
    );

    testWidgets(
      'when the network goes, a send of yours is lost on its way, and the network is back before the stream drops, '
      'then it goes again, and the server has it.',
      (tester) async {
        final server = Server(tester.binding.clock);
        final reach = Reach(clock: tester.binding.clock);
        final streams = Streams([server], reach);
        server.say(1);
        await tester.pump();
        var network = false;
        var taken = 0;

        reach.offline();
        final sent = sendOnce(reach, () async {
          if (!network) throw const SocketException('Network is unreachable');
          taken++;
        });
        await tester.pump();
        network = true;
        reach.online();
        await tester.pump();
        final has = taken;
        // Goes on whatever came of it, so that none waits past the test.
        reach.gaps.value++;
        await sent;
        await streams.close(tester);

        expect(has, 1);
      },
    );

    testWidgets(
      'when the network goes, the stream drops, and the network is back, the server not heard yet, '
      'then the server is still lost.',
      (tester) async {
        final server = Server(tester.binding.clock);
        final reach = Reach(clock: tester.binding.clock);
        final streams = Streams([server], reach);
        await tester.pump();

        reach.offline();
        server.goAway();
        await tester.pump();
        reach.online();
        final lost = reach.value.lost;
        await streams.close(tester);

        expect(lost, true);
      },
    );
  });

  group(
    "Given two of the app's streams, one on a server that tells it something every 5 s, and one that fails by itself each time it brought its events, both for a little over a minute (A778),",
    () {
      late Server server;
      late Failing failing;
      late Reach reach;
      late List<StreamSubscription<int>> listening;

      Future<void> forAMinute(WidgetTester tester) async {
        server = Server(tester.binding.clock);
        failing = Failing(tester.binding.clock, brings: 10);
        reach = Reach(clock: tester.binding.clock);
        listening = [
          reconnecting(server.open, reach: reach).listen((_) {}),
          reconnecting(failing.open, reach: reach).listen((_) {}),
        ];
        await _tellsFor(
          tester,
          server,
          every: const Duration(seconds: 5),
          within: const Duration(seconds: 65),
        );
      }

      Future<void> close(WidgetTester tester) async {
        for (final each in listening) {
          unawaited(each.cancel());
        }
        await tester.pump();
      }

      testWidgets(
        'when five more minutes pass, '
        'then the first stands open all along, and the other opens once a minute at the most.',
        (tester) async {
          await forAMinute(tester);
          final before = failing.opened.length;

          await _tellsFor(
            tester,
            server,
            every: const Duration(seconds: 5),
            within: const Duration(minutes: 5),
          );
          final opened = (
            first: server.opened,
            other: failing.opened.length - before,
          );
          await close(tester);

          expect(opened.first, 1);
          expect(opened.other, inInclusiveRange(1, 5));
        },
      );

      testWidgets(
        'when a third stream fails by itself, and is back half a second later, the first standing open, '
        'then the one that fails goes on with its own wait.',
        (tester) async {
          await forAMinute(tester);
          final before = failing.opened.length;
          final third = Server(tester.binding.clock);
          listening.add(reconnecting(third.open, reach: reach).listen((_) {}));

          third
            ..say(1)
            ..fail();
          await tester.pump(const Duration(milliseconds: 500));
          third.say(2);
          await tester.pump(Duration.zero);
          final opened = (
            third: third.opened,
            failing: failing.opened.length - before,
          );
          await close(tester);

          expect(opened, (third: 2, failing: 0));
        },
      );

      testWidgets(
        'when the server restarts, '
        'then the one that fails opens again with the other, its own wait cut short.',
        (tester) async {
          await forAMinute(tester);
          final before = failing.opened.length;

          server.goAway();
          await tester.pump(const Duration(seconds: 1));
          server.listening = true;
          await tester.pump(const Duration(seconds: 4));
          server.say(1);
          await tester.pump(Duration.zero);
          final opened = failing.opened.length - before;
          await close(tester);

          expect(opened, 1);
        },
      );

      testWidgets('when the phone comes back in sight, '
          'then the one that fails opens again at once.', (tester) async {
        await forAMinute(tester);
        final before = failing.opened.length;

        reach.tryAnew();
        final opened = failing.opened.length - before;
        await tester.pump(Duration.zero);
        await close(tester);

        expect(opened, 1);
      });

      testWidgets('when the server goes away, '
          "then it's lost since it went, not since the other failed.", (
        tester,
      ) async {
        await forAMinute(tester);
        await tester.pump(const Duration(seconds: 1));
        final went = tester.binding.clock.now();

        server.goAway();
        await tester.pump(const Duration(seconds: 1));
        final since = reach.value.since;
        await close(tester);

        expect(since, went);
      });
    },
  );

  testWidgets(
    "Given the app's one stream, which has failed by itself for a little over a minute, and waits for as long (A778), "
    'when another opens, and hears the server for half a minute, '
    'then the first opens again once, as the other first hears it.',
    (tester) async {
      final failing = Failing(tester.binding.clock, brings: 10);
      final reach = Reach(clock: tester.binding.clock);
      final waits = reconnecting(failing.open, reach: reach).listen((_) {});
      await tester.pump(const Duration(seconds: 65));
      final before = failing.opened.length;

      final server = Server(tester.binding.clock);
      final opens = tester.binding.clock.now();
      final streams = Streams([server], reach);
      server.say(1);
      await _tellsFor(
        tester,
        server,
        every: const Duration(seconds: 5),
        within: const Duration(seconds: 30),
      );
      final opened = failing.opened.sublist(before);
      unawaited(waits.cancel());
      await streams.close(tester);

      expect(opened, [opens]);
    },
  );

  testWidgets(
    "Given the app's two streams, each failing by itself each time it opens, the second first opened 10 s after the first, both for five minutes (A778), "
    'when five more minutes pass, '
    'then each opens once a minute.',
    (tester) async {
      final first = Failing(tester.binding.clock, brings: 10);
      final second = Failing(tester.binding.clock, brings: 10);
      final reach = Reach(clock: tester.binding.clock);
      final listening = [reconnecting(first.open, reach: reach).listen((_) {})];
      await tester.pump(const Duration(seconds: 10));
      listening.add(reconnecting(second.open, reach: reach).listen((_) {}));
      await tester.pump(const Duration(minutes: 5));
      final (firsts, seconds) = (first.opened.length, second.opened.length);

      await tester.pump(const Duration(minutes: 5));
      final opened = (
        first: first.opened.length - firsts,
        second: second.opened.length - seconds,
      );
      for (final each in listening) {
        unawaited(each.cancel());
      }
      await tester.pump();

      expect(opened, (first: 5, second: 5));
    },
  );

  testWidgets(
    "Given Ruddr in front, and the app's two streams, each failing by itself for a little over a minute, none of them open as their server goes away for 20 s (A778), "
    'when it listens again and 4 s pass, '
    'then both opened again, and the server stands reached.',
    (tester) async {
      final failing = [
        Failing(tester.binding.clock, brings: 10),
        Failing(tester.binding.clock, brings: 10),
      ];
      final reach = Reach(
        clock: tester.binding.clock,
        asks: (_) async => failing.first.listening,
      )..inFront = true;
      final watches = [
        for (final each in failing)
          reconnecting(each.open, reach: reach).listen((_) {}),
      ];
      await tester.pump(const Duration(seconds: 65));
      for (final each in failing) {
        each.listening = false;
      }
      await tester.pump(const Duration(seconds: 20));
      final back = tester.binding.clock.now();

      for (final each in failing) {
        each.listening = true;
      }
      await tester.pump(const Duration(seconds: 4));
      final opened = [
        for (final each in failing) each.opened.any((at) => at.isAfter(back)),
      ];
      final lost = reach.value.lost;
      for (final watch in watches) {
        unawaited(watch.cancel());
      }
      reach.dispose();
      await tester.pump();

      expect(opened, [true, true]);
      expect(lost, false);
    },
  );
}

/// Lets [within] pass, [server] telling its stream something [every] so long.
Future<void> _tellsFor(
  WidgetTester tester,
  Server server, {
  required Duration every,
  required Duration within,
}) async {
  for (var passed = Duration.zero; passed < within; passed += every) {
    await tester.pump(every);
    server.say(1);
    await tester.pump(Duration.zero);
  }
}
