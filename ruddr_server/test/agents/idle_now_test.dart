import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:test/test.dart';

import 'support/outside_homes.dart';

/// The check right before the signal that stops a session outside (SPEC
/// §8.5): the record, read at once, says the process runs that session,
/// idle, and the pid is still that process.
void main() {
  const session = '0b0e5d9c-bbbb-4a1a-8a1a-000000000001';
  const other = '0b0e5d9c-bbbb-4a1a-8a1a-000000000002';

  group('Given a process outside the app,', () {
    late OutsideHomes homes;
    late OutsideProcess process;
    late OutsideSessions sessions;

    setUpAll(() async {
      homes = await OutsideHomes.create();
      process = await OutsideProcess.start();
      sessions = OutsideSessions(
        homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
      );
    });

    test(
      'when its record says it runs the session idle, '
      'then it is idle now.',
      () async {
        await homes.record(
          process.pid,
          sessionId: session,
          procStart: process.procStart,
        );

        expect(
          sessions
              .storeOf(AgentKind.claude)!
              .idleNow(process.pid, session, process.procStart),
          isTrue,
        );
      },
    );

    test(
      'when its record says it runs the session busy, '
      'then it is not idle now.',
      () async {
        await homes.record(
          process.pid,
          sessionId: session,
          procStart: process.procStart,
          status: 'busy',
        );

        expect(
          sessions
              .storeOf(AgentKind.claude)!
              .idleNow(process.pid, session, process.procStart),
          isFalse,
        );
      },
    );

    test(
      'when its record says it runs another session idle, '
      'then the session is not idle now.',
      () async {
        await homes.record(
          process.pid,
          sessionId: other,
          procStart: process.procStart,
        );

        expect(
          sessions
              .storeOf(AgentKind.claude)!
              .idleNow(process.pid, session, process.procStart),
          isFalse,
        );
      },
    );

    test(
      'when its record gives another process start, '
      'then it is not idle now.',
      () async {
        await homes.record(process.pid, sessionId: session, procStart: '1');

        expect(
          sessions
              .storeOf(AgentKind.claude)!
              .idleNow(process.pid, session, '1'),
          isFalse,
        );
      },
    );

    test(
      'when its record is gone, '
      'then it is not idle now.',
      () async {
        await homes.removeRecord(process.pid);

        expect(
          sessions
              .storeOf(AgentKind.claude)!
              .idleNow(process.pid, session, process.procStart),
          isFalse,
        );
      },
    );
  });
}
