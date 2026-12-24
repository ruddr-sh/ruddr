import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/wire_fixtures.dart';
import 'list_order_test.dart' show rowTexts;
import 'live_line_test.dart' show chatsWith, lineReads, onLine;

// Right after you allow a command, while its agent's machine is about to say
// it works again, the command is its turn's, never one it left running
// (L603; shell.md, *A command it left running*).

void main() {
  group(
    'Given Design pages asking to run git tag v1.1 since 14:30, on your message "Tag it now.",',
    () {
      final asking = ChatState.designPages.copyWith(
        latest: 'Tag it now.',
        state: AgentState.idle,
        word: 'blocked',
        machineAtWork: false,
        machineTurnOpen: false,
        machineWaitsOnYou: true,
        running: true,
        command: 'git tag v1.1',
        commandSince: DateTime(2026, 11, 6, 14, 30),
        approvals: [ChatState.retryFix.approvals.first],
      );
      // Allowed: hc says it works, before its machine does.
      final allowed = asking.copyWith(
        approvals: const [],
        state: AgentState.working,
        word: 'working',
      );
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: chatsWith(asking)));

      testWidgets('when you allow it, '
          'then its row reads your message.', (tester) async {
        await pumpApp(tester, backend: backend);

        backend.chats = chatsWith(allowed);
        await deliver(tester);

        expect(rowTexts(tester, 'Design pages · kestrel').last, 'Tag it now.');
      });

      testWidgets('when you allow it with the list open on the phone, '
          'then its row reads your message.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        backend.chats = chatsWith(allowed);
        await deliver(tester);

        expect(rowTexts(tester, 'Design pages · kestrel').last, 'Tag it now.');
      });

      testWidgets('when you allow it with its chat open, '
          'then no line at its end names the command as one left running.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(allowed);
        await deliver(tester);

        expect(onLine('git tag v1.1'), findsNothing);
      });

      testWidgets(
        'when you allow it with its chat open and its machine says it works since 14:31, '
        "then its line's count starts at 0 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.chats = chatsWith(allowed);
          await deliver(tester);

          backend.chats = chatsWith(
            allowed.copyWith(
              machineAtWork: true,
              machineTurnOpen: true,
              machineWaitsOnYou: false,
              turnSince: DateTime(2026, 11, 6, 14, 31),
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(lineReads(tester).last, '0 s');
        },
      );

      test("when you allow it and its team's strip names what it does, "
          'then its word stays blocked, never running or idle.', () {
        expect(StatusWord.of(allowed, ended: false).$1, 'blocked');
      });
    },
  );

  test(
    "Given Retry fix's row whose Allow? you answered, dart test still running, its machine saying it waits on you, "
    'when the app maps it, '
    'then the chat runs nothing in the background.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          pendingApprovals: const <wire.ApprovalRequest>[],
          runningCommand: 'dart test',
          atWork: false,
          waitsOnYou: true,
        ),
      );

      expect((chat.running, chat.runsInBackground), (true, false));
    },
  );
}
