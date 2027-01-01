import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueReplyCard, PostReplyButton;
import 'package:ruddr_flutter/src/shell/review_post.dart' show GoesAs;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import 'motion.dart' show drawnOpacityOf;

// Your reply to an issue, or your comment on a pull request, posted at once
// (A804): from the card it waits on, and from the box on Comment.

/// The card your reply waits on, its Post reply, and the box's button that
/// posts, whatever it says.
Finder get replyCard => find.byType(IssueReplyCard);
Finder get postOnCard =>
    find.descendant(of: replyCard, matching: find.byType(PostReplyButton));
Finder get postInBox => find.descendant(
  of: find.byType(IssueBox),
  matching: find.byType(PostReplyButton),
);

/// Holds GitHub's answer to [backend]'s next Post of a reply until the
/// completer it gives completes, or the test ends.
Completer<void> holdPost(FakeBackend backend) =>
    holdNext(backend.issuePostsWait);

/// Holds what [waits] lists the waits of, one of [FakeBackend]'s, as
/// [FakeBackend.issueRepliesWait], until the completer it gives completes, or the
/// test ends.
Completer<void> holdNext(List<Future<void>> waits) {
  final held = Completer<void>();
  addTearDown(() {
    if (!held.isCompleted) held.complete();
  });
  waits.add(held.future);
  return held;
}

/// Loses the server's answers to the next [count] of what [waits] lists the
/// waits of, one of [FakeBackend]'s, as [FakeBackend.gitHubWordsWait].
void loseNext(List<Future<void>> waits, {required int count}) {
  for (var lost = 0; lost < count; lost++) {
    waits.add(Future.error(StateError('The connection dropped.'))..ignore());
  }
}

/// The words of each reply that reached GitHub, in order.
List<String> repliesPosted(FakeBackend backend) => [
  for (final (_, _, words) in backend.issueRepliesPosted) words,
];

/// Whether the one button at [button], or in it, takes a press.
bool takesPress(WidgetTester tester, Finder button) => switch (tester.widget(
  find.descendant(
    of: button,
    matching: find.byWidgetPredicate(
      (widget) => widget is Button || widget is IconButtonGhost,
    ),
    matchRoot: true,
  ),
)) {
  Button(:final onPressed) => onPressed != null,
  IconButtonGhost(:final onPressed) => onPressed != null,
  _ => throw StateError('No button.'),
};

/// How your reply's card stands: whether its words, [words], are dimmed, as
/// what's on its way is, and which of its buttons take a press.
({bool dimmed, String presses}) cardStands(WidgetTester tester, String words) =>
    (
      dimmed:
          drawnOpacityOf(
            tester,
            find.descendant(
              of: replyCard,
              matching: find.text(words, findRichText: true),
            ),
          ) ==
          PendingDim.dim,
      presses: [
        for (final label in ['Edit', 'Delete'])
          if (takesPress(tester, _iconOn(label))) label,
        if (takesPress(tester, postOnCard)) 'Post reply',
      ].join(', '),
    );

/// The card's icon button that says [label].
Finder _iconOn(String label) => find.descendant(
  of: replyCard,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// Who your words go as, before what posts them in [place], the card or the
/// box: what it reads, whether … cuts it, and whether it ends before the
/// button, which stands whole in [place], in its line.
({String says, bool cut, bool before, bool level}) goesAsIn(
  WidgetTester tester,
  Finder place,
) {
  final says = find.descendant(
    of: find.descendant(of: place, matching: find.byType(GoesAs)),
    matching: find.textContaining('As '),
  );
  final button = tester.getRect(
    find.descendant(of: place, matching: find.byType(PostReplyButton)),
  );
  final read = tester.getRect(says);
  final whole = tester.getRect(place);
  return (
    says: tester.widget<Text>(says).data!,
    cut: tester
        .renderObject<RenderParagraph>(
          find.descendant(of: says, matching: find.byType(RichText)),
        )
        .didExceedMaxLines,
    before: read.right <= button.left && button.right <= whole.right,
    level: (read.center.dy - button.center.dy).abs() < 1,
  );
}
