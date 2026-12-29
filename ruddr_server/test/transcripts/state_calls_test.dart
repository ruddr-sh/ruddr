import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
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
      'Given a set of the headline whose line is in a file, '
      'when it is read, '
      'then it is an update of now with no line: the call names the file alone.',
      () {
        expect(stateCallOf('ruddr state set now --file line.md'), (
          kind: ChatItemKind.stateUpdated,
          block: 'now',
          line: null,
        ));
      },
    );

    test(
      'Given an item s24 with its file before its title, '
      'when it is read, '
      'then it is an update of s24 with no line.',
      () {
        expect(
          stateCallOf(
            "ruddr state item s24 --file line.md --feature 'S24 · Pause one agent'",
          ),
          (kind: ChatItemKind.stateUpdated, block: 's24', line: null),
        );
      },
    );

    test(
      'Given a set of the headline from a file, with a command after it, '
      'when it is read, '
      'then it is no state line.',
      () {
        expect(
          stateCallOf('ruddr state set now --file line.md; pwd'),
          isNull,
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

    test(
      'Given an item conflict, the feature "Conflict resolution" with the reviewer on it and waiting on sync/p1, its line in a here-document, '
      'when it is read, '
      'then it is an update of conflict with its first line.',
      () {
        expect(
          stateCallOf(
            "ruddr state item conflict --feature 'Conflict resolution' "
            "--who reviewer --waits sync/p1 <<'MD'\n"
            'The reviewer is re-reviewing the two fixes\n'
            'Both fixes are in.\n'
            'MD',
          ),
          (
            kind: ChatItemKind.stateUpdated,
            block: 'conflict',
            line: 'The reviewer is re-reviewing the two fixes',
          ),
        );
      },
    );

    test(
      'Given an item crash, the fix "Crash on an empty table" in double quotes, '
      'when it is read, '
      'then it is an update of crash with its first line.',
      () {
        expect(
          stateCallOf(
            'ruddr state item crash --fix "Crash on an empty table" <<MD\n'
            'Next for the reviewer: a guard\n'
            'MD',
          ),
          (
            kind: ChatItemKind.stateUpdated,
            block: 'crash',
            line: 'Next for the reviewer: a guard',
          ),
        );
      },
    );

    test(
      'Given an item with both --feature and --fix, '
      'when it is read, '
      'then it is no state line: the CLI takes one of them.',
      () {
        expect(
          stateCallOf(
            "ruddr state item crash --fix Crash --feature Crash "
            "<<'MD'\nBuilding\nMD",
          ),
          isNull,
        );
      },
    );

    test(
      'Given an item conflict, the feature "Conflict resolution" with its steps, '
      'when it is read, '
      'then it is no state line, as the CLI refuses it too: an item has no steps.',
      () {
        expect(
          stateCallOf(
            "ruddr state item conflict --feature 'Conflict resolution' "
            "--steps 'Design,Build,Review,Ship' <<'MD'\n"
            'The reviewer is re-reviewing the two fixes\n'
            'MD',
          ),
          isNull,
        );
      },
    );

    test(
      'Given an item crash, the fix "Crash on an empty table" at Review, '
      'when it is read, '
      'then it is no state line, as the CLI refuses it too: an item has no stage.',
      () {
        expect(
          stateCallOf(
            "ruddr state item crash --fix 'Crash on an empty table' "
            "--at Review <<'MD'\n"
            'Next for the reviewer: a guard\n'
            'MD',
          ),
          isNull,
        );
      },
    );

    test(
      'Given retry marked done with "Merged to main", '
      'when it is read, '
      'then it is a drop of retry with that line.',
      () {
        expect(stateCallOf("ruddr state done retry 'Merged to main'"), (
          kind: ChatItemKind.stateDropped,
          block: 'retry',
          line: 'Merged to main',
        ));
      },
    );

    test(
      'Given schema put up next as the feature "Schema export", "After batch uploads", '
      'when it is read, '
      'then it is an update of schema with that line.',
      () {
        expect(
          stateCallOf(
            "ruddr state next schema --feature 'Schema export' "
            "'After batch uploads'",
          ),
          (
            kind: ChatItemKind.stateUpdated,
            block: 'schema',
            line: 'After batch uploads',
          ),
        );
      },
    );

    test(
      'Given the fact release, "Released", set to 0.9.2 on pub.dev in plain words, '
      'when it is read, '
      'then it is an update of release with its value.',
      () {
        expect(
          stateCallOf("ruddr state fact release 'Released' 0.9.2 on pub.dev"),
          (
            kind: ChatItemKind.stateUpdated,
            block: 'release',
            line: '0.9.2 on pub.dev',
          ),
        );
      },
    );

    test(
      'Given ci flagged, "Windows CI is twice as slow", with its line in double quotes, '
      'when it is read, '
      'then it is an update of ci with that line.',
      () {
        expect(
          stateCallOf(
            "ruddr state flag ci 'Windows CI is twice as slow' "
            "\"Since Monday's runner image; nothing fails\"",
          ),
          (
            kind: ChatItemKind.stateUpdated,
            block: 'ci',
            line: "Since Monday's runner image; nothing fails",
          ),
        );
      },
    );

    test(
      'Given the flag ci dropped with no line, '
      'when it is read, '
      'then it is a drop of ci with no line.',
      () {
        expect(stateCallOf('ruddr state drop ci'), (
          kind: ChatItemKind.stateDropped,
          block: 'ci',
          line: null,
        ));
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
