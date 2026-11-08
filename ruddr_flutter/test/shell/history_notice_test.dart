import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/info_run.dart';
import 'package:command_flutter/src/shell/thread_view.dart';
import 'package:command_flutter/src/widgets/fold.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// What Search's thread ends with while Claude deletes its history from
/// Nov 18, twelve days after the page's drawing.
const in12Days = "Claude deletes this chat's history from Nov 18, in 12 days";

/// Opens [chat] and waits for its view to arrive.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// A backend with Search alone, whose history Claude deletes from [at],
/// and its [thread], as the page draws it unless the test says.
FakeBackend searchExpiring(DateTime? at, {List<ThreadItem>? thread}) =>
    FakeBackend(
      chats: [ChatState.search],
      threads: {ChatState.search.id: thread ?? ChatState.searchThread},
      expiries: {ChatState.search.id: ?at},
    );

/// Search's thread with your message alone: nothing in it is stamped with a
/// time that midnight changes, so only the notice counts the days.
final yourMessageAlone = [ChatState.searchThread.first];

/// Waits from the page's drawing, at 14:31, until just after midnight.
Future<void> waitForMidnight(WidgetTester tester) =>
    tester.pump(const Duration(hours: 9, minutes: 30));

/// The words the open chat's thread shows lowest: what it ends with.
String endOfThread(WidgetTester tester) {
  final texts = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(RichText),
  );
  var lowest = texts.first;
  for (var index = 1; index < texts.evaluate().length; index++) {
    if (tester.getRect(texts.at(index)).bottom >
        tester.getRect(lowest).bottom) {
      lowest = texts.at(index);
    }
  }
  return tester.widget<RichText>(lowest).text.toPlainText();
}

/// How tall the notice that says [words] stands, as it opens or folds.
double noticeHeight(WidgetTester tester, String words) => tester
    .getSize(
      find.ancestor(of: find.text(words), matching: find.byType(Fold)).first,
    )
    .height;

void main() {
  testWidgets('Given Search, whose history Claude deletes from Nov 18, '
      'when the chat opens, '
      'then its thread ends with the day, in 12 days.', (tester) async {
    await pumpApp(
      tester,
      backend: searchExpiring(DateTime(2026, 11, 18, 9, 40)),
    );

    await showChat(tester, ChatState.search.id);

    expect(endOfThread(tester), in12Days);
  });

  testWidgets('Given Search, whose history Claude deletes from Nov 18, '
      'when the chat opens, '
      'then the notice is drawn as the other notices are, with their sign.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: searchExpiring(DateTime(2026, 11, 18, 9, 40)),
    );

    await showChat(tester, ChatState.search.id);

    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text(in12Days),
          matching: find.byType(InfoLineRow),
        ),
        matching: findGlyph(Glyphs.alert),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given Search, whose history Claude deletes from Nov 18, '
      'when the chat opens, '
      'then the notice is whole at once, as the rest of the newest page.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: searchExpiring(DateTime(2026, 11, 18, 9, 40)),
    );

    openChat(tester, ChatState.search.id);
    // The chat opens in one frame, and its newest page is in the next.
    await tester.pump();
    await tester.pump();
    final first = noticeHeight(tester, in12Days);
    await tester.pump(motionLimit);

    expect(first, noticeHeight(tester, in12Days));
  });

  testWidgets(
    'Given Search\'s thread, your message and its notice 12 days off, '
    'when midnight passes, '
    'then the notice says in 11 days, where it was.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchExpiring(
          DateTime(2026, 11, 18, 9, 40),
          thread: yourMessageAlone,
        ),
      );
      await showChat(tester, ChatState.search.id);
      final before = tester.getTopLeft(find.text(in12Days));

      await waitForMidnight(tester);
      await tester.pump();

      expect(
        tester.getTopLeft(
          find.text(
            "Claude deletes this chat's history from Nov 18, in 11 days",
          ),
        ),
        before,
      );
    },
  );

  testWidgets('Given Search, whose history Claude deletes in 20 days, '
      'when the chat opens, '
      'then its thread says nothing of it.', (tester) async {
    await pumpApp(
      tester,
      backend: searchExpiring(DateTime(2026, 11, 26, 9, 40)),
    );

    await showChat(tester, ChatState.search.id);

    expect(find.textContaining('deletes this chat'), findsNothing);
  });

  testWidgets(
    'Given Search, your message alone in its thread, whose history Claude deletes in 16 days, '
    'when midnight passes, '
    'then the notice opens in at the thread\'s end, within the motion limit.',
    (tester) async {
      const in15Days =
          "Claude deletes this chat's history from Nov 22, in 15 days";
      await pumpApp(
        tester,
        backend: searchExpiring(
          DateTime(2026, 11, 22, 9, 40),
          thread: yourMessageAlone,
        ),
      );
      await showChat(tester, ChatState.search.id);

      await waitForMidnight(tester);
      await tester.pump(midMotion);
      final opening = noticeHeight(tester, in15Days);
      final moved = await settle(tester);

      expect(opening, inExclusiveRange(0, noticeHeight(tester, in15Days)));
      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(endOfThread(tester), in15Days);
    },
  );

  testWidgets(
    'Given reduced motion and Search, whose history Claude deletes in 16 days, '
    'when midnight passes, '
    'then the notice is whole in one frame.',
    (tester) async {
      setReducedMotion(tester);
      await pumpApp(
        tester,
        backend: searchExpiring(DateTime(2026, 11, 22, 9, 40)),
      );
      await showChat(tester, ChatState.search.id);

      await waitForMidnight(tester);
      await tester.pump();

      expect(
        find.text("Claude deletes this chat's history from Nov 22, in 15 days"),
        findsOneWidget,
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets('Given Search\'s thread ending with its notice, '
      'when the day moves 30 days off, '
      'then the notice folds away within the motion limit.', (tester) async {
    final backend = searchExpiring(DateTime(2026, 11, 18, 9, 40));
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    final whole = noticeHeight(tester, in12Days);

    backend.expire(ChatState.search.id, DateTime(2026, 12, 18, 9, 40));
    await deliver(tester);
    await tester.pump(midMotion);
    final folding = noticeHeight(tester, in12Days);
    final moved = await settle(tester);

    expect(folding, inExclusiveRange(0, whole));
    expect(moved, lessThanOrEqualTo(motionLimit));
    expect(find.text(in12Days), findsNothing);
  });

  testWidgets('Given Search\'s thread ending with its notice, '
      'when Claude no longer deletes any of its history, '
      'then the notice goes.', (tester) async {
    final backend = searchExpiring(DateTime(2026, 11, 18, 9, 40));
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);

    backend.expire(ChatState.search.id, null);
    await deliver(tester);
    await settle(tester);

    expect(find.text(in12Days), findsNothing);
  });

  testWidgets('Given Search\'s thread ending with its notice, '
      'when the agent\'s next message arrives, '
      'then the notice still ends the thread.', (tester) async {
    final backend = searchExpiring(DateTime(2026, 11, 18, 9, 40));
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);

    backend.write(ChatState.search.id, [
      AgentMessage(
        id: 'reply-2',
        at: DateTime(2026, 11, 6, 14, 32),
        text: 'Both layouts are in the PR.',
      ),
    ]);
    await deliver(tester);
    await settle(tester);

    expect(endOfThread(tester), in12Days);
  });

  testWidgets(
    'Given Search with a message waiting for the agent and an expiry in twelve days, '
    'when the chat opens, '
    'then the retention line follows the queued message.',
    (tester) async {
      final queued = YourMessage(
        id: 'waiting',
        at: ChatState.drawnAt,
        text: 'Both widths, please.',
        queued: true,
      );
      final backend = searchExpiring(
        DateTime(2026, 11, 18, 9, 40),
        thread: [...yourMessageAlone, queued],
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.search.id);

      expect(find.text('Both widths, please.'), findsOneWidget);
      expect(endOfThread(tester), in12Days);
    },
  );

  testWidgets(
    'Given Retry fix blocked on its Allow? with an expiry in twelve days, '
    'when its chat opens, '
    'then the retention line follows the card.',
    (tester) async {
      final chat = ChatState.retryFix;
      final backend = FakeBackend(
        chats: [chat],
        expiries: {chat.id: DateTime(2026, 11, 18, 9, 40)},
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, chat.id);

      expect(find.text('Allow'), findsOneWidget);
      expect(endOfThread(tester), in12Days);
    },
  );

  testWidgets(
    'Given Search ending with two finished tool calls and an expiry in twelve days, '
    'when the chat opens, '
    'then the retention line stays outside their collapsed run.',
    (tester) async {
      final backend = searchExpiring(
        DateTime(2026, 11, 18, 9, 40),
        thread: [
          ToolCall(
            id: 'call-1',
            at: ChatState.drawnAt,
            name: 'Bash',
            summary: 'pwd',
          ),
          ToolCall(
            id: 'call-2',
            at: ChatState.drawnAt,
            name: 'Bash',
            summary: 'git status',
          ),
        ],
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.search.id);

      expect(find.text('pwd'), findsNothing);
      expect(find.text('git status'), findsOneWidget);
      expect(
        find.ancestor(of: find.text(in12Days), matching: find.byType(InfoRun)),
        findsNothing,
      );
      expect(endOfThread(tester), in12Days);
    },
  );

  testWidgets(
    'Given an open Search without a retention date, '
    'when the server supplies an expiry in twelve days, '
    'then the line opens in at the end and settles within the motion limit.',
    (tester) async {
      final backend = searchExpiring(null, thread: yourMessageAlone);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final before = tester.getTopLeft(find.byType(BubbleView));

      backend.expire(ChatState.search.id, DateTime(2026, 11, 18));
      await deliver(tester);
      await tester.pump(midMotion);
      final opening = noticeHeight(tester, in12Days);
      final during = tester.getTopLeft(find.byType(BubbleView));
      final moved = await settle(tester);
      final after = tester.getTopLeft(find.byType(BubbleView));

      expect(opening, inExclusiveRange(0, noticeHeight(tester, in12Days)));
      expect(during.dy, inExclusiveRange(after.dy, before.dy));
      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(endOfThread(tester), in12Days);
    },
  );

  testWidgets('Given reduced motion and Search ending with its retention line, '
      'when the server clears the expiry, '
      'then the line disappears immediately.', (tester) async {
    setReducedMotion(tester);
    final backend = searchExpiring(DateTime(2026, 11, 18));
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);

    backend.expire(ChatState.search.id, null);
    await deliver(tester);

    expect(find.text(in12Days), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given Search read halfway through thirty messages with no retention line, '
    'when the server supplies an expiry in twelve days, '
    'then the message being read stays where it was.',
    (tester) async {
      setReducedMotion(tester);
      final backend = searchExpiring(
        null,
        thread: [
          for (var n = 1; n <= 30; n++)
            YourMessage(id: 'm$n', at: ChatState.drawnAt, text: 'Message $n'),
        ],
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(ThreadView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      position.jumpTo(position.maxScrollExtent / 2);
      await tester.pumpAndSettle();
      final before = tester.getTopLeft(find.text('Message 15'));

      backend.expire(ChatState.search.id, DateTime(2026, 11, 18));
      await deliver(tester);
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.text('Message 15')), before);
    },
  );

  testWidgets(
    'Given Search read halfway through thirty messages with a retention line below, '
    'when the server clears the expiry, '
    'then the message being read stays where it was.',
    (tester) async {
      setReducedMotion(tester);
      final backend = searchExpiring(
        DateTime(2026, 11, 18),
        thread: [
          for (var n = 1; n <= 30; n++)
            YourMessage(id: 'm$n', at: ChatState.drawnAt, text: 'Message $n'),
        ],
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(ThreadView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      position.jumpTo(position.maxScrollExtent / 2);
      await tester.pumpAndSettle();
      final before = tester.getTopLeft(find.text('Message 15'));

      backend.expire(ChatState.search.id, null);
      await deliver(tester);
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.text('Message 15')), before);
    },
  );
}
