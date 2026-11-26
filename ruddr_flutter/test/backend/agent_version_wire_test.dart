import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/member_name_fixtures.dart';

// Which Claude Code or Codex a chat's agent runs, and the newer one it moves
// onto, as the server's row says them (S147, A128; agents.md, *Onto a new
// Claude Code or Codex*).

void main() {
  test(
    "Given the server's row of Design pages, its agent on 2.1.300 with 2.1.330 installed, "
    'when the app maps it, '
    'then its chat is on an older version, running 2.1.300 and moving to 2.1.330.',
    () {
      final chat = MemberNames.chatOf(
        MemberNames.row(
          id: 3,
          name: 'Design pages',
          seed: 'aadp',
        ).copyWith(agentVersion: '2.1.300', newVersion: '2.1.330'),
      );

      expect(
        (older: chat.onOlderVersion, version: chat.agentVersion),
        (
          older: true,
          version: const AgentVersion(runs: '2.1.300', newer: '2.1.330'),
        ),
      );
    },
  );

  test("Given the server's row of Design pages, its move to 2.1.330 failed, "
      'when the app maps it, '
      'then its chat is on no older version that moves, its failure kept.', () {
    final chat = MemberNames.chatOf(
      MemberNames.row(id: 3, name: 'Design pages', seed: 'aadp').copyWith(
        agentVersion: '2.1.300',
        newVersion: '2.1.330',
        moveFailure: "Claude Code didn't start",
      ),
    );

    expect(
      (older: chat.onOlderVersion, failure: chat.agentVersion?.moveFailure),
      (older: false, failure: "Claude Code didn't start"),
    );
  });

  test(
    "Given the server's row of Design pages, its agent on the version installed, "
    'when the app maps it, '
    'then its chat is on no older version.',
    () {
      final chat = MemberNames.chatOf(
        MemberNames.row(
          id: 3,
          name: 'Design pages',
          seed: 'aadp',
        ).copyWith(agentVersion: '2.1.330'),
      );

      expect(
        (older: chat.onOlderVersion, runs: chat.agentVersion?.runs),
        (older: false, runs: '2.1.330'),
      );
    },
  );
}
