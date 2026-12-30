import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_api.dart' show ClientApi;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/heard.dart';
import '../support/local_servers.dart';
import '../support/streams_opened.dart';
import 'project_terminals_wire_test.dart' show dartTestOnTheWire;

// Where the app opens the server's streams (S446; A783): on a connection apart from
// its calls', which ends as the network changes, for each to open anew.

/// How long a stream has to tell what it opens anew on.
const _tellsWithin = Duration(seconds: 10);

/// The code a phone pairs by, as the server tells it.
wire.PhonePairingEvent _codeOnTheWire(String code) => wire.PhonePairingEvent(
  kind: wire.PhonePairingEventKind.code,
  code: wire.PairingQr(
    code: code,
    endsAt: DateTime.utc(2026, 12, 29, 21),
    port: 8741,
    key: 'a' * 40,
    name: 'Desk',
  ),
);

void main() {
  test(
    "Given the source of the app's client of its server, "
    'when the guard reads how it opens each stream, '
    'then each opens as a watch does, but for a Find, which ends with its answer.',
    () {
      final otherwise = streamsTheAppOpensOtherwise();

      expect(otherwise, ['findInChat', 'findSubagent', 'findInMessages']);
    },
  );

  test(
    "Given a client's source with its chats watched, its terminals on the calls' connection, its phones there by name alone, its files there by another name, its pages on the streams' with nothing to end it, and its issues on either, "
    'when the guard reads how it opens each stream, '
    'then it names all but the first.',
    () {
      const source = '''
  @override
  Stream<A> watchChats() => _watched<A>(
    // The agents too.
    () => streams.chats.watchList(),
  );

  @override
  Stream<A> watchTerminals() => _watched(() => client.terminals.watch());

  @override
  Stream<A> watchPhones() => _watched<A>(client.pairing.phones);

  @override
  Stream<A> watchFiles() {
    final files = client.files;

    return _yours(() => files.watch());
  }

  @override
  Stream<({int page, List<A> notes})> watchPages() => streams.pages.watch();

  @override
  Stream<A> watchIssues(bool old) => old
      ? client.issues.watch()
      : _watched(() => streams.issues.watchOpen());
''';

      final otherwise = streamsOpenedOtherwise(source);

      expect(otherwise, [
        'watchTerminals',
        'watchPhones',
        'watchFiles',
        'watchPages',
        'watchIssues',
      ]);
    },
  );

  group(
    "Given the app on a server that tells project 2's terminals, none, the phones paired with it, none, and the code 1111-2222 for one to pair by,",
    () {
      late Map<String, Object> tells;
      late ClientApi api;
      late ServerBackend backend;

      setUpAll(reachLoopback);

      setUp(() async {
        tells = {
          'terminals.watchProject': wire.TerminalsEvent(
            kind: wire.TerminalsEventKind.snapshot,
            terminals: [],
          ),
          'pairing.phones': wire.PairedPhonesEvent(
            kind: wire.PairedPhonesEventKind.phones,
            phones: [],
          ),
          'pairing.pairPhone': _codeOnTheWire('1111-2222'),
        };
        final server = await fakeRuddr(0, tells: tells);
        api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
        addTearDown(api.close);
        backend = ServerBackend(api, wait: (_) => Duration.zero);
      });

      test(
        "when project 2's terminals are open, the network changes and dart test is one of them since, "
        'then the app lists it.',
        () async {
          final heard = Heard(
            backend.watchProjectTerminals(const ProjectId(2)),
          );
          await heard.next;

          tells['terminals.watchProject'] = wire.TerminalsEvent(
            kind: wire.TerminalsEventKind.snapshot,
            terminals: [dartTestOnTheWire()],
          );
          api.cutStreams();
          await heard.next.timeout(_tellsWithin, onTimeout: () => const []);

          expect(
            [
              for (final list in heard.said)
                [for (final terminal in list) terminal.name],
            ],
            [
              <String>[],
              ['dart test'],
            ],
          );
        },
      );

      test(
        "when the phones' list is open, the network changes and a Pixel 9 paired since, "
        'then the list has it.',
        () async {
          final heard = Heard(backend.pairedPhones());
          await heard.next;

          tells['pairing.phones'] = wire.PairedPhonesEvent(
            kind: wire.PairedPhonesEventKind.phones,
            phones: [
              wire.PairedPhone(
                id: 1,
                platform: wire.DevicePlatform.android,
                model: 'Pixel 9',
                here: true,
              ),
            ],
          );
          api.cutStreams();
          await heard.next.timeout(_tellsWithin, onTimeout: () => const []);

          expect(
            [
              for (final list in heard.said)
                [for (final phone in list) phone.name],
            ],
            [
              <String>[],
              ['Pixel 9'],
            ],
          );
        },
      );

      test(
        'when a phone is to pair, the network changes and the server gives the code 3333-4444 since, '
        'then that one takes the place of the first.',
        () async {
          final heard = Heard(backend.pairPhone());
          await heard.next;

          tells['pairing.pairPhone'] = _codeOnTheWire('3333-4444');
          api.cutStreams();
          await heard.next.timeout(
            _tellsWithin,
            onTimeout: () => heard.said.last,
          );

          expect(
            [
              for (final pairing in heard.said)
                if (pairing case PairingOffer(:final code)) code,
            ],
            ['11112222', '33334444'],
          );
        },
      );
    },
  );
}
