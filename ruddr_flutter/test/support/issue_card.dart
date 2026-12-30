import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/issues.dart' show ProjectIssue;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart' show KindTag;
import 'package:ruddr_flutter/src/shell/card_frame.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import 'fixtures.dart';
import 'issues.dart';
import 'pull_asks.dart' show HarborAsk;

// An issue's card in the chat Start gave it to (A688): the chats the tests of
// it start from, and what they read of one, on the desktop and the phone.

/// The card of harbor's #6021 in a chat, from Start pressed [ago] before the
/// drawing's time, as the server's records hold it.
IssueCard cliFlagCard({required Duration ago}) =>
    issueCardOf(HarborIssues.cliFlag, ago: ago);

/// The card of harbor's [issue] in a chat, as [cliFlagCard] is.
IssueCard issueCardOf(ProjectIssue issue, {required Duration ago}) => IssueCard(
  id: 'issue:21',
  at: HarborIssues.ago(ago),
  project: MadeUp.harbor.id,
  repository: 'harbor-dev/harbor',
  number: issue.number,
  title: issue.title,
);

/// harbor's issues, Release notes holding [talk], and a review's card in it
/// where [talk] has one of [HarborAsk.page]'s.
FakeBackend backendTalking(List<ThreadItem> talk) {
  final backend = HarborIssues.backend(
    threads: {HarborAsk.releaseNotes.id: talk},
  );
  if (talk.any((item) => item is PageCard)) {
    backend.agentPages = [
      ...backend.agentPages.where((page) => page.id != HarborAsk.page),
      HarborAsk.row.copyWith(chat: HarborAsk.releaseNotes.id),
    ];
  }
  return backend;
}

/// What the open chat draws, top to bottom: each card by its kind, what
/// follows it and its title, as `Issue #6021 The CLI…`, and each message by
/// its words.
List<String> chatRead(WidgetTester tester) {
  String words(Finder within) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: within, matching: find.byType(Text)),
    ))
      text.data ?? text.textSpan!.toPlainText(),
  ].join(' ');
  final read = <(double, String)>[
    for (final card in tester.widgetList<CardFrame>(
      _inThread(find.byType(CardFrame)),
    ))
      (
        tester.getTopLeft(find.byWidget(card)).dy,
        [
          card.kind,
          card.head,
          for (final span in card.title) span.toPlainText(),
        ].join(' ').replaceAll('  ', ' '),
      ),
    for (final bubble in tester.widgetList<BubbleView>(
      _inThread(find.byType(BubbleView)),
    ))
      (
        tester.getTopLeft(find.byWidget(bubble)).dy,
        switch (bubble.bubble.blocks.first) {
          YourMessage(:final text) || AgentMessage(:final text) => text,
          _ => words(find.byWidget(bubble)),
        },
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, words) in read) words];
}

/// The issue's card in the open chat, by the tag that says what it is.
Finder get issueCardInChat => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => widget is KindTag && widget.label == 'Issue',
  ),
  matching: find.byType(CardFrame),
);

/// The card's button that opens its issue.
Finder get openIssueButton =>
    find.descendant(of: issueCardInChat, matching: find.text('Open issue'));

Finder _inThread(Finder finder) =>
    find.descendant(of: find.byType(ThreadView), matching: finder);

/// The chat the last New coordinator of [backend] started.
ChatId startedIn(FakeBackend backend) =>
    backend.issueCoordinatorsStarted.last.$3;
