import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/card_lines.dart';
import 'package:ruddr_flutter/src/shell/message_frame.dart' show MessageFrame;
import 'package:ruddr_flutter/src/shell/message_text.dart' show MessageLine;

import 'descendant.dart';
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';
import 'thread_fixtures.dart';

// Long threads at a glance (threads.md, *A long thread, at a glance*;
// thread-lines/p1 A), every word made up: one script of who says what, first
// to last, told as a note's thread in a review, as GitHub's or as a chat's,
// and what a card stands of it.

/// Words in a thread: yours, or its agent's or the reviewer's; and how many
/// pictures they carry.
typedef Said = ({bool yours, String words, int pictures});
Said you(String words, {int pictures = 0}) =>
    (yours: true, words: words, pictures: pictures);
Said them(String words) => (yours: false, words: words, pictures: 0);

/// Your ask for a draft for GitHub with no words of yours, which begins a
/// thread as a line that says so, no message.
const Said youAskForDraft = (yours: true, words: '', pictures: 0);

/// Words of two paragraphs, [first] and then more, which never fit a line.
String long(String first) => '$first\n\nThe picker keeps the model you pick.';

DateTime _at(int message) =>
    DateTime(2026, 11, 6, 13).add(Duration(minutes: 5 * message));

/// [said] as the thread of your note `n1` on the picker's lines 42 to 43, each
/// its own entry, `n1` on; or of its agent's own note, where that's who begins
/// it.
List<PageEntry> noteSaying(List<Said> said) => [
  for (final (at, (:yours, :words, :pictures)) in said.indexed)
    PageEntry(
      kind: switch ((at, yours)) {
        (0, true) => PageEntryKind.note,
        (0, false) => PageEntryKind.agentNote,
        (_, true) => PageEntryKind.write,
        (_, false) => PageEntryKind.reply,
      },
      at: _at(at),
      id: 'n${at + 1}',
      note: 'n1',
      words: words,
      images: [for (var n = 1; n <= pictures; n++) 'picture-$at-$n.png'],
      asksDraft: yours && words.isEmpty,
      path: at == 0 ? ReviewPage.note.path : null,
      text: at == 0 ? ReviewPage.note.text : null,
      address: at == 0 ? ReviewPage.second : null,
    ),
];

/// That you read your note `n1`'s thread up to its message [n], from 1.
PageEntry readUpTo(int n) =>
    PageEntry(kind: PageEntryKind.read, at: _at(n), note: 'n1', upTo: n);

/// Your login on GitHub, in a thread told by [gitHubPartsSaying].
const yourLogin = 'mkepler';

/// PR #212's own parts, with [said] as the comments of tvaldez's thread on the
/// picker's lines 42 to 43, yours by [yourLogin] and theirs by tvaldez.
ReviewGitHub gitHubPartsSaying(List<Said> said) => ReviewGitHub(
  login: yourLogin,
  talk: [PullReview.description],
  threads: [
    ReviewGitHubThread(
      id: PullReview.thread.id,
      path: PullReview.thread.path,
      line: PullReview.thread.line,
      startLine: PullReview.thread.startLine,
      side: PullReview.thread.side,
      commit: PullReview.thread.commit,
      comments: [
        for (final (at, (:yours, :words, pictures: _)) in said.indexed)
          ReviewGitHubComment(
            id: PullReview.thread.id + at,
            who: yours ? yourLogin : 'tvaldez',
            at: gitHubSaidAt(at + 1),
            body: words,
          ),
      ],
    ),
  ],
);

/// PR #212's review with [said] in tvaldez's thread ([gitHubPartsSaying]), the
/// first [seen] of them had in front of you, or none said to be, as by a server
/// from before A763.
Review gitHubReviewSaying(List<Said> said, {required int? seen}) =>
    PullReview.reviewOf(
      gitHubSeenAt: switch (seen) {
        null => null,
        0 => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        final seen => gitHubSaidAt(seen),
      },
      github: gitHubPartsSaying(said),
    );

/// When comment [n], from 1, of a thread told by [gitHubPartsSaying] came.
DateTime gitHubSaidAt(int n) => _at(n - 1);

/// [gitHubReviewSaying], with [here] as your note's thread in it, here only,
/// all sent.
FakeBackend gitHubSaying(
  List<Said> said, {
  List<Said> here = const [],
  int? seen,
}) => ReviewPage.backend(
  row: ReviewPage.row.copyWith(sentUpTo: here.length),
  review: gitHubReviewSaying(said, seen: seen),
  view: ReviewPage.viewOf([
    for (final entry in noteSaying(here))
      entry.kind == PageEntryKind.note
          ? PageEntry(
              kind: PageEntryKind.note,
              at: entry.at,
              id: entry.id,
              note: entry.note,
              words: entry.words,
              path: entry.path,
              github: PullReview.thread.id,
            )
          : entry,
  ]),
);

/// Design pages' thread that [said] tells, *The picker's pick*, which waits on
/// you: read, or up to its first [read] messages.
ChatThread chatThreadSaying(List<Said> said, {int? read}) => ChatThread(
  id: const ChatThreadId(80),
  chat: Threaded.chat.id,
  number: 80,
  topic: "The picker's pick",
  openedAt: Threaded.at(12, 0),
  byAgent: !said.first.yours,
  replies: said.length,
  lastAt: _saidAt(said.length - 1),
  lastByAgent: !said.last.yours,
  yoursIn: said.any((each) => each.yours),
  agentAt: _saidAt(said.lastIndexWhere((each) => !each.yours)),
  readAt: _saidAt((read ?? said.length) - 1),
  waitsOnYou: true,
  unread: read != null,
);

DateTime _saidAt(int message) =>
    Threaded.at(12, 0).add(Duration(minutes: 5 * message));

/// Design pages, with [thread]'s messages as [said] tells them.
ThreadedBackend chatSaying(ChatThread thread, List<Said> said) =>
    Threaded.backend()
      ..tellThread(thread)
      ..writeToThread(thread.id, [
        for (final (at, each) in said.indexed) saidInChat(at, each),
      ]);

/// [said] as message [at] of the thread [chatThreadSaying] makes, from 0.
ThreadItem saidInChat(int at, Said said) => said.yours
    ? YourMessage(
        id: 'said:$at',
        at: _saidAt(at),
        text: said.words,
        images: [for (var n = 1; n <= said.pictures; n++) 'picture-$at-$n.png'],
      )
    : AgentMessage(id: 'said:$at', at: _saidAt(at), text: said.words);

/// What [card] shows of its thread, top to bottom: each message whole as its
/// first words, `line` before one that stands as a line, `opened` before one
/// opened from its line, and the row of the oldest by its own.
List<String> standsIn(WidgetTester tester, Finder card) {
  final stands = [
    for (final each in descendant(
      of: card,
      matching: find.byWidgetPredicate(
        (widget) => widget is MessageFrame || widget is EarlierRow,
      ),
    ).evaluate())
      (top: tester.getTopLeft(itself(each)).dy, says: _standsAs(each)),
  ]..sort((one, other) => one.top.compareTo(other.top));
  return [for (final each in stands) each.says];
}

/// How many of [card]'s messages stand as lines.
int linesIn(WidgetTester tester, Finder card) =>
    standsIn(tester, card).where((each) => each.startsWith('line ')).length;

String _standsAs(Element each) => switch (each.widget) {
  EarlierRow(:final notes) => '${notes.length} earlier messages',
  MessageFrame(:final text) => [
    ?switch (each.findAncestorWidgetOfExactType<EarlierLine>()) {
      EarlierLine(open: true) => 'opened',
      EarlierLine() => 'line',
      null => null,
    },
    text.split('\n').first,
  ].join(' '),
  _ => throw StateError('no message'),
};

/// The line of [card]'s thread whose first words are [words], cut at one.
Finder earlierLine(Finder card, String words) => descendant(
  of: card,
  matching: find.descendant(
    of: find.byType(EarlierLine),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is MessageLine && widget.text.split('\n').first == words,
    ),
  ),
);

/// The message of [card]'s thread opened from its line, whose words are
/// [words], on the first of its lines.
Finder openedIn(Finder card, String words) => descendant(
  of: card,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is EarlierLine && widget.open && widget.note.words == words,
  ),
);

/// The first of the words of [card]'s message that starts with [words], on its
/// line or once opened, and in both while the one fades into the other.
Finder firstWordsIn(Finder card, String words) => descendant(
  of: card,
  matching: find.textContaining(words, findRichText: true),
).first;

/// The row of [card]'s oldest messages.
Finder rowIn(Finder card) =>
    descendant(of: card, matching: find.byType(EarlierRow));

/// Clicks the first line of [message], a message opened from its line, or the
/// row of the oldest.
Future<void> clickFirstLine(WidgetTester tester, Finder message) =>
    tester.tapAt(tester.getTopLeft(message) + const Offset(40, 12));

/// A thread of five messages: your note, two answers of its agent's, then
/// your last question and its answer.
final fiveSaid = [
  you('Return before keeping it?'),
  them(
    'Yes: a second pick of the model you have keeps nothing. It returns '
    'before it writes, so the list never flickers and the file on disk stays '
    'as it was.\n\n'
    'The one case left is a model that leaves the list while it is picked: '
    'the picker then keeps the last one it knew.',
  ),
  them(
    'The model that leaves the list is tested too, in v2: its row goes, and '
    'the picker still names it until you pick another one.\n\n'
    'The test fails before the mend.',
  ),
  you('And when the list is empty?'),
  them('It never is: the model in use is always on it.'),
];

/// A thread of eleven, whose four oldest stand in one row.
final elevenSaid = [
  ...fiveSaid.take(2),
  you(
    'Fine. Say that last part in its doc, since whoever reads the picker '
    'first will ask why it keeps a model that the list no longer has.\n\n'
    'And test it.',
  ),
  them(
    'Said in its doc, and tested with a model taken off the list while its '
    'row is picked.\n\nThe test fails before the mend.',
  ),
  you(
    'Good. Does it also hold for the effort, which the same row keeps beside '
    'the model?\n\nThey read as one pick.',
  ),
  them(
    'It does now. The two go as one, so a pick of the same model with '
    'another effort is still kept.\n\nThat was a fault of its own.',
  ),
  you(
    'Then name it in the change, as whoever had it will look for it by what '
    'they saw.\n\nOne line is enough.',
  ),
  them(
    'Named: "Picking another effort for the same model is kept."\n\nIt is in '
    'v3.',
  ),
  them('v3 is ready, its tests green.'),
  ...fiveSaid.skip(3),
];
