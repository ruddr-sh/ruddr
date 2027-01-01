import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/widgets/jump_button.dart';

import '../support/answered.dart' show chipsOf;
import '../support/answered_fixtures.dart';
import '../support/app.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show startWithReview;
import 'opens_where_left_test.dart'
    show
        inThreadOf,
        openFromRow,
        releaseNotes,
        repliesOf,
        scrollUpTo,
        startOnSearch,
        topOf;
import 'warm_chat_test.dart' show rowOf, threadInSight;

// A chat you left at its foot opens at its newest line (A263; chat.md, *It
// opens where you left it*; L191; the owner, 2026-12-07: "Sometimes now,
// when I open the coordinator chat, it opens in a time of the past instead
// of on the last line"): what came while it was closed in place, as it
// opens kept, as it opens drawn anew after its view was let go, and as the
// bar of chips over its box comes with it; where you stand, at its foot or
// up its thread, kept as its view last told it, whatever of the thread is
// kept with it, as a turn whose only reply Ruddr drops keeps none.

/// Release notes' replies [from] to [to], "Reply 31: …" the first after
/// its thirty, a second apart from when the rows were drawn.
List<ThreadItem> laterReplies(int from, int to) => [
  for (var n = from; n <= to; n++)
    AgentMessage(
      id: 'reply-$n',
      at: ChatState.drawnAt.add(Duration(seconds: n)),
      text: 'Reply $n: the rail and the review, mostly, and a line more.',
    ),
];

/// Whether [text] in [chat]'s thread, there once, shows whole in its view.
bool showsWhole(WidgetTester tester, Chat chat, String text) {
  final found = inThreadOf(chat, text);
  if (found.evaluate().length != 1) return false;
  final view = tester.getRect(threadInSight(chat.id));
  final line = tester.getRect(found);
  return line.top >= view.top && line.bottom <= view.bottom;
}

/// Opens [others] in turn, the last left open: the chat open before them
/// is no longer one whose place is kept (A811).
Future<void> openInTurn(WidgetTester tester, List<Chat> others) async {
  for (final other in others) {
    await showChat(tester, other.id);
    await settle(tester);
  }
}

/// One chat more than the places the window keeps (A811).
final _others = [
  payments,
  marketing,
  quietCoordinator,
  ChatState.retryFix,
  ChatState.designPages,
  ChatState.observacoes,
  ChatState.search,
];

/// The fake server whose chats' turns are each their thread's last
/// [turnSize] items ([FilledChats]), until a turn passes whose only reply
/// Ruddr drops ([dropped]): from then its model's turn holds nothing, the
/// history above it its fill (A170), read by a key of its own.
class DroppedReplies extends FilledChats {
  DroppedReplies({
    super.chats,
    super.threads = const {},
    required super.turnSize,
    super.pageSize,
  }) : _items = threads;

  final Map<ChatId, List<ThreadItem>> _items;
  final _dropped = <ChatId, int>{};

  /// A turn of [chat]'s passes whose only reply Ruddr drops: its turn
  /// moves on, holding nothing, the history above it its [fill].
  void dropped(ChatId chat, ThreadPage fill) {
    final turns = _dropped[chat] = (_dropped[chat] ?? 0) + 1;
    fills[chat] = fill;
    fillKeys[chat] = 'fill above dropped turn $turns';
    turnMoves(chat);
  }

  @override
  ThreadPage turnOf(ChatId chat) {
    if (!_dropped.containsKey(chat)) return super.turnOf(chat);
    return ThreadPage(
      items: const [],
      before: '${(_items[chat] ?? const <ThreadItem>[]).length}',
      lead: const PageLead(yours: true, turnEnded: true),
    );
  }
}

void main() {
  group('Given Release notes, thirty replies read ten to a page,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: [
          ChatState.search,
          releaseNotes,
          payments,
          marketing,
          quietCoordinator,
          ChatState.retryFix,
          ChatState.designPages,
          ChatState.observacoes,
        ],
        threads: {releaseNotes.id: repliesOf(30)},
        pageSize: 10,
      ),
    );

    testWidgets(
      'left at its foot for Search, forty replies more come meanwhile, '
      'when its row is clicked again, '
      'then its newest, "Reply 70:", shows whole in its view from the first frame.',
      (tester) async {
        await startOnSearch(tester, backend);
        await openFromRow(tester, releaseNotes);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        for (final reply in laterReplies(31, 70)) {
          backend.write(releaseNotes.id, [reply]);
          await deliver(tester);
        }

        await tester.tap(rowOf(releaseNotes.id));
        await tester.pump();

        expect(showsWhole(tester, releaseNotes, 'Reply 70:'), isTrue);
      },
    );

    testWidgets(
      'left at its foot, its view let go as Payments, Marketing, Coordinator, Retry fix, Design pages, Observações and Search opened in turn, forty replies more come meanwhile, '
      'when its row is clicked again, '
      'then its newest, "Reply 70:", shows whole in its view.',
      (tester) async {
        await startOnSearch(tester, backend);
        await openFromRow(tester, releaseNotes);
        await openInTurn(tester, _others);
        for (final reply in laterReplies(31, 70)) {
          backend.write(releaseNotes.id, [reply]);
          await deliver(tester);
        }

        await openFromRow(tester, releaseNotes);

        expect(showsWhole(tester, releaseNotes, 'Reply 70:'), isTrue);
      },
    );

    testWidgets(
      'left scrolled up to "Reply 8:", its view let go as Payments, Marketing, Coordinator, Retry fix, Design pages, Observações and Search opened in turn, forty replies more come meanwhile, '
      'when its row is clicked again, '
      'then "Reply 8:" stands where it stood.',
      (tester) async {
        await startOnSearch(tester, backend);
        await openFromRow(tester, releaseNotes);
        await scrollUpTo(tester, releaseNotes, 'Reply 8:');
        final stood = topOf(tester, releaseNotes, 'Reply 8:');
        await openInTurn(tester, _others);
        for (final reply in laterReplies(31, 70)) {
          backend.write(releaseNotes.id, [reply]);
          await deliver(tester);
        }

        await openFromRow(tester, releaseNotes);

        expect(
          (topOf(tester, releaseNotes, 'Reply 8:') - stood).abs() < 1,
          isTrue,
        );
      },
    );
  });

  testWidgets(
    "Given Design pages left at its foot for Brief, its agent answering your note on the decisions page's rule and replying twenty times more meanwhile, "
    'when it opens again, the bar of chips over its box coming with it, '
    'then its newest reply shows whole in its view.',
    (tester) async {
      var at = DateTime(2026, 11, 6, 14, 40);
      final backend = AnsweredChat.backend(clock: Clock(() => at));
      await startWithReview(tester, backend);
      final chat = AnsweredChat.chat;
      await showChat(tester, DecisionsPage.brief.id);
      await letPageSettle(tester);
      backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
      for (var n = 1; n <= 20; n++) {
        at = at.add(const Duration(minutes: 1));
        backend.write(chat.id, [
          AgentMessage(
            id: 'later-$n',
            at: at,
            text: 'Later $n: the picker is in, its captures beside it.',
          ),
        ]);
        await deliver(tester);
      }

      await showChat(tester, chat.id);
      await letPageSettle(tester);

      expect(
        (
          chips: chipsOf(tester).join(', '),
          newest: showsWhole(tester, chat, 'Later 20:'),
        ),
        (chips: 'Decisions page', newest: true),
      );
    },
  );

  testWidgets(
    'Given app-implementer, thirty turns of yours, read up to "Reply 20 of app-implementer" while a turn passed whose only reply Ruddr drops, '
    'then back at its foot, left for Payments as another such turn passed, its view let go as Marketing, Coordinator, Retry fix, Design pages, Observações and Search opened in turn, '
    'when it opens again, '
    'then its newest, "Reply 30 of app-implementer", shows whole in its view.',
    (tester) async {
      final thread = keptTurnsOf(teamMember.name, 30);
      final backend = DroppedReplies(
        chats: [
          ChatState.search,
          quietCoordinator,
          teamMember,
          payments,
          marketing,
          ChatState.retryFix,
          ChatState.designPages,
          ChatState.observacoes,
        ],
        threads: {teamMember.id: thread},
        turnSize: 2,
        pageSize: 10,
      )..fills[teamMember.id] = fillOf(thread, from: 20, to: 58);
      final fill = fillOf(thread, from: 20);
      await startOnSearch(tester, backend);
      await showChat(tester, teamMember.id);
      await settle(tester);
      await scrollUpTo(tester, teamMember, 'Reply 20 of app-implementer');
      backend.dropped(teamMember.id, fill);
      await deliver(tester);
      await settle(tester);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is JumpButton && widget.label == 'To the latest',
        ),
      );
      await settle(tester);
      await showChat(tester, payments.id);
      backend.dropped(teamMember.id, fill);
      await deliver(tester);
      await settle(tester);
      await openInTurn(tester, _others.skip(1).toList());

      await showChat(tester, teamMember.id);
      await settle(tester);

      expect(
        showsWhole(tester, teamMember, 'Reply 30 of app-implementer'),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given app-implementer, thirty turns of yours, its turn holding only a reply Ruddr drops and the history above it its fill, read up to "Reply 5 of app-implementer", above its fill, '
    'and its view let go as Payments, Marketing, Coordinator, Retry fix, Design pages, Observações and Search opened in turn, '
    'when it opens again, '
    'then "Reply 5 of app-implementer" stands where it stood.',
    (tester) async {
      final thread = keptTurnsOf(teamMember.name, 30);
      final backend = DroppedReplies(
        chats: [
          ChatState.search,
          quietCoordinator,
          teamMember,
          payments,
          marketing,
          ChatState.retryFix,
          ChatState.designPages,
          ChatState.observacoes,
        ],
        threads: {teamMember.id: thread},
        turnSize: 2,
        pageSize: 10,
      )..dropped(teamMember.id, fillOf(thread, from: 40));
      await startOnSearch(tester, backend);
      await showChat(tester, teamMember.id);
      await settle(tester);
      await scrollUpTo(tester, teamMember, 'Reply 5 of app-implementer');
      final stood = topOf(tester, teamMember, 'Reply 5 of app-implementer');
      await openInTurn(tester, _others);

      await showChat(tester, teamMember.id);
      await settle(tester);

      expect(
        (topOf(tester, teamMember, 'Reply 5 of app-implementer') - stood)
                .abs() <
            1,
        isTrue,
      );
    },
  );
}
