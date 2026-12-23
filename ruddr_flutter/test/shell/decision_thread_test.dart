import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_agent_notes_test.dart' show coordinatingChats;

/// The words the panel decision's thread draws, in reading order.
List<String> threadWords(WidgetTester tester) =>
    wordsIn(tester, inPanel(find.byType(DecisionThread)));

/// The expanded decision's header button that shows and hides its thread.
Finder threadButton(String label) =>
    inPanel(find.widgetWithText(Button, label));

void main() {
  readsSemantics();

  group(
    "Given P8 at v2 in the side panel, with your note on A, the patch it brought and Design pages' reply,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
      );

      testWidgets(
        'when it shows, '
        'then its thread reads its count, your note, the patch and the reply, in that order.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          expect(threadWords(tester), [
            'THREAD',
            '· 2',
            'you',
            '14:36',
            'on A',
            'at v1',
            'Pop-out or the expand button that we have already added',
            'v2',
            'Patched A',
            'Design pages',
            '14:38',
            DecisionsPage.p8Reply.text,
          ]);
        },
      );

      testWidgets('when it shows, '
          "then Design pages' reply is under the chat's avatar.", (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(
          [
            for (final avatar in tester.widgetList<Avatar>(
              inThread(find.byType(Avatar)),
            ))
              avatar.seed,
          ],
          [DecisionsPage.designPages.avatarSeed],
        );
      });

      testWidgets(
        'when it shows, '
        "then your note's bubble is as wide as its words, narrower than the reply's.",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          expect(
            tester
                .getSize(
                  find
                      .ancestor(
                        of: inThread(
                          find.text(
                            'Pop-out or the expand button that we have already '
                            'added',
                          ),
                        ),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .width,
            lessThan(
              tester
                  .getSize(inThread(find.text(DecisionsPage.p8Reply.text!)))
                  .width,
            ),
          );
        },
      );

      testWidgets('when it shows, '
          'then A counts the note on it.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(inOption('A. Docked, with Expand', '1 note'), findsOneWidget);
      });

      testWidgets('when it shows, '
          'then B counts no notes.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(
          wordsIn(tester, optionOf('B. Always its own window')),
          isNot(contains(matches('note'))),
        );
      });
    },
  );

  // One agent, one name, its chat's, as a page's reply has it (L454; L520;
  // L539).
  testWidgets(
    'Given P8 in the side panel, Design pages coordinating its member "reviewer", its reply in the thread, '
    'when it shows, '
    "then the reply is headed Design pages, by its chat's name, never coordinator (L539).",
    (tester) async {
      final backend = FakeBackend(
        chats: coordinatingChats,
        projects: Projects.all,
        decisions: DecisionsPage.decisions,
        decisionViews: {
          ...DecisionsPage.views,
          DecisionsPage.p8.id: DecisionsPage.p8Thread,
        },
      );

      await showDecision(tester, backend, DecisionsPage.p8.id);

      final words = threadWords(tester);
      expect(
        (
          chat: words.where((each) => each == 'Design pages').length,
          role: words.where((each) => each == 'coordinator').length,
        ),
        (chat: 1, role: 0),
      );
    },
  );

  testWidgets('Given P8 at v1 with your note on a.desktop.2560.light, '
      'when it shows in the side panel, '
      'then A counts the note on its capture.', (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        views: {
          DecisionsPage.p8.id: DecisionsPage.p8View.copyWith(
            thread: [
              DecisionEntry(
                id: 'n1',
                kind: DecisionEntryKind.note,
                at: DateTime(2026, 11, 6, 14, 36),
                pin: 'a.desktop.2560.light.png',
                version: 1,
                text: 'The panel is cut at the right.',
              ),
            ],
          ),
        },
      ),
      DecisionsPage.p8.id,
    );

    expect(inOption('A. Docked, with Pop out', '1 note'), findsOneWidget);
  });

  testWidgets('Given P8 at v1 with your note on a.desktop.2560.light, '
      'when it shows in the side panel, '
      'then the note reads that it is on that capture.', (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        views: {
          DecisionsPage.p8.id: DecisionsPage.p8View.copyWith(
            thread: [
              DecisionEntry(
                id: 'n1',
                kind: DecisionEntryKind.note,
                at: DateTime(2026, 11, 6, 14, 36),
                pin: 'a.desktop.2560.light.png',
                version: 1,
                text: 'The panel is cut at the right.',
              ),
            ],
          ),
        },
      ),
      DecisionsPage.p8.id,
    );

    expect(threadWords(tester), [
      'THREAD',
      '· 1',
      'you',
      '14:36',
      'on a.desktop.2560.light',
      'The panel is cut at the right.',
    ]);
  });

  testWidgets('Given P8 settled on your answer of A, '
      'when it shows in the side panel, '
      'then its thread ends with your answer of A and its settle on A.', (
    tester,
  ) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        ),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
      ),
      DecisionsPage.p8.id,
    );

    expect(threadWords(tester), [
      'THREAD',
      '· 3',
      'you',
      '14:36',
      'on A',
      'at v1',
      'Pop-out or the expand button that we have already added',
      'v2',
      'Patched A',
      'Design pages',
      '14:38',
      DecisionsPage.p8Reply.text,
      'you',
      '14:44',
      'answered A',
      'Settled on A',
    ]);
  });

  testWidgets("Given Observações's screen, a check, answered Done at 14:10, "
      'when it shows in the side panel, '
      'then its thread reads your Done, and the check done.', (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
        ),
        views: {
          DecisionsPage.screenCheck.id: DecisionsPage.screenCheckView.copyWith(
            thread: [
              DecisionEntry(
                id: 'n1',
                kind: DecisionEntryKind.answer,
                at: DateTime(2026, 11, 6, 14, 10),
                version: 1,
              ),
              DecisionEntry(
                kind: DecisionEntryKind.settle,
                at: DateTime(2026, 11, 6, 14, 10),
              ),
            ],
          ),
        },
      ),
      DecisionsPage.screenCheck.id,
    );

    expect(threadWords(tester), [
      'THREAD',
      '· 1',
      'you',
      '14:10',
      'Done',
      'Done',
    ]);
  });

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and settled at 14:44, "
    'when it shows in the side panel, '
    'then its thread reads your approval, and the check approved.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.releaseCheck.copyWith(state: DecisionState.settled),
          ),
          views: {
            DecisionsPage.releaseCheck.id:
                DecisionsPage.releaseCheckSettledView,
          },
        ),
        DecisionsPage.releaseCheck.id,
      );

      expect(threadWords(tester), [
        'THREAD',
        '· 1',
        'you',
        '14:41',
        'Approved',
        'Approved',
      ]);
    },
  );

  testWidgets('Given P8 at v1 with no notes, '
      'when it shows in the side panel, '
      'then its thread tells how to pin a note.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    expect(threadWords(tester), [
      'THREAD',
      'No notes yet. Pin one to an option, a capture or the question.',
    ]);
  });

  testWidgets('Given P8 settled by its agent with no notes, '
      'when it shows in the side panel, '
      'then its thread holds its settle alone.', (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        ),
        views: {
          DecisionsPage.p8.id: DecisionsPage.p8View.copyWith(
            thread: [
              DecisionEntry(
                kind: DecisionEntryKind.settle,
                at: DateTime(2026, 11, 6, 14, 44),
                options: const ['A'],
              ),
            ],
          ),
        },
      ),
      DecisionsPage.p8.id,
    );

    expect(threadWords(tester), ['THREAD', 'Settled on A']);
  });

  group(
    'Given P8 at v1 in the side panel, with no notes, the server taking what you give at 14:40,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          clock: Clock.fixed(DateTime(2026, 11, 6, 14, 40)),
        ),
      );

      testWidgets('when a note is sent, '
          'then the thread holds it, with no mark of the question.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await writeInDecision(tester, 'Which screen is primary?');
        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(threadWords(tester), [
          'THREAD',
          '· 1',
          'you',
          '14:40',
          'Which screen is primary?',
        ]);
      });

      testWidgets('when a note is sent, '
          'then halfway through it shows partly as it opens into the thread.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        final words = inThread(find.text('Which screen is primary?'));

        await writeInDecision(tester, 'Which screen is primary?');
        await clickFoot(tester, 'Send');
        await tester.pump(midMotion);
        final halfway = foldShown(tester, words);
        await settle(tester);
        final opened = foldShown(tester, words);

        expect(halfway, inExclusiveRange(0, opened));
      });

      testWidgets('when a note holding a Markdown table is sent, '
          'then your bubble in the thread draws its table.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await writeInDecision(
          tester,
          '| Choice | Reason |\n| --- | --- |\n| A | Fits |',
        );
        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(inThread(find.text('Fits')), findsOneWidget);
      });
    },
  );

  testWidgets("Given P8 at v2, its agent's reply holding a Markdown table, "
      'when it shows in the side panel, '
      'then the thread draws the reply\'s table.', (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        views: {
          DecisionsPage.p8.id: DecisionsPage.p8Patched.copyWith(
            thread: [
              ...DecisionsPage.p8Patched.thread,
              DecisionEntry(
                id: 'n2',
                kind: DecisionEntryKind.reply,
                at: DateTime(2026, 11, 6, 14, 38),
                text:
                    'Both, side by side:\n\n'
                    '| Choice | Reason |\n| --- | --- |\n| A | Fits |',
              ),
            ],
          ),
        },
      ),
      DecisionsPage.p8.id,
    );

    expect(inThread(find.text('Fits')), findsOneWidget);
  });

  group(
    "Given P8 at v2 expanded, with your note on A, the patch it brought and Design pages' reply,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
      );

      testWidgets(
        'when it shows, '
        'then its header offers its thread, counting the note and the reply.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            expanded: true,
          );

          expect(threadButton('Thread · 2'), findsOneWidget);
        },
      );

      testWidgets('when it shows, '
          'then its thread is hidden.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );

        expect(inPanel(find.byType(DecisionThread)), findsNothing);
      });

      testWidgets('when it shows, '
          'then its field is at its foot.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );

        expect(
          tester.getBottomLeft(decisionFoot).dy,
          tester.getBottomLeft(find.byType(DecisionPane)).dy,
        );
      });

      testWidgets('when it shows, '
          "then its field's foot spans the decision's whole width.", (
        tester,
      ) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );

        expect(
          tester.getSize(decisionFoot).width,
          tester.getSize(find.byType(DecisionPane)).width,
        );
      });

      testWidgets(
        'when it shows, '
        'then under its field it does not say who waits, as its header does.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            expanded: true,
          );

          expect(inFoot(find.text('Design pages waits for it')), findsNothing);
        },
      );

      testWidgets(
        'when Thread · 2 is clicked, '
        'then the thread shows beside the decision, as the docked one reads it.',
        (tester) async {
          await showDecision(
            tester,
            backend,
            DecisionsPage.p8.id,
            expanded: true,
          );

          await tester.tap(threadButton('Thread · 2'));
          await settle(tester);

          expect(threadWords(tester), [
            'THREAD',
            '· 2',
            'you',
            '14:36',
            'on A',
            'at v1',
            'Pop-out or the expand button that we have already added',
            'v2',
            'Patched A',
            'Design pages',
            '14:38',
            DecisionsPage.p8Reply.text,
          ]);
        },
      );

      testWidgets('when Thread · 2 is clicked, '
          "then the thread's column reaches down to the decision's foot.", (
        tester,
      ) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );

        await tester.tap(threadButton('Thread · 2'));
        await settle(tester);

        expect(
          tester
              .getBottomLeft(
                find
                    .ancestor(
                      of: inPanel(find.byType(DecisionThread)),
                      matching: find.byType(SingleChildScrollView),
                    )
                    .first,
              )
              .dy,
          tester.getBottomLeft(find.byType(DecisionPane)).dy,
        );
      });

      testWidgets('when Thread · 2 is clicked, '
          'then halfway through the thread shows partly as it slides in.', (
        tester,
      ) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );
        final thread = inPanel(find.byType(DecisionThread));

        await tester.tap(threadButton('Thread · 2'));
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = foldShownAcross(tester, thread);
        await settle(tester);
        final shown = foldShownAcross(tester, thread);

        expect(halfway, inExclusiveRange(0, shown));
      });

      testWidgets('when Thread · 2 is clicked, '
          "then nothing moves any more within motion.md's limit.", (
        tester,
      ) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );

        await tester.tap(threadButton('Thread · 2'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(tester.hasRunningAnimations, isFalse);
      });

      testWidgets('when Thread · 2 is clicked twice, '
          'then the thread is hidden again.', (tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );

        await tester.tap(threadButton('Thread · 2'));
        await settle(tester);
        await tester.tap(threadButton('Thread · 2'));
        await settle(tester);

        expect(inPanel(find.byType(DecisionThread)), findsNothing);
      });
    },
  );

  testWidgets('Given reduced motion, P8 at v2 expanded with its thread, '
      'when Thread · 2 is clicked, '
      'then one frame shows the whole thread and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await showDecision(
      tester,
      DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
      ),
      DecisionsPage.p8.id,
      expanded: true,
    );
    final thread = inPanel(find.byType(DecisionThread));

    await tester.tap(threadButton('Thread · 2'));
    await tester.pump();

    expect(
      (
        tester
            .widget<SizeTransition>(
              find
                  .ancestor(
                    of: thread,
                    matching: find.bySubtype<SizeTransition>(),
                  )
                  .first,
            )
            .sizeFactor
            .value,
        tester.hasRunningAnimations,
      ),
      (1.0, false),
    );
  });

  group(
    'Given P8 at v2 expanded in a desktop window 600 wide, too narrow for it and its thread beside,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
      );

      Future<void> showNarrow(WidgetTester tester) async {
        await showDecision(
          tester,
          backend,
          DecisionsPage.p8.id,
          expanded: true,
        );
        setWindowSize(tester, const Size(600, 800));
        await settle(tester);
      }

      testWidgets('when Thread · 2 is clicked, '
          'then its thread shows.', (tester) async {
        await showNarrow(tester);

        await tester.tap(threadButton('Thread · 2'));
        await settle(tester);

        expect(threadWords(tester), contains(DecisionsPage.p8Reply.text));
      });

      testWidgets(
        'when Thread · 2 is clicked, '
        "then the decision's field keeps its width, its end under the thread's column.",
        (tester) async {
          await showNarrow(tester);

          await tester.tap(threadButton('Thread · 2'));
          await settle(tester);

          expect(
            tester.getTopRight(decisionFoot).dx,
            greaterThan(
              tester.getTopLeft(inPanel(find.byType(DecisionThread))).dx,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given P8 at v2 expanded with its thread shown, and docked again since, '
    'when Expand is clicked, '
    'then halfway through, as the panel grows, its thread shows beside the decision.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
        DecisionsPage.p8.id,
        expanded: true,
      );
      await tester.tap(threadButton('Thread · 2'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Collapse'));
      await settle(tester);

      await tester.tap(find.bySemanticsLabel('Expand'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is DecisionPane && widget.expanded,
          ),
          matching: find.byType(DecisionThread),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given P8 at v2, its v2 seen, marked with a reply you have not seen, '
    'when it shows in the side panel, '
    'then the window tells the server you saw it, with no version.',
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(
            latestVersion: 2,
            seenVersion: 2,
            replyUnseen: true,
          ),
        ),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
      );

      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(backend.seen, [(DecisionsPage.p8.id, null)]);
    },
  );

  testWidgets('Given P8 at v2, the newest you had seen v1, '
      'when it shows in the side panel, '
      'then the window tells the server you saw v2.', (tester) async {
    final backend = DecisionsPage.backend(
      decisions: DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 1),
      ),
      views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
    );

    await showDecision(tester, backend, DecisionsPage.p8.id);

    expect(backend.seen, [(DecisionsPage.p8.id, 2)]);
  });

  group('Given P8 at v2 in the side panel, its v2 seen, unmarked,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 2),
        ),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
    );

    testWidgets('when it shows, '
        'then the window tells the server nothing.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(backend.seen, isEmpty);
    });

    testWidgets('when its agent replies, as the server marks it, '
        'then the window tells the server you saw it, with no version.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(
            latestVersion: 2,
            seenVersion: 2,
            replyUnseen: true,
          ),
        );
      await deliver(tester);
      await tester.pump();

      expect(backend.seen, [(DecisionsPage.p8.id, null)]);
    });
  });
}
