import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show Decision;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/work.dart' show WorkRow;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NoteCard, PageSheet;
import 'package:ruddr_flutter/src/shell/thread_row.dart'
    show ThreadLines, ThreadRow;
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import 'decision_panel.dart' show wordsIn;
import 'files_fixtures.dart';
import 'keys.dart' show findTip;
import 'page_fixtures.dart';
import 'pages.dart';
import 'review_fixtures.dart';
import 'work_fixtures.dart';

// The same threads of yours on a page and on a file's lines (A498), and what
// each place says of them, on both devices: a page's margin and Files', and
// the phone's sheet over each.

/// Where a thread stands, as its agent and you left it.
enum Stands {
  /// Its agent answered you.
  waiting,

  /// Your words are its last, and its agent has them.
  answered,

  /// Your last words didn't go to its agent: on a page they wait for Send
  /// notes, on a file's lines the server refused them.
  notSent,

  /// Your last words went, and wait for its agent to take them: a page's
  /// alone here.
  queued,

  /// Your words are its last, and what it's on is gone from the page: a
  /// page's alone here.
  gone,

  /// Its agent answered, and it was resolved.
  resolved,
}

/// One of the threads: your first [words] in it, and where it [stands].
typedef Same = ({String words, Stands stands});

/// Your last words, not sent or queued, and its agent's answer, in those that
/// have them.
const _unsent = 'And on the phone?';
const _answer = 'It does now.';

/// When what a thread holds at [minute] was written.
DateTime _at(int minute) => DateTime(2026, 11, 6, 14, minute);

/// How many of [threads]' words their agent has taken, as their notes'
/// numbers and its answers' go, and how many went, those queued after them.
({int taken, int sent}) _upTo(List<Same> threads) =>
    (taken: 2 * threads.length, sent: 3 * threads.length);

/// What a page's view holds of [threads], each on what [on] gives for its
/// place among them: each note's own number, then its answer's; after them
/// all, yours that went and wait for its agent, then yours that didn't go.
List<PageEntry> _entriesOf(
  List<Same> threads,
  PageEntry Function(int index, String id, DateTime at, String words) on,
) {
  final (:taken, :sent) = _upTo(threads);
  return [
    for (final (index, same) in threads.indexed) ...[
      on(index, 'n${2 * index + 1}', _at(index), same.words),
      if (same.stands case Stands.waiting || Stands.resolved)
        PageEntry(
          kind: PageEntryKind.reply,
          at: _at(20 + index),
          id: 'n${2 * index + 2}',
          note: 'n${2 * index + 1}',
          words: _answer,
        ),
      if (same.stands case Stands.notSent || Stands.queued)
        PageEntry(
          kind: PageEntryKind.write,
          at: _at(40 + index),
          id: 'n${(same.stands == Stands.queued ? taken : sent) + index + 1}',
          note: 'n${2 * index + 1}',
          words: _unsent,
        ),
      if (same.stands == Stands.resolved)
        PageEntry(
          kind: PageEntryKind.resolve,
          at: _at(50 + index),
          note: 'n${2 * index + 1}',
          upTo: 2 * index + 1,
          byYou: true,
        ),
    ],
  ];
}

/// [threads] on the decisions page, each its element in turn down the page,
/// its notes going together, so that words wait for Send notes there, and
/// its [questions], P9 and P10 as they stand.
FakeBackend pageWith(
  List<Same> threads, {
  List<Decision> questions = const [],
}) {
  final (:taken, :sent) = _upTo(threads);
  final row = PagesPage.page.copyWith(
    notes: PageNotes.together,
    sentUpTo: sent,
    watchedUpTo: taken,
    seenVersion: 1,
  );
  final backend = PagesPage.backend(
    row: row,
    questions: questions,
    view: AgentPageView(
      page: PagesPage.id,
      version: 1,
      file: PagesPage.file,
      thread: _entriesOf(
        threads,
        (index, id, at, words) => PageEntry(
          kind: PageEntryKind.note,
          at: at,
          id: id,
          note: id,
          words: words,
          version: 1,
          path: '#rules > li:nth-child(${index + 1})',
          text: 'Rule ${index + 1}',
        ),
      ),
    ),
  );
  // Words that went are given to a live agent at once.
  if (threads.any((same) => same.stands == Stands.queued)) {
    backend
      ..notesHeldFor.add(PagesPage.chat.id)
      ..agentPages = [row];
  }
  return backend;
}

/// [threads] on the picker's lines in the review, each a line of its own in
/// turn from 42 down.
FakeBackend reviewWith(List<Same> threads) => ReviewPage.backend(
  row: ReviewPage.row.copyWith(sentUpTo: _upTo(threads).sent),
  view: ReviewPage.viewOf(
    _entriesOf(
      threads,
      (index, id, at, words) => PageEntry(
        kind: PageEntryKind.note,
        at: at,
        id: id,
        note: id,
        words: words,
        path: '${ReviewPage.picker}:${42 + index}',
        text: ReviewPage.pickerAtHead[41 + index],
        address: ReviewPage.second,
      ),
    ),
  ),
);

/// The web side of [pageWith]'s page, whose elements stand 60 points apart,
/// but for those gone from it.
FakePageWeb pageWebWith(List<Same> threads) => FakePageWeb()
  ..notePlaces.addAll({
    for (final (index, same) in threads.indexed)
      if (same.stands != Stands.gone)
        'n${2 * index + 1}': Rect.fromLTWH(24, 40 + 60.0 * index, 300, 22),
  })
  ..goneNotes.addAll({
    for (final (index, same) in threads.indexed)
      if (same.stands == Stands.gone) 'n${2 * index + 1}',
  });

/// [threads] on socket_path.dart's lines in kestrel's Files, each a line of
/// its own in turn down the file, told in another order than the lines'.
FakeBackend fileWith(List<Same> threads, {List<WorkRow> work = const []}) {
  DateTime at(int minute) => DateTime(2026, 11, 19, 14, minute);
  final notes = [
    for (final (index, same) in threads.indexed)
      ChatThread(
        id: ChatThreadId(60 + index),
        chat: CodeWork.designPages.id,
        number: 10 + index,
        topic: same.words,
        openedAt: at(59 - index),
        replies: switch (same.stands) {
          Stands.waiting || Stands.resolved => 1,
          Stands.answered ||
          Stands.notSent ||
          Stands.queued ||
          Stands.gone => 0,
        },
        lastAt: at(59 - index),
        lastByAgent: same.stands == Stands.waiting,
        yoursIn: true,
        waitsOnYou: same.stands == Stands.waiting,
        resolvedAt: same.stands == Stands.resolved ? CodeWork.now : null,
        resolvedByAgent: same.stands == Stands.resolved ? false : null,
        lines: (
          folder: CodeFiles.kestrel,
          path: CodeFiles.socketPath,
          first: index + 1,
          last: index + 1,
        ),
      ),
  ];
  return CodeFiles.backend(
    chats: CodeWork.chats,
    worktrees: CodeFiles.worktrees,
    files: CodeFiles.files,
    work: work,
    notes: notes,
    said: {
      for (final (index, same) in threads.indexed)
        notes[index].id: [
          YourMessage(id: 'y$index', at: at(0), text: same.words),
          if (same.stands case Stands.waiting || Stands.resolved)
            AgentMessage(id: 'a$index', at: at(1), text: _answer),
          if (same.stands == Stands.notSent)
            YourMessage(
              id: 'u$index',
              at: at(2),
              text: _unsent,
              sending: const Sending(behind: false, notSent: true),
            ),
        ],
    },
  );
}

/// The phone's sheet, over a page or a file.
Finder get anySheet => find.byType(PageSheet);

/// Presses Resolve, the server never answering, and lets the act pass its
/// wait.
Future<void> resolveLate(
  WidgetTester tester,
  FakeBackend backend,
  Finder within,
) async {
  final never = Completer<void>().future;
  backend
    ..notedAfter = never
    ..threadsAfter = never;
  await tester.tap(find.descendant(of: within, matching: findTip('Resolve')));
  await tester.pump();
  await tester.pump(Acts.wait);
  await letPageSettle(tester);
}

/// What the phone's sheet's rows say, in its order, each its words, where it
/// stands and a dot while it's unread, but for what it's on, which a page
/// names by its element and a file by its lines.
List<String> rowsSaid(WidgetTester tester) => [
  for (final element in find.byType(ThreadRow).evaluate())
    if (find.byElementPredicate((each) => each == element) case final row)
      [
        ...wordsIn(tester, row).where((words) => !words.startsWith('On “')),
        if (find
            .descendant(of: row, matching: find.byType(UnreadDot))
            .evaluate()
            .isNotEmpty)
          '•',
      ].join(' '),
];

/// What [margin]'s cards say, from its top down, each its first words, and
/// whether it says Not sent, Waits for Send notes or On its way.
List<String> cardsSaid(WidgetTester tester, Finder margin) {
  final cards = find.descendant(
    of: margin,
    matching: find.byWidgetPredicate(
      (widget) => widget is ThreadCard || widget is NoteCard,
    ),
  );
  final said = [
    for (final element in cards.evaluate())
      if (find.byElementPredicate((each) => each == element) case final card)
        (
          top: tester.getTopLeft(card).dy,
          words: [
            wordsIn(tester, card).first,
            for (final state in [
              'Not sent',
              'Waits for Send notes',
              'On its way',
            ])
              if (find
                  .descendant(
                    of: card,
                    matching: find.textContaining(state, findRichText: true),
                  )
                  .evaluate()
                  .isNotEmpty)
                state,
          ].join(' '),
        ),
  ]..sort((a, b) => a.top.compareTo(b.top));
  return [for (final card in said) card.words];
}

/// What every thread and question listed in [place] says ([ThreadLines]), a
/// margin's folded cards and a sheet's rows alike, by its words: its words,
/// where it stands, and a dot while it's unread; but for what it's on,
/// which a margin's card says only away from it.
List<String> linesSaid(WidgetTester tester, Finder place) => [
  for (final element
      in find
          .descendant(of: place, matching: find.byType(ThreadLines))
          .evaluate())
    if (find.byElementPredicate((each) => each == element) case final lines)
      [
        ...wordsIn(
          tester,
          lines,
        ).where((words) => words != (element.widget as ThreadLines).on),
        if (find
            .descendant(of: lines, matching: find.byType(UnreadDot))
            .evaluate()
            .isNotEmpty)
          '•',
      ].join(' / '),
]..sort();
