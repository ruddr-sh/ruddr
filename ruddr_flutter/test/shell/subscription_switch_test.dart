import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart' show InfoLineRow;
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../widgets/agent_mark_test.dart' show drawingOf;
import 'formatted_bubble_test.dart' show styleOf;
import 'live_line_test.dart' show onLineSaying;

// The switch at a limit, in the window (S204; subscriptions.md, *The
// switch, at the limit*; design page 32, the switch): a chat whose
// subscription's usage limit stops its turn says which ran out and when it
// resets, in place of Claude's own words of it; while it switches, its
// working line and its row say where it goes on, in place of the pause and
// the resume its restart takes; and once it's back, its line says so, with
// what it runs on. The page's rows were drawn at 14:31 on Friday, 6
// November 2026.

/// Finds [text] in the open chat's thread, a line or a part of one.
Finder inThread(String text) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.text(text, findRichText: true),
);

/// Finds [text] on the line of what the agent does now.
Finder onLine(String text) => find.descendant(
  of: find.byType(LiveLine),
  matching: find.text(text, findRichText: true),
);

/// [line] on a chat's row in the list.
Finder rowLine(String line) => find.descendant(
  of: find.byType(ChatRow),
  matching: find.text(line, findRichText: true),
);

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Every chat at rest, Design pages' agent live in t3.
List<Chat> get chats => [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.designPages.id ? chat.copyWith(agentId: 't3') : chat,
];

/// Design pages' usage limit, which its subscription ran out of.
Interruption switchingToSecond() => Interruption(
  cause: InterruptionCause.usageLimit,
  since: at(14, 30),
  switchingTo: 'Second',
);

/// Writes [items] to Design pages' thread, and lets them in.
Future<void> writes(
  WidgetTester tester,
  FakeBackend backend,
  List<ThreadItem> items,
) async {
  backend.write(ChatState.designPages.id, items);
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  group(
    'Given Design pages, its Claude at rest, its thread holding its last reply,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: chats,
          threads: {
            ChatState.designPages.id: [
              AgentMessage(id: 'ready', at: at(14, 0), text: 'Ready.'),
            ],
          },
        );
      });

      testWidgets(
        "when its chat is open, Claude's own words of Main's usage limit come, and the server's line of it follows in their place, "
        "then its thread says Claude's usage limit ran out on Main, its week, resetting Mon 09:00, and Claude's words are gone.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await writes(tester, backend, [
            AgentMessage(
              id: 'limit',
              at: at(14, 30),
              text: "You've hit your limit",
            ),
          ]);

          await writes(tester, backend, [
            SubscriptionChange(
              id: 'limit',
              at: at(14, 30),
              ranOut: true,
              subscription: 'Main',
              window: UsageWindowKind.week,
              resetsAt: DateTime(2026, 11, 9, 9),
            ),
          ]);

          expect(
            [
              inThread("Claude's usage limit ran out on Main"),
              inThread('· its week · resets Mon 09:00'),
              inThread("You've hit your limit"),
            ].map((finder) => finder.evaluate().length),
            [1, 1, 0],
          );
        },
      );

      testWidgets(
        "when its chat is open and the server's line of Second's 5 hours comes, "
        "then the line leads with Claude's mark as the status bar draws it, in the muted ink of the run's lines (L368).",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          await writes(tester, backend, [
            SubscriptionChange(
              id: 'limit',
              at: at(14, 30),
              ranOut: true,
              subscription: 'Second',
              window: UsageWindowKind.fiveHours,
              resetsAt: at(16, 0),
            ),
          ]);

          final glyph = tester.widget<Glyph>(
            find.descendant(
              of: find.ancestor(
                of: inThread("Claude's usage limit ran out on Second"),
                matching: find.byType(InfoLineRow),
              ),
              matching: find.byType(Glyph),
            ),
          );
          expect(
            drawingOf(glyph.data),
            drawingOf(agentMarkOf(FakeAgents.claude)),
          );
          expect(
            glyph.color,
            Palette.of(tester.element(find.byType(ThreadView))).ink4,
          );
        },
      );

      testWidgets(
        'when its chat is open and a usage limit comes with no window known and no reset, '
        "then its thread says Claude's usage limit ran out on Second.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          await writes(tester, backend, [
            SubscriptionChange(
              id: 'limit',
              at: at(14, 30),
              ranOut: true,
              subscription: 'Second',
            ),
          ]);

          expect(
            inThread("Claude's usage limit ran out on Second"),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its chat is open and its process comes back on Second, on Opus at high effort, '
        'then its thread says Switched session to Second subscription · Opus, high, Second drawn as code.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          await writes(tester, backend, [
            SubscriptionChange(
              id: 'switch:1',
              at: at(14, 31),
              ranOut: false,
              subscription: 'Second',
              runsOn: const RunsOn('Opus', 'high'),
            ),
          ]);

          expect(
            [
              inThread(
                'Switched session to Second subscription',
              ).evaluate().length,
              inThread('· Opus, high').evaluate().length,
              styleOf(tester, 'Second').fontFamily,
              styleOf(tester, 'Switched session to ').fontFamily == Fonts.code,
            ],
            [1, 1, Fonts.code, false],
          );
        },
      );

      testWidgets(
        'when its turn stops on its usage limit, Ruddr switches it to Second, and its chat opens, '
        'then its working line says Switching session to Second subscription….',
        (tester) async {
          await pumpApp(tester, backend: backend);
          backend.endsShort(ChatState.designPages.id, switchingToSecond());
          await deliver(tester);

          await showChat(tester, ChatState.designPages.id);

          expect(
            onLine('Switching session to Second subscription…'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Ruddr switches it to Second, its restart ending its process as a pause does, and its chat opens, '
        'then its working line says Switching session to Second subscription…, never Pausing.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          backend.endsShort(ChatState.designPages.id, switchingToSecond());
          backend.chats = [
            for (final chat in backend.chats)
              chat.id == ChatState.designPages.id
                  ? chat.copyWith(pausing: true)
                  : chat,
          ];
          await deliver(tester);

          await showChat(tester, ChatState.designPages.id);

          expect(
            [
              onLine('Switching session to Second subscription…'),
              onLineSaying('Pausing'),
            ].map((finder) => finder.evaluate().length),
            [1, 0],
          );
        },
      );

      testWidgets(
        'when its turn stops on its usage limit and Ruddr switches it to Second, '
        'then its row says Switching session to Second subscription….',
        (tester) async {
          await pumpApp(tester, backend: backend);

          backend.endsShort(ChatState.designPages.id, switchingToSecond());
          await deliver(tester);

          expect(
            rowLine('Switching session to Second subscription…'),
            findsOneWidget,
          );
        },
      );
    },
  );
}
