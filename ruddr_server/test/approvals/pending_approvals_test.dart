import 'dart:convert';

import 'package:command_server/src/approvals/pending_approvals.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/terminal.dart';
import 'package:test/test.dart';

/// 2026-11-07 08:00:00 UTC.
const blockedMs = 1794038400000;
final blockedAt = DateTime.fromMillisecondsSinceEpoch(blockedMs, isUtc: true);

/// The hook's id for a request it made at 2026-11-07 08:00:00.5 UTC.
const askId = 'a1794038400500000000';

const after = Duration(seconds: 2);

HcTerminal terminal({
  String state = 'live',
  Map<String, String> labels = const {},
  HcStatus? status,
}) => HcTerminal(
  address: 't7',
  state: state,
  labels: {
    'app': 'command',
    'command.agent': 'claude',
    'command.chat': '1',
    ...labels,
  },
  status: status,
  statusMs: status == null ? null : blockedMs,
  turn: 5,
  createdMs: blockedMs - 60000,
);

const permission = HcStatus(
  'blocked',
  kind: 'permission',
  msg: 'approve Bash: ls -la',
);

String ask(String tool, String what) =>
    jsonEncode({'tool': tool, 'what': what});

void main() {
  group('Given a terminal whose hook asks to run ls -la with Bash,', () {
    late HcTerminal input;

    setUpAll(() {
      input = terminal(
        labels: {'command.ask.$askId': ask('Bash', 'ls -la')},
        status: permission,
      );
    });

    group('when its approvals are read,', () {
      late List<ApprovalRequest> approvals;

      setUpAll(() {
        approvals = approvalsOf(
          input,
          now: blockedAt.add(const Duration(minutes: 5)),
          dialogAfter: after,
        );
      });

      test('then there is one hook card with its id, tool and summary.', () {
        expect(
          [
            for (final a in approvals)
              (a.id, a.agentId, a.kind, a.tool, a.summary),
          ],
          [(askId, 't7', ApprovalKind.hook, 'Bash', 'ls -la')],
        );
      });

      test('then the card was asked at the time its id carries.', () {
        expect(
          approvals.single.requestedAt,
          DateTime.utc(2026, 11, 7, 8, 0, 0, 500),
        );
      });
    });
  });

  test(
    'Given a terminal whose hook asked twice, the newer first in its labels, '
    'when its approvals are read, '
    'then the older comes first.',
    () {
      const older = 'a1794038400100000000';
      final approvals = approvalsOf(
        terminal(
          labels: {
            'command.ask.$askId': ask('Write', '/work/b.txt'),
            'command.ask.$older': ask('Bash', 'ls'),
          },
          status: permission,
        ),
        now: blockedAt,
        dialogAfter: after,
      );

      expect([for (final a in approvals) a.id], [older, askId]);
    },
  );

  test(
    'Given a terminal whose ask label is not the hook\'s JSON, '
    'when its approvals are read, '
    'then its card shows the label as it is, with an unknown tool.',
    () {
      final approvals = approvalsOf(
        terminal(labels: {'command.ask.$askId': 'run it?'}),
        now: blockedAt,
        dialogAfter: after,
      );

      expect(
        [for (final a in approvals) (a.tool, a.summary)],
        [('?', 'run it?')],
      );
    },
  );

  test(
    'Given a finished terminal that still carries an ask, '
    'when its approvals are read, '
    'then it has none.',
    () {
      final approvals = approvalsOf(
        terminal(
          state: 'finished',
          labels: {'command.ask.$askId': ask('Bash', 'ls -la')},
        ),
        now: blockedAt,
        dialogAfter: after,
      );

      expect(approvals, isEmpty);
    },
  );

  group(
    'Given a terminal hc reports blocked on a permission at turn 5, with no ask,',
    () {
      late HcTerminal blocked;

      setUpAll(() {
        blocked = terminal(status: permission);
      });

      test(
        'when its approvals are read before the dialog\'s wait has passed, '
        'then it has none, as the hook\'s ask may still be on its way.',
        () {
          final approvals = approvalsOf(
            blocked,
            now: blockedAt.add(const Duration(milliseconds: 1999)),
            dialogAfter: after,
          );

          expect(approvals, isEmpty);
        },
      );

      test(
        'when its approvals are read once the wait has passed, '
        'then it has Claude\'s own dialog, named by the turn, with the action hc reports.',
        () {
          final approvals = approvalsOf(
            blocked,
            now: blockedAt.add(after),
            dialogAfter: after,
          );

          expect(
            [
              for (final a in approvals)
                (a.id, a.kind, a.tool, a.summary, a.requestedAt),
            ],
            [('dialog:t7:5', ApprovalKind.dialog, 'Bash', 'ls -la', blockedAt)],
          );
        },
      );
    },
  );

  test(
    'Given a terminal blocked on a permission whose hook just took an answer, '
    'when its approvals are read, '
    'then it has none: Claude is moving on.',
    () {
      final approvals = approvalsOf(
        terminal(labels: {'command.ack.$askId': 'allow'}, status: permission),
        now: blockedAt.add(const Duration(minutes: 5)),
        dialogAfter: after,
      );

      expect(approvals, isEmpty);
    },
  );

  test(
    'Given a terminal blocked on a permission whose hook took an answer and gave up on a newer ask, '
    'when its approvals are read, '
    'then it has Claude\'s own dialog.',
    () {
      final approvals = approvalsOf(
        terminal(
          labels: {
            'command.ack.a1794038400100000000': 'allow',
            'command.ack.$askId': 'expired',
          },
          status: permission,
        ),
        now: blockedAt.add(const Duration(minutes: 5)),
        dialogAfter: after,
      );

      expect([for (final a in approvals) a.id], ['dialog:t7:5']);
    },
  );

  test(
    'Given a terminal hc reports blocked on a question, '
    'when its approvals are read, '
    'then it has none.',
    () {
      final approvals = approvalsOf(
        terminal(status: const HcStatus('blocked', kind: 'question')),
        now: blockedAt.add(const Duration(minutes: 5)),
        dialogAfter: after,
      );

      expect(approvals, isEmpty);
    },
  );

  test(
    'Given approval kind and outcome words from a newer server, '
    'when their wire models are decoded, '
    'then both unknown values use their fallback.',
    () {
      final request = ApprovalRequest.fromJson({
        'id': 'future-request',
        'agentId': 't7',
        'kind': 'future-kind',
        'tool': 'Bash',
        'summary': 'ls',
        'requestedAt': blockedAt.toIso8601String(),
      });
      final answer = ApprovalAnswer.fromJson({'outcome': 'future-outcome'});

      expect(request.kind, ApprovalKind.unknown);
      expect(answer.outcome, ApprovalOutcome.unknown);
    },
  );

  test(
    'Given dialog ids and others, '
    'when they are read as dialog ids, '
    'then only a dialog\'s gives its terminal and turn.',
    () {
      expect(
        [
          for (final id in ['dialog:t7:5', 'dialog:t7:x', askId, 'dialog::5'])
            dialogOf(id),
        ],
        [(address: 't7', turn: 5), null, null, null],
      );
    },
  );
}
