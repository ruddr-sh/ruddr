import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_threads_wait_test.dart' show holdPageViews;

// A page's notes and a decision's thread rise in under the face they waited
// behind, as a chat's history does (chat.md, *The history rises in under its
// face*; loading.md, *What it read rises in as the face goes*;
// history-glide/c1): the piece they share does it (WaitsFor).

/// The view [finder]'s one widget waits in, behind its face.
Finder viewOf(Finder finder) =>
    find.ancestor(of: finder, matching: find.byType(WaitsFor)).first;

/// How whole what [finder] finds is drawn in the view it waits in, and how
/// far under that view's top it stands, wherever the view itself slides.
({double shows, double under}) standsInView(
  WidgetTester tester,
  Finder finder,
) {
  final view = tester.element(viewOf(finder));
  var shows = 1.0;
  tester.element(finder).visitAncestorElements((ancestor) {
    if (ancestor.widget case FadeTransition(:final opacity)) {
      shows *= opacity.value;
    }
    return ancestor != view;
  });
  return (
    shows: shows,
    under: tester.getTopLeft(finder).dy - tester.getTopLeft(viewOf(finder)).dy,
  );
}

/// Pumps the frames that bring what the server told, until [finder] finds it.
Future<void> comes(WidgetTester tester, Finder finder) async {
  await tester.pump();
  for (var frame = 0; frame < 5 && finder.evaluate().isEmpty; frame++) {
    await tester.pump();
  }
}

/// Lets the view that waits show its face, and the face come in whole.
Future<void> faceComesIn(WidgetTester tester) async {
  await tester.pump(onItsWayAfter);
  await tester.pump(motionLimit);
}

/// Completes [held], which [face]'s view waits for, and reads the face and
/// [line], of what comes, half the rise on, each against where it stands
/// before or after it.
Future<({bool faceRisen, bool faceFading, bool lineFading, bool lineBelow})>
comesHalfway(
  WidgetTester tester,
  Completer<void> held, {
  required Finder face,
  required Finder line,
}) async {
  final stood = standsInView(tester, face).under;
  held.complete();
  await comes(tester, line);
  await tester.pump(Motion.full.long ~/ 2);
  final leaving = standsInView(tester, face);
  final coming = standsInView(tester, line);
  await tester.pump(Motion.full.long);
  await tester.pump();
  final rests = standsInView(tester, line).under;
  printOnFailure('$stood $leaving $coming $rests');
  return (
    faceRisen: leaving.under < stood,
    faceFading: leaving.shows > 0 && leaving.shows < 1,
    lineFading: coming.shows > 0 && coming.shows < 1,
    lineBelow: coming.under > rests && coming.under - rests < historyRise,
  );
}

/// What [comesHalfway] reads as what a view read rises in under its face.
const rising = (
  faceRisen: true,
  faceFading: true,
  lineFading: true,
  lineBelow: true,
);

void main() {
  readsSemantics();

  final face = find.byType(WaitFace);
  final note = find.text(PagesPage.noteWords, findRichText: true);

  group(
    'Given Design pages on the desktop, its decisions page holding your note on a rule,',
    () {
      late FakeBackend backend;

      setUp(() => backend = PagesPage.backend(view: PagesPage.v1));

      testWidgets(
        'when the server holds its view, the page and its Threads open, the face comes in, the view comes and half the rise passes, '
        "then in the margin the face has risen from where it stood, fading, as your note rises in under it, part shown, less than its rise below its place.",
        (tester) async {
          final held = holdPageViews(backend);
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(tester);
          await tester.tap(threadsButton);
          await tester.pump();
          await faceComesIn(tester);

          final halfway = await comesHalfway(
            tester,
            held,
            face: inMargin(face),
            line: inMargin(note),
          );

          expect(halfway, rising);
        },
      );

      testWidgets(
        'when the system asks for reduced motion, the server holds its view, the page and its Threads open, the face comes in and the view comes, '
        'then your note stands whole in the margin at once, with no face.',
        (tester) async {
          setReducedMotion(tester);
          final held = holdPageViews(backend);
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(tester);
          await tester.tap(threadsButton);
          await tester.pump();
          await faceComesIn(tester);
          final waited = inMargin(face).evaluate().length;

          held.complete();
          await comes(tester, inMargin(note));
          await tester.pump();

          expect(
            (
              waited: waited,
              face: inMargin(face).evaluate().length,
              shows: standsInView(tester, inMargin(note)).shows,
            ),
            (waited: 1, face: 0, shows: 1.0),
          );
        },
      );

      testWidgets(
        'when the page opened before opens again with its Threads, the server holding its view, '
        'then your note stands whole in the margin at its place from the first frame, with no face.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(tester);
          await closeSidePanel(tester);
          holdPageViews(backend);
          await openPageIn(tester);

          await tester.tap(threadsButton);
          await comes(tester, inMargin(note));
          final first = standsInView(tester, inMargin(note));
          final faces = inMargin(face).evaluate().length;
          await letPageSettle(tester);
          final rests = standsInView(tester, inMargin(note));

          expect(
            (shows: first.shows, moved: rests.under - first.under, face: faces),
            (shows: 1.0, moved: 0.0, face: 0),
          );
        },
      );
    },
  );

  group(
    'Given Design pages on the phone, its decisions page holding your note on a rule, the server holding its view, the page and its Threads open, and the face come in,',
    () {
      Future<(FakeBackend, Completer<void>)> open(WidgetTester tester) async {
        final backend = PagesPage.backend(view: PagesPage.v1);
        final held = holdPageViews(backend);
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await openPageIn(tester);
        await tester.tap(threadsButton);
        await tester.pump();
        await faceComesIn(tester);
        return (backend, held);
      }

      Finder inSheet(Finder finder) =>
          find.descendant(of: theSheet, matching: finder);

      testWidgets(
        'when the view comes and half the rise passes, '
        "then in the sheet the face has risen from where it stood, fading, as your note's row rises in under it, part shown, less than its rise below its place.",
        (tester) async {
          final (_, held) = await open(tester);

          final halfway = await comesHalfway(
            tester,
            held,
            face: inSheet(face),
            line: inSheet(note),
          );

          expect(halfway, rising);
        },
      );

      testWidgets(
        "when the view comes, its rise ends and the server tells its agent's reply in your note, "
        "then your note's row stays whole where it stands, with no face.",
        (tester) async {
          final (backend, held) = await open(tester);

          held.complete();
          await letPageSettle(tester);
          final rested = standsInView(tester, inSheet(note));
          backend.tellPage(PagesPage.id, PagesPage.v1Talked);
          await deliver(tester);
          final now = standsInView(tester, inSheet(note));

          expect(
            (
              rested: rested.shows,
              shows: now.shows,
              moved: now.under - rested.under,
              face: inSheet(face).evaluate().length,
            ),
            (rested: 1.0, shows: 1.0, moved: 0.0, face: 0),
          );
        },
      );
    },
  );

  group('Given Shell P8 on the desktop, your note on A in its thread,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
    );

    final inThread = inPanel(
      find.text(DecisionsPage.p8Note.text!, findRichText: true),
    );

    testWidgets(
      'when the server holds its view, it opens in the side panel, the face comes in, the view comes and half the rise passes, '
      'then the face has risen from where it stood, fading, as your note rises in under it, part shown, less than its rise below its place.',
      (tester) async {
        final held = holdDecisionViews(backend);
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await faceComesIn(tester);

        final halfway = await comesHalfway(
          tester,
          held,
          face: inPanel(face),
          line: inThread,
        );

        expect(halfway, rising);
      },
    );

    testWidgets(
      "when it opens in the side panel behind its face, its rise ends and the server tells Design pages' reply under your note, "
      'then your note stays whole where it stands, with no face.',
      (tester) async {
        final held = holdDecisionViews(backend);
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await faceComesIn(tester);
        held.complete();
        await comes(tester, inThread);
        await settle(tester);
        final rested = standsInView(tester, inThread);

        backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Thread);
        await deliver(tester);
        final now = standsInView(tester, inThread);

        expect(
          (
            rested: rested.shows,
            shows: now.shows,
            moved: now.under - rested.under,
            face: inPanel(face).evaluate().length,
          ),
          (rested: 1.0, shows: 1.0, moved: 0.0, face: 0),
        );
      },
    );
  });

  group('Given Shell P8 on the phone, your note on A in its thread,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
    );

    final inThread = wordsOnDecision(DecisionsPage.p8Note.text!);

    testWidgets(
      'when the server holds its view, its screen opens, the face comes in, the view comes and half the rise passes, '
      'then the face has risen from where it stood, fading, as your note rises in under it, part shown, less than its rise below its place.',
      (tester) async {
        final held = holdDecisionViews(backend);
        await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
        await faceComesIn(tester);

        final halfway = await comesHalfway(
          tester,
          held,
          face: onDecision(face),
          line: inThread,
        );

        expect(halfway, rising);
      },
    );
  });
}
