import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart' show midMotion, opacityOf;
import '../support/pages.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'icon_tips_test.dart' show inPanel, openContextWhole;
import 'notes_test.dart' show kestrelsNotes;
import 'window_keys_test.dart'
    show openDesignPages, threadsBoxHasKeys, withAllDoors;

// A list that can grow has + in its head, and every list has Find as its
// first row (navigation.md, *Doors, menus and keys*, rules 3 and 4; design
// page 23): Threads' + puts the cursor in its box and Notes' starts a note;
// the chat's Decisions find with the server's Find, kept to the chat's,
// and its Threads by their titles and their words.

/// The Find of the list the side panel shows.
Finder get panelFind => inPanel(find.byType(FindField));

/// + in the side panel's head, while Threads' list shows.
Finder get threadsPlus => inPanel(iconNamed('New thread'));

/// The words of the Find of the list the panel shows.
Finder get panelFindText => inPanel(
  find.descendant(
    of: find.byType(FindField),
    matching: find.byType(EditableText),
  ),
);

/// Types [text] in the Find of the list the panel shows, and waits out
/// what it finds and moves.
Future<void> typeInPanelFind(WidgetTester tester, String text) async {
  await tester.enterText(panelFindText, text);
  await deliver(tester);
  await letPageSettle(tester);
}

/// The topics of the thread cards the panel shows, in their order.
List<String> cardsShown(WidgetTester tester) => [
  for (final card in tester.widgetList<ThreadCard>(find.byType(ThreadCard)))
    card.thread.topic,
];

/// Design pages' P8 and Brief's P3, with their questions, the server's
/// Find giving [finds] for each words in each chat's Decisions.
FakeBackend withP8AndP3({
  required Map<(String, ChatId), List<DecisionMatch>> finds,
}) => FakeBackend(
  chats: DecisionsPage.chats,
  projects: Projects.all,
  threads: {DecisionsPage.designPages.id: const []},
  decisions: [
    DecisionsPage.p8.copyWith(question: DecisionsPage.p8Question),
    DecisionsPage.p3.copyWith(question: DecisionsPage.p3Question),
  ],
  decisionViews: DecisionsPage.views,
  chatDecisionFinds: finds,
);

void main() {
  group(
    "Given Design pages open on the desktop, its Threads' list in the panel,",
    () {
      testWidgets("when the panel's + is clicked, "
          "then the box at the Threads' foot holds the keys.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.threads);

        await tapThenSettle(tester, threadsPlus);

        expect(threadsBoxHasKeys(tester), isTrue);
      });

      testWidgets("when the pointer rests on the panel's +, "
          'then its tip says New thread.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.threads);

        await restOn(tester, threadsPlus);

        expect(tipSays(threadsPlus, 'New thread'), findsOneWidget);
      });

      testWidgets("when A context with no window is opened in the panel, "
          "then the panel's head has no +, the thread's bar being its own.", (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.threads);

        await openContextWhole(tester);

        expect(threadsPlus, findsNothing);
      });

      testWidgets('when the Threads show, '
          "then Find is their first row, reading 'Find a thread'.", (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());

        await goThrough(tester, PanelKind.threads);

        expect(
          (
            find: find
                .descendant(of: panelFind, matching: find.text('Find a thread'))
                .evaluate()
                .length,
            first:
                tester.getBottomLeft(panelFind).dy <=
                tester.getTopLeft(find.byType(ThreadCard).first).dy,
          ),
          (find: 1, first: true),
        );
      });

      testWidgets("when 'Pause' is typed in its Find, "
          'then the cards show Pause beside the name alone, by its title.', (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.threads);

        await typeInPanelFind(tester, 'Pause');

        expect(cardsShown(tester), [Threaded.pause.topic]);
      });

      testWidgets("when '212k' is typed in its Find, "
          'then the cards show A context with no window alone, by its words.', (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.threads);

        await typeInPanelFind(tester, '212k');

        expect(cardsShown(tester), [Threaded.context.topic]);
      });

      testWidgets("when 'settled as the page drew it' is typed in its Find, "
          'then the four resolved threads show, Settled open for them.', (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.threads);

        await typeInPanelFind(tester, 'settled as the page drew it');

        expect(cardsShown(tester).toSet(), {
          for (final thread in Threaded.resolved) thread.topic,
        });
      });

      testWidgets("when 'Pause' is typed in its Find, "
          'then its Find says it found 1.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await goThrough(tester, PanelKind.threads);

        await typeInPanelFind(tester, 'Pause');

        expect(
          find.descendant(of: panelFind, matching: find.text('1 found')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Design pages open on the desktop, its Decisions in the panel, Find finding its P8 and Brief's P3 for 'window',",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = withP8AndP3(
          finds: {
            ('window', DecisionsPage.designPages.id): [
              DecisionMatch(
                decision: DecisionsPage.p8.id,
                where: MatchedIn.question,
                line: DecisionsPage.p8Question,
              ),
              DecisionMatch(
                decision: DecisionsPage.p3.id,
                where: MatchedIn.context,
                line: 'The first window of the prototypes.',
              ),
            ],
          },
        ),
      );

      testWidgets(
        'when the Decisions show, '
        "then Find is their first row, reading 'Find a decision, a topic or a code'.",
        (tester) async {
          await openDesignPages(tester, backend);

          await goThrough(tester, PanelKind.decisions);

          expect(
            (
              find: find
                  .descendant(
                    of: panelFind,
                    matching: find.text('Find a decision, a topic or a code'),
                  )
                  .evaluate()
                  .length,
              first:
                  tester.getBottomLeft(panelFind).dy <=
                  tester.getTopLeft(inPanel(find.text('WAITING ON YOU'))).dy,
            ),
            (find: 1, first: true),
          );
        },
      );

      testWidgets("when 'window' is typed in its Find, "
          "then the list holds P8 alone, Brief's P3 being another chat's.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await goThrough(tester, PanelKind.decisions);

        await typeInPanelFind(tester, 'window');

        expect(
          (
            p8: inPanel(find.text(DecisionsPage.p8Question)).evaluate().length,
            p3: inPanel(find.text(DecisionsPage.p3Question)).evaluate().length,
          ),
          (p8: 1, p3: 0),
        );
      });

      testWidgets("when 'window' is typed in its Find, "
          'then its Find says it found 1.', (tester) async {
        await openDesignPages(tester, backend);
        await goThrough(tester, PanelKind.decisions);

        await typeInPanelFind(tester, 'window');

        expect(
          find.descendant(of: panelFind, matching: find.text('1 found')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Design pages open on the desktop, its Decisions in the panel, Find finding nothing for 'zebra',",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = withP8AndP3(
          finds: {('zebra', DecisionsPage.designPages.id): const []},
        ),
      );

      testWidgets(
        "when 'zebra' is typed in its Find, "
        'then midway the list is cross-fading to the line saying no decision holds it.',
        (tester) async {
          await openDesignPages(tester, backend);
          await goThrough(tester, PanelKind.decisions);

          await tester.enterText(panelFindText, 'zebra');
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            opacityOf(tester, inPanel(find.text('WAITING ON YOU'))),
            inExclusiveRange(0, 1),
          );
          expect(
            opacityOf(tester, inPanel(find.text('No decision holds “zebra”.'))),
            inExclusiveRange(0, 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, Design pages open on the desktop, its Decisions in the panel, Find finding nothing for 'zebra', "
    "when 'zebra' is typed in its Find, "
    'then the line saying no decision holds it shows as the server answers, the list gone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openDesignPages(
        tester,
        withP8AndP3(finds: {('zebra', DecisionsPage.designPages.id): const []}),
      );
      await goThrough(tester, PanelKind.decisions);

      await tester.enterText(panelFindText, 'zebra');
      await deliver(tester);

      expect(
        (
          list: inPanel(find.text('WAITING ON YOU')).evaluate().length,
          none: inPanel(
            find.text('No decision holds “zebra”.'),
          ).evaluate().length,
          moving: tester.hasRunningAnimations,
        ),
        (list: 0, none: 1, moving: false),
      );
    },
  );

  testWidgets(
    'Given Porto, a chat in no project, open on the desktop, its Decisions in the panel holding its "Which day?", '
    "and Find finding that question for 'day' in Porto's Decisions, "
    "when 'day' is typed in its Find, "
    'then its Find says it found 1, "Which day?".',
    (tester) async {
      final porto = Chat(
        id: const ChatId(41),
        name: 'Porto',
        // In no project, as the app names it: by its folder.
        project: 'no_project',
        folder: '~/.ruddr/agents/no_project',
        latest: 'Which day suits the trip?',
        latestAt: DateTime(2026, 11, 6, 14, 31),
        seed: 'p0r7',
      );
      // Where the server keeps a chat in no project's decisions, which no
      // project's id is (S355).
      final day = Decision(
        id: const DecisionId(41),
        project: const ProjectId(-41),
        topic: 'misc',
        code: 'p1',
        chat: porto.id,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 14, 31),
        question: 'Which day?',
      );
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [porto],
          projects: Projects.all,
          threads: {porto.id: const []},
          decisions: [day],
          chatDecisionFinds: {
            ('day', porto.id): [
              DecisionMatch(
                decision: day.id,
                where: MatchedIn.question,
                line: 'Which day?',
              ),
            ],
          },
        ),
        frame: FakeFrame(),
      );
      await readDecisions(tester);
      await showChat(tester, porto.id);
      await goThrough(tester, PanelKind.decisions);

      await typeInPanelFind(tester, 'day');

      expect(
        (
          found: find
              .descendant(of: panelFind, matching: find.text('1 found'))
              .evaluate()
              .length,
          day: inPanel(find.text('Which day?')).evaluate().length,
        ),
        (found: 1, day: 1),
      );
    },
  );

  group("Given kestrel's Notes open on the desktop,", () {
    testWidgets("when the pointer rests on the +, in the Notes' head, "
        'then its tip says New note.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await restOn(tester, notesPlus);

      expect(tipSays(notesPlus, 'New note'), findsOneWidget);
    });

    testWidgets("when the + in the Notes' head is clicked, "
        'then a new note opens over the three, at the top.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: kestrelsNotes());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);

      await tapThenSettle(tester, notesPlus);

      expect(
        [
          for (final card in tester.widgetList<NoteCard>(find.byType(NoteCard)))
            card.note.isEmpty,
        ],
        [true, false, false, false],
      );
    });
  });
}
