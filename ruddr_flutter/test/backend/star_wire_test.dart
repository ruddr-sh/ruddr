import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/model/star.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/local_servers.dart';
import 'server_backend_test.dart' show backendOver;

// The ask for a star as the window reads it from the server's watch, and
// your star and the ask's end as the window asks them of it (S642; stars.md,
// *The app asks once*).

void main() {
  setUpAll(reachLoopback);

  group("Given the star's stream,", () {
    late FakeApi api;
    late Heard<StarAsk?> asks;

    setUp(() {
      api = FakeApi();
      asks = Heard(backendOver(api).watchStarAsk());
    });

    test(
      'when the server tells it may ask as ana-dev, who has not starred Ruddr, '
      'then the window reads that ask.',
      () async {
        await api.tellStarAsk(
          wire.StarAsk(login: 'ana-dev', asks: true, starred: false),
        );

        expect(asks.said, [const StarAsk(login: 'ana-dev', asks: true)]);
      },
    );

    test('when the server tells ana-dev starred Ruddr, '
        'then the window reads it starred, with no ask.', () async {
      await api.tellStarAsk(
        wire.StarAsk(login: 'ana-dev', asks: false, starred: true),
      );

      expect(asks.said, [const StarAsk(login: 'ana-dev', starred: true)]);
    });

    test('when the server is one from before S642, which has no such call, '
        'then the window reads no ask, and watches it no more.', () async {
      await api.tellStarAsk(null);

      expect(asks.said, [null]);
      expect(api.starAsks, hasLength(1));
    });
  });

  test('Given a server from before S642, on the wire, '
      'when the app watches the ask, '
      'then it hears none, and the watch ends.', () async {
    final [port] = await freePorts(1);
    await fakeRuddr(port);
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
    addTearDown(api.close);

    final heard = await api.watchStarAsk().toList().timeout(
      const Duration(seconds: 10),
    );

    expect(heard, [null]);
  });

  group('Given a server that takes your star,', () {
    late FakeApi api;

    setUp(() => api = FakeApi());

    test('when you star Ruddr and GitHub takes it, '
        'then it reads starred, asked of the server once.', () async {
      final outcome = await backendOver(api).star();

      expect(outcome, StarOutcome.starred);
      expect(api.calls, [
        ['star'],
      ]);
    });

    test('when you star Ruddr with no login there, '
        'then it reads no login.', () async {
      api.starOutcome = wire.StarOutcome.noLogin;
      final outcome = await backendOver(api).star();

      expect(outcome, StarOutcome.noLogin);
    });

    test('when you star Ruddr and GitHub refuses it, '
        'then it reads refused.', () async {
      api.starOutcome = wire.StarOutcome.refused;
      final outcome = await backendOver(api).star();

      expect(outcome, StarOutcome.refused);
    });

    test('when the server says a word this app does not know of your star, '
        'then it reads refused, which opens the page on GitHub.', () async {
      api.starOutcome = wire.StarOutcome.unknown;
      final outcome = await backendOver(api).star();

      expect(outcome, StarOutcome.refused);
    });

    test("when you star Ruddr and the server can't reach GitHub, "
        "then it fails in the server's words.", () async {
      api.starFailure = wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: "GitHub can't be reached: try again",
      );
      final failure = await backendOver(api).star().then<Object?>(
        (outcome) => outcome,
        onError: (Object error) => error,
      );

      expect(failure, isA<Refused>());
    });

    test('when you close the ask, '
        'then the server is told to end it.', () async {
      await backendOver(api).closeStar();

      expect(api.calls, [
        ['closeStar'],
      ]);
    });
  });
}
