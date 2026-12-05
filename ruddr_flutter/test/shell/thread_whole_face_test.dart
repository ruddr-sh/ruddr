import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show FaceLeaves, OnItsWayFace, onItsWayAfter;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A thread given the whole panel takes its messages in as a chat takes its
// history (design page 57; L324): with none of them yet, its agent's face
// stands in its middle, and they rise in under it as it rises ahead of
// them; while older ones come above those it shows, the face stands at
// their top.

/// The face where the whole thread's messages will stand, and as it
/// leaves.
Finder get wholeFace => find.descendant(
  of: find.byType(ThreadWhole),
  matching: find.byType(OnItsWayFace),
);

/// [words] under the whole thread's face.
Finder wholeFaceSays(String words) =>
    find.descendant(of: wholeFace, matching: find.text(words));

/// What the whole thread draws of [text].
Finder inWhole(String text) => find.descendant(
  of: find.byType(ThreadWhole),
  matching: find.textContaining(text, findRichText: true),
);

/// A context with no window's latest reply.
const latestReply = 'The same: 212k beside Send, and its sheet says it.';

/// Opens A context with no window's card from its line, then gives it the
/// whole panel, before the card's wait has held [onItsWayAfter].
Future<void> openWhole(WidgetTester tester) async {
  await tester.tap(lineOf(Threaded.context));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(iconNamed('Open in the panel'));
  await tester.pump();
}

void main() {
  group(
    'Given Design pages with its threads, A context with no window\'s messages held on their way,',
    () {
      // Held in the test's own time, which its pumps run.
      testWidgets(
        'when A context is given the whole panel and 600 ms pass, '
        'then its agent\'s face stands working in its middle over "Reading the history…".',
        (tester) async {
          final backend = ThreadedBackend()..holdPages();
          await startThreaded(tester, backend);

          await openWhole(tester);
          await tester.pump(const Duration(milliseconds: 600));

          final whole = tester.getRect(find.byType(ThreadWhole));
          final face = tester.getCenter(
            find.descendant(of: wholeFace, matching: find.byType(ChatAvatar)),
          );
          expect(
            (
              says: wholeFaceSays('Reading the history…').evaluate().length,
              working: tester
                  .widget<ChatAvatar>(
                    find.descendant(
                      of: wholeFace,
                      matching: find.byType(ChatAvatar),
                    ),
                  )
                  .moving,
              across: (face.dx - whole.center.dx).abs() < 1,
              middleHalf:
                  face.dy > whole.top + whole.height / 4 &&
                  face.dy < whole.bottom - whole.height / 4,
            ),
            (says: 1, working: true, across: true, middleHalf: true),
          );
        },
      );

      testWidgets(
        'when A context is given the whole panel, its face comes in, its messages come and half the rise passes, '
        'then its face has risen from its middle, fading, as its latest reply rises in under it, part shown.',
        (tester) async {
          final backend = ThreadedBackend()..holdPages();
          await startThreaded(tester, backend);
          await openWhole(tester);
          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);
          final stood = tester.getCenter(wholeFace);

          backend.letPagesCome();
          await deliver(tester);
          await tester.pump(Motion.full.long ~/ 2);
          final leaving = find.descendant(
            of: find.byType(FaceLeaves),
            matching: wholeFace,
          );
          final reply = opacityOf(tester, inWhole(latestReply));

          expect(
            (
              risen: tester.getCenter(leaving).dy < stood.dy,
              fading:
                  opacityOf(tester, leaving) > 0 &&
                  opacityOf(tester, leaving) < 1,
              reply: reply > 0 && reply < 1,
            ),
            (risen: true, fading: true, reply: true),
          );
        },
      );

      testWidgets(
        'when A context is given the whole panel, its face comes in, its messages come and the rise ends, '
        'then its latest reply shows whole, and no face stands in it.',
        (tester) async {
          final backend = ThreadedBackend()..holdPages();
          await startThreaded(tester, backend);
          await openWhole(tester);
          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);

          backend.letPagesCome();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              reply: opacityOf(tester, inWhole(latestReply)),
              face: wholeFace.evaluate().length,
            ),
            (reply: 1.0, face: 0),
          );
        },
      );
    },
  );

  group(
    'Given Design pages with its threads, A context with no window read two messages a page, each page before its newest held on its way,',
    () {
      late ThreadedBackend backend;

      setUp(
        () => backend = ThreadedBackend(threadPageSize: 2)..holdOlderPages(),
      );

      testWidgets(
        'when A context is given the whole panel and 600 ms pass, '
        'then its agent\'s face stands at the top of its messages over "Reading the history…", above your question on its newest page.',
        (tester) async {
          await startThreaded(tester, backend);

          await openWhole(tester);
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pump(motionLimit);

          expect(
            (
              says: wholeFaceSays('Reading the history…').evaluate().length,
              above:
                  tester.getRect(wholeFace).bottom <=
                  tester.getRect(inWhole('Good. And the phone?')).top,
            ),
            (says: 1, above: true),
          );
        },
      );

      testWidgets(
        'when A context is given the whole panel, its face comes in, its pages come and the rise ends, '
        'then your question it started from shows whole, and no face stands in it.',
        (tester) async {
          await startThreaded(tester, backend);
          await openWhole(tester);
          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);

          backend.letOlderPagesCome();
          await settle(tester);

          expect(
            (
              question: opacityOf(tester, inWhole('Before L67')),
              face: wholeFace.evaluate().length,
            ),
            (question: 1.0, face: 0),
          );
        },
      );
    },
  );
}
