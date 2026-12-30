import 'package:flutter_test/flutter_test.dart';

import '../support/silent_server.dart';

// A network that takes all and answers nothing, as in a lift or on a train
// (A597; loading.md, *Out of reach*): nothing drops, so the app tells by the
// silence alone, while Ruddr is in front of you. A server not heard for ten
// seconds is lost, as one whose connection ended is, and the app's streams
// open again. What the server sends by itself, its machine's reading every
// 5 s, says it's there; only once that stops is it asked.

/// How often the server tells its machine's reading, as the owner's PC does.
const _reading = Duration(seconds: 5);

void main() {
  group('Given Ruddr in front, its server heard as it opened,', () {
    testWidgets('when its network answers nothing for 9 s, '
        'then the server stands reached.', (tester) async {
      final server = await _watchInFront(tester, tellsEvery: _reading);

      server.goesSilent();
      await tester.pump(const Duration(seconds: 9));
      final lost = server.reach.value.lost;
      await server.close(tester);

      expect(lost, false);
    });

    testWidgets('when its network answers nothing for 10 s, '
        'then the server is lost since it was last heard.', (tester) async {
      final server = await _watchInFront(tester, tellsEvery: _reading);

      server.goesSilent();
      await _passes(tester, const Duration(seconds: 10));
      final since = server.reach.value.since;
      final heard = server.heard;
      await server.close(tester);

      expect(since, heard);
    });

    testWidgets(
      'when its network answers nothing for 5 s, and is back for a minute, '
      'then the server was never lost, and its stream goes on.',
      (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);

        server.goesSilent();
        await _passes(tester, const Duration(seconds: 5));
        server.returns();
        await _passes(tester, const Duration(minutes: 1));
        final (losses, openings) = (server.losses.length, server.openings);
        await server.close(tester);

        expect((losses: losses, openings: openings), (losses: 0, openings: 1));
      },
    );

    testWidgets(
      'when its network answers nothing for 15 s, and is back for 10 s, '
      'then the server was lost once, and is reached again.',
      (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);

        server.goesSilent();
        await _passes(tester, const Duration(seconds: 15));
        server.returns();
        await _passes(tester, const Duration(seconds: 10));
        final (losses, lost) = (server.losses.length, server.reach.value.lost);
        await server.close(tester);

        expect((losses: losses, lost: lost), (losses: 1, lost: false));
      },
    );

    testWidgets(
      'when its network answers nothing for 2 min, and is back for 10 s, '
      'then the server was lost once, and is reached again.',
      (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);

        server.goesSilent();
        await _passes(tester, const Duration(minutes: 2));
        server.returns();
        await _passes(tester, const Duration(seconds: 10));
        final (losses, lost) = (server.losses.length, server.reach.value.lost);
        await server.close(tester);

        expect((losses: losses, lost: lost), (losses: 1, lost: false));
      },
    );

    testWidgets('when a minute passes with its reading every 5 s, '
        "then it's asked nothing.", (tester) async {
      final server = await _watchInFront(tester, tellsEvery: _reading);

      await _passes(tester, const Duration(minutes: 1));
      final asked = server.asked;
      await server.close(tester);

      expect(asked, 0);
    });

    testWidgets(
      "when a minute passes in which it has nothing to tell, and it answers each time it's asked, "
      'then it was never lost.',
      (tester) async {
        final server = await _watchInFront(tester, tellsEvery: null);

        await _passes(tester, const Duration(minutes: 1));
        final (losses, asked) = (server.losses.length, server.asked);
        await server.close(tester);

        expect((losses: losses, asked: asked > 0), (losses: 0, asked: true));
      },
    );

    testWidgets(
      'when 30 s pass in which its network brings only bytes, a few each second, of an event that is not whole yet, '
      'then it was neither asked nor lost.',
      (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);

        server.goesSilent();
        for (var second = 0; second < 30; second++) {
          server.reach.hears(streams: true);
          await tester.pump(const Duration(seconds: 1));
        }
        final (losses, asked) = (server.losses.length, server.asked);
        await server.close(tester);

        expect((losses: losses, asked: asked), (losses: 0, asked: 0));
      },
    );

    testWidgets(
      "when it says it's restarting, and its network answers nothing for 30 s, "
      'then it stands reached.',
      (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);

        server.reach.restarting();
        server.goesSilent();
        await _passes(tester, const Duration(seconds: 30));
        final lost = server.reach.value.lost;
        await server.close(tester);

        expect(lost, false);
      },
    );
  });

  testWidgets(
    'Given a PC that takes the stream Ruddr opens on it, and then answers nothing, '
    'when 11 s pass in front of you, '
    'then the server is lost since it opened, and the stream has opened again.',
    (tester) async {
      final server = SilentServer(tester.binding.clock, tellsEvery: _reading)
        ..mute = true
        ..goesSilent();
      final opened = tester.binding.clock.now();
      server.reach.inFront = true;
      server.watched();

      await _passes(tester, const Duration(seconds: 11));
      final (since, openings) = (server.reach.value.since, server.openings);
      await server.close(tester);

      expect((since: since, openings: openings), (since: opened, openings: 2));
    },
  );

  testWidgets(
    'Given a PC that takes the stream Ruddr opens on it and brings nothing there, and answers all else it is asked, '
    'when 11 s pass in front of you with an answer each second, '
    'then the stream has opened again, and the server was never lost.',
    (tester) async {
      final server = SilentServer(tester.binding.clock, tellsEvery: _reading)
        ..mute = true;
      server.reach.inFront = true;
      server.watched();

      for (var second = 0; second < 11; second++) {
        server.reach.hears(streams: false);
        await tester.pump(const Duration(seconds: 1));
      }
      final (losses, openings) = (server.losses.length, server.openings);
      await server.close(tester);

      expect((losses: losses, openings: openings), (losses: 0, openings: 2));
    },
  );

  testWidgets(
    'Given a PC that takes the stream Ruddr opens on it, whose first event is long, over a slow network, '
    'when 30 s pass with some bytes of that event each second, '
    'then the server was never lost, and the stream goes on.',
    (tester) async {
      final server = SilentServer(tester.binding.clock, tellsEvery: _reading)
        ..mute = true;
      server.reach.inFront = true;
      server.watched();

      for (var second = 0; second < 30; second++) {
        server.reach.hears(streams: true);
        await tester.pump(const Duration(seconds: 1));
      }
      final (losses, openings) = (server.losses.length, server.openings);
      await server.close(tester);

      expect((losses: losses, openings: openings), (losses: 0, openings: 1));
    },
  );

  testWidgets(
    'Given Ruddr put away, its PC having taken its stream and brought nothing on it, '
    'when 2 min pass, '
    'then the stream is left as it stands.',
    (tester) async {
      final server = SilentServer(tester.binding.clock, tellsEvery: _reading)
        ..mute = true;
      server.reach.inFront = true;
      server.watched();
      await tester.pump();
      server.reach.inFront = false;

      await _passes(tester, const Duration(minutes: 2));
      final openings = server.openings;
      await server.close(tester);

      expect(openings, 1);
    },
  );

  testWidgets(
    'Given Ruddr opening on a look for its server that takes 2 s, and a network that answers nothing, '
    'when 10 s have passed since that look began, '
    'then the server is lost since then.',
    (tester) async {
      final server = SilentServer(tester.binding.clock, tellsEvery: _reading)
        ..goesSilent();
      final began = tester.binding.clock.now();
      server.reach.looks();
      await _passes(tester, const Duration(seconds: 2));
      server.reach.inFront = true;
      server.watched();

      await _passes(tester, const Duration(seconds: 8));
      final since = server.reach.value.since;
      await server.close(tester);

      expect(since, began);
    },
  );

  testWidgets('Given Ruddr in front, its server heard as it opened, '
      'when the phone is left with no network, Ruddr is put away and back, and the phone joins a network that answers nothing for 10 s, '
      'then the server is lost.', (tester) async {
    final server = await _watchInFront(tester, tellsEvery: _reading);

    server.goesSilent();
    server.reach.offline();
    server.reach
      ..inFront = false
      ..inFront = true
      ..online();
    await _passes(tester, const Duration(seconds: 10));
    final lost = server.reach.value.lost;
    await server.close(tester);

    expect(lost, true);
  });

  testWidgets(
    'Given Ruddr in front, its stream of its server gone quiet as the phone joined another network, over which the server answers what it is asked, '
    'when 15 s have passed on that network, '
    'then the stream opened again, and the server was never lost.',
    (tester) async {
      final server = await _watchInFront(tester, tellsEvery: null);
      server.reach.online();

      await _passes(tester, const Duration(seconds: 15));
      final (openings, losses) = (server.openings, server.losses.length);
      await server.close(tester);

      expect((openings: openings, losses: losses), (openings: 2, losses: 0));
    },
  );

  testWidgets(
    'Given Ruddr in front, its server telling its reading every 5 s through a change of network, '
    'when a minute has passed on that network, '
    'then its stream goes on.',
    (tester) async {
      final server = await _watchInFront(tester, tellsEvery: _reading);
      server.reach.online();

      await _passes(tester, const Duration(minutes: 1));
      final openings = server.openings;
      await server.close(tester);

      expect(openings, 1);
    },
  );

  testWidgets('Given a network that answers nothing, '
      'when Ruddr opens on it and 10 s pass, '
      'then its server is lost since it opened.', (tester) async {
    final server = SilentServer(tester.binding.clock, tellsEvery: _reading);
    server.goesSilent();
    final opened = tester.binding.clock.now();

    server.reach.inFront = true;
    server.watched();
    await _passes(tester, const Duration(seconds: 10));
    final since = server.reach.value.since;
    await server.close(tester);

    expect(since, opened);
  });

  group(
    'Given Ruddr put away since it heard its server, and its network answering nothing since,',
    () {
      testWidgets('when 2 min pass, '
          'then the server was neither asked nor lost.', (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);
        server.reach.inFront = false;
        server.goesSilent();

        await _passes(tester, const Duration(minutes: 2));
        final (losses, asked) = (server.losses.length, server.asked);
        await server.close(tester);

        expect((losses: losses, asked: asked), (losses: 0, asked: 0));
      });

      testWidgets('when 2 min pass and Ruddr is back in front for 9 s, '
          'then the server stands reached.', (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);
        server.reach.inFront = false;
        server.goesSilent();

        await _passes(tester, const Duration(minutes: 2));
        server.reach.inFront = true;
        await _passes(tester, const Duration(seconds: 9));
        final lost = server.reach.value.lost;
        await server.close(tester);

        expect(lost, false);
      });

      testWidgets('when 2 min pass and Ruddr is back in front for 10 s, '
          'then the server is lost.', (tester) async {
        final server = await _watchInFront(tester, tellsEvery: _reading);
        server.reach.inFront = false;
        server.goesSilent();

        await _passes(tester, const Duration(minutes: 2));
        server.reach.inFront = true;
        await _passes(tester, const Duration(seconds: 10));
        final lost = server.reach.value.lost;
        await server.close(tester);

        expect(lost, true);
      });
    },
  );

  testWidgets(
    "Given Ruddr put away, its connection ended and its stream opening again over a network that brings nothing, "
    'when Ruddr is back in front with its network, and that opening runs out of its time, '
    'then the server is never lost, and its stream hears it.',
    (tester) async {
      final server = await _watchInFront(tester, tellsEvery: _reading);
      server.reach.inFront = false;
      server.goesSilent();
      server.connectionEnds();
      await _passes(tester, const Duration(seconds: 3));

      server.returns();
      final back = tester.binding.clock.now();
      server.reach
        ..inFront = true
        ..tryAnew();
      await _passes(tester, const Duration(seconds: 6));
      final (losses, heard) = (server.losses.length, server.heard);
      await server.close(tester);

      expect(
        (losses: losses, heard: heard.isAfter(back)),
        (losses: 0, heard: true),
      );
    },
  );
}

/// The open app has heard the server's first reading.
Future<SilentServer> _watchInFront(
  WidgetTester tester, {
  required Duration? tellsEvery,
}) async {
  final server = SilentServer(tester.binding.clock, tellsEvery: tellsEvery);
  server.reach.inFront = true;
  server.watched();
  await tester.pump();
  return server;
}

/// [time] passes, a second at a time, all that falls due in each heard.
Future<void> _passes(WidgetTester tester, Duration time) async {
  for (var passed = 0; passed < time.inSeconds; passed++) {
    await tester.pump(const Duration(seconds: 1));
  }
}
