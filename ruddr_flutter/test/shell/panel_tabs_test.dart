import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewList;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart' show zoomTab;
import '../support/tabs.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show cardOf;
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show inPanel, openCodeDoor, showDoorsFiles;
import 'files_test.dart' show codeSwitchTo;
import 'page_margin_test.dart' show p9Card;
import 'page_one_margin_test.dart'
    show marginBackend, marginClose, marginWeb, openTab;
import 'project_code_test.dart' show openCode;
import 'state_today_test.dart' show openToday;
import 'team_review_test.dart' show openTeamReview;
import 'thread_hover_test.dart' show showThreads;

// A panel's tabs are the rail's, on a row of their own (look.md, *Tabs*;
// buttons/p3 A; A222): Threads' filter, Code's switch, a review's keys,
// the Code door's switch and the timeline's zoom each draw the rail's
// tabs; a panel's stand on a row under its title, from its content's left
// edge.

/// A team's review of pebble_sync's sync-v2, with nothing to review yet,
/// [waiting] of its threads waiting on you: each your note on the review
/// itself with its agent's answer.
FakeBackend teamReviewWaiting(int waiting) => TeamReview.backend(
  review: TeamReview.reviewOf(
    folders: const [
      ReviewFolder(
        key: '',
        name: 'pebble_sync',
        branch: 'sync-v2',
        base: TeamReview.base,
        head: TeamReview.landed,
        started: true,
      ),
    ],
    units: const [],
    files: const [],
    commits: const [],
  ),
  view: AgentPageView(
    page: TeamReview.id,
    version: 0,
    file: '',
    thread: [
      for (var index = 0; index < waiting; index++) ...[
        PageEntry(
          kind: PageEntryKind.note,
          at: DateTime(2026, 11, 6, 13).add(Duration(minutes: index * 2)),
          id: 'n${index * 2 + 1}',
          note: 'n${index * 2 + 1}',
          words: 'Question ${index + 1} about this review.',
          path: 'review',
        ),
        PageEntry(
          kind: PageEntryKind.reply,
          at: DateTime(2026, 11, 6, 13).add(Duration(minutes: index * 2 + 1)),
          id: 'n${index * 2 + 2}',
          note: 'n${index * 2 + 1}',
          words: 'Answer ${index + 1}.',
        ),
      ],
    ],
  ),
);

/// How the review list's keys stand: their words in order, on how many
/// rows, which of them their tabs cut short, and whether they end inside
/// the list.
({String words, int rows, String cut, bool inside}) keysRowOf(
  WidgetTester tester,
) {
  final tabs = find.descendant(
    of: find.byType(ReviewList),
    matching: find.byWidgetPredicate((widget) => widget is Tabs),
  );
  final keys = find.descendant(of: tabs, matching: find.byType(RichText));
  final words = [
    for (final key in tester.widgetList<RichText>(keys)) key.text.toPlainText(),
  ];
  return (
    words: words.join(' '),
    rows: {
      for (final (at, _) in words.indexed) tester.getTopLeft(keys.at(at)).dy,
    }.length,
    cut: [
      for (final (at, word) in words.indexed)
        if (tester.renderObject<RenderParagraph>(keys.at(at)).didExceedMaxLines)
          word,
    ].join(', '),
    inside:
        tester.getRect(tabs.first).right <=
        tester.getRect(find.byType(ReviewList)).right,
  );
}

/// The chat's Threads panel's filter's [label].
Finder panelTab(String label) =>
    find.descendant(of: find.byType(ChatThreads), matching: find.text(label));

void main() {
  readsSemantics();

  testWidgets('Given v1 given the window, '
      'when its threads show beside it, '
      "then its margin's filter's Open stands as the rail's tabs do.", (
    tester,
  ) async {
    await startWithPage(tester, marginBackend(), marginWeb());
    await openPageExpanded(tester);

    await openThreads(tester);

    expect(tabLookOf(tester, openTab), railTabLookOn(tester, openTab));
  });

  testWidgets(
    'Given v1 given the window, P9 open on it, '
    'when its threads show beside it, '
    "then its margin's filter stands on a row of its own under the margin's ×, from P9's card's left edge.",
    (tester) async {
      await startWithPage(tester, marginBackend(), marginWeb());
      await openPageExpanded(tester);

      await openThreads(tester);

      final filter = tester.getRect(tabsOf(openTab).first);
      expect(
        (
          under: filter.top >= tester.getRect(marginClose).bottom,
          left: filter.left,
        ),
        (under: true, left: tester.getRect(p9Card).left),
      );
    },
  );

  testWidgets('Given Design pages, '
      'when its Threads open in the panel, '
      "then their filter's Open stands as the rail's tabs do.", (tester) async {
    await showThreads(tester, Threaded.backend());

    expect(
      tabLookOf(tester, panelTab('Open')),
      railTabLookOn(tester, panelTab('Open')),
    );
  });

  testWidgets(
    'Given Design pages, its context thread open, '
    'when its Threads open in the panel, '
    "then their filter stands on a row of its own under the panel's title, from the context thread's card's left edge.",
    (tester) async {
      await showThreads(tester, Threaded.backend());

      final filter = tester.getRect(tabsOf(panelTab('Open')).first);
      expect(
        (
          under: filter.top >= tester.getRect(panelNamed('Threads')).bottom,
          left: filter.left,
        ),
        (under: true, left: tester.getRect(cardOf(Threaded.context)).left),
      );
    },
  );

  group("Given kestrel's work and its worktrees' files, on the desktop,", () {
    late FakeBackend backend;

    setUp(
      () => backend = CodeWork.backend(
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      ),
    );

    testWidgets("when Optimizer's Code door opens on its Files, "
        "then the door's switch's Files stands as the rail's tabs do.", (
      tester,
    ) async {
      await startOnKestrel(tester, backend);
      await openCodeDoor(tester, CodeWork.optimizer.id);

      await showDoorsFiles(tester);

      final files = inPanel(find.text('Files'));
      expect(tabLookOf(tester, files), railTabLookOn(tester, files));
    });

    testWidgets(
      "when Optimizer's Code door opens on its Files, "
      "then the door's switch stands on a row of its own under the door's title and over Find, from Find's left edge.",
      (tester) async {
        await startOnKestrel(tester, backend);
        await openCodeDoor(tester, CodeWork.optimizer.id);

        await showDoorsFiles(tester);

        final switcher = tester.getRect(
          tabsOf(inPanel(find.text('Files'))).first,
        );
        final findField = tester.getRect(inPanel(find.byType(FindField)));
        expect(
          (
            underTitle:
                switcher.top >= tester.getRect(panelNamed('Code')).bottom,
            overFind: switcher.bottom <= findField.top,
            left: switcher.left,
          ),
          (underTitle: true, overFind: true, left: findField.left),
        );
      },
    );

    testWidgets(
      "when Optimizer's Code door opens on its Work, "
      "then the door's switch stands on a row of its own under the door's title and over Optimizer's row, from the row's left edge.",
      (tester) async {
        await startOnKestrel(tester, backend);

        await openCodeDoor(tester, CodeWork.optimizer.id);

        final switcher = tester.getRect(
          tabsOf(inPanel(find.text('Work'))).first,
        );
        final row = tester.getRect(inPanel(find.byType(WorkRowTile)).first);
        expect(
          (
            underTitle:
                switcher.top >= tester.getRect(panelNamed('Code')).bottom,
            overRow: switcher.bottom <= row.top,
            left: switcher.left,
          ),
          (underTitle: true, overRow: true, left: row.left),
        );
      },
    );

    testWidgets("when kestrel's Code opens, "
        "then its switch's Work stands as the rail's tabs do.", (tester) async {
      await startOnKestrel(tester, backend);

      await openCode(tester);

      expect(
        tabLookOf(tester, codeSwitchTo('Work')),
        railTabLookOn(tester, codeSwitchTo('Work')),
      );
    });
  });

  group(
    "Given the review given the window, your note on lines 42 to 43 with its agent's reply, which you haven't read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
        ),
      );

      testWidgets('when its list shows, '
          "then its keys' Threads stands as the rail's tabs do.", (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          tabLookOf(tester, threadsKey),
          railTabLookOn(tester, threadsKey),
        );
      });

      testWidgets(
        'when its list shows, '
        "then its keys' Threads says the 1 waiting on you after its name, in the accent.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          final words = tester.widget<Text>(threadsKey).textSpan!;
          final count = (words as TextSpan).children!.single as TextSpan;
          expect(
            (all: words.toPlainText(), countColour: count.style?.color),
            (
              all: 'Threads 1',
              countColour: Palette.of(tester.element(threadsKey)).accent,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a team's review of pebble_sync's sync-v2, none of its threads waiting on you, "
    'when it opens, '
    'then its four keys, Units, Files, Threads and Commits, stand whole on one row inside its list.',
    (tester) async {
      await openTeamReview(tester, teamReviewWaiting(0));

      expect(keysRowOf(tester), (
        words: 'Units Files Threads Commits',
        rows: 1,
        cut: '',
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given a team's review of pebble_sync's sync-v2, twelve of its threads waiting on you, "
    'when it opens, '
    'then its four keys, Threads saying 12, stand whole on one row inside its list.',
    (tester) async {
      await openTeamReview(tester, teamReviewWaiting(12));

      expect(keysRowOf(tester), (
        words: 'Units Files Threads 12 Commits',
        rows: 1,
        cut: '',
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given a team's review of pebble_sync's sync-v2, 123 of its threads waiting on you, "
    'when it opens, '
    'then its four keys, Threads saying 123, stand whole on one row inside its list.',
    (tester) async {
      await openTeamReview(tester, teamReviewWaiting(123));

      expect(keysRowOf(tester), (
        words: 'Units Files Threads 123 Commits',
        rows: 1,
        cut: '',
        inside: true,
      ));
    },
  );

  testWidgets("Given Sync v2's state, "
      'when its Today opens, '
      "then its zoom's 4 h stands as the rail's tabs do.", (tester) async {
    await openToday(tester, StatePage.backend(state: StatePage.today));

    expect(
      tabLookOf(tester, zoomTab('4 h')),
      railTabLookOn(tester, zoomTab('4 h')),
    );
  });
}
