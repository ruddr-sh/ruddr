import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/wire_fixtures.dart';

// Where a chat's agent moved onto a newer Claude Code or Codex, as the
// server's wire says it (S147; agents.md, Onto a new Claude Code or Codex):
// Ruddr's line, the program and its version, and why it couldn't come back
// when it couldn't.

void main() {
  test(
    "Given the server's line where Retry fix's agent moved onto Claude Code 2.1.330, at 15:10, "
    'when the app maps it, '
    "then the thread's item is the move onto Claude Code 2.1.330, at 15:10, with no failure.",
    () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.newVersion).copyWith(
          id: 'move:4',
          at: DateTime.utc(2026, 11, 6, 15, 10),
          text: 'Claude Code 2.1.330',
        ),
      );

      expect(
        switch (item) {
          NewVersion(:final id, :final at, :final onto, :final failure) => (
            id,
            at,
            onto,
            failure,
          ),
          _ => item,
        },
        (
          'move:4',
          DateTime.utc(2026, 11, 6, 15, 10),
          'Claude Code 2.1.330',
          null,
        ),
      );
    },
  );

  test(
    "Given the server's line where Retry fix's agent couldn't move onto Codex 0.170.0, hc saying refused, "
    'when the app maps it, '
    "then the thread's item is the move onto Codex 0.170.0, with refused as why.",
    () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.newVersion,
        ).copyWith(id: 'move:5', text: 'Codex 0.170.0', failure: 'refused'),
      );

      expect(
        switch (item) {
          NewVersion(:final onto, :final failure) => (onto, failure),
          _ => item,
        },
        ('Codex 0.170.0', 'refused'),
      );
    },
  );
}
