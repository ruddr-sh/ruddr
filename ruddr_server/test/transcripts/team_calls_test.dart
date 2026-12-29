import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/team_calls.dart';
import 'package:test/test.dart';

/// An agent's own calls of the agents' CLI, in the forms the roles teach
/// (SPEC §19, §20), read as team lines in place of tool calls.
void main() {
  group('Reading a shell command as a team line', () {
    test(
      'Given a start of an implementer with its task in a here-document, '
      'when it is read, '
      'then it is a start naming the role, with the task.',
      () {
        expect(
          teamCallOf(
            "ruddr agent start implementer <<'MD'\n"
            'Fix the parser.\nWith a test.\nMD',
          ),
          (
            kind: ChatItemKind.startedAgent,
            toName: 'implementer',
            text: 'Fix the parser.\nWith a test.',
          ),
        );
      },
    );

    test(
      'Given a start with --worktree and --name, '
      'when it is read, '
      'then it names the member by its name.',
      () {
        expect(
          teamCallOf(
            'ruddr agent start reviewer --worktree feature/x --name second '
            '<<EOF\nReview it\nEOF\n',
          ),
          (
            kind: ChatItemKind.startedAgent,
            toName: 'second',
            text: 'Review it',
          ),
        );
      },
    );

    test(
      'Given a start of a reviewer with --model astra and --effort xhigh, '
      'when it is read, '
      'then it is a start naming the role, with the task.',
      () {
        expect(
          teamCallOf(
            'ruddr agent start reviewer --model astra --effort xhigh '
            "<<'MD'\nReview the parser.\nMD",
          ),
          (
            kind: ChatItemKind.startedAgent,
            toName: 'reviewer',
            text: 'Review the parser.',
          ),
        );
      },
    );

    test(
      'Given a start that names --model twice, '
      'when it is read, '
      'then it is no team line, as the CLI refuses it too.',
      () {
        expect(
          teamCallOf(
            'ruddr agent start reviewer --model astra --model sol '
            "<<'MD'\nGo\nMD",
          ),
          isNull,
        );
      },
    );

    test(
      'Given a start of a reviewer named second whose task is in a file, '
      'when it is read, '
      'then it is a start of second, with no text: the call names the file alone.',
      () {
        expect(
          teamCallOf(
            'ruddr agent start reviewer --name second --file .ruddr/task.md',
          ),
          (kind: ChatItemKind.startedAgent, toName: 'second', text: ''),
        );
      },
    );

    test(
      'Given a start with neither a task nor a file, '
      'when it is read, '
      'then it is no team line.',
      () {
        expect(teamCallOf('ruddr agent start reviewer --name second'), isNull);
      },
    );

    test(
      'Given a send to the coordinator whose message is in a file, as Codex\'s agents send every one, '
      'when it is read, '
      'then it is a message to coordinator, with no text: the call names the file alone.',
      () {
        expect(
          teamCallOf(
            'ruddr agent send coordinator --file .ruddr/scratch/mail.md',
          ),
          (kind: ChatItemKind.toAgent, toName: 'coordinator', text: ''),
        );
      },
    );

    test(
      'Given a send to chat 5 whose message is in a file, '
      'when it is read, '
      'then it is a message to chat:5, with no text.',
      () {
        expect(
          teamCallOf('ruddr agent send chat:5 --file /tmp/mail.md'),
          (kind: ChatItemKind.toAgent, toName: 'chat:5', text: ''),
        );
      },
    );

    test(
      'Given a send from a file followed by another command, '
      'when it is read, '
      'then it is no team line.',
      () {
        expect(
          teamCallOf('ruddr agent send coordinator --file mail.md; rm mail.md'),
          isNull,
        );
      },
    );

    test(
      'Given a send to the coordinator, '
      'when it is read, '
      'then it is a message to coordinator, with its text.',
      () {
        expect(
          teamCallOf(
            'ruddr agent send coordinator <<"MD"\nDone: the parser.\nMD',
          ),
          (
            kind: ChatItemKind.toAgent,
            toName: 'coordinator',
            text: 'Done: the parser.',
          ),
        );
      },
    );

    test(
      'Given a worktree add, '
      'when it is read, '
      'then it is a worktree line with the branch.',
      () {
        expect(teamCallOf('ruddr worktree add feature/search'), (
          kind: ChatItemKind.madeWorktree,
          toName: null,
          text: 'feature/search',
        ));
      },
    );

    test(
      'Given a send after a cd, '
      'when it is read, '
      'then it is no team line: only the taught forms are.',
      () {
        expect(
          teamCallOf(
            'cd /work && ruddr agent send coordinator <<\'MD\'\nHi\nMD',
          ),
          isNull,
        );
      },
    );

    test(
      'Given a send whose here-document goes on after its end, '
      'when it is read, '
      'then it is no team line.',
      () {
        expect(
          teamCallOf("ruddr agent send coordinator <<'MD'\nHi\nMD\necho done"),
          isNull,
        );
      },
    );

    test(
      'Given a send piped in from echo, '
      'when it is read, '
      'then it is no team line.',
      () {
        expect(teamCallOf('echo Hi | ruddr agent send coordinator'), isNull);
      },
    );

    test(
      'Given a start that names --name twice, '
      'when it is read, '
      'then it is no team line, as the CLI refuses it too.',
      () {
        expect(
          teamCallOf(
            "ruddr agent start implementer --name a --name b <<'MD'\nGo\nMD",
          ),
          isNull,
        );
      },
    );

    test(
      'Given a fresh start of the reviewer, '
      'when it is read, '
      'then it is a fresh start naming the reviewer, with no text.',
      () {
        expect(teamCallOf('ruddr agent fresh reviewer\n'), (
          kind: ChatItemKind.freshAgent,
          toName: 'reviewer',
          text: '',
        ));
      },
    );

    test(
      'Given a fresh start of the reviewer with a pipe after it, '
      'when it is read, '
      'then it is no team line.',
      () {
        expect(teamCallOf('ruddr agent fresh reviewer | tail -1'), isNull);
      },
    );

    test(
      'Given an agent ls, '
      'when it is read, '
      'then it is no team line: it changes nothing to show.',
      () {
        expect(teamCallOf('ruddr agent ls'), isNull);
      },
    );
  });

  group('Claude\'s transcript', () {
    const adapter = ClaudeAdapter();

    String bash(String command) => jsonEncode({
      'type': 'assistant',
      'uuid': 'u-1',
      'timestamp': '2026-11-08T12:00:00.000Z',
      'message': {
        'id': 'm-1',
        'content': [
          {
            'type': 'tool_use',
            'id': 'toolu_1',
            'name': 'Bash',
            'input': {'command': command, 'description': 'Ask the reviewer'},
          },
        ],
      },
    });

    test(
      'Given a Bash call that sends the reviewer a message, '
      'when its line is read, '
      'then it is a team line to reviewer, its call id kept for its result.',
      () {
        final entry = adapter.parse(
          bash("ruddr agent send reviewer <<'MD'\nCompare A and B.\nMD"),
        );
        final item = (entry as ItemEntry).item;

        expect(
          (
            item.id,
            item.kind,
            item.toName,
            item.text,
            item.toolCallId,
            item.running,
          ),
          (
            'u-1',
            ChatItemKind.toAgent,
            'reviewer',
            'Compare A and B.',
            'toolu_1',
            false,
          ),
        );
      },
    );

    test(
      'Given a Bash call of another command, '
      'when its line is read, '
      'then it stays a running tool call.',
      () {
        final item = (adapter.parse(bash('flutter test')) as ItemEntry).item;

        expect((item.kind, item.running), (ChatItemKind.toolCall, true));
      },
    );
  });

  group('Codex\'s transcript', () {
    const adapter = CodexAdapter();

    String command(String script, String output) => jsonEncode({
      'timestamp': '2026-11-08T12:00:00.000Z',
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
      'Given a command that starts a member, and what the CLI printed, '
      'when its line is read, '
      'then it is a start with the task and that result.',
      () {
        final item =
            (adapter.parse(
                      command(
                        "ruddr agent start implementer <<'MD'\nFix it\nMD",
                        'implementer-2\n',
                      ),
                    )
                    as ItemEntry)
                .item;

        expect(
          (item.kind, item.toName, item.text, item.result, item.toolCallId),
          (
            ChatItemKind.startedAgent,
            'implementer',
            'Fix it',
            'implementer-2',
            'exec-1',
          ),
        );
      },
    );

    test(
      'Given a command of another kind, '
      'when its line is read, '
      'then it stays a tool call with its output.',
      () {
        final item =
            (adapter.parse(command('ls -a', 'a\nb\n')) as ItemEntry).item;

        expect(
          (item.kind, item.toolSummary, item.text),
          (ChatItemKind.toolCall, 'ls -a', 'a\nb\n'),
        );
      },
    );
  });
}
