import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/chat_number_fixtures.dart';
import '../support/fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import 'call_notifications_test.dart' show callIn, readSearchBehind;
import 'copy_test.dart' show aMouse, click, copyOf;
import 'formatted_bubble_test.dart' show styleOf;
import 'mention_test.dart' show chipsInThread;
import 'team_lines_test.dart' show clipboardOf;

// A chat written by its number, `chat 26` or `chat:26`, as agents write
// one, is that chat's chip, by its name now, while the app lists it, a click
// away from it (mentions.md, *A chat written by its number is its chip
// too*; L181); in code, in a link and in a mention written out, it stays as
// written. A line reads it `@name`.

/// Starts the app on Design pages' thread, its first word then [thread], on
/// [chats], the mentions page's and Payments unless given, and opens it.
Future<void> showDesignPages(
  WidgetTester tester,
  List<ThreadItem> thread, {
  List<Chat>? chats,
}) async {
  await pumpApp(tester, backend: ChatNumbers.backend(thread, chats: chats));
  await showChat(tester, MentionsPage.designPages.id);
}

/// A turn of Cadernos's that ended, its first line [title], called in
/// [show].
Call cadernosSays(String title, CallShow show) => Call(
  id: 50,
  item: CallItem(CallType.finished, ChatState.cadernos.id),
  at: CallsPage.at,
  showAs: show,
  chatName: ChatState.cadernos.name,
  avatarSeed: ChatState.cadernos.seed!,
  project: ChatState.cadernos.project,
  title: title,
);

/// Where a chip stands in the words a bubble draws around it.
const chipSpot = '￼';

/// The words of the one paragraph in the thread holding [words], each chip
/// in them [chipSpot].
String wordsWith(WidgetTester tester, String words) => tester
    .widget<RichText>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is RichText && widget.text.toPlainText().contains(words),
        ),
      ),
    )
    .text
    .toPlainText();

void main() {
  testWidgets(
    "Given Design pages' thread ending with its agent's Tell chat 26 the plans are in., "
    'when Design pages opens, '
    "then chat 26 is Payments' chip.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Tell chat 26 the plans are in.'),
      ]);

      expect(
        (
          chip: chipsInThread(tester).single,
          named: chipNamed('Payments').evaluate().length,
          written: find.textContaining('chat 26').evaluate().length,
        ),
        (chip: ChatNumbers.payments.id, named: 1, written: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Tell chat 26 the plans are in., "
    "when Payments' chip is clicked, "
    'then Payments opens.',
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Tell chat 26 the plans are in.'),
      ]);

      await tester.tap(chipNamed('Payments'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatNumbers.payments.id,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's chat:26 has the plans., "
    'when Design pages opens, '
    "then chat:26 is Payments' chip.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('chat:26 has the plans.'),
      ]);

      expect(
        (
          chip: chipsInThread(tester).single,
          written: find.textContaining('chat:26').evaluate().length,
        ),
        (chip: ChatNumbers.payments.id, written: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Chat 26's plans are in., "
    'when Design pages opens, '
    "then Chat 26 is Payments' chip, and 's plans are in. follows it.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says("Chat 26's plans are in."),
      ]);

      expect(
        (
          chip: chipsInThread(tester).single,
          after: find.textContaining("'s plans are in.").evaluate().length,
          written: find.textContaining('Chat 26').evaluate().length,
        ),
        (chip: ChatNumbers.payments.id, after: 1, written: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with your Ask chat 26 for the plans., "
    'when Design pages opens, '
    "then chat 26 is Payments' chip in your message too.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.yours('Ask chat 26 for the plans.'),
      ]);

      expect(chipsInThread(tester), [ChatNumbers.payments.id]);
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Tell chat 99 the plans are in., chat 99 a chat the app doesn't list, "
    'when Design pages opens, '
    'then it stays as written.',
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Tell chat 99 the plans are in.'),
      ]);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find
              .textContaining('Tell chat 99 the plans are in.')
              .evaluate()
              .length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Tell chat 260 the plans are in., chat 260 a chat the app doesn't list, "
    'when Design pages opens, '
    "then it stays as written, and no chip of Payments' chat 26 is in it.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Tell chat 260 the plans are in.'),
      ]);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find
              .textContaining('Tell chat 260 the plans are in.')
              .evaluate()
              .length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Run `ruddr agent send chat:26` now., "
    'when Design pages opens, '
    'then chat:26 is drawn as code, as written, and no chip.',
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Run `ruddr agent send chat:26` now.'),
      ]);

      expect(
        (
          code: styleOf(tester, 'ruddr agent send chat:26').fontFamily,
          chips: chipsInThread(tester).length,
        ),
        (code: Fonts.code, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's code block holding ruddr agent send chat:26, "
    'when Design pages opens, '
    'then the block keeps chat:26 as written, and no chip.',
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Run it:\n\n```\nruddr agent send chat:26\n```'),
      ]);

      expect(
        (
          code: find
              .textContaining('ruddr agent send chat:26')
              .evaluate()
              .length,
          chips: chipsInThread(tester).length,
        ),
        (code: 1, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's link [Tell chat 26](https://ruddr.sh/plans), "
    'when Design pages opens, '
    'then the link reads Tell chat 26, as written, and no chip.',
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('See [Tell chat 26](https://ruddr.sh/plans) next.'),
      ]);

      expect(
        (
          link: find.textContaining('Tell chat 26').evaluate().length,
          chips: chipsInThread(tester).length,
        ),
        (link: 1, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's address https://ruddr.sh/chat:26, "
    'when Design pages opens, '
    'then the address stays as written, and no chip.',
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('It lives at https://ruddr.sh/chat:26 now.'),
      ]);

      expect(
        (
          address: find
              .textContaining('https://ruddr.sh/chat:26')
              .evaluate()
              .length,
          chips: chipsInThread(tester).length,
        ),
        (address: 1, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with your Ask @Payments (chat 26) for the plans., "
    'when Design pages opens, '
    "then it is one chip, Payments', and (chat 26) shows nowhere.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.yours('Ask @Payments (chat 26) for the plans.'),
      ]);

      expect(
        (
          chip: chipsInThread(tester).single,
          written: find.textContaining('chat 26').evaluate().length,
        ),
        (chip: ChatNumbers.payments.id, written: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Tell chat 26 the plans are in., "
    'when Payments is renamed Plans, '
    'then the chip reads Plans.',
    (tester) async {
      final backend = ChatNumbers.backend([
        ChatNumbers.says('Tell chat 26 the plans are in.'),
      ]);
      await pumpApp(tester, backend: backend);
      await showChat(tester, MentionsPage.designPages.id);

      backend.chats = [
        ...MentionsPage.chats,
        ChatNumbers.payments.copyWith(name: 'Plans'),
      ];
      await deliver(tester);

      expect(
        (
          plans: chipNamed('Plans').evaluate().length,
          payments: chipNamed('Payments').evaluate().length,
        ),
        (plans: 1, payments: 0),
      );
    },
  );

  testWidgets(
    "Given Payments archived, and Design pages' thread ending with its agent's Tell chat 26 the plans are in., "
    'when Design pages opens, '
    "then chat 26 is Payments' chip.",
    (tester) async {
      await showDesignPages(
        tester,
        [ChatNumbers.says('Tell chat 26 the plans are in.')],
        chats: [
          ...MentionsPage.chats,
          ChatNumbers.payments.copyWith(archivedAt: MentionsPage.at(19, 0)),
        ],
      );

      expect(chipsInThread(tester), [ChatNumbers.payments.id]);
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Tell chat 26 the plans are in., "
    "when you click the message's Copy, "
    'then the clipboard holds Tell chat 26 the plans are in., as written.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ChatNumbers.backend([
          ChatNumbers.says('Tell chat 26 the plans are in.'),
        ]),
        frame: FakeFrame(),
      );
      await showChat(tester, MentionsPage.designPages.id);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(
        tester.getCenter(find.textContaining('the plans are in.')),
      );
      await settle(tester);
      await click(tester, mouse, copyOf('the plans are in.'));
      await settle(tester);

      expect(copied, ['Tell chat 26 the plans are in.']);
    },
  );

  testWidgets(
    "Given Design pages' latest message Tell chat 26 the plans are in., "
    'when the rail lists Design pages, '
    'then its row reads Tell @Payments the plans are in.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in ChatNumbers.chats)
              chat.id == MentionsPage.designPages.id
                  ? chat.copyWith(latest: 'Tell chat 26 the plans are in.')
                  : chat,
          ],
        ),
      );

      await deliver(tester);

      expect(
        find.descendant(
          of: find.byType(ChatRow),
          matching: find.text('Tell @Payments the plans are in.'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given the desktop app behind another app, on Search, and Payments listed, '
    "when Cadernos's turn ends with Tell chat 26 the plans are in. in a notification, "
    "then Windows' notification reads Tell @Payments the plans are in.",
    (tester) async {
      final backend = callsBackend();
      backend.chats = [...backend.chats, ChatNumbers.payments];
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );

      await callIn(
        tester,
        backend,
        cadernosSays('Tell chat 26 the plans are in.', CallShow.notification),
      );

      expect(
        notifications.shownXml.single,
        contains('<text>Tell @Payments the plans are in.</text>'),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Chats 25 and 26 haven't answered yet., "
    'when Design pages opens, '
    "then it draws Marketing's chip, and, then Payments' chip, and chats shows nowhere.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says("Chats 25 and 26 haven't answered yet."),
      ]);

      expect(chipsInThread(tester), [
        ChatNumbers.marketing.id,
        ChatNumbers.payments.id,
      ]);
      expect(
        wordsWith(tester, "haven't answered yet."),
        "$chipSpot and $chipSpot haven't answered yet.",
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Ask chats 25, 26 and 27., "
    'when Design pages opens, '
    "then it draws Marketing's, Payments' and Landing's chips, in that order.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Ask chats 25, 26 and 27.'),
      ]);

      expect(chipsInThread(tester), [
        ChatNumbers.marketing.id,
        ChatNumbers.payments.id,
        ChatNumbers.landing.id,
      ]);
      expect(
        wordsWith(tester, 'Ask '),
        'Ask $chipSpot, $chipSpot and $chipSpot.',
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Ask chats 25, 26, and 27., "
    'when Design pages opens, '
    "then it draws Marketing's, Payments' and Landing's chips, its comma before and kept.",
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Ask chats 25, 26, and 27.'),
      ]);

      expect(chipsInThread(tester), [
        ChatNumbers.marketing.id,
        ChatNumbers.payments.id,
        ChatNumbers.landing.id,
      ]);
      expect(
        wordsWith(tester, 'Ask '),
        'Ask $chipSpot, $chipSpot, and $chipSpot.',
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Ask chats 25 or 26., "
    'when Design pages opens, '
    "then it draws Marketing's chip, or, then Payments' chip.",
    (tester) async {
      await showDesignPages(tester, [ChatNumbers.says('Ask chats 25 or 26.')]);

      expect(chipsInThread(tester), [
        ChatNumbers.marketing.id,
        ChatNumbers.payments.id,
      ]);
      expect(wordsWith(tester, 'Ask '), 'Ask $chipSpot or $chipSpot.');
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Ask chats 25 and 99., chat 99 a chat the app doesn't list, "
    'when Design pages opens, '
    'then the whole list stays as written, with no chip.',
    (tester) async {
      await showDesignPages(tester, [ChatNumbers.says('Ask chats 25 and 99.')]);

      expect(
        (
          chips: chipsInThread(tester).length,
          written: find
              .textContaining('Ask chats 25 and 99.')
              .evaluate()
              .length,
        ),
        (chips: 0, written: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Run `ruddr ask chats 25 and 26` now., "
    'when Design pages opens, '
    'then chats 25 and 26 is drawn as code, as written, and no chip.',
    (tester) async {
      await showDesignPages(tester, [
        ChatNumbers.says('Run `ruddr ask chats 25 and 26` now.'),
      ]);

      expect(
        (
          code: styleOf(tester, 'ruddr ask chats 25 and 26').fontFamily,
          chips: chipsInThread(tester).length,
        ),
        (code: Fonts.code, chips: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending with its agent's Chats 25 and 26 haven't answered yet., "
    "when you click the message's Copy, "
    "then the clipboard holds Chats 25 and 26 haven't answered yet., as written.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ChatNumbers.backend([
          ChatNumbers.says("Chats 25 and 26 haven't answered yet."),
        ]),
        frame: FakeFrame(),
      );
      await showChat(tester, MentionsPage.designPages.id);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(
        tester.getCenter(find.textContaining("haven't answered yet.")),
      );
      await settle(tester);
      await click(tester, mouse, copyOf("haven't answered yet."));
      await settle(tester);

      expect(copied, ["Chats 25 and 26 haven't answered yet."]);
    },
  );

  testWidgets(
    "Given Design pages' latest message Chats 25 and 26 haven't answered yet., "
    'when the rail lists Design pages, '
    "then its row reads @Marketing and @Payments haven't answered yet.",
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in ChatNumbers.chats)
              chat.id == MentionsPage.designPages.id
                  ? chat.copyWith(
                      latest: "Chats 25 and 26 haven't answered yet.",
                    )
                  : chat,
          ],
        ),
      );

      await deliver(tester);

      expect(
        find.descendant(
          of: find.byType(ChatRow),
          matching: find.text("@Marketing and @Payments haven't answered yet."),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given the desktop app behind another app, on Search, and Marketing and Payments listed, '
    "when Cadernos's turn ends with Chats 25 and 26 haven't answered yet. in a notification, "
    "then Windows' notification reads @Marketing and @Payments haven't answered yet.",
    (tester) async {
      final backend = callsBackend();
      backend.chats = [
        ...backend.chats,
        ChatNumbers.marketing,
        ChatNumbers.payments,
      ];
      final notifications = FakeNotifications();
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );

      await callIn(
        tester,
        backend,
        cadernosSays(
          "Chats 25 and 26 haven't answered yet.",
          CallShow.notification,
        ),
      );

      expect(
        notifications.shownXml.single,
        contains(
          '<text>@Marketing and @Payments haven&apos;t answered yet.</text>',
        ),
      );
    },
  );

  testWidgets('Given the desktop app in front, on Search, and Payments listed, '
      "when Cadernos's turn ends with Tell chat 26 the plans are in. in a toast, "
      'then the toast reads Tell @Payments the plans are in.', (tester) async {
    final backend = callsBackend();
    backend.chats = [...backend.chats, ChatNumbers.payments];
    await readSearchBehind(
      tester,
      backend,
      frame: FakeFrame(),
      notifications: FakeNotifications(),
    );

    await callIn(
      tester,
      backend,
      cadernosSays('Tell chat 26 the plans are in.', CallShow.toast),
    );

    expect(
      onToast(find.textContaining('Tell @Payments the plans are in.')),
      findsOneWidget,
    );
  });
}
