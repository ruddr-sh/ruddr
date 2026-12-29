import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/title_bar.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart';
import '../support/member_name_fixtures.dart';
import '../support/mentions.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'title_bar_test.dart' show narrowWindow;
import 'window_keys_test.dart' show clickComposer;

// A member reads by its name in its team everywhere, never by the first
// prompt that started it or its transcript's title, which the server keeps
// as its chat's name; a chat in no team reads by its name (L232). The
// owner, 2026-11-26: "Why have your references to the team shown as their
// initial message instead their names?", and on a member's chat: "Seems a
// bad reference that also appears when I open their chats". A member's
// name is its team's, so its menu has no Rename, and F2 renames nothing.

/// Starts the app on [chats], Design pages' thread [thread], and opens
/// [chat].
Future<void> openIn(
  WidgetTester tester,
  List<Chat> chats,
  ChatId chat, {
  List<ThreadItem> thread = const [],
}) async {
  await pumpApp(tester, backend: MemberNames.backend(chats, thread: thread));
  await showChat(tester, chat);
}

/// The words of the title bar's title.
String titleBarOf(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(of: find.byType(TitleBar), matching: find.byType(Text)),
    )
    .map((text) => text.data)
    .whereType<String>()
    .where((text) => text.contains(' · '))
    .single;

void main() {
  readsSemantics();

  group(
    "Given Design pages, chat 3, whose team's server-reviewer, chat 9, the server names by the first prompt that started it,",
    () {
      late List<Chat> chats;

      setUp(() {
        chats = [
          MemberNames.chatOf(
            MemberNames.row(
              id: 3,
              name: 'Design pages',
              seed: 'aa53',
              members: [wire.TeamMember(chatId: 9, name: 'server-reviewer')],
            ),
          ),
          MemberNames.chatOf(
            MemberNames.row(
              id: 9,
              name: 'You are the `server-reviewer`. Read your brief.',
              seed: 'a9sr',
              memberName: 'server-reviewer',
              coordinator: 3,
            ),
          ),
        ];
      });

      testWidgets(
        "when Design pages' agent writes Ask chat 9 for a second look., "
        'then chat 9 is a chip reading server-reviewer (L232).',
        (tester) async {
          await openIn(
            tester,
            chats,
            const ChatId(3),
            thread: [MemberNames.says('Ask chat 9 for a second look.')],
          );

          expect(chipNamed('server-reviewer'), findsOneWidget);
        },
      );

      testWidgets(
        'when chat 9 opens, '
        'then its head reads server-reviewer, and its first prompt names nothing (L232).',
        (tester) async {
          await openIn(tester, chats, const ChatId(9));

          expect(
            (
              named: find.text('server-reviewer').evaluate().length,
              prompt: find.textContaining('Read your brief').evaluate().length,
            ),
            (named: 1, prompt: 0),
          );
        },
      );

      testWidgets('when chat 9 opens, '
          'then its box reads Message server-reviewer… (L232).', (
        tester,
      ) async {
        await openIn(tester, chats, const ChatId(9));

        expect(find.text('Message server-reviewer…'), findsOneWidget);
      });

      testWidgets(
        "when chat 9 opens in a window narrow enough for the phone's layout, "
        'then the title bar reads server-reviewer · kestrel (L232).',
        (tester) async {
          setWindowSize(tester, narrowWindow);
          await pumpApp(
            tester,
            backend: MemberNames.backend(chats),
            frame: FakeFrame(),
          );
          await showChat(tester, const ChatId(9));

          expect(titleBarOf(tester), 'server-reviewer · kestrel');
        },
      );

      testWidgets("when chat 9's menu opens, "
          'then it holds no Rename, its name being its team\'s (L232).', (
        tester,
      ) async {
        await openIn(tester, chats, const ChatId(9));

        await tester.tap(headerMenu);
        await settle(tester);

        expect(
          menuOf(tester),
          "New: New thread · New page · New terminal, —, Find in this chat, Start fresh, Agent's terminal, —, Archive, Delete…",
        );
      });

      testWidgets("when F2 is pressed in chat 9's box, "
          'then nothing asks to rename it (L232).', (tester) async {
        await openIn(tester, chats, const ChatId(9));

        await clickComposer(tester);
        await pressKey(tester, LogicalKeyboardKey.f2);
        await tester.pump();
        await tester.pump();

        expect(containerOf(tester).read(renameAskProvider), isNull);
      });
    },
  );

  group(
    "Given Design pages, chat 3, whose team's server-implementer-2, chat 30, the server names by its transcript's title,",
    () {
      late List<Chat> chats;

      setUp(() {
        chats = [
          MemberNames.chatOf(
            MemberNames.row(
              id: 3,
              name: 'Design pages',
              seed: 'aa53',
              members: [
                wire.TeamMember(chatId: 30, name: 'server-implementer-2'),
              ],
            ),
          ),
          MemberNames.chatOf(
            MemberNames.row(
              id: 30,
              name: 'Platform steps on macOS',
              seed: 'a3s0',
              memberName: 'server-implementer-2',
              coordinator: 3,
            ),
          ),
        ];
      });

      testWidgets(
        "when Design pages' agent writes Ask chat 30 for the macOS steps., "
        'then chat 30 is a chip reading server-implementer-2 (L232).',
        (tester) async {
          await openIn(
            tester,
            chats,
            const ChatId(3),
            thread: [MemberNames.says('Ask chat 30 for the macOS steps.')],
          );

          expect(chipNamed('server-implementer-2'), findsOneWidget);
        },
      );

      testWidgets(
        'when chat 30 opens, '
        "then its head reads server-implementer-2, and its transcript's title names nothing (L232).",
        (tester) async {
          await openIn(tester, chats, const ChatId(30));

          expect(
            (
              named: find.text('server-implementer-2').evaluate().length,
              title: find
                  .textContaining('Platform steps on macOS')
                  .evaluate()
                  .length,
            ),
            (named: 1, title: 0),
          );
        },
      );

      testWidgets('when chat 30 opens, '
          'then its box reads Message server-implementer-2… (L232).', (
        tester,
      ) async {
        await openIn(tester, chats, const ChatId(30));

        expect(find.text('Message server-implementer-2…'), findsOneWidget);
      });

      testWidgets(
        "when chat 30 opens in a window narrow enough for the phone's layout, "
        'then the title bar reads server-implementer-2 · kestrel (L232).',
        (tester) async {
          setWindowSize(tester, narrowWindow);
          await pumpApp(
            tester,
            backend: MemberNames.backend(chats),
            frame: FakeFrame(),
          );
          await showChat(tester, const ChatId(30));

          expect(titleBarOf(tester), 'server-implementer-2 · kestrel');
        },
      );
    },
  );

  group('Given Payments, chat 26, in no team, the server names Payments,', () {
    late List<Chat> chats;

    setUp(() {
      chats = [
        MemberNames.chatOf(
          MemberNames.row(id: 3, name: 'Design pages', seed: 'aa53'),
        ),
        MemberNames.chatOf(
          MemberNames.row(id: 26, name: 'Payments', seed: 'a2p6'),
        ),
      ];
    });

    testWidgets(
      "when Design pages' agent writes Tell chat 26 the plans are in., "
      'then chat 26 is a chip reading Payments (L232).',
      (tester) async {
        await openIn(
          tester,
          chats,
          const ChatId(3),
          thread: [MemberNames.says('Tell chat 26 the plans are in.')],
        );

        expect(chipNamed('Payments'), findsOneWidget);
      },
    );

    testWidgets('when chat 26 opens, '
        'then its box reads Message Payments… (L232).', (tester) async {
      await openIn(tester, chats, const ChatId(26));

      expect(find.text('Message Payments…'), findsOneWidget);
    });

    testWidgets(
      "when chat 26 opens in a window narrow enough for the phone's layout, "
      'then the title bar reads Payments · kestrel (L232).',
      (tester) async {
        setWindowSize(tester, narrowWindow);
        await pumpApp(
          tester,
          backend: MemberNames.backend(chats),
          frame: FakeFrame(),
        );
        await showChat(tester, const ChatId(26));

        expect(titleBarOf(tester), 'Payments · kestrel');
      },
    );

    testWidgets("when chat 26's menu opens, "
        'then it holds Rename (L232).', (tester) async {
      await openIn(tester, chats, const ChatId(26));

      await tester.tap(headerMenu);
      await settle(tester);

      expect(
        menuOf(tester),
        "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, —, Archive, Delete…",
      );
    });

    testWidgets("when F2 is pressed in chat 26's box, "
        'then its name in the head turns into its field (L232).', (
      tester,
    ) async {
      await openIn(tester, chats, const ChatId(26));

      await clickComposer(tester);
      await pressKey(tester, LogicalKeyboardKey.f2);
      await tester.pump();
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(ChatName),
          matching: find.byType(NameField),
        ),
        findsOneWidget,
      );
    });
  });
}
