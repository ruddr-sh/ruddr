import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

// What the server says of a disk that takes no writes (S749), as the app
// reads it (A536).

void main() {
  final since = DateTime(2026, 11, 6, 14, 20);
  final until = DateTime(2026, 11, 6, 14, 28);

  test(
    "Given the server's machine whose C:, which WSL's disk grows on, has 9 GB left, "
    'when the app reads it, '
    'then its trouble is that it is nearly full, by its drive and what is left.',
    () {
      final machine = machineOf(
        wire.Machine(
          diskTrouble: wire.DiskTrouble(
            kind: wire.DiskTroubleKind.low,
            since: since,
            drive: 'C:',
            left: 9 << 30,
            growsHere: true,
          ),
        ),
      );

      expect(
        machine.diskTrouble,
        DiskTrouble(
          kind: DiskTroubleKind.low,
          since: since,
          drive: 'C:',
          left: 9 << 30,
          growsHere: true,
        ),
      );
    },
  );

  test(
    "Given a server's machine whose disk's trouble is of a kind the app doesn't know, "
    'when the app reads it, '
    'then it has none.',
    () {
      final machine = machineOf(
        wire.Machine(
          diskTrouble: wire.DiskTrouble(
            kind: wire.DiskTroubleKind.unknown,
            since: since,
          ),
        ),
      );

      expect(machine.diskTrouble, isNull);
    },
  );

  test("Given an agent's words the server holds in memory alone, "
      'when the app reads them, '
      'then they are its message, marked so.', () {
    final item = itemOf(
      wire.ChatItem(
        id: 'held-1',
        kind: wire.ChatItemKind.assistantText,
        at: since,
        text: "I can't go on.",
        fromMemory: true,
        queued: false,
        running: false,
        truncated: false,
      ),
    );

    expect(
      item,
      isA<AgentMessage>()
          .having((message) => message.text, 'text', "I can't go on.")
          .having((message) => message.fromMemory, 'fromMemory', isTrue),
    );
  });

  test('Given a line of when the disk took no writes, from 14:20 to 14:28, '
      'when the app reads it, '
      'then it is an outage from the one to the other.', () {
    final item = itemOf(
      wire.ChatItem(
        id: 'disk:1',
        kind: wire.ChatItemKind.diskOutage,
        at: until,
        disk: wire.DiskTrouble(
          kind: wire.DiskTroubleKind.refuses,
          since: since,
          until: until,
        ),
        queued: false,
        running: false,
        truncated: false,
      ),
    );

    expect(
      item,
      isA<DiskOutage>()
          .having((outage) => outage.since, 'since', since)
          .having((outage) => outage.until, 'until', until),
    );
  });

  test("Given the server refusing a send as its disk takes no writes, "
      'when the app reads why, '
      'then the refusal is in its words, and offers no Try again.', () {
    final refused = RefusedByServer(
      wire.AgentException(
        kind: wire.AgentErrorKind.failed,
        message: "your PC's disk takes no writes",
      ),
    );

    expect(
      (reason: refused.reason, passes: refused.passes),
      (reason: "Your PC's disk takes no writes.", passes: false),
    );
  });

  test(
    "Given the server's machine whose account holds 118 of its 128 file watchers, "
    'when the app reads it, '
    'then it has both numbers (S972).',
    () {
      final machine = machineOf(
        wire.Machine(fileWatchers: wire.AccountWatchers(held: 118, most: 128)),
      );

      expect(machine.fileWatchers, const AccountWatchers(held: 118, most: 128));
    },
  );
}
