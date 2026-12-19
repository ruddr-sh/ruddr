import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/unselected.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show longReply, noteOf;
import 'page_margin_test.dart' show n4Card;
import 'thread_fold_test.dart' show showN4Whole;
import 'thread_hover_test.dart' show outsideThePanel, showThreads;

// A card whose thread is taller than its room (threads.md, *A card open
// whole scrolls to its foot*; L171): open, it takes at most half the
// margin's room, its head at its top and its box at its foot, its messages
// scrolling between them; open or whole, it opens on its newest message,
// whose end stands above the box.

/// [thread]'s card's box.
Finder boxOf(ChatThread thread) =>
    find.descendant(of: cardOf(thread), matching: find.byType(ThreadBox));

/// [thread]'s card's head, the row its title stands in.
Finder headRowOf(ChatThread thread) => find
    .ancestor(of: headOfCard(thread), matching: find.byType(Unselected))
    .first;

/// The Threads panel's margin of cards.
final margin = find.byType(MarginCards);

/// Design pages' threads in the panel, A context with no window's last
/// message a 40-line reply of yours.
Future<void> showContextLong(WidgetTester tester) async {
  final backend = Threaded.backend();
  backend.writeToThread(Threaded.context.id, [longReply]);
  await showThreads(tester, backend);
}

void main() {
  readsSemantics();

  group(
    'Given A context with no window open, its last message a 40-line reply of yours, '
    'when the Threads panel shows,',
    () {
      testWidgets('then nothing overflows.', (tester) async {
        await showContextLong(tester);

        expect(tester.takeException(), isNull);
      });

      testWidgets('then its card stands inside the margin.', (tester) async {
        await showContextLong(tester);
        final card = tester.getRect(cardOf(Threaded.context));
        final room = tester.getRect(margin);

        expect(
          (top: card.top >= room.top, bottom: card.bottom <= room.bottom),
          (top: true, bottom: true),
        );
      });

      testWidgets('then its card is at most half the margin tall.', (
        tester,
      ) async {
        await showContextLong(tester);

        expect(
          tester.getSize(cardOf(Threaded.context)).height,
          lessThanOrEqualTo(tester.getSize(margin).height / 2),
        );
      });

      testWidgets(
        'then its head stands whole at its top and its box at its foot.',
        (tester) async {
          await showContextLong(tester);
          final card = tester.getRect(cardOf(Threaded.context));
          final head = tester.getRect(headRowOf(Threaded.context));
          final box = tester.getRect(boxOf(Threaded.context));

          expect(
            (headTop: head.top - card.top, boxFoot: card.bottom - box.bottom),
            (headTop: 11, boxFoot: 13),
          );
        },
      );

      testWidgets("then your reply's end stands one gap above the box.", (
        tester,
      ) async {
        await showContextLong(tester);

        expect(
          tester.getRect(boxOf(Threaded.context)).top -
              tester.getRect(noteOf(longReply.id)).bottom,
          8,
        );
      });
    },
  );

  group('Given A context with no window open, its messages short, '
      'when the Threads panel shows,', () {
    testWidgets('then its first message stands one gap under its head.', (
      tester,
    ) async {
      await showThreads(tester, Threaded.backend());
      final notes = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(ThreadNote),
      );

      expect(
        tester.getRect(notes.first).top -
            tester.getRect(headRowOf(Threaded.context)).bottom,
        8,
      );
    });

    testWidgets('then the box stands one gap under its last message.', (
      tester,
    ) async {
      await showThreads(tester, Threaded.backend());
      final notes = find.descendant(
        of: cardOf(Threaded.context),
        matching: find.byType(ThreadNote),
      );

      expect(
        tester.getRect(boxOf(Threaded.context)).top -
            tester.getRect(notes.last).bottom,
        8,
      );
    });
  });

  group(
    'Given A context with no window open in the Threads panel, its last message a 40-line reply of yours,',
    () {
      testWidgets('when the pointer rests on its card and it opens whole, '
          "then your reply's end stands one gap above the box.", (
        tester,
      ) async {
        await showContextLong(tester);
        final mouse = await mouseIn(tester);

        await mouse.moveTo(tester.getCenter(cardOf(Threaded.context)));
        await tester.pump(Motion.cardRest);
        await settle(tester);

        expect(
          (
            look: lookOf(tester, Threaded.context),
            gap:
                tester.getRect(boxOf(Threaded.context)).top -
                tester.getRect(noteOf(longReply.id)).bottom,
          ),
          (look: ThreadCardLook.whole, gap: 8),
        );
      });

      testWidgets(
        'when the pointer rests on its card, then leaves the panel, '
        "then it stands open again, your reply's end one gap above the box.",
        (tester) async {
          await showContextLong(tester);
          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(cardOf(Threaded.context)));
          await tester.pump(Motion.cardRest);
          await settle(tester);

          await mouse.moveTo(outsideThePanel(tester));
          await settle(tester);

          expect(
            (
              look: lookOf(tester, Threaded.context),
              gap:
                  tester.getRect(boxOf(Threaded.context)).top -
                  tester.getRect(noteOf(longReply.id)).bottom,
            ),
            (look: ThreadCardLook.open, gap: 8),
          );
        },
      );
    },
  );

  testWidgets(
    "Given v1 given the window with n4's 40-line reply, its threads beside it, "
    "when n4's card is clicked and opens whole, "
    "then the reply's last line stands just above its field.",
    (tester) async {
      await showN4Whole(tester);
      final reply = tester.getRect(
        find
            .descendant(
              of: n4Card,
              matching: find.textContaining(
                'Line 40 of the reply',
                findRichText: true,
              ),
            )
            .first,
      );
      final field = tester.getRect(
        find.descendant(of: n4Card, matching: find.byType(EditableText)).first,
      );

      expect(field.top - reply.bottom, inInclusiveRange(0, 20));
    },
  );
}
