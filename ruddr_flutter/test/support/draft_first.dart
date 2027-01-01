import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';

// A thread of a PR's review whose agent drafted a comment for GitHub on its lines
// (L736; thread-apart/p1 A), as the desktop's cards and the phone's sheet draw it.

/// What stands down such a thread, by its words: GitHub's card, whose draft it
/// is, then your talk's.
const draftHead = 'drafted by Design pages · ';
const draftWords = 'Return before keeping it, so a second pick keeps nothing.';
const talkHead = 'Your talk';
const hereOnly = 'Here only';
const agentWords = 'Every pick writes the settings file.';
const boxHint = 'Write a note for Design pages';

/// What your talk's card is called folded to its line, and what a screen reader
/// hears it named, open or folded (L770).
const talkFolded = 'You and Design pages';
const talkHeard = 'Your talk with Design pages, here only';

/// Design pages' own note on the picker's lines 42 to 43 of PR #212, and
/// with [drafted] the comment it drafted there for GitHub.
FakeBackend agentNoted({required bool drafted}) => PullReview.backend(
  thread: [
    PageEntry(
      kind: PageEntryKind.agentNote,
      at: DateTime(2026, 11, 23, 11),
      id: 'n1',
      note: 'n1',
      words: agentWords,
      path: '${ReviewPage.picker}:42-43',
      byChat: ReviewPage.chat.id,
      address: ReviewPage.second,
    ),
    if (drafted)
      PageEntry(
        kind: PageEntryKind.draft,
        at: DateTime(2026, 11, 23, 11, 4),
        id: 'n2',
        note: 'n1',
        words: draftWords,
      ),
  ],
  github: PullReview.githubOf(threads: const []),
);

/// The note as page 141 draws it (`#card-a`): its agent's words, and the
/// comment for GitHub it drafted, as you edited it where it's [byYou].
FakeBackend asPage141({required bool byYou}) => PullReview.backend(
  thread: [
    PageEntry(
      kind: PageEntryKind.agentNote,
      at: DateTime(2026, 11, 23, 11),
      id: 'n1',
      note: 'n1',
      words:
          '**Every pick writes the settings file,** a second one of the same model too.\n\n'
          "The draft suggests returning first. I haven't measured the write, so I wrote it as a question.",
      path: '${ReviewPage.picker}:42-43',
      byChat: ReviewPage.chat.id,
      address: ReviewPage.second,
    ),
    PageEntry(
      kind: PageEntryKind.draft,
      at: DateTime(2026, 11, 23, 11, 4),
      id: 'n2',
      note: 'n1',
      words:
          'Suggestion: could this return early when the model is picked already?\n\n'
          'Each pick writes the settings file. Returning before `_keep` saves the second write, and the tests on a pick still hold.',
      byYou: byYou,
    ),
  ],
  github: PullReview.githubOf(threads: const []),
);

/// What page 141 has you writing in its box.
const writing141 =
    'Can this even happen? The list closes on the first pick, so I never saw a second one.';

/// Those of [words] that show in [place], from the top down.
List<String> downIn(WidgetTester tester, Finder place, List<String> words) {
  final tops = {
    for (final each in words)
      if (find
              .descendant(
                of: place,
                matching: find.textContaining(each, findRichText: true),
              )
              .evaluate()
              .firstOrNull
          case final shown?)
        each: tester.getTopLeft(find.byElementPredicate((e) => e == shown)).dy,
  };
  return tops.keys.toList()..sort((a, b) => tops[a]!.compareTo(tops[b]!));
}
