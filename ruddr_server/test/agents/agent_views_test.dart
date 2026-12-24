import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_views.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

final launchedAt = DateTime.utc(2026, 11, 7, 12);

HcTerminal terminal({
  String state = 'live',
  HcStatus? status,
  bool reported = false,
  Map<String, HcStatus> records = const {},
  Map<String, String> labels = const {
    'app': 'ruddr',
    'ruddr.agent': 'claude',
    'ruddr.chat': '4',
  },
}) => HcTerminal(
  address: 't7',
  state: state,
  cwd: '/work/demo',
  labels: labels,
  status: status,
  statusMs: status == null ? null : launchedAt.millisecondsSinceEpoch + 900,
  records: records,
  reported: reported,
  createdMs: launchedAt.millisecondsSinceEpoch,
);

AgentView view(HcTerminal terminal, {required Duration after}) => agentViewOf(
  terminal,
  chatId: 4,
  now: launchedAt.add(after),
);

void main() {
  // Its machine alone calls a start that tells nothing (S677).
  test(
    'Given a live Claude terminal that never reported a status, '
    'when seen a minute after launch, '
    'then it has not stopped.',
    () {
      expect(
        view(terminal(), after: const Duration(minutes: 1)).stopped,
        isNull,
      );
    },
  );

  test(
    'Given a live Codex terminal that asks about its folder as it starts, '
    'when it is seen, '
    'then it is blocked on a permission.',
    () {
      final asks = terminal(
        reported: true,
        records: const {
          'startup/trust': HcStatus('blocked', kind: 'permission'),
        },
      );

      final status = view(asks, after: Duration.zero).status;

      expect(
        (status?.state, status?.blockKind),
        (AgentState.blocked, 'permission'),
      );
    },
  );

  test(
    'Given a live Codex terminal at work, its question at its start on record, '
    'when it is seen, '
    'then it works.',
    () {
      final works = terminal(
        status: const HcStatus('working'),
        reported: true,
        records: const {
          'startup/trust': HcStatus('blocked', kind: 'permission'),
        },
      );

      expect(
        view(works, after: Duration.zero).status?.state,
        AgentState.working,
      );
    },
  );

  test(
    'Given a live terminal that reported idle, '
    'when seen a minute after launch, '
    'then it has not stopped.',
    () {
      final idle = terminal(status: const HcStatus('idle'), reported: true);

      expect(view(idle, after: const Duration(minutes: 1)).stopped, isNull);
    },
  );

  test(
    'Given a live terminal whose status is error, '
    'when it is seen, '
    'then it stopped on an error.',
    () {
      final failed = terminal(status: const HcStatus('error'), reported: true);

      expect(view(failed, after: Duration.zero).stopped, AgentStop.error);
    },
  );

  test(
    'Given a finished terminal, '
    'when it is seen, '
    'then it stopped as exited.',
    () {
      final finished = terminal(state: 'finished', reported: true);

      expect(view(finished, after: Duration.zero).stopped, AgentStop.exited);
    },
  );

  group(
    'Given a terminal blocked on a permission with a message and progress, '
    'when it is seen,',
    () {
      late AgentView blocked;

      setUpAll(() {
        blocked = view(
          terminal(
            status: const HcStatus(
              'blocked',
              kind: 'permission',
              msg: 'approve Bash: ls',
              progress: 40,
            ),
            reported: true,
          ),
          after: const Duration(seconds: 5),
        );
      });

      test('then its status keeps every fact.', () {
        expect(blocked.status!.toJson(), {
          '__className__': 'AgentStatusView',
          'state': 'blocked',
          'word': 'blocked',
          'blockKind': 'permission',
          'message': 'approve Bash: ls',
          'progress': 40,
          'since': '2026-11-07T12:00:00.900Z',
        });
      });

      test('then it is Claude in chat 4 and its folder.', () {
        expect(
          (blocked.kind, blocked.chatId, blocked.cwd, blocked.live),
          (
            AgentKind.claude,
            4,
            '/work/demo',
            true,
          ),
        );
      });
    },
  );

  test(
    'Given a terminal whose status word is new to the server, '
    'when it is seen, '
    'then its state is unknown and its word is kept.',
    () {
      final thinking = terminal(
        status: const HcStatus('pondering'),
        reported: true,
      );

      final status = view(thinking, after: Duration.zero).status!;

      expect((status.state, status.word), (AgentState.unknown, 'pondering'));
    },
  );

  test(
    'Given a terminal labelled with an agent the server does not know, '
    'when it is seen, '
    'then its kind is unknown.',
    () {
      final other = terminal(
        labels: {
          'app': 'ruddr',
          'ruddr.agent': 'gemini',
          'ruddr.chat': '4',
        },
      );

      expect(view(other, after: Duration.zero).kind, AgentKind.unknown);
    },
  );
}
