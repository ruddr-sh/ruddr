import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/pages.dart' show goThrough;
import '../support/phone.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'live_line_test.dart' show chatsWith;
import 'live_step_test.dart' show ask, codexAtWork;

// A poll's command on the live line is set as its call's line sets its
// words, and so is a command left running once its turn ended: as code
// when its call's adapter marks it code (L377; chat.md, *Its next step*,
// 6: "a command as code"; design page 60's cases-live P, cases-restart C
// and cases-page F), else in Geist, as Claude's description of a Bash call
// (S426), wherever the line reads it from: the step the server decides,
// the poll its thread holds, or the row's command, the newest left
// running, for a poll whose call the server never read, as after a
// restart.

/// The command Design pages' agent left running, as its call names it.
const waited = 'sleep 10; echo waited';

/// The font family the live line draws [text] in, the whole of one of its
/// texts, the line within [within] when given.
String? familyOnLine(WidgetTester tester, String text, {Finder? within}) =>
    tester
        .widget<RichText>(
          find.descendant(
            of: within == null
                ? find.byType(LiveLine)
                : find.descendant(of: within, matching: find.byType(LiveLine)),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is RichText && widget.text.toPlainText() == text,
            ),
          ),
        )
        .text
        .style
        ?.fontFamily;

/// Design pages' chats, its agent at work since 15:45:54 on a turn run in A
/// context with no window, its row's [step] that thread's.
List<Chat> threadedAt(LiveStep step) => [
  Threaded.chat.copyWith(
    state: AgentState.working,
    since: Threaded.at(15, 45).add(const Duration(seconds: 54)),
    step: step,
  ),
  Threaded.syncV2,
];

/// Design pages' Codex agent's poll of the command its session 9292 runs,
/// running, which names [waitsOn], the command it waits on, when the
/// server knows its call, as its call marks it, code or not
/// ([waitsOnCode]).
ToolCall pollOf({String? waitsOn, bool waitsOnCode = false}) => ToolCall(
  id: 'call-poll',
  at: DateTime(2026, 11, 6, 14, 30, 59),
  name: 'exec',
  summary:
      'const r = await tools.write_stdin({session_id: 9292, yield_time_ms: 15000});',
  callId: 'call-poll',
  running: true,
  noStep: true,
  waitsOn: waitsOn,
  waitsOnCode: waitsOnCode,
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
        'when its row brings the step the server decides, its poll of sleep 10; echo waited, live, which its call marks as code, '
        'then the line draws sleep 10; echo waited in the code font, as its call\'s line does.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            codexAtWork(
              since: since,
              step: const StepWaits(waited, code: true),
            ),
          );
          await deliver(tester);

          expect(familyOnLine(tester, waited), Fonts.code);
        },
      );

      testWidgets(
        'when its thread brings a poll whose call the server never read, as after a restart, its row naming sleep 10; echo waited, the newest it left running, as code, '
        'then the line draws sleep 10; echo waited in the code font.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [pollOf()]);
          backend.chats = chatsWith(
            codexAtWork(since: since).copyWith(
              command: waited,
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
              commandCode: true,
            ),
          );
          await deliver(tester);

          expect(familyOnLine(tester, waited), Fonts.code);
        },
      );

      testWidgets(
        'when its thread\'s page brings its poll, which names sleep 10; echo waited, the command it waits on, as code, its call on no page read, '
        'then the line draws sleep 10; echo waited in the code font.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            pollOf(waitsOn: waited, waitsOnCode: true),
          ]);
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
        'when its card names flutter build web, which it left running since 14:29:48, as code, '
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
              commandCode: true,
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(familyOnLine(tester, 'flutter build web'), Fonts.code);
        },
      );

      testWidgets(
        'when its card names Start the follow loop that waits for a fold to land, Claude\'s description of the Bash call it left running since 14:29:48, as words, '
        'then the line draws the description in Geist, as its call\'s line does (S426).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'Start the follow loop that waits for a fold to land',
              commandSince: DateTime(2026, 11, 6, 14, 29, 48),
              commandCode: false,
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            familyOnLine(
              tester,
              'Start the follow loop that waits for a fold to land',
            ),
            Fonts.ui,
          );
        },
      );

      testWidgets(
        'when its card names flutter build web, which it left running since 14:29:48, from a server before S426, unmarked, '
        'then the line draws flutter build web in the code font, as before (chat.md, One machine decides it, 3).',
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
          await tester.pump(motionLimit);

          expect(familyOnLine(tester, 'flutter build web'), Fonts.code);
        },
      );

      testWidgets(
        'when its card names /tmp/run-build.sh, the Bash call with no description it left running since 14:29:48, as code, '
        'then the line draws /tmp/run-build.sh whole in the code font, as its run does, never as a file\'s name and folder (S426).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: '/tmp/run-build.sh',
              commandSince: DateTime(2026, 11, 6, 14, 29, 48),
              commandCode: true,
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(familyOnLine(tester, '/tmp/run-build.sh'), Fonts.code);
        },
      );

      testWidgets(
        'when its card names Read /tmp/notes.md, Claude\'s description of the Bash call it left running since 14:29:48, as words, '
        'then the line draws Read /tmp/notes.md whole in Geist, as its run does, never as a file\'s name and folder (S426).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'Read /tmp/notes.md',
              commandSince: DateTime(2026, 11, 6, 14, 29, 48),
              commandCode: false,
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(familyOnLine(tester, 'Read /tmp/notes.md'), Fonts.ui);
        },
      );
    },
  );

  group(
    'Given Design pages on the phone, its agent at rest after its turn ended at 14:30:54, with no command left running,',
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
        'when its card names flutter build web, which it left running since 14:29:48, as code, '
        'then the line draws flutter build web in the code font (S426).',
        (tester) async {
          setPhoneDrawingSize(tester);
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
              commandCode: true,
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(familyOnLine(tester, 'flutter build web'), Fonts.code);
        },
      );

      testWidgets(
        'when its card names Start the follow loop that waits for a fold to land, Claude\'s description of the Bash call it left running since 14:29:48, as words, '
        'then the line draws the description in Geist (S426).',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'Start the follow loop that waits for a fold to land',
              commandSince: DateTime(2026, 11, 6, 14, 29, 48),
              commandCode: false,
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            familyOnLine(
              tester,
              'Start the follow loop that waits for a fold to land',
            ),
            Fonts.ui,
          );
        },
      );
    },
  );

  group(
    "Given Design pages with its Threads open, its agent at work since 15:45:54, six seconds before the drawing, on a turn run in A context with no window, its row's step its poll of sleep 10; echo waited in that thread, which its call marks as code,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend();
        backend.chats = threadedAt(
          StepWaits(waited, code: true, thread: Threaded.context.id),
        );
      });

      testWidgets(
        "when the thread's card shows, "
        'then its line draws sleep 10; echo waited in the code font (S426).',
        (tester) async {
          await startThreaded(tester, backend);

          await goThrough(tester, PanelKind.threads);

          expect(
            familyOnLine(tester, waited, within: cardOf(Threaded.context)),
            Fonts.code,
          );
        },
      );
    },
  );

  group(
    "Given Design pages with its Threads open, its agent at work since 15:45:54, six seconds before the drawing, on a turn run in A context with no window, its row's step its poll of Wait for the build in that thread, which its call marks as words,",
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend();
        backend.chats = threadedAt(
          StepWaits(
            'Wait for the build',
            code: false,
            thread: Threaded.context.id,
          ),
        );
      });

      testWidgets("when the thread's card shows, "
          'then its line draws Wait for the build in Geist (S426).', (
        tester,
      ) async {
        await startThreaded(tester, backend);

        await goThrough(tester, PanelKind.threads);

        expect(
          familyOnLine(
            tester,
            'Wait for the build',
            within: cardOf(Threaded.context),
          ),
          Fonts.ui,
        );
      });
    },
  );
}
