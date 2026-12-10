import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import 'live_line_test.dart' show chatsWith;
import 'live_step_test.dart' show ask, codexAtWork;

// A poll's command on the live line is set as code, as its call's line
// sets it, and so is a command left running once its turn ended (L377; chat.md, *Its next step*, 6: "a command as code"; design
// page 60's cases-live P, cases-restart C and cases-page F), wherever the
// line reads it from: the step the server decides, the poll its thread
// holds, or the row's command, the newest left running, for a poll whose
// call the server never read, as after a restart.

/// The command Design pages' agent left running, as its call names it.
const waited = 'sleep 10; echo waited';

/// The font family the live line draws [text] in, the whole of one of its
/// texts.
String? familyOnLine(WidgetTester tester, String text) => tester
    .widget<RichText>(
      find.descendant(
        of: find.byType(LiveLine),
        matching: find.byWidgetPredicate(
          (widget) => widget is RichText && widget.text.toPlainText() == text,
        ),
      ),
    )
    .text
    .style
    ?.fontFamily;

/// Design pages' Codex agent's poll of the command its session 9292 runs,
/// running, which names [waitsOn], the command it waits on, when the
/// server knows its call.
ToolCall pollOf({String? waitsOn}) => ToolCall(
  id: 'call-poll',
  at: DateTime(2026, 11, 6, 14, 30, 59),
  name: 'exec',
  summary:
      'const r = await tools.write_stdin({session_id: 9292, yield_time_ms: 15000});',
  callId: 'call-poll',
  running: true,
  noStep: true,
  waitsOn: waitsOn,
);

void main() {
  group(
    'Given Design pages open, its Codex agent at work on your ask since 14:30:54, six seconds before the drawing, with no words of its own yet,',
    () {
      final since = DateTime(2026, 11, 6, 14, 30, 54);
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: chatsWith(codexAtWork(since: since)),
          threads: {
            ChatState.designPages.id: [ask],
          },
        );
      });

      testWidgets(
        'when its row brings the step the server decides, its poll of sleep 10; echo waited, live, '
        'then the line draws sleep 10; echo waited in the code font, as its call\'s line does.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            codexAtWork(since: since, step: const StepWaits(waited)),
          );
          await deliver(tester);

          expect(familyOnLine(tester, waited), Fonts.code);
        },
      );

      testWidgets(
        'when its thread brings a poll whose call the server never read, as after a restart, its row naming sleep 10; echo waited, the newest it left running, '
        'then the line draws sleep 10; echo waited in the code font.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [pollOf()]);
          backend.chats = chatsWith(
            codexAtWork(since: since).copyWith(
              command: waited,
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          expect(familyOnLine(tester, waited), Fonts.code);
        },
      );

      testWidgets(
        'when its thread\'s page brings its poll, which names sleep 10; echo waited, the command it waits on, its call on no page read, '
        'then the line draws sleep 10; echo waited in the code font.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [pollOf(waitsOn: waited)]);
          await deliver(tester);

          expect(familyOnLine(tester, waited), Fonts.code);
        },
      );
    },
  );

  group(
    'Given Design pages open, its agent at rest after its turn ended at 14:30:54, with no command left running,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: chatsWith(
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
            ),
          ),
          threads: {
            ChatState.designPages.id: [ask],
          },
        );
      });

      testWidgets(
        'when its card names flutter build web, which it left running since 14:29:48, '
        'then the line draws flutter build web in the code font, as a poll\'s command (L377).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'flutter build web',
              commandSince: DateTime(2026, 11, 6, 14, 29, 48),
            ),
          );
          await deliver(tester);

          expect(familyOnLine(tester, 'flutter build web'), Fonts.code);
        },
      );
    },
  );
}
