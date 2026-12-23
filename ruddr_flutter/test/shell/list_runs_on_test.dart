import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/warm_chat.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/line_box.dart';

import '../support/agents.dart' show grok;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart'
    show archivedFoot, archivedRowOf, showAgentsPage;
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf, lookThrough;
import '../support/keys.dart' show shownTip, tipSays;
import '../support/models_page_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import 'agent_card_test.dart' show chooseAgent;
import 'new_chat_draft_test.dart' show leaveNewChatWith;
import 'warm_chat_test.dart' show pumpUntil, threadOf;

// The list names what each chat runs on: a hover on an avatar, its tip,
// and Ctrl held, every chat's agent, model and effort (picker.md, *The
// list names it on a hover, and with Ctrl*; small-r2/p3, 3 and 4; design
// page 97 v4, Model and effort; A395).

/// The avatar of the chat named [name] in its row of the list, not its
/// working members' faces.
Finder avatarOf(String name) => find.descendant(
  of: chatRowOf(name),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatAvatar && widget.chat.name == name,
  ),
);

/// What the line under the name of the chat named [name] reads in its row,
/// each of its words as one, two crossing each other as ` / `.
String lineOf(WidgetTester tester, String name) =>
    lineOfRow(tester, chatRowOf(name));

/// What the line under its chat's name reads in [row], as [lineOf].
String lineOfRow(WidgetTester tester, Finder row) {
  final line = find.descendant(of: row, matching: find.byType(LineBox)).at(1);
  return [
    for (final words in tester.widgetList<RichText>(
      find.descendant(of: line, matching: find.byType(RichText)),
    ))
      words.text.toPlainText(),
  ].join(' / ');
}

/// What each row's line reads, by its chat's name.
Map<String, String> linesOf(WidgetTester tester) => {
  for (final row in tester.widgetList<ChatRow>(find.byType(ChatRow)))
    row.chat.name: lineOf(tester, row.chat.name),
};

/// The agent's mark each row's avatar shows at its foot, by its chat's
/// name; null for none.
Map<String, GlyphData?> marksOf(WidgetTester tester) => {
  for (final row in tester.widgetList<ChatRow>(find.byType(ChatRow)))
    row.chat.name: tester
        .widgetList<AgentFoot>(
          find.descendant(
            of: avatarOf(row.chat.name),
            matching: find.byType(AgentFoot),
          ),
        )
        .singleOrNull
        ?.mark,
};

/// The agent's mark on [row]'s avatar, or null while it shows none.
GlyphData? markOfRow(WidgetTester tester, Finder row) => tester
    .widgetList<AgentFoot>(
      find.descendant(
        of: find.descendant(of: row, matching: find.byType(ChatAvatar)),
        matching: find.byType(AgentFoot),
      ),
    )
    .singleOrNull
    ?.mark;

/// Where each row stands in the window, by its chat's name.
Map<String, Rect> rowsAt(WidgetTester tester) => {
  for (final row in tester.widgetList<ChatRow>(find.byType(ChatRow)))
    row.chat.name: tester.getRect(chatRowOf(row.chat.name)),
};

/// Starts the app on [backend] in a desktop window, opens [open] and lets
/// the list come to rest.
Future<void> startOn(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId open,
}) async {
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  openChat(tester, open);
  await settle(tester);
}

/// Each agent's own mark, as its descriptor gives it.
final claudeMark = agentMarkOf(FakeAgents.claude);
final codexMark = agentMarkOf(FakeAgents.codex);
final grokMark = agentMarkOf(grok);
final antigravityMark = agentMarkOf(FakeAgents.antigravity);

void main() {
  group(
    "Given Design pages, kestrel's coordinator on Claude running Opus · max, open among the list's rows, on the desktop,",
    () {
      testWidgets(
        'when the pointer rests on its avatar in the list, '
        'then its tip says coordinator · Claude · Opus · max (small-r2/p3 3).',
        (tester) async {
          await startOn(
            tester,
            PickerPage.backend(PickerPage.designPages),
            open: PickerPage.designPages.id,
          );

          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(avatarOf('Design pages')));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            tipSays(
              avatarOf('Design pages'),
              'coordinator · Claude · Opus · max',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Ctrl is held and Opus · high, picked for it, lands, '
          'then its line names Opus · high (small-r2/p3 4).', (tester) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await startOn(tester, backend, open: PickerPage.designPages.id);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);
        await backend.pick(
          PickerPage.designPages.id,
          const RunsOn('Opus', 'high'),
        );
        await settle(tester);

        expect(lineOf(tester, 'Design pages'), 'Opus · high');
      });
    },
  );

  testWidgets(
    "Given Design pages at rest on Claude with no model its server names, among the list's rows, on the desktop, "
    'when Ctrl is held, '
    'then its line names its agent alone, Claude (small-r2/p3 4; A395).',
    (tester) async {
      await startOn(
        tester,
        PickerPage.backend(PickerPage.on(AgentKind.claude, null)),
        open: PickerPage.designPages.id,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(lineOf(tester, 'Design pages'), 'Claude');
    },
  );

  group(
    "Given the shell page's chats at rest, Search open, on page 97's models, "
    'but Triage on Grok 4.7 · high and Cadernos on Antigravity running Gemini 3.5 Pro · high, on the desktop,',
    () {
      testWidgets(
        'when Ctrl is held, '
        "then each row's avatar shows its own agent's mark (small-r2/p3 4).",
        (tester) async {
          await startOn(
            tester,
            ModelsPage.onEveryAgentBackend(),
            open: ChatState.search.id,
          );

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await settle(tester);

          expect(marksOf(tester), {
            'Retry fix': claudeMark,
            'Search': claudeMark,
            'Design pages': claudeMark,
            'Observações': codexMark,
            'Contagens': codexMark,
            'Triage': grokMark,
            'Cadernos': antigravityMark,
            'Home': claudeMark,
          });
        },
      );

      testWidgets('when Ctrl is held, '
          "then each row's line names its model and effort (small-r2/p3 4).", (
        tester,
      ) async {
        await startOn(
          tester,
          ModelsPage.onEveryAgentBackend(),
          open: ChatState.search.id,
        );

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(linesOf(tester), {
          'Retry fix': 'Sonnet 5.5 · high',
          'Search': 'Opus 5.5 · xhigh',
          'Design pages': 'Opus 5.5 · xhigh',
          'Observações': 'GPT-6.3 Astra · high',
          'Contagens': 'GPT-6.3 Astra · high',
          'Triage': 'Grok 4.7 · high',
          'Cadernos': 'Gemini 3.5 Pro · high',
          'Home': 'Opus 5.5 · xhigh',
        });
      });

      testWidgets('when Ctrl is held, '
          'then every row stands where it stood before (small-r2/p3 4).', (
        tester,
      ) async {
        await startOn(
          tester,
          ModelsPage.onEveryAgentBackend(),
          open: ChatState.search.id,
        );
        final before = rowsAt(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(rowsAt(tester), before);
      });

      testWidgets('when Ctrl is held and let go, '
          "then each row's line reads its preview again (small-r2/p3 4).", (
        tester,
      ) async {
        await startOn(
          tester,
          ModelsPage.onEveryAgentBackend(),
          open: ChatState.search.id,
        );

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(linesOf(tester), {
          'Retry fix': 'Allow? · git push origin fix/sync-retry',
          'Search':
              'Two layouts are ready, captured at both widths in light and dark.',
          'Design pages': 'Drawing the Projects view.',
          'Observações': 'Waiting for your answer.',
          'Contagens': 'Ready for you to look at.',
          'Triage': 'Batch 3 of 4: 12 issues carded.',
          'Cadernos': 'Its change is in.',
          'Home': 'Three header spacings captured.',
        });
      });

      testWidgets('when Ctrl is held and let go, '
          'then no avatar shows a mark of its agent (small-r2/p3 4).', (
        tester,
      ) async {
        await startOn(
          tester,
          ModelsPage.onEveryAgentBackend(),
          open: ChatState.search.id,
        );

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(find.byType(AgentFoot), findsNothing);
      });

      testWidgets('when Ctrl is held and let go, '
          'then every row stands where it stood before (small-r2/p3 4).', (
        tester,
      ) async {
        await startOn(
          tester,
          ModelsPage.onEveryAgentBackend(),
          open: ChatState.search.id,
        );
        final before = rowsAt(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(rowsAt(tester), before);
      });

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row, "
        "then Design pages shows in Search's place, as Ctrl's hover did before (small-r2/p3 4).",
        (tester) async {
          await startOn(
            tester,
            ModelsPage.onEveryAgentBackend(),
            open: ChatState.search.id,
          );
          final mouse = await mouseIn(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await mouse.moveTo(tester.getCenter(chatRowOf('Design pages')));
          await tester.pump(warmRest);
          await pumpUntil(tester, find.text('Preview'));
          await settle(tester);

          expect(
            (
              designPages: opacityOf(
                tester,
                threadOf(ChatState.designPages.id),
              ),
              search: opacityOf(tester, threadOf(ChatState.search.id)),
            ),
            (designPages: 1.0, search: 0.0),
          );
        },
      );

      testWidgets(
        'when Ctrl is pressed, '
        "then Triage's mark fades in, and is whole once it ends (small-r2/p3 4).",
        (tester) async {
          await startOn(
            tester,
            ModelsPage.onEveryAgentBackend(),
            open: ChatState.search.id,
          );
          final mark = find.descendant(
            of: avatarOf('Triage'),
            matching: find.byType(AgentFoot),
          );

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          final started = moving(tester);
          await tester.pump(midMotion);
          final halfway = opacityOf(tester, mark);
          final took = await settle(tester);
          final end = opacityOf(tester, mark);

          expect(
            (
              started: started,
              halfway: halfway > 0 && halfway < 1,
              end: end,
              within: took <= motionLimit,
            ),
            (started: true, halfway: true, end: 1.0, within: true),
          );
        },
      );

      testWidgets(
        'when Ctrl is pressed, '
        "then Triage's preview fades out as its model and effort fade in (small-r2/p3 4).",
        (tester) async {
          await startOn(
            tester,
            ModelsPage.onEveryAgentBackend(),
            open: ChatState.search.id,
          );
          Finder inTriage(String words) => find.descendant(
            of: chatRowOf('Triage'),
            matching: find.text(words),
          );

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          await tester.pump(midMotion);
          final preview = opacityOf(
            tester,
            inTriage('Batch 3 of 4: 12 issues carded.'),
          );
          final model = opacityOf(tester, inTriage('Grok 4.7 · high'));

          expect(
            (
              preview: preview > 0 && preview < 1,
              model: model > 0 && model < 1,
            ),
            (preview: true, model: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the shell page's chats at rest, Search open, on page 97's models, on the desktop, under reduced motion, "
    'when Ctrl is pressed, '
    "then Triage's mark is whole in the next frame, nothing moving (small-r2/p3 4).",
    (tester) async {
      setReducedMotion(tester);
      await startOn(
        tester,
        ModelsPage.backend(ModelsPage.chats),
        open: ChatState.search.id,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(
        (
          mark: opacityOf(
            tester,
            find.descendant(
              of: avatarOf('Triage'),
              matching: find.byType(AgentFoot),
            ),
          ),
          moving: moving(tester),
        ),
        (mark: 1.0, moving: false),
      );
    },
  );

  group(
    "Given a new chat open with Codex chosen in its card before its first message, Search's left behind, on the desktop,",
    () {
      testWidgets('when the pointer rests on its avatar in the list, '
          'then no tip shows, as it has no agent yet (A395).', (tester) async {
        await startOn(
          tester,
          ModelsPage.backend(ModelsPage.chats),
          open: ChatState.search.id,
        );
        await tapPlus(tester);
        await settle(tester);
        await chooseAgent(tester, 'Codex');
        await settle(tester);

        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(avatarOf('New chat')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(shownTip, findsNothing);
      });

      testWidgets('when Ctrl is held, '
          'then its row keeps its line, Not started, its avatar bare (A395).', (
        tester,
      ) async {
        await startOn(
          tester,
          ModelsPage.backend(ModelsPage.chats),
          open: ChatState.search.id,
        );
        await tapPlus(tester);
        await settle(tester);
        await chooseAgent(tester, 'Codex');
        await settle(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(
          (line: lineOf(tester, 'New chat'), mark: marksOf(tester)['New chat']),
          (line: 'Not started', mark: null),
        );
      });
    },
  );

  group(
    'Given a new chat left with "The empty state." in its box for Search, among page 97\'s chats, on the desktop,',
    () {
      testWidgets('when the pointer rests on its avatar in the list, '
          'then no tip shows, as it has no agent yet (A395).', (tester) async {
        await startOn(
          tester,
          ModelsPage.backend(ModelsPage.chats),
          open: ChatState.search.id,
        );
        await leaveNewChatWith(tester, 'The empty state.');
        await settle(tester);

        final mouse = await mouseIn(tester);
        await mouse.moveTo(tester.getCenter(avatarOf('New chat')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(shownTip, findsNothing);
      });

      testWidgets('when Ctrl is held, '
          'then its row keeps its Draft: line, its avatar bare (A395).', (
        tester,
      ) async {
        await startOn(
          tester,
          ModelsPage.backend(ModelsPage.chats),
          open: ChatState.search.id,
        );
        await leaveNewChatWith(tester, 'The empty state.');
        await settle(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(
          (line: lineOf(tester, 'New chat'), mark: marksOf(tester)['New chat']),
          (line: 'Draft: The empty state.', mark: null),
        );
      });
    },
  );

  testWidgets(
    "Given the shell page's chats at rest on page 97's models seen through Focus, Search open, on the desktop, "
    'when Ctrl is held, '
    "then Retry fix's row, waiting on your Allow?, shows Claude's mark and names Sonnet 5.5 · high (small-r2/p3 4; A395).",
    (tester) async {
      await startOn(
        tester,
        ModelsPage.backend(ModelsPage.chats),
        open: ChatState.search.id,
      );
      await lookThrough(tester, 'Focus');
      await settle(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(
        (line: lineOf(tester, 'Retry fix'), mark: marksOf(tester)['Retry fix']),
        (line: 'Sonnet 5.5 · high', mark: claudeMark),
      );
    },
  );

  testWidgets(
    "Given the shell page's chats at rest on page 97's models seen through Focus, Search open, on the desktop, "
    "when the pointer rests on Retry fix's avatar, "
    'then its tip says Claude · Sonnet 5.5 · high (small-r2/p3 3; A395).',
    (tester) async {
      await startOn(
        tester,
        ModelsPage.backend(ModelsPage.chats),
        open: ChatState.search.id,
      );
      await lookThrough(tester, 'Focus');
      await settle(tester);

      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(avatarOf('Retry fix')));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        tipSays(avatarOf('Retry fix'), 'Claude · Sonnet 5.5 · high'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given design page 17's chats, Retry backoff archived on Claude with no model its server names, its row open under the archived foot, on the desktop, "
    "when the pointer rests on Retry backoff's avatar, "
    'then its tip says its agent alone, Claude (small-r2/p3 3; A395).',
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await tester.tap(archivedFoot);
      await settle(tester);
      final avatar = find.descendant(
        of: archivedRowOf('Retry backoff'),
        matching: find.byType(ChatAvatar),
      );

      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(avatar));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tipSays(avatar, 'Claude'), findsOneWidget);
    },
  );

  testWidgets(
    "Given design page 17's chats, Retry backoff archived on Claude with no model its server names, its row open under the archived foot, on the desktop, "
    'when Ctrl is held, '
    "then Retry backoff's archived row shows Claude's mark and names its agent alone, Claude (small-r2/p3 4; A395).",
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await tester.tap(archivedFoot);
      await settle(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(
        (
          line: lineOfRow(tester, archivedRowOf('Retry backoff')),
          mark: markOfRow(tester, archivedRowOf('Retry backoff')),
        ),
        (line: 'Claude', mark: claudeMark),
      );
    },
  );

  testWidgets(
    "Given the shell page's chats at rest on page 97's models, on Windows, its window narrowed to the phone's layout, "
    'when Ctrl is held, '
    "then Search's row shows Claude's mark and names Opus 5.5 · xhigh, as Windows has Ctrl in any layout (small-r2/p3 4; navigation.md rule 5).",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ModelsPage.backend(ModelsPage.chats),
        frame: FakeFrame(),
        asItsPlatform: true,
      );
      await settle(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(
        (line: lineOf(tester, 'Search'), mark: marksOf(tester)['Search']),
        (line: 'Opus 5.5 · xhigh', mark: claudeMark),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given the shell page's chats at rest on page 97's models, on Android, its screen as big as a desktop's, "
    'when Ctrl is held on its keyboard, '
    "then Search's row reads its preview, its avatar bare, as the phone names none (small-r2/p3 4; A395).",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ModelsPage.backend(ModelsPage.chats),
        asItsPlatform: true,
      );
      await settle(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(
        (line: lineOf(tester, 'Search'), mark: marksOf(tester)['Search']),
        (
          line:
              'Two layouts are ready, captured at both widths in light and dark.',
          mark: null,
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    "Given the shell page's chats at rest on page 97's models, on the phone, "
    'when Ctrl is held, '
    "then Search's row reads its preview, its avatar bare, as the phone has no Ctrl (small-r2/p3 4; A395).",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ModelsPage.backend(ModelsPage.chats),
        onPhone: true,
      );
      await settle(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(
        (line: lineOf(tester, 'Search'), mark: marksOf(tester)['Search']),
        (
          line:
              'Two layouts are ready, captured at both widths in light and dark.',
          mark: null,
        ),
      );
    },
  );
}
