import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NoteCard, PageSheet, SheetRow;
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import 'decision_panel.dart' show wordsIn;
import 'files_fixtures.dart';
import 'keys.dart' show findTip;
import 'page_fixtures.dart';
import 'pages.dart';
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

  /// Your last words didn't go to its agent.
  notSent,

  /// Its agent answered, and it was resolved.
  resolved,
}

/// One of the threads: your first [words] in it, and where it [stands].
typedef Same = ({String words, Stands stands});

/// Your words that didn't go, and its agent's answer, in those that have them.
const _unsent = 'And on the phone?';
const _answer = 'It does now.';

/// [threads] on the decisions page, each its element in turn down the page,
/// its notes going together, so that words wait for Send notes there.
FakeBackend pageWith(List<Same> threads) {
  DateTime at(int minute) => DateTime(2026, 11, 6, 14, minute);
  // Each note's own number, then its answer's, and yours that didn't go
  // after them all.
  final numbers = [for (final index in threads.indexed) 2 * index.$1 + 1];
  final sent = 2 * threads.length;
  return PagesPage.backend(
    row: PagesPage.page.copyWith(
      notes: PageNotes.together,
      sentUpTo: sent,
      watchedUpTo: sent,
      seenVersion: 1,
    ),
    view: AgentPageView(
      page: PagesPage.id,
      version: 1,
      file: PagesPage.file,
      thread: [
        for (final (index, same) in threads.indexed) ...[
          PageEntry(
            kind: PageEntryKind.note,
            at: at(index),
            id: 'n${numbers[index]}',
            note: 'n${numbers[index]}',
            words: same.words,
            version: 1,
            path: '#rules > li:nth-child(${index + 1})',
            text: 'Rule ${index + 1}',
          ),
          if (same.stands case Stands.waiting || Stands.resolved)
            PageEntry(
              kind: PageEntryKind.reply,
              at: at(20 + index),
              id: 'n${numbers[index] + 1}',
              note: 'n${numbers[index]}',
              words: _answer,
            ),
          if (same.stands == Stands.notSent)
            PageEntry(
              kind: PageEntryKind.write,
              at: at(40 + index),
              id: 'n${sent + index + 1}',
              note: 'n${numbers[index]}',
              words: _unsent,
            ),
          if (same.stands == Stands.resolved)
            PageEntry(
              kind: PageEntryKind.resolve,
              at: at(50 + index),
              note: 'n${numbers[index]}',
              upTo: numbers[index],
              byYou: true,
            ),
        ],
      ],
    ),
  );
}

/// The web side of [pageWith]'s page, whose elements stand 60 points apart.
FakePageWeb pageWebWith(List<Same> threads) =>
    FakePageWeb()
      ..notePlaces.addAll({
        for (final (index, _) in threads.indexed)
          'n${2 * index + 1}': Rect.fromLTWH(24, 40 + 60.0 * index, 300, 22),
      });

/// [threads] on socket_path.dart's lines in kestrel's Files, each a line of
/// its own in turn down the file, told in another order than the lines'.
FakeBackend fileWith(List<Same> threads) {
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
          Stands.answered || Stands.notSent => 0,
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
  for (final element in find.byType(SheetRow).evaluate())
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
/// whether it says Not sent or On its way.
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
            for (final state in ['Not sent', 'On its way'])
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
