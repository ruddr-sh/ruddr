import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart' show chatTerminalOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver, heard;

// A project's terminals on the wire (A258; S378, S393; SPEC §12.1): every
// chat's, watched from `terminals.watchProject`, each with when it
// started, ended and last printed, and whether it prints now.

/// dart test as the server lists it: chat 5's, at t9, from 13:55 to 14:01,
/// when it last printed.
wire.ChatTerminal dartTestOnTheWire() => wire.ChatTerminal(
  address: 't9',
  chatId: 5,
  name: 'dart test',
  running: false,
  startedAt: DateTime.utc(2026, 12, 7, 13, 55),
  endedAt: DateTime.utc(2026, 12, 7, 14, 1),
  printing: false,
  printedAt: DateTime.utc(2026, 12, 7, 14, 1),
  unseen: false,
);

void main() {
  test("Given chat 5's dart test on the wire, ended at 14:01, "
      'when the app maps it, '
      'then it has its start, its end and its last print, not printing.', () {
    final terminal = chatTerminalOf(dartTestOnTheWire());

    expect(
      terminal,
      ChatTerminal(
        address: 't9',
        chat: const ChatId(5),
        name: 'dart test',
        startedAt: DateTime.utc(2026, 12, 7, 13, 55),
        running: false,
        endedAt: DateTime.utc(2026, 12, 7, 14, 1),
        printedAt: DateTime.utc(2026, 12, 7, 14, 1),
      ),
    );
  });

  test(
    'Given a terminal on the wire from a server before S393, with no word of its printing, '
    'when the app maps it, '
    'then it reads as not printing.',
    () {
      final terminal = chatTerminalOf(
        wire.ChatTerminal(
          address: 't9',
          chatId: 5,
          name: 'dart test',
          running: true,
          startedAt: DateTime.utc(2026, 12, 7, 13, 55),
        ),
      );

      expect(terminal.printing, isFalse);
    },
  );

  test("Given chat 5's flutter run on the wire, printing now, "
      'when the app maps it, '
      'then it reads as printing.', () {
    final terminal = chatTerminalOf(
      wire.ChatTerminal(
        address: 't8',
        chatId: 5,
        name: 'flutter run',
        running: true,
        startedAt: DateTime.utc(2026, 12, 7, 13, 58),
        printing: true,
        printedAt: DateTime.utc(2026, 12, 7, 14, 30),
        unseen: false,
      ),
    );

    expect(terminal.printing, isTrue);
  });

  group("Given project 2's terminals watched from the server,", () {
    late FakeApi api;
    late List<List<ChatTerminal>> lists;

    setUp(() async {
      api = FakeApi();
      lists = heard(backendOver(api).watchProjectTerminals(const ProjectId(2)));
      await pumpEventQueue();
    });

    test("when the server sends their snapshot, "
        "then the app watches project 2's and lists dart test.", () async {
      api.projectTerminalsWatches[2]!.single.add(
        wire.TerminalsEvent(
          kind: wire.TerminalsEventKind.snapshot,
          terminals: [dartTestOnTheWire()],
        ),
      );
      await pumpEventQueue();

      expect(api.calls, [
        ['watchProjectTerminals', 2],
      ]);
      expect(lists.single.single.name, 'dart test');
    });

    test(
      'when the server lists dart test, the connection then drops, and the server lists them anew with none, '
      'then they are watched again, and none is listed.',
      () async {
        api.projectTerminalsWatches[2]!.single.add(
          wire.TerminalsEvent(
            kind: wire.TerminalsEventKind.snapshot,
            terminals: [dartTestOnTheWire()],
          ),
        );
        await pumpEventQueue();
        await api.projectTerminalsWatches[2]!.single.close();
        await pumpEventQueue();
        api.projectTerminalsWatches[2]!.last.add(
          wire.TerminalsEvent(
            kind: wire.TerminalsEventKind.snapshot,
            terminals: const [],
          ),
        );
        await pumpEventQueue();

        expect(
          (
            watches: api.projectTerminalsWatches[2]!.length,
            listed: lists.last.length,
          ),
          (watches: 2, listed: 0),
        );
      },
    );
  });
}
