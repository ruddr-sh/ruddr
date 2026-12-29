import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/github_words.dart' show NamesYourFolder;

import 'fixtures.dart';
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';

// What a place that posts on GitHub says of a folder on your computer its
// words name (L649), as the tests of the desktop and of the phone read it.

/// The lines on show that say so.
Finder get folderLine => find.descendant(
  of: find.byType(NamesYourFolder),
  matching: find.byType(Text),
);

/// What each of them reads, whole.
List<String> folderLinesRead(WidgetTester tester) => [
  for (final line in tester.widgetList<Text>(folderLine)) line.data!,
];

/// PR #212's review, whose Post sheet reads: a comment on lines, a reply
/// and a summary, as given (mechanics only).
FakeBackend reviewSending({
  String comment = 'Watch the pick here?',
  String reply = 'It returns first.',
  String summary = 'The pick reads well.',
}) => PullReview.backend(
  thread: [ReviewPage.note, PullReview.lineDrafted],
  sheet: PullReview.sheetOf(
    comments: [
      ReviewPostComment(
        note: 'n1',
        path: ReviewPage.picker,
        line: 13,
        side: CodeSide.head,
        body: comment,
      ),
    ],
    replies: [
      ReviewPostReply(
        note: 'n11',
        to: 501,
        path: ReviewPage.picker,
        line: 43,
        body: reply,
      ),
    ],
    summary: summary,
  ),
);

/// The chats at rest, [on] with a repository on GitHub and one note,
/// [title] over [text] (mechanics only).
FakeBackend noteOnGitHub(
  Project on, {
  required String title,
  required String text,
}) => FakeBackend(
  chats: ChatState.atRest,
  projects: [
    for (final each in ProjectState.projects)
      each.id == on.id
          ? Project(
              id: on.id,
              name: on.name,
              folder: on.folder,
              palette: on.palette,
              gitHub: 'ruddr-sh/ruddr',
            )
          : each,
  ],
  notes: {
    on.id: [Note(id: 'n-folder', project: on.id, title: title, text: text)],
  },
);
