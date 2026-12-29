import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard, SheetNav;
import 'package:ruddr_flutter/src/shell/thread_row.dart'
    show ThreadLines, ThreadRow;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetTitle;

import '../phone/files_test.dart' show inFileScreen, showFilesOnPhone;
import '../phone/review_phone_test.dart' show phoneThreads;
import '../support/app.dart' show showChat;
import '../support/decision_panel.dart' show wordsIn;
import '../support/files_fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import 'files_test.dart' show showKestrelFiles, socketPathRows;
import 'page_settled_questions_test.dart' show p9Settled;
import 'page_stands_for_questions_test.dart' show answeredA;

// A page's threads are one list, on the desktop and the phone (AGENTS.md,
// Code: what differs is the layout; A500): its margin and its sheet over it
// say the same of each thread and each question, under the same filter, with
// the same count. A thread opened stands in one frame in the phone's sheet,
// over a page, a file or a review's code (A534), with its card's words.

/// Six threads down the page, one of each standing, the second of which you
/// resolve as its last act.
const six = <Same>[
  (words: 'Which chats wait on you?', stands: Stands.waiting),
  (words: 'The bar jumps as it opens.', stands: Stands.answered),
  (words: 'Say who is typing.', stands: Stands.notSent),
  (words: 'Keep the dates short.', stands: Stands.queued),
  (words: 'Align the second row.', stands: Stands.gone),
  (words: 'Round the corners.', stands: Stands.resolved),
];

/// Two threads, on a page, on a file's lines or on a review's, the first's
/// agent answered, the second's last words not sent.
const two = <Same>[
  (words: 'Which chats wait on you?', stands: Stands.waiting),
  (words: 'Say who is typing.', stands: Stands.notSent),
];

/// Opens the decisions page on the phone, on [backend], its sheet on the list
/// of its threads, [two].
Future<void> openList(WidgetTester tester, FakeBackend backend) async {
  await startPhoneWithPage(tester, backend, pageWebWith(two));
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
}

/// What the page's list says of [six], P9 settled on A and P10 open, the
/// second's Resolve on its way past its wait.
const said = (
  head: 'Threads 5',
  filters: 'Open Resolved All',
  open: [
    'Align the second row.',
    'Keep the dates short. / Queued',
    'P10 · What does the built list show? / Waits on you',
    'Say who is typing. / Not sent',
    'Which chats wait on you? / 1 reply',
  ],
  resolved: [
    'P9 · Where does Try it open? / Settled · A',
    'Round the corners. / 1 reply',
    'The bar jumps as it opens. / On its way',
  ],
);

/// Opens the thread of [words], one of [threads] on the decisions page, whole
/// in the phone's sheet over it. Its backend.
Future<FakeBackend> openOverPage(
  WidgetTester tester,
  List<Same> threads,
  String words,
) async {
  final backend = pageWith(threads);
  await startPhoneWithPage(tester, backend, pageWebWith(threads));
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await openThreads(tester);
  await tester.tap(find.descendant(of: anySheet, matching: find.text(words)));
  await letPageSettle(tester);
  return backend;
}

/// Opens the thread of [words], one of [threads] on socket_path.dart, whole
/// in the phone's sheet over it. Its backend.
Future<FakeBackend> openOverFile(
  WidgetTester tester,
  List<Same> threads,
  String words,
) async {
  final backend = fileWith(threads);
  await showFilesOnPhone(tester, backend);
  await openInTree(tester, socketPathRows);
  await tester.tap(inFileScreen(findTip('Threads')));
  await letPageSettle(tester);
  await tester.tap(fileThreadRow(words));
  await letPageSettle(tester);
  return backend;
}

/// Opens the thread of [words], one of [threads] on the review's picker,
/// whole in the phone's sheet over its code. Its backend.
Future<FakeBackend> openOverReview(
  WidgetTester tester,
  List<Same> threads,
  String words,
) async {
  final backend = reviewWith(threads);
  await openReviewOnPhone(tester, backend);
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
  await tester.tap(
    inReviewList(find.textContaining(words, findRichText: true)),
  );
  await letPageSettle(tester);
  return backend;
}

/// Where the parts of the thread whole in the phone's sheet stand, from its
/// head's top left: ‹ Threads, ‹, › and Resolve by their middles, and the
/// room beside its box, on its left and its right.
({Offset threads, Offset before, Offset after, Offset resolve, Offset box})
partsIn(WidgetTester tester) {
  Finder within(Finder finder) =>
      find.descendant(of: anySheet, matching: finder);
  final head = tester.getRect(within(find.byType(SheetNav)));
  Offset middleOf(Finder part) {
    final at = tester.getCenter(within(part)) - head.topLeft;
    return Offset(at.dx.roundToDouble(), at.dy.roundToDouble());
  }

  final box = tester.getRect(within(find.byType(MessageBox)));
  return (
    threads: middleOf(find.bySemanticsLabel('Back to the threads')),
    before: middleOf(findTip('The thread before')),
    after: middleOf(findTip('The thread after')),
    resolve: middleOf(findTip('Resolve')),
    box: Offset(
      (box.left - head.left).roundToDouble(),
      (head.right - box.right).roundToDouble(),
    ),
  );
}

/// The one thread's card whole, a page's, a review's or a file's, in [place].
Finder cardWhole(Finder place) => find.descendant(
  of: place,
  matching: find.byWidgetPredicate(
    (widget) =>
        (widget is NoteCard && widget.look == ThreadCardLook.whole) ||
        (widget is ThreadCard && widget.look == ThreadCardLook.whole),
  ),
);

/// What [two]'s first says whole, on the page, on the file and on the review.
const wholeOnPage =
    'On “Rule 1” · its start · 14:00 / Which chats wait on you? / Design pages · 14:20 / It does now. / Reply…';
const wholeOnFile =
    'Which chats wait on you? / 1 reply · 14:59 / On “socket_path.dart 1” / Design pages · 14:01 / It does now. / Reply in Which chats wait on you?… / Design pages / answers: it works in this folder';
const wholeOnReview =
    'On “picker.dart 42” · 14:00 / Which chats wait on you? / Design pages · 14:20 / It does now. / Write a note for Design pages';

/// What [place] says as it lists the page's threads: its [head]'s title and
/// count, its filters, and its lines under Open, then under Resolved.
Future<
  ({String head, String filters, List<String> open, List<String> resolved})
>
saidIn(WidgetTester tester, Finder place, {required Finder head}) async {
  Finder within(Finder finder) => find.descendant(of: place, matching: finder);
  // Its Threads and count, a margin's in two texts; Send notes stands after
  // them in a sheet's.
  final title = wordsIn(
    tester,
    head,
  ).join(' ').replaceAll('  ', ' ').split(' Send').first;
  final filters = wordsIn(
    tester,
    within(find.byType(ThreadsFilterTabs)),
  ).join(' ');
  final open = linesSaid(tester, place);
  await tester.tap(within(find.text(ThreadsFilter.resolved.label)));
  await letPageSettle(tester);
  return (
    head: title,
    filters: filters,
    open: open,
    resolved: linesSaid(tester, place),
  );
}

/// The questions [place] lists with their icon in the accent, by their words,
/// from its top down: each the one its icon stands level with.
List<String> inAccent(WidgetTester tester, Finder place) {
  final accent = Palette.of(tester.element(place)).accent;
  Finder within(Finder finder) => find.descendant(of: place, matching: finder);
  return [
    for (final icon in within(
      find.byWidgetPredicate(
        (widget) =>
            widget is Glyph &&
            widget.data == Glyphs.decide &&
            widget.color == accent,
      ),
    ).evaluate())
      for (final lines in within(find.byType(ThreadLines)).evaluate())
        if (_rectOf(lines).inflate(1).top <= _rectOf(icon).center.dy &&
            _rectOf(icon).center.dy <= _rectOf(lines).inflate(1).bottom)
          (lines.widget as ThreadLines).text,
  ];
}

Rect _rectOf(Element element) {
  final box = element.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

void main() {
  readsSemantics();

  group(
    'Given the decisions page with a thread answered, one to resolve, one with words not sent, one queued, one gone from it and one resolved, P9 settled and P10 open,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pageWith(six, questions: [p9Settled, PagesPage.p10]),
      );

      testWidgets(
        "when its threads show in the desktop's margin and the second is resolved, the server silent past its wait, "
        'then the margin counts the five open, filters them, and says each on its lines.',
        (tester) async {
          await startWithPage(tester, backend, pageWebWith(six));
          await openPageExpanded(tester);
          await openThreads(tester);
          final second = find.descendant(
            of: theMargin,
            matching: find.ancestor(
              of: find.text(six[1].words),
              matching: find.byType(NoteCard),
            ),
          );
          await tester.tap(second);
          await letPageSettle(tester);
          await resolveLate(tester, backend, second);

          final margin = await saidIn(
            tester,
            theMargin,
            head: find.descendant(
              of: theMargin,
              matching: find.byType(MarginHead),
            ),
          );

          expect(margin.toString(), said.toString());
        },
      );

      testWidgets(
        "when its threads show in the phone's sheet and the second is resolved, the server silent past its wait, "
        'then the sheet counts the five open, filters them, and says each on its lines.',
        (tester) async {
          await startPhoneWithPage(tester, backend, pageWebWith(six));
          await showChat(tester, PagesPage.chat.id);
          await tester.tap(find.text('Open page'));
          await letPageSettle(tester);
          await backToTheList(tester);
          await tester.tap(
            find.descendant(of: anySheet, matching: find.text(six[1].words)),
          );
          await letPageSettle(tester);
          await resolveLate(tester, backend, anySheet);

          final sheet = await saidIn(
            tester,
            anySheet,
            head: find.byType(SheetTitle),
          );

          expect(sheet.toString(), said.toString());
        },
      );
    },
  );

  group(
    'Given the decisions page with a thread answered and one with words not sent, P9 answered with A and waiting on its agent, and P10 waiting on you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pageWith(
          two,
          questions: [answeredA(PagesPage.p9), PagesPage.p10],
        ),
      );

      testWidgets("when its threads show in the desktop's margin, "
          'then P10 alone has its icon in the accent.', (tester) async {
        await startWithPage(tester, backend, pageWebWith(two));
        await openPageExpanded(tester);
        await openThreads(tester);

        expect(inAccent(tester, theMargin), [PagesPage.p10Question]);
      });

      testWidgets("when its threads show in the phone's sheet, "
          'then P10 alone has its icon in the accent.', (tester) async {
        await openList(tester, backend);

        expect(inAccent(tester, anySheet), [PagesPage.p10Question]);
      });

      testWidgets(
        "when its threads show in the phone's sheet, "
        'then each row tells a screen reader its words, where it stands and what it is on.',
        (tester) async {
          await openList(tester, backend);

          expect(
            [
              for (final row in find.byType(ThreadRow).evaluate())
                tester
                    .getSemantics(
                      find.byElementPredicate((each) => each == row),
                    )
                    .label,
            ],
            [
              'P9 · Where does Try it open?\nAnswered A\nFrom the card · waits on Design pages',
              'P10 · What does the built list show?\nWaits on you\nTry it',
              'Which chats wait on you?\n1 reply\nOn “Rule 1” · its start',
              'Say who is typing.\nNot sent\nOn “Rule 2” · its start',
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given the same two threads on a page, on a file's lines and on a review's, "
    "when each one's first is opened whole in the phone's sheet, "
    'then each sheet has ‹ Threads, ‹, ›, Resolve and its box in the same places (A534).',
    (tester) async {
      await openOverPage(tester, two, two[0].words);
      final overPage = partsIn(tester);
      await tester.pumpWidget(const SizedBox());
      await openOverFile(tester, two, two[0].words);
      final overFile = partsIn(tester);
      await tester.pumpWidget(const SizedBox());
      await openOverReview(tester, two, two[0].words);
      final overReview = partsIn(tester);

      expect(
        (file: overFile, review: overReview),
        (file: overPage, review: overPage),
      );
    },
  );

  group('Given two threads on the decisions page, the first answered,', () {
    testWidgets("when the first is opened whole in the desktop's margin, "
        'then its card says its words, its answer and its box.', (
      tester,
    ) async {
      await startWithPage(tester, pageWith(two), pageWebWith(two));
      await openPageExpanded(tester);
      await openThreads(tester);
      await tester.tap(
        find.descendant(of: theMargin, matching: find.text(two[0].words)),
      );
      await letPageSettle(tester);

      expect(wordsIn(tester, cardWhole(theMargin)).join(' / '), wholeOnPage);
    });

    testWidgets("when the first is opened whole in the phone's sheet, "
        'then it says what its card in the margin does.', (tester) async {
      await openOverPage(tester, two, two[0].words);

      expect(wordsIn(tester, cardWhole(anySheet)).join(' / '), wholeOnPage);
    });
  });

  group("Given two threads on a file's lines, the first answered,", () {
    testWidgets("when the first is opened whole in the desktop's margin, "
        'then its card says its words, its answer and its box.', (
      tester,
    ) async {
      await showKestrelFiles(tester, fileWith(two));
      await openInTree(tester, socketPathRows);
      await tester.tap(
        find.descendant(of: filesMargin, matching: find.text(two[0].words)),
      );
      await letPageSettle(tester);

      expect(wordsIn(tester, cardWhole(filesMargin)).join(' / '), wholeOnFile);
    });

    testWidgets("when the first is opened whole in the phone's sheet, "
        'then it says what its card in the margin does.', (tester) async {
      await openOverFile(tester, two, two[0].words);

      expect(wordsIn(tester, cardWhole(anySheet)).join(' / '), wholeOnFile);
    });
  });

  group("Given two threads on a review's lines, the first answered,", () {
    testWidgets(
      "when the first is opened whole under its line in the desktop's code, "
      'then its card says its words, its answer and its box.',
      (tester) async {
        await startWithReview(tester, reviewWith(two));
        await openReviewOnFile(tester, 'picker.dart');
        await openWhole(tester, noteCardOf('n1'));

        expect(wordsIn(tester, noteCardOf('n1')).join(' / '), wholeOnReview);
      },
    );

    testWidgets("when the first is opened whole in the phone's sheet, "
        'then it says what its card under its line does.', (tester) async {
      await openOverReview(tester, two, two[0].words);

      expect(wordsIn(tester, cardWhole(anySheet)).join(' / '), wholeOnReview);
    });
  });
}
