import 'package:command_server/src/agents/agent_views.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/terminal.dart';
import 'package:test/test.dart';

final launchedAt = DateTime.utc(2026, 11, 7, 12);

HcTerminal terminal({
  String state = 'live',
  HcStatus? status,
  bool reported = false,
  Map<String, String> labels = const {
    'app': 'command',
    'command.agent': 'claude',
    'command.chat': '4',
  },
}) => HcTerminal(
  address: 't7',
  state: state,
  cwd: '/work/demo',
  labels: labels,
  status: status,
  statusMs: status == null ? null : launchedAt.millisecondsSinceEpoch + 900,
  reported: reported,
  createdMs: launchedAt.millisecondsSinceEpoch,
);

AgentView view(HcTerminal terminal, {required Duration after}) => agentViewOf(
  terminal,
  chatId: 4,
  now: launchedAt.add(after),
  attentionAfter: const Duration(seconds: 20),
);

void main() {
  group('Given a live Claude terminal that never reported a status,', () {
    test(
      'when seen 19 s after launch, '
      'then it has not stopped.',
      () {
        expect(
          view(terminal(), after: const Duration(seconds: 19)).stopped,
          isNull,
        );
      },
    );

    test(
      'when seen 20 s after launch, '
      'then it stopped with no status.',
      () {
        expect(
          view(terminal(), after: const Duration(seconds: 20)).stopped,
          AgentStop.noStatus,
        );
      },
    );
  });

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
          'app': 'command',
          'command.agent': 'gemini',
          'command.chat': '4',
        },
      );

      expect(view(other, after: Duration.zero).kind, AgentKind.unknown);
    },
  );
}
