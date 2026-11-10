import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/state_calls.dart';
import 'package:test/test.dart';

/// An agent's own changes to its chat's state, in the forms the quiet skill
/// teaches (quiet.md, The CLI), read as lines in the run in place of tool
/// calls: "Updated S24" with its new line, "Dropped S24" with its last.
void main() {
  group('Reading a shell command as a state line', () {
    test(
      'Given a set of s24 with its title, its members and a detail in a here-document, '
      'when it is read, '
      'then it is an update of s24 with its first line.',
      () {
        expect(
          stateCallOf(
            "ruddr state set s24 --title 'S24 · Pause one agent' "
            "--who server-implementer server-reviewer <<'MD'\n"
            'Through the gate, in review\n'
            'The server-reviewer has it.\n'
            'MD',
          ),
          (
            kind: ChatItemKind.stateUpdated,
            block: 's24',
            line: 'Through the gate, in review',
          ),
        );
      },
    );

    test(
      'Given a set of the headline, '
      'when it is read, '
      'then it is an update of now with its line.',
      () {
        expect(stateCallOf("ruddr state set now <<'MD'\nLanding round 2\nMD"), (
          kind: ChatItemKind.stateUpdated,
          block: 'now',
          line: 'Landing round 2',
        ));
      },
    );

    test(
      'Given a set of s24 whose --who comes before its --title in double quotes, '
      'when it is read, '
      'then it is an update of s24.',
      () {
        expect(
          stateCallOf(
            'ruddr state set s24 --who reviewer --title "S24" <<EOF\n'
            'Review round 3\n'
            'EOF\n',
          ),
          (
            kind: ChatItemKind.stateUpdated,
            block: 's24',
            line: 'Review round 3',
          ),
        );
      },
    );

    test(
      'Given a set of s24 whose first line is blank, '
      'when it is read, '
      'then it is an update of s24 with no line.',
      () {
        expect(
          stateCallOf("ruddr state set s24 <<'MD'\n\nReview round 3\nMD"),
          (kind: ChatItemKind.stateUpdated, block: 's24', line: null),
        );
      },
    );

    test(
      'Given a drop of s23 with its last line in single quotes, '
      'when it is read, '
      'then it is a drop of s23 with that line.',
      () {
        expect(
          stateCallOf("ruddr state drop s23 'S23 and A23 · landed as a7e19eb'"),
          (
            kind: ChatItemKind.stateDropped,
            block: 's23',
            line: 'S23 and A23 · landed as a7e19eb',
          ),
        );
      },
    );

    test(
      'Given a drop of s23 with its last line as plain words, '
      'when it is read, '
      'then it is a drop of s23 with the words, as the CLI joins them.',
      () {
        expect(
          stateCallOf('ruddr state drop s23 S23 and A23  ·  landed'),
          (
            kind: ChatItemKind.stateDropped,
            block: 's23',
            line: 'S23 and A23 · landed',
          ),
        );
      },
    );

    test(
      'Given a drop whose last line in double quotes names a variable, '
      'when it is read, '
      'then it is no state line: a shell would change the line.',
      () {
        expect(stateCallOf(r'ruddr state drop s23 "Landed as $SHA"'), isNull);
      },
    );

    test(
      'Given a drop whose plain words hold a comment, '
      'when it is read, '
      'then it is no state line.',
      () {
        expect(stateCallOf('ruddr state drop s23 Landed as #188'), isNull);
      },
    );

    test(
      'Given a set after a cd, '
      'when it is read, '
      'then it is no state line: only the taught forms are.',
      () {
        expect(
          stateCallOf("cd /work && ruddr state set now <<'MD'\nLanding\nMD"),
          isNull,
        );
      },
    );

    test(
      'Given a set whose here-document goes on after its end, '
      'when it is read, '
      'then it is no state line.',
      () {
        expect(
          stateCallOf("ruddr state set now <<'MD'\nLanding\nMD\necho done"),
          isNull,
        );
      },
    );

    test(
      'Given a set whose here-document never ends, '
      'when it is read, '
      'then it is no state line.',
      () {
        expect(stateCallOf("ruddr state set now <<'MD'\nLanding"), isNull);
      },
    );

    test(
      'Given a set that names --title twice, '
      'when it is read, '
      'then it is no state line, as the CLI refuses it too.',
      () {
        expect(
          stateCallOf(
            "ruddr state set s24 --title A --title B <<'MD'\nLanding\nMD",
          ),
          isNull,
        );
      },
    );

    test(
      'Given a set with a flag the CLI has not, '
      'when it is read, '
      'then it is no state line.',
      () {
        expect(
          stateCallOf("ruddr state set s24 --version 2 <<'MD'\nLanding\nMD"),
          isNull,
        );
      },
    );

    test(
      'Given a show of the state, '
      'when it is read, '
      'then it is no state line: it changes nothing to show.',
      () {
        expect(stateCallOf('ruddr state show'), isNull);
      },
    );

    test(
      'Given a reply to question q1 on s24, '
      'when it is read, '
      'then it is no state line: its answer shows under the block.',
      () {
        expect(
          stateCallOf("ruddr state reply s24 q1 <<'MD'\nRound 3.\nMD"),
          isNull,
        );
      },
    );
  });

  group('Claude\'s transcript', () {
    const adapter = ClaudeAdapter();

    String bash(String command) => jsonEncode({
      'type': 'assistant',
      'uuid': 'u-1',
      'timestamp': '2026-11-09T17:02:00.000Z',
      'message': {
        'id': 'm-1',
        'content': [
          {
            'type': 'tool_use',
            'id': 'toolu_1',
            'name': 'Bash',
            'input': {'command': command, 'description': 'Update s24'},
          },
        ],
      },
    });

    test(
      'Given a Bash call that sets s24 "Review round 3", '
      'when its line is read, '
      'then it is an update of s24 with that line, its call id kept for its result.',
      () {
        final entry = adapter.parse(
          bash("ruddr state set s24 <<'MD'\nReview round 3\nMD"),
        );
        final item = (entry as ItemEntry).item;

        expect(
          (
            item.id,
            item.kind,
            item.stateBlock,
            item.text,
            item.toolCallId,
            item.running,
          ),
          (
            'u-1',
            ChatItemKind.stateUpdated,
            's24',
            'Review round 3',
            'toolu_1',
            false,
          ),
        );
      },
    );

    test(
      'Given a Bash call that sends the reviewer a message, '
      'when its line is read, '
      'then it is a team line, with no block.',
      () {
        final item =
            (adapter.parse(
                      bash("ruddr agent send reviewer <<'MD'\nGo on\nMD"),
                    )
                    as ItemEntry)
                .item;

        expect((item.kind, item.stateBlock), (ChatItemKind.toAgent, null));
      },
    );

    test(
      'Given a Bash call that shows the state, '
      'when its line is read, '
      'then it stays a running tool call.',
      () {
        final item =
            (adapter.parse(bash('ruddr state show')) as ItemEntry).item;

        expect((item.kind, item.running), (ChatItemKind.toolCall, true));
      },
    );
  });

  group('Codex\'s transcript', () {
    const adapter = CodexAdapter();

    String command(String script, String output) => jsonEncode({
      'timestamp': '2026-11-09T17:40:00.000Z',
      'type': 'event_msg',
      'payload': {
        'type': 'item_completed',
        'item': {
          'type': 'CommandExecution',
          'id': 'exec-1',
          'command': ['/bin/bash', '-lc', script],
          'aggregated_output': output,
        },
      },
    });

    test(
      'Given a command that drops s23, and what the CLI printed, '
      'when its line is read, '
      'then it is a drop of s23 with its last line and that result.',
      () {
        final item =
            (adapter.parse(
                      command(
                        "ruddr state drop s23 'Landed as a7e19eb'",
                        's23 · dropped\n',
                      ),
                    )
                    as ItemEntry)
                .item;

        expect(
          (
            item.kind,
            item.stateBlock,
            item.text,
            item.result,
            item.toolCallId,
          ),
          (
            ChatItemKind.stateDropped,
            's23',
            'Landed as a7e19eb',
            's23 · dropped',
            'exec-1',
          ),
        );
      },
    );
  });
}
