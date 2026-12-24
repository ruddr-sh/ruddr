import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';

import '../support/app.dart';
import '../support/captures.dart' show windowRectOf;
import '../support/decision_fixtures.dart';
import '../support/decisions_view.dart' show clickRow;
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show longReply;

// Every list the wheel scrolls glides as the chat's thread does (L132;
// chat.md, *Fixes you asked for*, 2): a notch's step eases there over a
// short glide, landing where Flutter's own would jump, and with the
// system's animations off it jumps there.

/// A desktop window too short for the lists below.
const shortWindow = Size(1280, 480);

/// How far the scroll that holds [inside] has scrolled down.
double scrolledAt(WidgetTester tester, Finder inside) => tester
    .state<ScrollableState>(
      find.ancestor(of: inside, matching: find.byType(Scrollable)).first,
    )
    .position
    .pixels;

/// How far the first scroll in [list] has scrolled down.
double scrolledIn(WidgetTester tester, Finder list) => tester
    .state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)).first,
    )
    .position
    .pixels;

/// How far the first scroll in [list] stands up from its foot.
double upFromFoot(WidgetTester tester, Finder list) {
  final position = tester
      .state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      )
      .position;
  return position.maxScrollExtent - position.pixels;
}

/// kestrel's twelve notes, each updated a minute after the one before.
final twelveNotes = [
  for (var n = 1; n <= 12; n++)
    Note(
      id: 'note-$n',
      project: Projects.kestrel.id,
      title: 'Note $n',
      text: 'What note $n says.',
      updatedAt: DateTime(2026, 11, 6, 9, n),
    ),
];

/// Opens kestrel's Notes, holding [twelveNotes], in a [shortWindow].
Future<void> openTwelveNotes(WidgetTester tester) async {
  setWindowSize(tester, shortWindow);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      projects: ProjectState.projects,
      notes: {Projects.kestrel.id: twelveNotes},
    ),
  );
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
}

/// Opens kestrel's Decisions in a [shortWindow], its Review page topic open
/// under Settled, so that the list runs past the window's foot: with no
/// row of topics over it (L164), it fits within 5 px otherwise.
Future<void> openKestrelsDecisions(WidgetTester tester) async {
  setWindowSize(tester, shortWindow);
  await pumpApp(tester, backend: DecisionsView.backend());
  await readDecisions(tester);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);
  await clickRow(tester, 'Review page');
}

/// Twenty pages of Design pages', each opened a minute after the one before.
final twentyPages = [
  for (var n = 1; n <= 20; n++)
    AgentPage(
      id: PageId(100 + n),
      project: Projects.kestrel.id,
      topic: 'topic-$n',
      chat: PagesPage.chat.id,
      file: 'design/topic-$n/index.html',
      latestVersion: 1,
      openedAt: DateTime(2026, 11, 6, 13, n),
      title: 'Page $n',
    ),
];

/// Opens Design pages' Pages, holding [twentyPages], in a [shortWindow],
/// with all twenty shown.
Future<void> openTwentyPages(WidgetTester tester) async {
  await startWithPage(
    tester,
    FakeBackend(
      chats: DecisionsPage.chats,
      projects: Projects.all,
      pages: twentyPages,
      pageViews: {
        for (final page in twentyPages)
          page.id: AgentPageView(page: page.id, version: 1, file: page.file),
      },
    ),
    FakePageWeb(),
    size: shortWindow,
  );
  await openPages(tester);
  await tester.tap(
    find.descendant(of: pagesList, matching: find.text('15 more')),
  );
  await settle(tester);
}

/// Opens the state of Sync v2 working alone, its list under Today and
/// Next, in a [shortWindow].
Future<void> openSyncV2State(WidgetTester tester) async {
  await showStatePage(
    tester,
    StatePage.backend(chats: StatePage.alone),
    StatePage.syncV2.id,
    window: shortWindow,
  );
  await openState(tester);
}

/// Opens A context with no window whole in the panel, with [longReply] at
/// its foot, the panel at its foot.
Future<void> openLongThread(WidgetTester tester) async {
  final backend = Threaded.backend();
  await startThreaded(tester, backend);
  await tapThenSettle(tester, lineOf(Threaded.context));
  await tapThenSettle(tester, iconNamed('Open in the panel'));
  backend.writeToThread(Threaded.context.id, [longReply]);
  await deliver(tester);
  await settle(tester);
}

/// Opens the app at rest in a [shortWindow], too short for its
/// rail's chats.
Future<void> openShortRail(WidgetTester tester) async {
  setWindowSize(tester, shortWindow);
  await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's Notes holding twelve notes, in a window 480 high,",
    () {
      testWidgets('when a notch of the wheel scrolls them 100 down, '
          'then midway they have glided part of the way.', (tester) async {
        await openTwelveNotes(tester);
        final notes = find.byType(ProjectNotes);

        await turnWheel(tester, tester.getCenter(notes), 100);
        await tester.pump(midMotion);

        expect(scrolledIn(tester, notes), inExclusiveRange(0, 100));
      });

      testWidgets('when a notch of the wheel scrolls them 100 down, '
          'then within the limit they rest 100 down.', (tester) async {
        await openTwelveNotes(tester);
        final notes = find.byType(ProjectNotes);

        await turnWheel(tester, tester.getCenter(notes), 100);
        await tester.pump(motionLimit);

        expect(scrolledIn(tester, notes), 100);
      });

      testWidgets("the system's animations off, "
          'when a notch of the wheel scrolls them 100 down, '
          'then at the next frame they rest 100 down.', (tester) async {
        setReducedMotion(tester);
        await openTwelveNotes(tester);
        final notes = find.byType(ProjectNotes);

        await turnWheel(tester, tester.getCenter(notes), 100);

        expect(scrolledIn(tester, notes), 100);
      });
    },
  );

  group(
    "Given kestrel's Decisions, its Review page topic open, in a window 480 high,",
    () {
      testWidgets('when a notch of the wheel scrolls them 30 down, '
          'then midway they have glided part of the way.', (tester) async {
        await openKestrelsDecisions(tester);
        final decisions = find.byType(ProjectDecisions);

        await turnWheel(tester, tester.getCenter(decisions), 30);
        await tester.pump(midMotion);

        expect(scrolledIn(tester, decisions), inExclusiveRange(0, 30));
      });

      testWidgets('when a notch of the wheel scrolls them 30 down, '
          'then within the limit they rest 30 down.', (tester) async {
        await openKestrelsDecisions(tester);
        final decisions = find.byType(ProjectDecisions);

        await turnWheel(tester, tester.getCenter(decisions), 30);
        await tester.pump(motionLimit);

        expect(scrolledIn(tester, decisions), 30);
      });

      testWidgets("the system's animations off, "
          'when a notch of the wheel scrolls them 30 down, '
          'then at the next frame they rest 30 down.', (tester) async {
        setReducedMotion(tester);
        await openKestrelsDecisions(tester);
        final decisions = find.byType(ProjectDecisions);

        await turnWheel(tester, tester.getCenter(decisions), 30);

        expect(scrolledIn(tester, decisions), 30);
      });
    },
  );

  group(
    "Given Design pages' Pages holding twenty pages, all shown, in a window 480 high,",
    () {
      testWidgets('when a notch of the wheel scrolls them 100 down, '
          'then midway they have glided part of the way.', (tester) async {
        await openTwentyPages(tester);

        await turnWheel(tester, tester.getCenter(pagesList), 100);
        await tester.pump(midMotion);

        expect(scrolledIn(tester, pagesList), inExclusiveRange(0, 100));
      });

      testWidgets('when a notch of the wheel scrolls them 100 down, '
          'then within the limit they rest 100 down.', (tester) async {
        await openTwentyPages(tester);

        await turnWheel(tester, tester.getCenter(pagesList), 100);
        await tester.pump(motionLimit);

        expect(scrolledIn(tester, pagesList), 100);
      });

      testWidgets("the system's animations off, "
          'when a notch of the wheel scrolls them 100 down, '
          'then at the next frame they rest 100 down.', (tester) async {
        setReducedMotion(tester);
        await openTwentyPages(tester);

        await turnWheel(tester, tester.getCenter(pagesList), 100);

        expect(scrolledIn(tester, pagesList), 100);
      });
    },
  );

  group(
    "Given Sync v2 working alone, its state open, in a window 480 high,",
    () {
      testWidgets('when a notch of the wheel scrolls it 40 down, '
          'then midway it has glided part of the way.', (tester) async {
        await openSyncV2State(tester);
        final state = find.byType(StatePanel);

        await turnWheel(tester, tester.getCenter(state), 40);
        await tester.pump(midMotion);

        expect(scrolledIn(tester, state), inExclusiveRange(0, 40));
      });

      testWidgets('when a notch of the wheel scrolls it 40 down, '
          'then within the limit it rests 40 down.', (tester) async {
        await openSyncV2State(tester);
        final state = find.byType(StatePanel);

        await turnWheel(tester, tester.getCenter(state), 40);
        await tester.pump(motionLimit);

        expect(scrolledIn(tester, state), 40);
      });

      testWidgets("the system's animations off, "
          'when a notch of the wheel scrolls it 40 down, '
          'then at the next frame it rests 40 down.', (tester) async {
        setReducedMotion(tester);
        await openSyncV2State(tester);
        final state = find.byType(StatePanel);

        await turnWheel(tester, tester.getCenter(state), 40);

        expect(scrolledIn(tester, state), 40);
      });
    },
  );

  group(
    'Given A context with no window open whole in the panel, a reply 40 lines long at its foot,',
    () {
      testWidgets('when a notch of the wheel scrolls it 100 up, '
          'then midway it has glided part of the way.', (tester) async {
        await openLongThread(tester);
        final thread = find.byType(ThreadWhole);

        await turnWheel(tester, tester.getCenter(thread), -100);
        await tester.pump(midMotion);

        expect(upFromFoot(tester, thread), inExclusiveRange(0, 100));
      });

      testWidgets('when a notch of the wheel scrolls it 100 up, '
          'then within the limit it rests 100 up from its foot.', (
        tester,
      ) async {
        await openLongThread(tester);
        final thread = find.byType(ThreadWhole);

        await turnWheel(tester, tester.getCenter(thread), -100);
        await tester.pump(motionLimit);

        expect(upFromFoot(tester, thread), 100);
      });

      testWidgets("the system's animations off, "
          'when a notch of the wheel scrolls it 100 up, '
          'then at the next frame it rests 100 up from its foot.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await openLongThread(tester);
        final thread = find.byType(ThreadWhole);

        await turnWheel(tester, tester.getCenter(thread), -100);

        expect(upFromFoot(tester, thread), 100);
      });
    },
  );

  group("Given the rail's chats, in a window 480 high,", () {
    testWidgets('when a notch of the wheel scrolls them 50 down, '
        'then midway they have glided part of the way.', (tester) async {
      await openShortRail(tester);
      final chats = find.byType(ChatList);

      await turnWheel(
        tester,
        windowRectOf(tester, chats).topLeft + const Offset(40, 20),
        50,
      );
      await tester.pump(midMotion);

      expect(scrolledAt(tester, chats), inExclusiveRange(0, 50));
    });

    testWidgets('when a notch of the wheel scrolls them 50 down, '
        'then within the limit they rest 50 down.', (tester) async {
      await openShortRail(tester);
      final chats = find.byType(ChatList);

      await turnWheel(
        tester,
        windowRectOf(tester, chats).topLeft + const Offset(40, 20),
        50,
      );
      await tester.pump(motionLimit);

      expect(scrolledAt(tester, chats), 50);
    });

    testWidgets("the system's animations off, "
        'when a notch of the wheel scrolls them 50 down, '
        'then at the next frame they rest 50 down.', (tester) async {
      setReducedMotion(tester);
      await openShortRail(tester);
      final chats = find.byType(ChatList);

      await turnWheel(
        tester,
        windowRectOf(tester, chats).topLeft + const Offset(40, 20),
        50,
      );

      expect(scrolledAt(tester, chats), 50);
    });
  });
}
