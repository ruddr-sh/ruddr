import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show chatTerminalOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver, heard, toldOf;

// A chat's own terminals on the wire (A257; S378; SPEC §12.1): the list of
// a chat's, watched again after a drop, a refusal told in the server's
// words, and one of yours started, viewed and ended through `terminals`.

/// flutter run as the server lists it: chat 2's, at t7, running since
/// 13:58, printed while hidden as [unseen] says, which a server before
/// S393 leaves out.
wire.ChatTerminal flutterRunOnTheWire({bool? unseen = true}) =>
    wire.ChatTerminal(
      address: 't7',
      chatId: 2,
      name: 'flutter run',
      running: true,
      startedAt: DateTime.utc(2026, 12, 7, 13, 58),
      unseen: unseen,
    );

/// The server's list of a chat's terminals, of [kind], holding [terminals].
wire.TerminalsEvent terminalsOf(
  wire.TerminalsEventKind kind,
  List<wire.ChatTerminal> terminals,
) => wire.TerminalsEvent(kind: kind, terminals: terminals);

void main() {
  test(
    "Given chat 2's flutter run on the wire, at t7, printed while hidden, "
    'when the app maps it, '
    "then it is chat 2's flutter run at t7, running, printed while hidden.",
    () {
      final terminal = chatTerminalOf(flutterRunOnTheWire());

      expect(
        terminal,
        ChatTerminal(
          address: 't7',
          chat: const ChatId(2),
          name: 'flutter run',
          startedAt: DateTime.utc(2026, 12, 7, 13, 58),
          unseen: true,
        ),
      );
    },
  );

  test(
    'Given flutter run on the wire from a server before S393, with no word of what it printed, '
    'when the app maps it, '
    'then it reads as not printed while hidden.',
    () {
      final terminal = chatTerminalOf(flutterRunOnTheWire(unseen: null));

      expect(terminal.unseen, isFalse);
    },
  );

  group("Given chat 2's terminals watched from the server,", () {
    late FakeApi api;
    late List<List<ChatTerminal>> lists;

    setUp(() async {
      api = FakeApi();
      lists = heard(backendOver(api).watchChatTerminals(const ChatId(2)));
      await pumpEventQueue();
    });

    test('when the server sends their snapshot, then a change, '
        'then the app lists flutter run, then flutter run and bash.', () async {
      api.terminalsWatches[2]!.single
        ..add(
          terminalsOf(wire.TerminalsEventKind.snapshot, [
            flutterRunOnTheWire(),
          ]),
        )
        ..add(
          terminalsOf(wire.TerminalsEventKind.changed, [
            flutterRunOnTheWire(),
            wire.ChatTerminal(
              address: 't8',
              chatId: 2,
              name: 'bash',
              running: true,
              startedAt: DateTime.utc(2026, 12, 7, 14, 2),
            ),
          ]),
        );
      await pumpEventQueue();

      expect(
        [
          for (final list in lists) [for (final each in list) each.name],
        ],
        [
          ['flutter run'],
          ['flutter run', 'bash'],
        ],
      );
    });

    test(
      "when the server sends their snapshot, then a kind the app doesn't know, "
      'then the app keeps the snapshot alone.',
      () async {
        api.terminalsWatches[2]!.single
          ..add(
            terminalsOf(wire.TerminalsEventKind.snapshot, [
              flutterRunOnTheWire(),
            ]),
          )
          ..add(terminalsOf(wire.TerminalsEventKind.unknown, const []));
        await pumpEventQueue();

        expect(lists, hasLength(1));
      },
    );

    test(
      'when the connection drops and the server lists anew, '
      'then they are watched again, and the app lists what the new snapshot holds.',
      () async {
        final first = api.terminalsWatches[2]!.single;
        first.add(
          terminalsOf(wire.TerminalsEventKind.snapshot, [
            flutterRunOnTheWire(),
          ]),
        );
        await pumpEventQueue();
        await first.close();
        await pumpEventQueue();
        api.terminalsWatches[2]!.last.add(
          terminalsOf(wire.TerminalsEventKind.snapshot, const []),
        );
        await pumpEventQueue();

        expect(
          (watches: api.terminalsWatches[2]!.length, last: lists.last.length),
          (watches: 2, last: 0),
        );
      },
    );
  });

  test("Given the server refusing chat 2's terminals, a chat it doesn't have, "
      'when the app watches them, '
      'then the watch fails as refused, in its words.', () async {
    final api = FakeApi();
    final errors = <Object>[];
    final watch = backendOver(
      api,
    ).watchChatTerminals(const ChatId(2)).listen((_) {}, onError: errors.add);
    addTearDown(watch.cancel);
    await pumpEventQueue();

    api.terminalsWatches[2]!.single.addError(
      wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no chat 2',
      ),
    );
    await pumpEventQueue();

    expect(errors.single, isA<Refused>());
  });

  group('Given the server starting flutter run at t7 for chat 2,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi()..opened = flutterRunOnTheWire(unseen: false);
      backend = backendOver(api);
    });

    test(
      'when the app starts a terminal in chat 2, '
      "then the server opens one for chat 2, and the app has chat 2's flutter run at t7.",
      () async {
        final started = await backend.startChatTerminal(const ChatId(2));

        expect(api.calls, [
          ['openTerminal', 2],
        ]);
        expect(
          started,
          ChatTerminal(
            address: 't7',
            chat: const ChatId(2),
            name: 'flutter run',
            startedAt: DateTime.utc(2026, 12, 7, 13, 58),
          ),
        );
      },
    );

    test(
      "when the app views t7 from a view 80 by 24, and t7 prints, "
      'then the server is asked to view t7, told its size, and the app hears what it printed.',
      () async {
        final events = <TerminalEvent>[];
        final watch = backend
            .chatTerminal(
              't7',
              Stream.fromIterable([
                const TerminalViewSized(cols: 80, rows: 24),
              ]),
            )
            .listen(events.add);
        addTearDown(watch.cancel);
        await pumpEventQueue();

        api.yourTerminalWatches['t7']!.events.add(
          wire.TerminalEvent(
            kind: wire.TerminalEventKind.output,
            bytes: ByteData.sublistView(utf8.encode('Hot reload.')),
          ),
        );
        await pumpEventQueue();

        expect(api.calls, [
          ['yourTerminal', 't7'],
        ]);
        expect(api.yourTerminalWatches['t7']!.told.map(toldOf), [
          ['size', 80, 24],
        ]);
        expect(events, [TerminalOutput(utf8.encode('Hot reload.'))]);
      },
    );

    test("when the app ends t7 with its tab's ×, "
        'then the server ends t7.', () async {
      await backend.endChatTerminal('t7');

      expect(api.calls, [
        ['endTerminal', 't7'],
      ]);
    });
  });

  test("Given the server refusing a tab's × while hc is out of reach, "
      'when the app ends t7, '
      'then it fails as refused, in its words.', () async {
    final api = FakeApi()
      ..terminalRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: 'hc is unavailable',
      );

    final ending = backendOver(api).endChatTerminal('t7');

    await expectLater(
      ending,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'hc is unavailable.',
        ),
      ),
    );
  });
}
