import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/long_lists.dart';
import '../support/long_team.dart';
import '../support/motion.dart';
import '../support/state_strip.dart';
import '../support/team_rows.dart';

// L599: a long team's strip takes at most half the room between its chat's
// header and its message box, and past that its rows scroll in it.

/// The strip and the message box in the window, and the rows the strip has
/// whole in sight, by name.
({Rect strip, Rect box, List<String> rows}) read(WidgetTester tester) {
  final strip = tester.getRect(find.byType(TeamStrip));
  return (
    strip: strip,
    box: tester.getRect(find.byType(Composer)),
    rows: [
      for (final (index, name) in teamRowNames(tester).indexed)
        if (tester.getRect(find.byType(StripRow).at(index)) case final at
            when at.top >= strip.top && at.bottom <= strip.bottom)
          name,
    ],
  );
}

/// Whether [strip] takes half the room from its own top down to [box], to
/// half a pixel.
bool takesHalf(Rect strip, Rect box) =>
    (strip.height * 2 - (box.top - strip.top)).abs() <= 1;

/// How far up from the strip's foot it fades into its ground: the one box
/// drawn in a gradient over its rows.
double fadeOf(WidgetTester tester) => tester
    .getSize(
      find.descendant(
        of: find.byType(TeamStrip),
        matching: find.byWidgetPredicate(
          (widget) => switch (widget) {
            DecoratedBox(decoration: BoxDecoration(gradient: _?)) => true,
            _ => false,
          },
        ),
      ),
    )
    .height;

/// Where the row of the member named [name] stands in the window.
double topOf(WidgetTester tester, String name) =>
    tester.getRect(find.widgetWithText(StripRow, name)).top;

/// Goes back from the agent's screen to its chat, and reads how tall its
/// team's strip stands in each frame until it has come in.
Future<List<double>> heightsGoingBack(WidgetTester tester) {
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(openScreenProvider.notifier).close();
  return eachFrame(
    tester,
    motionLimit,
    () => tester.getSize(find.byType(TeamStrip)).height,
  );
}

void main() {
  testWidgets(
    'Given a team of 26 in a window of 1280 by 800, '
    "when its team's strip opens, "
    'then it takes half the room over the message box, which stands whole, from its first rows.',
    (tester) async {
      const window = Size(1280, 800);

      await openTeamIn(tester, teamBackend(teamOf(to: 26)), window: window);
      final (:strip, :box, :rows) = read(tester);

      expect(takesHalf(strip, box), isTrue, reason: '$strip over $box');
      expect((Offset.zero & window).contains(box.bottomCenter), isTrue);
      expect(rows.first, 'member 1');
      expect(rows, isNot(contains('member 26')));
    },
  );

  testWidgets('Given a team of 26 in a window 640 tall, '
      "when its team's strip opens, "
      'then it takes half the room over the message box, which stands whole.', (
    tester,
  ) async {
    const window = Size(1280, 640);

    await openTeamIn(tester, teamBackend(teamOf(to: 26)), window: window);
    final (:strip, :box, rows: _) = read(tester);

    expect(takesHalf(strip, box), isTrue, reason: '$strip over $box');
    expect((Offset.zero & window).contains(box.bottomCenter), isTrue);
  });

  testWidgets('Given a team of 60 in a window of 1280 by 800, '
      "when its team's strip opens, "
      'then it takes half the room over the message box, which stands whole.', (
    tester,
  ) async {
    const window = Size(1280, 800);

    await openTeamIn(tester, teamBackend(teamOf(to: 60)), window: window);
    final (:strip, :box, rows: _) = read(tester);

    expect(takesHalf(strip, box), isTrue, reason: '$strip over $box');
    expect((Offset.zero & window).contains(box.bottomCenter), isTrue);
  });

  testWidgets('Given a team of 60 in a window 640 tall, '
      "when its team's strip opens, "
      'then it takes half the room over the message box, which stands whole.', (
    tester,
  ) async {
    const window = Size(1280, 640);

    await openTeamIn(tester, teamBackend(teamOf(to: 60)), window: window);
    final (:strip, :box, rows: _) = read(tester);

    expect(takesHalf(strip, box), isTrue, reason: '$strip over $box');
    expect((Offset.zero & window).contains(box.bottomCenter), isTrue);
  });

  testWidgets("Given a team of 26 with its strip open, "
      'when you write ten lines in the message box, '
      'then its strip gives way with the thread, taking half the room left.', (
    tester,
  ) async {
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: const Size(1280, 800),
    );
    final before = read(tester);

    await tester.enterText(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
      List.filled(10, 'One more line').join('\n'),
    );
    await settle(tester);
    final after = read(tester);

    expect(after.box.height, greaterThan(before.box.height));
    expect(
      takesHalf(after.strip, after.box),
      isTrue,
      reason: '${after.strip} over ${after.box}',
    );
  });

  testWidgets('Given a team of three in a window of 1280 by 800, '
      "when its team's strip opens, "
      'then it shows each of its rows, and scrolls none.', (tester) async {
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 3)),
      window: const Size(1280, 800),
    );
    final rows = read(tester).rows;

    expect(rows, ['member 1', 'member 2', 'member 3']);
    expect(positionIn(tester, find.byType(TeamStrip)).maxScrollExtent, 0);
  });

  testWidgets('Given a team of 26 with its strip open, '
      'when the wheel turns over the strip, '
      'then its rows scroll, and the thread stays.', (tester) async {
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: const Size(1280, 800),
    );
    final row = topOf(tester, 'member 5');
    final thread = positionIn(tester, find.byType(ThreadView)).pixels;

    await scrollStrip(tester, by: 90);

    expect(topOf(tester, 'member 5'), lessThan(row));
    expect(positionIn(tester, find.byType(ThreadView)).pixels, thread);
  });

  testWidgets('Given a team of 26 with its strip open, '
      'when the wheel turns up over the thread, '
      'then the thread scrolls, and the rows stay.', (tester) async {
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: const Size(1280, 800),
    );
    final row = topOf(tester, 'member 5');
    final thread = positionIn(tester, find.byType(ThreadView)).pixels;

    await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -90);
    await settle(tester);

    expect(topOf(tester, 'member 5'), row);
    expect(
      positionIn(tester, find.byType(ThreadView)).pixels,
      isNot(closeTo(thread, 1)),
    );
  });

  testWidgets('Given a team of 26 in a window of 1280 by 800, '
      "when its team's strip opens, "
      'then it fades at its foot, over the rows that follow.', (tester) async {
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: const Size(1280, 800),
    );
    final fade = fadeOf(tester);

    expect(fade, greaterThan(0));
    expect(read(tester).rows, isNot(contains('member 26')));
  });

  testWidgets('Given a team of 26 with its strip open, '
      'when its rows scroll to the last one, '
      'then the last one stands whole, and nothing fades.', (tester) async {
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 26)),
      window: const Size(1280, 800),
    );
    final before = fadeOf(tester);

    await scrollStrip(tester, by: 2000);

    expect(before, greaterThan(0));
    expect(fadeOf(tester), 0);
    expect(read(tester).rows.last, 'member 26');
  });

  testWidgets('Given a team of three in a window of 1280 by 800, '
      "when its team's strip opens, "
      'then nothing of it fades.', (tester) async {
    await openTeamIn(
      tester,
      teamBackend(teamOf(to: 3)),
      window: const Size(1280, 800),
    );
    final fade = fadeOf(tester);

    expect(fade, 0);
  });

  testWidgets(
    "Given a team of 26 with its strip open and its agent's screen in the chat's place, "
    'when you go back to its chat, '
    'then its strip stands as tall in each frame as in the last.',
    (tester) async {
      await openTeamIn(
        tester,
        teamBackend(teamOf(to: 26)),
        window: const Size(1280, 800),
      );
      await showAgentScreen(tester, buildTeam);

      final heights = await heightsGoingBack(tester);

      expect(heights.last, greaterThan(0));
      expect(heights, everyElement(heights.last));
    },
  );

  testWidgets(
    "Given a team of 26 with its strip open, ten lines written and its agent's screen in the chat's place, "
    'when you go back to its chat, '
    'then its strip stands as tall in each frame as in the last.',
    (tester) async {
      await openTeamIn(
        tester,
        teamBackend(teamOf(to: 26)),
        window: const Size(1280, 800),
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(Composer),
          matching: find.byType(EditableText),
        ),
        List.filled(10, 'One more line').join('\n'),
      );
      await settle(tester);
      await showAgentScreen(tester, buildTeam);

      final heights = await heightsGoingBack(tester);

      expect(heights.last, greaterThan(0));
      expect(heights, everyElement(heights.last));
    },
  );

  group('Given a team of 26 with its strip scrolled to its middle,', () {
    testWidgets('when its first member goes, '
        'then the row you were on stays where it stood.', (tester) async {
      final backend = teamBackend(teamOf(to: 26));
      await openTeamIn(tester, backend, window: const Size(1280, 800));
      await scrollStrip(tester, by: 200);
      final name = read(tester).rows.first;
      final before = topOf(tester, name);

      backend.chats = teamOf(from: 2, to: 26);
      await tester.pump();
      await settle(tester);

      expect(find.widgetWithText(StripRow, 'member 1'), findsNothing);
      expect(topOf(tester, name), closeTo(before, .5));
    });

    testWidgets('when a member comes over its first, '
        'then the row you were on stays where it stood.', (tester) async {
      final backend = teamBackend(teamOf(from: 2, to: 27));
      await openTeamIn(tester, backend, window: const Size(1280, 800));
      await scrollStrip(tester, by: 200);
      final name = read(tester).rows.first;
      final before = topOf(tester, name);

      backend.chats = teamOf(to: 27);
      await tester.pump();
      await settle(tester);

      expect(find.widgetWithText(StripRow, 'member 1'), findsOneWidget);
      expect(topOf(tester, name), closeTo(before, .5));
    });

    testWidgets('when it closes and opens again, '
        'then it opens on its first rows.', (tester) async {
      await openTeamIn(
        tester,
        teamBackend(teamOf(to: 26)),
        window: const Size(1280, 800),
      );
      await scrollStrip(tester, by: 200);
      final scrolled = read(tester).rows.first;

      await openTeamStrip(tester);
      await openTeamStrip(tester);
      final again = read(tester).rows.first;

      expect((scrolled == 'member 1', again), (false, 'member 1'));
    });
  });
}
