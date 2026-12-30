import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/pull_request.dart' show IssueGlance;

import 'fixtures.dart';
import 'issue_threads.dart';
import 'issues.dart';
import 'pull_asks.dart' show HarborAsk;

// harbor's #6150, given to Release notes, with your note on quayside's
// comment and its agent's answer (A751), as a chat's bar and its line lead to
// it.

/// #6150's page, whose notes are yours on it, by what Release notes calls it:
/// on its chip and in your note's line.
final PageId issuePage = FakeBackend.issuePageOf(number);
const issueCalled = 'Issue harbor 6150';

/// harbor's issues, #6150, as [issue] has it when given, given to Release
/// notes, your [note] on quayside's comment there, or on the comment at [path],
/// and its agent's [answer], which you haven't read; and [others] of your notes
/// after it, each by its comment's path.
Future<FakeBackend> backendAnswering({
  required String note,
  required String answer,
  String path = commentPath,
  IssueGlance? issue,
  Map<String, String> others = const {},
}) async {
  final backend = HarborIssues.backend();
  if (issue != null) backend.tellIssue(MadeUp.harbor.id, issue);
  await backend.giveIssue(
    MadeUp.harbor.id,
    number,
    HarborAsk.releaseNotes.id,
    'Work on it.',
  );
  await backend.openIssue(MadeUp.harbor.id, number);
  for (final (path, words) in [
    (path, note),
    ...others.entries.map((each) => (each.key, each.value)),
  ]) {
    await backend.noteOnPage(
      issuePage,
      version: 1,
      path: path,
      text: path,
      address: '',
      words: words,
    );
  }
  backend.replyInPageNote(issuePage, 'n1', answer);
  return backend;
}

/// Your note's line in the chat, whose middle is what it's on.
Finder get noteLine =>
    find.textContaining('Your note on $issueCalled', findRichText: true).last;
