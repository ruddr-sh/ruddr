import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'opens_in_place_test.dart' show openSearch;
import 'queue_test.dart' show inThread;

// A block of a message cuts its words only while it opens, as a fold does:
// at rest, a chat's chip on its first line, a little taller than the line,
// keeps its whole border wherever the thread rests (L325).

/// The agent's reply in Search at 14:[minute], its words [text].
AgentMessage reply(String id, int minute, String text) => AgentMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, minute),
  messageId: id,
  text: text,
);

/// The chip in the open chat's thread.
final chipInThread = find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(MentionChip),
);

/// Scrolls the open chat's thread back from its foot, by some twenty points,
/// until [chip]'s top stands [fraction] of a screen pixel down from a
/// pixel's top edge, the window drawing one pixel a point under the app's
/// zoom.
Future<void> restTopBetweenPixels(
  WidgetTester tester,
  Finder chip, {
  required double fraction,
}) async {
  final position = tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ThreadView),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;
  // How far the chip's top stands from where it should, either way, within
  // half a pixel.
  double off() {
    final top = tester.getTopLeft(chip).dy;
    return (top - fraction + .5) % 1 - .5;
  }

  position.jumpTo(position.pixels + 20);
  await tester.pump();
  // How far the chip moves on the screen for a point of scrolling back.
  final from = tester.getTopLeft(chip).dy;
  position.jumpTo(position.pixels + 1);
  await tester.pump();
  final moves = tester.getTopLeft(chip).dy - from;
  for (var tries = 0; tries < 8 && off().abs() > .01; tries++) {
    position.jumpTo(position.pixels - off() / moves);
    await tester.pump();
  }
  if (off().abs() > .01) {
    throw StateError('the chip rests ${off()} off a pixel at $fraction');
  }
}

/// The rows of the screen across [chip]'s top edge, top to bottom, and
/// across its bottom edge, bottom to top, in the column through its middle,
/// each named for what it shows: `page`, the thread's ground beyond the
/// chip, `chip`, its ground inside, or `border`, its line, and the same
/// name of rows in a run once, as `page, border, chip`.
Future<({String top, String bottom})> edgesOf(
  WidgetTester tester,
  Finder chip,
) async {
  final rect = tester.getRect(chip);
  final painted = await paintWindow(tester);
  final x = rect.center.dx;
  Color row(int y) => painted.at(Offset(x, y + .5));
  String across(int outside, int inside, int step) {
    final page = row(outside - 2 * step), ground = row(inside + 2 * step);
    final runs = <String>[];
    for (var y = outside; y != inside + step; y += step) {
      final pixel = row(y);
      final name = pixel == page
          ? 'page'
          : pixel == ground
          ? 'chip'
          : 'border';
      if (runs.isEmpty || runs.last != name) runs.add(name);
    }
    return runs.join(', ');
  }

  final top = rect.top.floor(), bottom = rect.bottom.floor();
  return (
    top: across(top - 1, top + 2, 1),
    bottom: across(bottom + 1, bottom - 2, -1),
  );
}

void main() {
  testWidgets(
    "Given Search's thread, the coordinator's reply four from its foot whose first line names Retry fix by its number, as its chip, "
    'when the thread rests with the chip on the desktop, its top 0.45 of a screen pixel into a row, '
    'then the chip draws its top border whole, the page, then one row of its border, then its ground, as at its bottom.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: TeamState.atRest,
          threads: {
            TeamState.search.id: [
              for (var i = 0; i < 12; i++)
                reply('before-$i', i, 'Line $i of what came before.'),
              reply(
                'chip',
                30,
                "I had the cause of chat 1's stuck history wrong earlier.\n"
                    'The fix has passed review and is waiting to land.',
              ),
              for (var i = 0; i < 4; i++)
                reply('after-$i', 40 + i, 'Line $i of what came after.'),
            ],
          },
        ),
      );
      await showChat(tester, TeamState.search.id);

      await restTopBetweenPixels(tester, chipInThread, fraction: .45);
      final edges = await edgesOf(tester, chipInThread);

      expect(edges, (top: 'page, border, chip', bottom: 'page, border, chip'));
    },
  );

  testWidgets(
    "Given Search's thread open, "
    "when another block of the agent's reply arrives, "
    'then, halfway open, it shows its words from their foot, cut above where it has opened to.',
    (tester) async {
      const block = 'Both are in the page.';
      final backend = await openSearch(tester);

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 30),
          messageId: 'search-reply',
          text: block,
        ),
      ]);
      await deliver(tester);
      await tester.pump(midMotion);
      final fold = find
          .ancestor(of: inThread(block), matching: find.byType(ClipRect))
          .first;
      final words = tester.getRect(inThread(block));
      final shown = tester.getRect(fold);
      final cut = tester.renderObject<RenderClipRect>(fold).clipBehavior;
      await tester.pump(motionLimit);
      final open = tester.getRect(fold);

      expect(shown.height, lessThan(open.height));
      expect(words.bottom, moreOrLessEquals(shown.bottom));
      expect(cut, Clip.hardEdge);
    },
  );
}
