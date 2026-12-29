import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/face_dots.dart';
import '../support/large_team.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart' show inState, openState;
import 'team_test.dart' show rowOf;

// A574: a face's dot stands whole over the face after it wherever a team's
// faces stack, as page 130 draws it, where the next face hid more than half
// of it. Captures of the three places, for the coordinator to hold.

/// Opens the coordinator's chat on [backend] in a window 1280 by 800, two
/// pixels a point, so that the dot's ring is wider than one, and lets it all
/// come in.
Future<void> openTeam(WidgetTester tester, FakeBackend backend) async {
  tester.view
    ..physicalSize = const Size(2560, 1600)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(largeTeamAt),
  );
  await showChat(tester, lead);
}

void main() {
  group(
    'Given a team of 32 whose fourth, at work, waits at an Allow? its coordinator is to answer,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: teamWithADot(
            largeTeamLead(atWork: true, members: Iterable.generate(32)),
          ),
        ),
      );

      testWidgets(
        "when its coordinator's chat opens, "
        "then in the header the fourth's dot stands whole over the fifth's face, ringed by the ground (small-r8/p1 D).",
        (tester) async {
          await openTeam(tester, backend);

          final button = find.byType(TeamButton);
          final dot = await dotIn(
            tester,
            button,
            ground: Palette.of(tester.element(button)).page,
          );
          await captureWindow(tester, 'team/dot-in-header.desktop');

          expect(dot, (overNext: true, whole: true, ringed: true));
        },
      );

      testWidgets(
        'when the list shows its coordinator, '
        "then on its row the fourth's dot stands whole over the fifth's face, ringed by the row's ground.",
        (tester) async {
          await openTeam(tester, backend);

          final faces = find.descendant(
            of: rowOf(lead),
            matching: find.byType(TeamAvatars),
          );
          final dot = await dotIn(
            tester,
            faces,
            ground: tester.widget<TeamAvatars>(faces).ring,
          );
          await captureElement(tester, rowOf(lead), 'team/dot-in-row.desktop');

          expect(dot, (overNext: true, whole: true, ringed: true));
        },
      );
    },
  );

  testWidgets(
    'Given an agent with no team, whose state has an item with four agents on it, the second, at work, waiting at an Allow?, '
    'when its state is opened, '
    "then on that item the second's dot stands whole over the third's face, ringed by the ground.",
    (tester) async {
      final backend = FakeBackend(
        chats: teamWithADot(largeTeamLead(atWork: true, members: const [])),
        states: {
          lead: StateView(
            blocks: [
              StateBlock(
                id: StateBlock.now,
                lines: [QuietPage.line(1, 16, 57, 'S25 in its last review')],
                changedAt: largeTeamAt,
              ),
              StateBlock(
                id: 's25',
                title: 'S25 · Projects and notes',
                members: [
                  for (final index in [2, 3, 4, 5])
                    Member(chat: memberAt(index), name: 'member-$index'),
                ],
                lines: [QuietPage.line(1, 16, 40, 'In its last review')],
                changedAt: largeTeamAt,
              ),
            ],
          ),
        },
      );
      await openTeam(tester, backend);

      await openState(tester);

      final faces = inState(find.byType(TeamAvatars));
      final dot = await dotIn(
        tester,
        faces,
        ground: tester.widget<TeamAvatars>(faces).ring,
      );
      await captureWindow(tester, 'team/dot-in-state.desktop');

      expect(dot, (overNext: true, whole: true, ringed: true));
    },
  );
}
