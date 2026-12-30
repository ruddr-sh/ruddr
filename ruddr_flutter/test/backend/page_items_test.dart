import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/wire_fixtures.dart';

/// A page's card and lines (S52; decisions.md, A page in the app) and an
/// issue's card (A688) in a chat's items, and a page's question among the decisions.
void main() {
  group("Given Design pages' thread from the server,", () {
    test("when it holds the decisions page's card, "
        "then the card is the page's, at its time.", () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.pageCard,
        ).copyWith(id: 'page:1', pageId: 1),
      );

      expect(item, isA<PageCard>());
      item as PageCard;
      expect(
        (item.id, item.page, item.at),
        ('page:1', const PageId(1), DateTime.utc(2026, 11, 6, 14, 29)),
      );
    });

    test('when it holds a page card with no page, '
        'then it draws nothing for it.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.pageCard));

      expect(item, isNull);
    });

    test("when it holds the card of harbor's issue #6021, "
        'then the card is that issue, by its title, at its time (A688).', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.issueCard).copyWith(
          id: 'issue:21',
          issue: wire.IssueGiven(
            projectId: 4,
            repository: 'harbor-dev/harbor',
            number: 6021,
            title: 'The CLI forgets `--berth` on restart',
          ),
        ),
      );

      expect(item, isA<IssueCard>());
      item as IssueCard;
      expect(
        (
          item.id,
          item.project,
          item.repository,
          item.number,
          item.title,
          item.at,
        ),
        (
          'issue:21',
          const ProjectId(4),
          'harbor-dev/harbor',
          6021,
          'The CLI forgets `--berth` on restart',
          DateTime.utc(2026, 11, 6, 14, 29),
        ),
      );
    });

    test("when it holds an issue's card with no issue, "
        'then it draws nothing for it (A688).', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.issueCard));

      expect(item, isNull);
    });

    test("when it holds the line for your note on the decisions page's rule, "
        "then the line is the page's, with your note on itself.", () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.pageLine).copyWith(
          id: 'page:1:n1',
          pageId: 1,
          pageEntry: wire.PageEntry(
            id: 'n1',
            kind: wire.PageEntryKind.note,
            at: DateTime.utc(2026, 11, 6, 14, 2),
            version: 1,
            path: '#rules > li:nth-child(3)',
            element: 'Try it opens that option in the App tab.',
            address: '#d-card',
            text: 'Could Try it open an overlay instead?',
          ),
        ),
      );

      expect(item, isA<PageLine>());
      item as PageLine;
      expect(
        (item.page, item.entry.kind, item.entry.note, item.entry.words),
        (
          const PageId(1),
          PageEntryKind.note,
          'n1',
          'Could Try it open an overlay instead?',
        ),
      );
    });

    test('when it holds the line for your words in n1, '
        "then the line is the page's, for your words in n1.", () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.pageLine).copyWith(
          id: 'page:1:n2',
          pageId: 1,
          pageEntry: wire.PageEntry(
            id: 'n2',
            kind: wire.PageEntryKind.write,
            at: DateTime.utc(2026, 11, 6, 14, 31),
            note: 'n1',
            text: 'And on the phone?',
          ),
        ),
      );

      expect(item, isA<PageLine>());
      item as PageLine;
      expect(
        (item.entry.kind, item.entry.note, item.entry.words),
        (PageEntryKind.write, 'n1', 'And on the phone?'),
      );
    });

    test("when it holds the line for the decisions page's v2, "
        "then the line is the page's, for v2.", () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.pageLine).copyWith(
          id: 'page:1:v2',
          pageId: 1,
          pageEntry: wire.PageEntry(
            kind: wire.PageEntryKind.version,
            at: DateTime.utc(2026, 11, 6, 14, 20),
            version: 2,
            answers: ['n1'],
          ),
        ),
      );

      expect(item, isA<PageLine>());
      item as PageLine;
      expect((item.entry.kind, item.entry.version), (PageEntryKind.version, 2));
    });

    test(
      "when it holds the line for its agent's drop of the decisions page, "
      "then the line is the page's drop, naming P9, the question it withdrew.",
      () {
        final item = itemOf(
          itemOfKind(wire.ChatItemKind.pageLine).copyWith(
            id: 'page:1:drop',
            pageId: 1,
            pageEntry: wire.PageEntry(
              kind: wire.PageEntryKind.drop,
              at: DateTime.utc(2026, 11, 6, 14, 40),
              questions: ['p9'],
            ),
          ),
        );

        expect(item, isA<PageLine>());
        item as PageLine;
        expect(
          [item.entry.kind, ...item.entry.opened],
          [PageEntryKind.drop, 'p9'],
        );
      },
    );

    test(
      "when it holds the line for PR #212's review closing as the PR merged, "
      "then the line is the review's close, merged, with the PR's page.",
      () {
        final item = itemOf(
          itemOfKind(wire.ChatItemKind.pageLine).copyWith(
            id: 'page:7:close',
            pageId: 7,
            pageEntry: wire.PageEntry(
              kind: wire.PageEntryKind.close,
              at: DateTime.utc(2026, 12, 1, 10),
              text: 'merged',
              url: 'https://github.com/acme/rocket-sled/pull/212',
            ),
          ),
        );

        expect(item, isA<PageLine>());
        item as PageLine;
        expect(
          (item.entry.kind, item.entry.words, item.entry.url),
          (
            PageEntryKind.close,
            'merged',
            'https://github.com/acme/rocket-sled/pull/212',
          ),
        );
      },
    );

    test("when it holds the line for the decisions page's coming back, "
        "then the line is the page's coming back.", () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.pageLine).copyWith(
          id: 'page:1:back',
          pageId: 1,
          pageEntry: wire.PageEntry(
            kind: wire.PageEntryKind.back,
            at: DateTime.utc(2026, 11, 6, 14, 50),
          ),
        ),
      );

      expect(item, isA<PageLine>());
      item as PageLine;
      expect(item.entry.kind, PageEntryKind.back);
    });

    test(
      "when it holds the line for the decisions page's move to Brief, which Brief's agent opened it in, "
      "then the line is the page's move, from Design pages to Brief.",
      () {
        final item = itemOf(
          itemOfKind(wire.ChatItemKind.pageLine).copyWith(
            id: 'page:1:move',
            pageId: 1,
            pageEntry: wire.PageEntry(
              kind: wire.PageEntryKind.move,
              at: DateTime.utc(2026, 11, 6, 15),
              fromChatId: 3,
              toChatId: 9,
            ),
          ),
        );

        expect(item, isA<PageLine>());
        item as PageLine;
        expect(
          (item.entry.kind, item.entry.fromChat, item.entry.toChat),
          (PageEntryKind.move, const ChatId(3), const ChatId(9)),
        );
      },
    );

    test(
      "when it holds a line for the agent's reply, which the chat's own words say, "
      'then it draws nothing for it.',
      () {
        final item = itemOf(
          itemOfKind(wire.ChatItemKind.pageLine).copyWith(
            id: 'page:1:n2',
            pageId: 1,
            pageEntry: wire.PageEntry(
              id: 'n2',
              kind: wire.PageEntryKind.reply,
              at: DateTime.utc(2026, 11, 6, 14, 10),
              note: 'n1',
              text: 'An overlay, then, in v2.',
            ),
          ),
        );

        expect(item, isNull);
      },
    );
  });

  test(
    "Given P9's row, a question of the decisions page at the card's state, on the card, started by your note n1, "
    'when the app maps it, '
    'then the decision is on the page, with its state, its element and its note.',
    () {
      final decision = decisionOf(
        wire.Decision(
          id: 9,
          projectId: 3,
          topic: 'decisions-page',
          code: 'p9',
          chatId: 3,
          state: wire.DecisionState.waiting,
          kind: wire.DecisionKind.one,
          latestVersion: 1,
          folder: 'decisions/3/decisions-page/p9',
          openedAt: DateTime.utc(2026, 11, 6, 14, 20),
          pageAt: '#d-card',
          pageOn: '#dvCard',
          fromNote: 'n1',
        ),
      );

      expect(
        (
          decision?.onPage,
          decision?.pageAt,
          decision?.pageOn,
          decision?.fromNote,
        ),
        (true, '#d-card', '#dvCard', 'n1'),
      );
    },
  );
}
