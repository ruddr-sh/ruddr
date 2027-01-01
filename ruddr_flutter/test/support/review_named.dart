import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/work.dart'
    show WorkFolder, WorkKind, WorkRow, WorkWaits;
import 'package:ruddr_flutter/src/shell/card_frame.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';

/// Two reviews of one chat that read the same but for their repository and
/// their PR's number (L752): Design pages opened a PR in harbor and one in its
/// docs, both of the branch docs/safari-wasm, titled alike. Every name in them
/// is made up.
abstract final class TwinReviews {
  static final chat = DecisionsPage.designPages;

  static const title = 'docs: `wasm` in Safari';
  static const branch = 'docs/safari-wasm';

  static const harbor = PageId(71);
  static const docs = PageId(72);

  /// Review [id] on Design pages' chat, as the server names it: by
  /// [repository] and its PR's number [pull], or by neither from a server
  /// before L752; waiting on you for its agent's answer where it [waits].
  static AgentPage rowOf(
    PageId id, {
    required String topic,
    required String? repository,
    required int? pull,
    String title = title,
    bool waits = false,
  }) => AgentPage(
    id: id,
    project: Projects.kestrel.id,
    topic: topic,
    chat: chat.id,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: DateTime(2026, 11, 6, 13, 30 + id.value - harbor.value),
    title: title,
    reviewRepository: repository,
    reviewPull: pull,
    waitsOnYou: waits ? WorkWaits.answer : null,
    waitsOnYouSince: waits ? DateTime(2026, 11, 6, 14) : null,
    notes: PageNotes.together,
  );

  static final harborRow = rowOf(
    harbor,
    topic: 'pr-harbor-481',
    repository: 'harbor',
    pull: 481,
  );
  static final docsRow = rowOf(
    docs,
    topic: 'pr-harbor-docs-73',
    repository: 'harbor_docs',
    pull: 73,
  );

  /// The PR of [page], or its branch with no PR where [url] is null: one
  /// commit, [head], on [branch] against main.
  static Review reviewOf(
    PageId page, {
    required String head,
    required String? url,
    String? title = title,
  }) => Review(
    page: page,
    source: url == null ? ReviewSource.branch : ReviewSource.pr,
    url: url,
    title: title,
    branch: branch,
    baseBranch: 'main',
    base: '0a1b2c3d4e5f60718293a4b5c6d7e8f901234567',
    head: head,
    commits: [
      ReviewCommit(
        sha: head,
        subject: 'docs: Safari runs the build',
        at: DateTime(2026, 11, 6, 13),
        author: 'you',
      ),
    ],
    state: ReviewState(head: head),
  );

  static const harborHead = '74271bd0a1b2c3d4e5f60718293a4b5c6d7e8f90';
  static const docsHead = 'd97c006f5e4d3c2b1a09f8e7d6c5b4a392817065';

  static final harborReview = reviewOf(
    harbor,
    head: harborHead,
    url: 'https://github.com/harbor-dev/harbor/pull/481',
  );
  static final docsReview = reviewOf(
    docs,
    head: docsHead,
    url: 'https://github.com/harbor-dev/harbor_docs/pull/73',
  );

  /// Design pages holding [reviews], each by its row, with their cards in its
  /// chat, [lines] after them, and each PR's row in its Code.
  static FakeBackend backend(
    Map<AgentPage, Review> reviews, {
    List<ThreadItem> lines = const [],
  }) => FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      chat.id: [
        for (final row in reviews.keys)
          PageCard(id: 'page:${row.id.value}', at: row.openedAt!, page: row.id),
        ...lines,
      ],
    },
    decisions: DecisionsPage.decisions,
    decisionViews: DecisionsPage.views,
    pages: [...reviews.keys],
    pageViews: {
      for (final row in reviews.keys)
        row.id: AgentPageView(page: row.id, version: 0, file: ''),
    },
    work: {
      Projects.kestrel.id: [
        for (final MapEntry(key: row, value: review) in reviews.entries)
          if (row.reviewRepository case final repository?)
            WorkRow(
              key: 'pr:${row.id.value}',
              closes: const [],
              kind: WorkKind.pr,
              chat: chat.id,
              page: row.id,
              faces: [chat.id],
              folders: [WorkFolder(name: repository, branch: review.branch)],
              title: review.title,
              files: 1,
              added: 12,
              removed: 3,
              at: row.openedAt,
              group: ReviewGroup.toReview,
            ),
      ],
    },
    reviews: {
      for (final MapEntry(key: row, value: review) in reviews.entries)
        row.id: review,
    },
  );

  /// Both reviews.
  static FakeBackend both({List<ThreadItem> lines = const []}) =>
      backend({harborRow: harborReview, docsRow: docsReview}, lines: lines);
}

/// What each card of the open chat says it is, top to bottom: what its head
/// says beside Review, then the line under it.
List<(String, String)> reviewCardsRead(WidgetTester tester) => [
  for (final card
      in find.byType(CardFrame).evaluate().toList()
        ..sort((a, b) => _topOf(a).compareTo(_topOf(b))))
    (_headOf(card).text.toPlainText(), _titleOf(card)),
];

/// Whether [name], which the only card's head starts with, stands whole in
/// it: each of its letters drawn inside the head's room.
bool nameWhole(WidgetTester tester, String name) {
  final head = _headOf(find.byType(CardFrame).evaluate().single);
  final room = Offset.zero & head.size;
  return head.text.toPlainText().startsWith(name) &&
      Iterable<int>.generate(name.length).every((at) {
        final boxes = head.getBoxesForSelection(
          TextSelection(baseOffset: at, extentOffset: at + 1),
        );
        return boxes.isNotEmpty &&
            boxes.every((box) => room.contains(box.toRect().center));
      });
}

double _topOf(Element card) =>
    (card.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;

/// Open review on the card of the review named [name].
Finder openReviewOf(String name) => find.descendant(
  of: find.ancestor(
    of: find.textContaining(name, findRichText: true),
    matching: find.byType(CardFrame),
  ),
  matching: find.text('Open review'),
);

RenderParagraph _headOf(Element card) => _paragraphsOf(card)[1];

String _titleOf(Element card) => _paragraphsOf(card)[3].text.toPlainText();

/// A card's lines as it draws them: Review, its head, its time, its title.
List<RenderParagraph> _paragraphsOf(Element card) => [
  for (final text
      in find
          .descendant(
            of: find.byElementPredicate((element) => element == card),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is RichText &&
                  widget.text.toPlainText().trim().isNotEmpty,
            ),
          )
          .evaluate())
    text.renderObject! as RenderParagraph,
];
