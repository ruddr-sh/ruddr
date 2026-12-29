import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionEntry;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageQuestionShows;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show atFoot;

import '../support/app.dart';
import '../support/decision_panel.dart';
import '../support/decision_read.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/system.dart' show setReducedMotion;
import 'decision_thread_test.dart' show threadButton;
import 'page_margin_test.dart' show webWith;
import 'thread_foot_test.dart' show talkIn;

// What you send shows whole at its thread's foot, however long it was in the
// box you wrote it in (A579): the box took that room from the view, which had
// held all of the thread, and gives it back as your words go. Once you
// scrolled up, the view stays where you scrolled it. Every thread but the
// chat's tells its foot by one piece (FollowsFoot): here a decision's, in the
// side panel, given the window and on its page; a page's note's, a review's
// and GitHub's in sent_shows_cards_test.dart; a chat's thread, a file's, an
// issue and the chat in sent_shows_threads_test.dart.

/// The page's server with its question P9, and [talk] in P9's thread after
/// the note it came from.
FakeBackend p9Backend({required List<DecisionEntry> talk}) =>
    PagesPage.backend(questions: [PagesPage.p9])..tellView(
      PagesPage.p9.id,
      PagesPage.p9View.copyWith(thread: [...PagesPage.p9View.thread, ...talk]),
    );

/// The scroll the open decision shows its thread in.
Finder get panelView => talkIn(find.byType(DecisionPane));

/// Writes your note [long] paragraphs long in the decision's box, under its
/// thread, and sends it.
Future<void> sendNote(WidgetTester tester, int long) async {
  await writeMine(tester, long, box: decisionWords, view: panelView);
  await tapSend(tester, footSend);
}

/// Writes your note [long] paragraphs long in the expanded decision's box,
/// which stands under its options, beside its thread, and sends it.
Future<void> sendInExpanded(WidgetTester tester, int long) async {
  await writeInDecision(tester, mine(long));
  await settle(tester);
  await tapSend(tester, footSend);
}

/// Where [view], a scroll, stands in each frame from now until motion.md's
/// limit.
Future<List<double>> _standsEachFrame(WidgetTester tester, Finder view) async {
  const frame = Duration(milliseconds: 16);
  final stood = [standsAt(tester, view).pixels];
  for (var passed = frame; passed <= motionLimit; passed += frame) {
    await tester.pump(frame);
    stood.add(standsAt(tester, view).pixels);
  }
  return stood;
}

void main() {
  readsSemantics();

  group('Given a decision whole in the side panel, nothing in its thread,', () {
    Future<void> open(WidgetTester tester) async {
      await showDecision(
        tester,
        lampsBackend(lampsView(context: 1, a: 1, b: 1, c: 1)),
        lamps.id,
      );
      await fitWindowTo(tester, panelView);
      holdsAll(tester, panelView);
    }

    testWidgets('when you send one paragraph, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 1);

      expect(noteStands(tester, 1, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send four paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 4);

      expect(noteStands(tester, 4, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send twelve paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 12);

      expect(noteStands(tester, 12, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    group('and the pointer at rest on its option By size,', () {
      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, inPanel(find.text(bySize)));

        await sendNote(tester, 1);

        expect(noteStands(tester, 1, view: panelView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, inPanel(find.text(bySize)));

        await sendNote(tester, 4);

        expect(noteStands(tester, 4, view: panelView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);
        await restOn(tester, inPanel(find.text(bySize)));

        await sendNote(tester, 12);

        expect(noteStands(tester, 12, view: panelView), (
          endInSight: true,
          atFoot: true,
        ));
      });
    });
  });

  group(
    'Given a decision longer than the side panel holds, scrolled up from its foot,',
    () {
      Future<double> open(WidgetTester tester) async {
        await showDecision(
          tester,
          lampsBackend(
            lampsView(
              context: 4,
              a: 2,
              b: 2,
              c: 2,
              talk: [lampsReply(2, long: 4)],
            ),
          ),
          lamps.id,
        );
        return scrolledUp(tester, find.byType(DecisionPane));
      }

      testWidgets('when you send one paragraph, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendNote(tester, 1);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendNote(tester, 4);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendNote(tester, 12);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });
    },
  );

  group(
    'Given a decision given the window, its thread open and whole in its column,',
    () {
      Future<void> open(WidgetTester tester) async {
        await showDecision(
          tester,
          lampsBackend(
            lampsView(
              context: 1,
              a: 1,
              b: 1,
              c: 1,
              talk: [lampsReply(2, long: 4)],
            ),
          ),
          lamps.id,
          expanded: true,
        );
        await tester.tap(threadButton('Thread · 1'));
        await settle(tester);
        await fitWindowTo(tester, panelView);
        holdsAll(tester, panelView);
      }

      testWidgets('when you send one paragraph, '
          "then it ends at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInExpanded(tester, 1);

        expect(noteStands(tester, 1, view: panelView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send four paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInExpanded(tester, 4);

        expect(noteStands(tester, 4, view: panelView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      testWidgets('when you send twelve paragraphs, '
          "then they end at the view's foot, in sight.", (tester) async {
        await open(tester);

        await sendInExpanded(tester, 12);

        expect(noteStands(tester, 12, view: panelView), (
          endInSight: true,
          atFoot: true,
        ));
      });

      group("and the pointer at rest on its agent's reply,", () {
        testWidgets('when you send one paragraph, '
            "then it ends at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(panelView, 'Reply 2, 1:'));

          await sendInExpanded(tester, 1);

          expect(noteStands(tester, 1, view: panelView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(panelView, 'Reply 2, 1:'));

          await sendInExpanded(tester, 4);

          expect(noteStands(tester, 4, view: panelView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(tester, saidIn(panelView, 'Reply 2, 1:'));

          await sendInExpanded(tester, 12);

          expect(noteStands(tester, 12, view: panelView), (
            endInSight: true,
            atFoot: true,
          ));
        });
      });
    },
  );

  group(
    'Given a decision given the window, its thread open, longer than its column holds and scrolled up from its foot,',
    () {
      Future<double> open(WidgetTester tester) async {
        await showDecision(
          tester,
          lampsBackend(
            lampsView(
              context: 1,
              a: 1,
              b: 1,
              c: 1,
              talk: [lampsReply(2, long: 12)],
            ),
          ),
          lamps.id,
          expanded: true,
        );
        await tester.tap(threadButton('Thread · 1'));
        await settle(tester);
        return scrolledUp(tester, find.byType(DecisionPane));
      }

      testWidgets('when you send one paragraph, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInExpanded(tester, 1);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInExpanded(tester, 4);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendInExpanded(tester, 12);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });
    },
  );

  group("Given a page's question whole in the page's margin,", () {
    Future<void> open(WidgetTester tester) async {
      await startWithPage(tester, p9Backend(talk: const []), webWith());
      await openPageExpanded(tester, shows: PageQuestionShows(PagesPage.p9.id));
      await fitWindowTo(tester, panelView);
      holdsAll(tester, panelView);
    }

    testWidgets('when you send one paragraph, '
        "then it ends at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 1);

      expect(noteStands(tester, 1, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send four paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 4);

      expect(noteStands(tester, 4, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    testWidgets('when you send twelve paragraphs, '
        "then they end at the view's foot, in sight.", (tester) async {
      await open(tester);

      await sendNote(tester, 12);

      expect(noteStands(tester, 12, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    });

    group(
      'and the pointer at rest on its option An overlay with its own instance,',
      () {
        testWidgets('when you send one paragraph, '
            "then it ends at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(
            tester,
            inPanel(find.text('An overlay with its own instance')),
          );

          await sendNote(tester, 1);

          expect(noteStands(tester, 1, view: panelView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send four paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(
            tester,
            inPanel(find.text('An overlay with its own instance')),
          );

          await sendNote(tester, 4);

          expect(noteStands(tester, 4, view: panelView), (
            endInSight: true,
            atFoot: true,
          ));
        });

        testWidgets('when you send twelve paragraphs, '
            "then they end at the view's foot, in sight.", (tester) async {
          await open(tester);
          await restOn(
            tester,
            inPanel(find.text('An overlay with its own instance')),
          );

          await sendNote(tester, 12);

          expect(noteStands(tester, 12, view: panelView), (
            endInSight: true,
            atFoot: true,
          ));
        });
      },
    );
  });

  group(
    "Given a page's question longer than the page's margin holds, scrolled up from its foot,",
    () {
      Future<double> open(WidgetTester tester) async {
        await startWithPage(
          tester,
          p9Backend(talk: [lampsReply(2, long: 12)]),
          webWith(),
        );
        await openPageExpanded(
          tester,
          shows: PageQuestionShows(PagesPage.p9.id),
        );
        return scrolledUp(tester, find.byType(DecisionPane));
      }

      testWidgets('when you send one paragraph, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendNote(tester, 1);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send four paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendNote(tester, 4);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });

      testWidgets('when you send twelve paragraphs, '
          'then the view stays where you scrolled it, your words under it.', (
        tester,
      ) async {
        final stood = await open(tester);

        await sendNote(tester, 12);

        expect(readsAt(tester, panelView), (at: stood, noteUnder: true));
      });
    },
  );

  testWidgets(
    'Given a decision whole in the side panel, a note of four paragraphs in its box, '
    'when you send it, '
    "then the view glides down with it as it opens in, never back, and stands at its foot within motion.md's limit.",
    (tester) async {
      final backend = lampsBackend(lampsView(context: 1, a: 1, b: 1, c: 1));
      await showDecision(tester, backend, lamps.id);
      await fitWindowTo(tester, panelView);
      await writeMine(tester, 4, box: decisionWords, view: panelView);

      await clickFoot(tester, 'Send');
      final stood = await _standsEachFrame(tester, panelView);

      final ways = [
        for (var at = 1; at < stood.length; at++) stood[at] - stood[at - 1],
      ];
      expect(
        (
          steps: ways.where((way) => way > 0).length > 2,
          back: ways.where((way) => way < 0).length,
          atFoot: atFoot(standsAt(tester, panelView)),
        ),
        (steps: true, back: 0, atFoot: true),
      );
    },
  );

  testWidgets(
    'Given reduced motion, a decision whole in the side panel, a note of four paragraphs in its box, '
    'when you send it, '
    "then the frames that show it show it at the view's foot, nothing moving after.",
    (tester) async {
      setReducedMotion(tester);
      final backend = lampsBackend(lampsView(context: 1, a: 1, b: 1, c: 1));
      await showDecision(tester, backend, lamps.id);
      await fitWindowTo(tester, panelView);
      await writeMine(tester, 4, box: decisionWords, view: panelView);

      await clickFoot(tester, 'Send');
      final end = saidIn(panelView, 'Mine, 4:');
      final shown = noteStands(tester, 4, view: panelView);
      final stood = tester.getRect(end);
      await settle(tester);

      expect(shown, (endInSight: true, atFoot: true));
      expect(tester.getRect(end), stood);
    },
  );

  testWidgets(
    'Given a decision whole in the side panel, a note of four paragraphs in its box, and its option By name, half under the box, picked, which brought it into sight, and unpicked, '
    'when you send the note, '
    "then it ends at the view's foot, in sight.",
    (tester) async {
      final backend = lampsBackend(lampsView(context: 1, a: 1, b: 1, c: 1));
      await showDecision(tester, backend, lamps.id);
      await fitWindowTo(tester, panelView);
      await writeMine(tester, 4, box: decisionWords, view: panelView);
      await tester.tap(inPanel(find.text(byName)));
      await settle(tester);
      if (standsAt(tester, panelView).pixels == 0) {
        throw StateError('Nothing scrolled for the option picked.');
      }
      await tester.tap(inPanel(find.text(byName)));
      await settle(tester);

      await clickFoot(tester, 'Send');
      await settle(tester);

      expect(noteStands(tester, 4, view: panelView), (
        endInSight: true,
        atFoot: true,
      ));
    },
  );

  testWidgets(
    "Given a decision whole in the side panel, its agent's reply of twelve paragraphs come in under the option the pointer rests on, out of sight, "
    'when you send one line, '
    'then the view lands near its foot at once, glides the rest of the way, and stands there.',
    (tester) async {
      final view = lampsView(context: 1, a: 1, b: 1, c: 1);
      final backend = lampsBackend(view);
      holdAnswers(backend);
      await showDecision(tester, backend, lamps.id);
      await fitWindowTo(tester, panelView);
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(inPanel(find.text(byQuay))));
      await settle(tester);
      backend.tellView(
        lamps.id,
        view.copyWith(thread: [lampsReply(2, long: 12)]),
      );
      await deliver(tester);
      await settle(tester);
      final far = standsAt(tester, panelView).extentAfter;
      await writeInDecision(tester, 'Which quay comes first?');

      await tester.tap(footSend);
      await tester.pump();
      final near = standsAt(tester, panelView).extentAfter;
      await settle(tester);

      expect(
        (
          far: far > Motion.landingGlide,
          near: near > 0 && near <= Motion.landingGlide,
          atFoot: atFoot(standsAt(tester, panelView)),
        ),
        (far: true, near: true, atFoot: true),
      );
    },
  );
}
