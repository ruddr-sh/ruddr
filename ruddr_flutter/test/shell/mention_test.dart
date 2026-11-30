import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import 'formatted_bubble_test.dart' show styleOf;
import 'warm_chat_test.dart' show previewOf, rowOf, threadOf;

// Every message draws its mentions as chips (mentions.md; A85): one
// written out as your words went, `@name (chat N)`, and an @ naming an
// agent the app lists bare, this chat's team's first, else the rail's; a
// click on one opens its chat. Anything else stays as written.

/// Your message at 14:30, its words [text].
YourMessage yours(String text) =>
    YourMessage(id: 'yours', at: DateTime(2026, 11, 6, 14, 30), text: text);

/// The agent's reply at 14:31, its words [text].
AgentMessage reply(String text) => AgentMessage(
  id: 'reply',
  at: DateTime(2026, 11, 6, 14, 31),
  messageId: 'reply',
  text: text,
);

/// The chats the mention chips in the open chat's thread name, in order.
List<ChatId> chipsInThread(WidgetTester tester) => [
  for (final chip in tester.widgetList<MentionChip>(
    find.descendant(
      of: find.byType(ThreadView),
      matching: find.byType(MentionChip),
    ),
  ))
    chip.mention.chat,
];

/// Starts the app on the team state, its chat [chat]'s thread [thread], and
/// opens it.
Future<void> showThread(
  WidgetTester tester,
  ChatId chat,
  List<ThreadItem> thread, {
  List<Chat>? chats,
}) async {
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: chats ?? TeamState.atRest,
      threads: {chat: thread},
    ),
  );
  await showChat(tester, chat);
}

void main() {
  testWidgets(
    "Given Search's thread ending with your message naming its reviewer as it went, @reviewer (chat 23), "
    'when Search opens, '
    "then the reviewer's chip stands in its place, and (chat 23) shows nowhere.",
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Ask @reviewer (chat 23) for a second pass on B.'),
      ]);

      expect(
        (
          chip: chipNamed('reviewer').evaluate().length,
          written: find.textContaining('(chat 23)').evaluate().length,
        ),
        (chip: 1, written: 0),
      );
    },
  );

  testWidgets(
    "Given Search's thread ending with its coordinator's reply naming its reviewer bare, "
    'when Search opens, '
    "then @reviewer is the reviewer's chip.",
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Who looks at B next?'),
        reply('I asked @reviewer for a second pass on B.'),
      ]);

      expect(chipsInThread(tester), [TeamState.reviewer.id]);
    },
  );

  testWidgets(
    "Given Search's thread ending with your message naming Retry fix's tester and a coordinator, "
    'when Search opens, '
    "then @tester is Retry fix's tester's chip, another team's member, and @coordinator stays as written, as Search has none.",
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Ask @tester and @coordinator for their logs.'),
      ]);

      expect(
        (
          chips: chipsInThread(tester).join(', '),
          written: find.textContaining('@coordinator').evaluate().length,
        ),
        (chips: '${TeamState.tester.id}', written: 1),
      );
    },
  );

  testWidgets(
    "Given the reviewer's chat ending with your message naming its coordinator, its sibling implementer and itself, "
    "when the reviewer's chat opens, "
    'then @coordinator and @implementer are chips of Search and its implementer, and @reviewer, its own name, is not.',
    (tester) async {
      await showThread(tester, TeamState.reviewer.id, [
        yours('Tell @coordinator and @implementer what @reviewer found.'),
      ]);

      expect(chipsInThread(tester), [
        TeamState.search.id,
        TeamState.implementer.id,
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending with its coordinator naming its implementer bare, a name Retry fix's implementer has too, "
    'when Search opens, '
    "then the chip is Search's own implementer's.",
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Who builds it?'),
        reply('@implementer builds the empty state.'),
      ]);

      expect(chipsInThread(tester), [TeamState.implementer.id]);
    },
  );

  testWidgets(
    "Given Search's thread ending with its coordinator naming Retry fix bare, a chat the rail lists, "
    'when Search opens, '
    "then @Retry fix is Retry fix's chip.",
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Who else has a fix?'),
        reply('@Retry fix has one waiting for your OK.'),
      ]);

      expect(chipsInThread(tester), [ChatState.retryFix.id]);
    },
  );

  testWidgets(
    "Given Triage's thread ending with its reply naming implementer bare, a name Search's, Retry fix's and Contagens's teams each have, "
    'when Triage opens, '
    'then it stays as written, no chip.',
    (tester) async {
      await showThread(tester, ChatState.triage.id, [
        yours('Who builds it?'),
        reply('@implementer builds the empty state.'),
      ]);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find.textContaining('@implementer builds').evaluate().length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Search's thread ending with your message naming a chat not titled yet as it went, @New chat (chat 11), "
    'when Search opens, '
    "then that chat's chip stands in its place.",
    (tester) async {
      await showThread(
        tester,
        TeamState.search.id,
        [yours('Ask @New chat (chat 11) what it reads.')],
        chats: [...TeamState.atRest, MentionsPage.untitled],
      );

      expect(chipsInThread(tester), [MentionsPage.untitled.id]);
    },
  );

  testWidgets(
    "Given Search's thread ending with your message naming a chat the app doesn't list, @someone (chat 99), "
    'when Search opens, '
    'then it stays as written.',
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Ask @someone (chat 99) too.'),
      ]);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find.textContaining('@someone (chat 99)').evaluate().length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Search's thread ending with your message naming its reviewer by a chat the app doesn't list, @reviewer (chat 999), "
    'when Search opens, '
    "then it stays as written, and @reviewer in it is no chip of Search's reviewer.",
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Ask @reviewer (chat 999) next.'),
      ]);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find
              .textContaining('@reviewer (chat 999)')
              .evaluate()
              .length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with your message naming Larch' Search as it went, @Search (chat 2), and Retry fix renamed Search, "
    "when Larch' Search is renamed Search results, "
    'then the mention stays as written, and no chip opens the other Search.',
    (tester) async {
      final other = ChatState.retryFix.copyWith(name: 'Search');
      final backend = FakeBackend(
        chats: [ChatState.designPages, ChatState.search, other],
        threads: {
          ChatState.designPages.id: [yours('Ask @Search (chat 2) next.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = [
        ChatState.designPages,
        ChatState.search.copyWith(name: 'Search results'),
        other,
      ];
      await deliver(tester);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find.textContaining('@Search (chat 2)').evaluate().length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with your message naming Larch' Search results as it went, @Search results (chat 2), and Retry fix renamed Search, "
    'when Search results is renamed Results list, '
    'then the mention stays as written, and no chip opens the other Search.',
    (tester) async {
      final other = ChatState.retryFix.copyWith(name: 'Search');
      final backend = FakeBackend(
        chats: [
          ChatState.designPages,
          ChatState.search.copyWith(name: 'Search results'),
          other,
        ],
        threads: {
          ChatState.designPages.id: [
            yours('Ask @Search results (chat 2) next.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = [
        ChatState.designPages,
        ChatState.search.copyWith(name: 'Results list'),
        other,
      ];
      await deliver(tester);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find
              .textContaining('@Search results (chat 2)')
              .evaluate()
              .length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Larch' Search renamed Search results, Retry fix renamed Search, and Design pages' thread ending with your message naming a chat the app doesn't list, @Search results (chat 999), "
    'when Design pages opens, '
    'then the mention stays as written, and neither name in it is a chip.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ChatState.designPages,
            ChatState.search.copyWith(name: 'Search results'),
            ChatState.retryFix.copyWith(name: 'Search'),
          ],
          threads: {
            ChatState.designPages.id: [
              yours('Ask @Search results (chat 999) next.'),
            ],
          },
        ),
      );

      await showChat(tester, ChatState.designPages.id);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find
              .textContaining('@Search results (chat 999)')
              .evaluate()
              .length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Search open, and Design pages' thread ending with its coordinator's reply naming its app-reviewer bare, "
    "when Ctrl is held and the pointer rests on Design pages' row, "
    "then its preview draws @app-reviewer as Design pages' app-reviewer's chip.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: MentionsPage.chats,
          threads: {
            MentionsPage.designPages.id: [
              yours('Who looks next?'),
              reply('@app-reviewer looks at A77 next.'),
            ],
          },
        ),
      );
      await showChat(tester, ChatState.search.id);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(rowOf(ChatState.search.id)),
      );
      addTearDown(mouse.removePointer);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await previewOf(tester, mouse, MentionsPage.designPages.id);

      expect(
        [
          for (final chip in tester.widgetList<MentionChip>(
            find.descendant(
              of: threadOf(MentionsPage.designPages.id),
              matching: find.byType(MentionChip),
            ),
          ))
            chip.mention.chat,
        ],
        [MentionsPage.appReviewer.id],
      );
    },
  );

  testWidgets(
    "Given Search's thread ending with your message naming its reviewer in a code span, "
    'when Search opens, '
    'then @reviewer is drawn as code, as you wrote it, and no chip.',
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Run it as `@reviewer`, its hc name.'),
      ]);

      expect(
        (
          code: styleOf(tester, '@reviewer').fontFamily,
          chips: chipsInThread(tester).length,
        ),
        (code: Fonts.code, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Search's thread ending with its coordinator's reply naming its reviewer bare, "
    'when the chip is clicked, '
    "then the reviewer's chat opens.",
    (tester) async {
      await showThread(tester, TeamState.search.id, [
        yours('Who looks at B next?'),
        reply('I asked @reviewer for a second pass on B.'),
      ]);

      await tester.tap(chipNamed('reviewer'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(inChatArea(TeamState.reviewer.name), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search open on your message naming a reviewer while its team is its prototyper and its implementer, "
    'when its reviewer joins its team, '
    "then @reviewer is the reviewer's chip.",
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in TeamState.atRest)
            if (chat.id == TeamState.search.id)
              TeamState.teamOf(ChatState.search, [
                TeamState.prototyper,
                TeamState.implementer,
              ])
            else if (chat.id != TeamState.reviewer.id)
              chat,
        ],
        threads: {
          TeamState.search.id: [yours('Start a @reviewer for B.')],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, TeamState.search.id);

      backend.chats = [
        for (final chat in TeamState.atRest)
          if (chat.id == TeamState.search.id)
            TeamState.teamOf(ChatState.search, [
              TeamState.prototyper,
              TeamState.implementer,
              TeamState.reviewer,
            ])
          else
            chat,
      ];
      await deliver(tester);

      expect(chipsInThread(tester), [TeamState.reviewer.id]);
    },
  );

  testWidgets(
    "Given Design pages' latest message naming app-reviewer as it went, Ask @app-reviewer (chat 92) now., "
    'when the rail lists Design pages, '
    'then its row reads Ask @app-reviewer now., the name alone and plain.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in MentionsPage.chats)
              chat.id == MentionsPage.designPages.id
                  ? chat.copyWith(latest: 'Ask @app-reviewer (chat 92) now.')
                  : chat,
          ],
        ),
      );

      await deliver(tester);

      expect(
        find.descendant(
          of: find.byType(ChatRow),
          matching: find.text('Ask @app-reviewer now.'),
        ),
        findsOneWidget,
      );
    },
  );

  test(
    "Given a call on Design pages' decision, its question naming app-reviewer as it went, "
    "when it is written as Windows' notification, "
    'then its text reads @app-reviewer alone.',
    () {
      final xml = toastXml(mentionCall);

      expect(xml, contains('<text>Should @app-reviewer look again?</text>'));
    },
  );

  test(
    "Given a call on Design pages' decision, its question naming app-reviewer as it went, "
    "when the phone's notification reads it, "
    'then its body reads @app-reviewer alone.',
    () {
      final words = pushedWords(mentionCall.item, mentionCall);

      expect(words.body, 'Should @app-reviewer look again?');
    },
  );
}

/// A call on a decision of Design pages', its question naming app-reviewer
/// as an agent's words name it when they come from yours.
final mentionCall = Call(
  id: 49,
  item: CallItem(
    CallType.decision,
    MentionsPage.designPages.id,
    decision: DecisionsPage.observacoesQuestion.id,
  ),
  at: CallsPage.at,
  showAs: CallShow.toast,
  chatName: MentionsPage.designPages.name,
  avatarSeed: MentionsPage.designPages.seed!,
  project: MentionsPage.designPages.project,
  decisionKind: DecisionKind.one,
  title: 'Should @app-reviewer (chat 92) look again?',
);
