import 'package:flutter/widgets.dart' show Size, Text;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/issues.dart' show ProjectIssue;
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance;
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueBar;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show IssuePageTools;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show railProvider;

import 'app.dart' show showChat;
import 'calls.dart' show containerOf;
import 'fixtures.dart';
import 'issue_card.dart';
import 'issues.dart';
import 'motion.dart';
import 'pull_asks.dart' show HarborAsk;
import 'pull_requests.dart' show buttonIn;

// An issue beside its chat, in the side panel (A752): Release notes, given
// one of harbor's by Start, its card in the chat, and what the tests press
// there.

/// Release notes with the card of harbor's [issue], given it an hour ago,
/// which [worksOn] it, as Release notes does; null for no chat, as Start's
/// Undo leaves it; the issue with as many [comments] by quayside.
FakeBackend backendGiven(
  ProjectIssue issue, {
  required ChatId? worksOn,
  int comments = 0,
}) {
  final post = HarborIssues.glanceOf(issue);
  return backendTalking([issueCardOf(issue, ago: const Duration(hours: 1))])
    ..tellIssue(
      MadeUp.harbor.id,
      IssueGlance(
        number: post.number,
        title: post.title,
        url: post.url,
        post: post.post,
        comments: [
          for (var nth = 1; nth <= comments; nth++)
            IssueComment(
              id: issue.number * 100 + nth,
              login: 'quayside',
              at: HarborIssues.ago(Duration(hours: 20, minutes: -nth)),
              body: 'Berth $nth drifts too.',
            ),
        ],
        login: post.login,
        chat: worksOn,
      ),
    );
}

/// Starts the app on [backend], in a [window] so big, else a desktop
/// drawing's, and opens Release notes from Chats.
Future<void> startOnReleaseNotes(
  WidgetTester tester,
  FakeBackend backend, {
  Size? window,
  List<Override> overrides = const [],
}) async {
  await startOnIssues(tester, backend, window: window, overrides: overrides);
  containerOf(tester).read(railProvider.notifier).showChats();
  await showChat(tester, HarborAsk.releaseNotes.id);
  await settle(tester);
}

/// Clicks Open issue on the card in the chat, and waits out what it moves.
Future<void> clickOpenIssue(WidgetTester tester) async {
  await tester.tap(openIssueButton);
  await settle(tester);
}

/// What the issue's bar names, as it's drawn there, but for its page's tools:
/// its number, and its title once that has come in beside it.
List<String> barNames(WidgetTester tester) => [
  for (final text
      in find
          .descendant(of: find.byType(IssueBar), matching: find.byType(Text))
          .evaluate())
    if (text.findAncestorWidgetOfExactType<IssuePageTools>() == null &&
        opacityOf(tester, find.byWidget(text.widget)) == 1)
      switch (text.widget) {
        final Text text => text.data ?? text.textSpan!.toPlainText(),
        _ => '',
      },
];

/// The issue's bar's button named [name], as the panel's Expand.
Finder inIssueBar(String name) => buttonIn(find.byType(IssueBar), name);

/// Clicks the issue's bar's button named [name], and waits out what it moves.
Future<void> clickInIssueBar(WidgetTester tester, String name) async {
  await tester.tap(inIssueBar(name));
  await settle(tester);
}
