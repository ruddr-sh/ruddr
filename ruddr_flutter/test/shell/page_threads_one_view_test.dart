import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/thread_row.dart'
    show ThreadLines, ThreadRow;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetTitle;

import '../support/app.dart' show showChat;
import '../support/decision_panel.dart' show wordsIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import 'page_settled_questions_test.dart' show p9Settled;
import 'page_stands_for_questions_test.dart' show answeredA;

// A page's threads are one list, on the desktop and the phone (AGENTS.md,
// Code: what differs is the layout; A500): its margin and its sheet over it
// say the same of each thread and each question, under the same filter, with
// the same count.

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

/// Two threads down the page, the second's last words not sent.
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
}
