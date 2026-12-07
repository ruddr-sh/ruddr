import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/model/thread.dart' show PageLine;

import 'decision_fixtures.dart';
import 'fixtures.dart';
import 'page_fixtures.dart';
import 'review_fixtures.dart';

/// Design pages, whose agent answers your notes where they stand (S356;
/// design page 62, *Where its agent answered*): its review's card with
/// your note on the picker's lines 42 to 43, then the decisions page's card
/// with your note on its rule, and P8, whose thread holds your note on its
/// A and the patch it brought; none answered yet. Its agent's replies come
/// by the backend's own calls, at the times its clock tells. The words are
/// the fixtures' own, made up.
abstract final class AnsweredChat {
  static final chat = DecisionsPage.designPages;

  /// Your note's line on the decisions page in the chat, as it was sent.
  static final pageNoteLine = PageLine(
    id: 'page:1:n1',
    at: PagesPage.note.at,
    page: PagesPage.id,
    entry: PagesPage.note,
  );

  /// The agent's replies: on the review, on the decisions page and on P8.
  static final reviewReply = ReviewPage.reply.words!;
  static final pageReply = PagesPage.reply.words!;
  static final decisionReply = DecisionsPage.p8Reply.text!;

  /// A backend with Design pages as above, telling the times its replies
  /// come by [clock].
  static FakeBackend backend({required Clock clock}) => FakeBackend(
    chats: DecisionsPage.chats,
    projects: Projects.all,
    threads: {
      chat.id: [
        ReviewPage.card,
        ReviewPage.noteLine,
        PagesPage.card,
        pageNoteLine,
      ],
    },
    decisions: DecisionsPage.decisions,
    decisionViews: {
      ...DecisionsPage.views,
      DecisionsPage.p8.id: DecisionsPage.p8Patched,
    },
    pages: [ReviewPage.row.copyWith(sentUpTo: 9), PagesPage.page],
    pageViews: {
      ReviewPage.id: AgentPageView(
        page: ReviewPage.id,
        version: 0,
        file: '',
        thread: [ReviewPage.note],
      ),
      PagesPage.id: PagesPage.v1,
    },
    pageFiles: PagesPage.files,
    reviews: {ReviewPage.id: ReviewPage.reviewOf()},
    reviewFiles: {
      (ReviewPage.id, ReviewPage.picker, CodeSide.head):
          ReviewPage.pickerAtHead,
    },
    clock: clock,
  );
}
