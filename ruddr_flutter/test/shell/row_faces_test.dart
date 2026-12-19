import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show FontSizes;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart';

import '../support/app.dart';
import '../support/avatars.dart';
import '../support/fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/phone.dart';
import 'team_test.dart' show minisOf, openStrip, rowOf;

// A row shows up to nine working members' faces (L290; shell.md, *A row
// shows up to nine working members' faces*; design page 51, n4): past nine
// it shows eight, then a ball in the project's colour holding +N for the
// rest, moving as a working face does; the chat's team strip shows them
// all; the phone's rows take the same rule.

/// [count] members of Search's team, each at work.
List<Chat> workingMembers(int count) => [
  for (var at = 1; at <= count; at++)
    TeamState.member(
      id: 300 + at,
      name: 'member-$at',
      of: ChatState.search,
      kind: AgentKind.claude,
      seed: 'face$at',
      agentId: 'w$at',
      state: AgentState.working,
    ),
];

/// The chats with Search coordinating [members], and the members' own.
FakeBackend searchWith(List<Chat> members) => FakeBackend(
  chats: [
    for (final chat in ChatState.atRest)
      chat.id == ChatState.search.id
          ? TeamState.teamOf(ChatState.search, members)
          : chat,
    ...members,
  ],
);

/// The faces on Search's row, the ball's not among them.
Finder get searchFaces => find.descendant(
  of: minisOf(ChatState.search.id),
  matching: find.byWidgetPredicate(
    (widget) => widget is Avatar && widget.ball == null,
  ),
);

/// The ball on Search's row.
Finder get searchBall => find.descendant(
  of: minisOf(ChatState.search.id),
  matching: find.byWidgetPredicate(
    (widget) => widget is Avatar && widget.ball != null,
  ),
);

/// What the one ball on Search's row holds, and its colour.
({String label, Color colour})? ballOf(WidgetTester tester) =>
    tester.widget<Avatar>(searchBall).ball;

/// Where the time on the row of [chat] ends, at its right.
double timeEndOf(WidgetTester tester, Chat chat) => tester
    .getRect(
      find.descendant(
        of: rowOf(chat.id),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.softWrap == false &&
              widget.style?.fontSize == FontSizes.xs,
        ),
      ),
    )
    .right;

/// Search, its agent asking an Allow? for [members], working.
Chat searchAsking(List<Chat> members) => TeamState.teamOf(
  ChatState.search.copyWith(
    approvals: [
      Approval(
        id: 'tests',
        summary: 'flutter test',
        requestedAt: DateTime(2026, 11, 6, 14, 30),
      ),
    ],
  ),
  members,
);

void main() {
  group('Given Search with nine members at work, on the desktop,', () {
    late FakeBackend backend;

    setUp(() {
      backend = searchWith(workingMembers(9));
    });

    testWidgets('when the window opens, '
        "then Search's row shows the nine faces, and no ball.", (tester) async {
      await pumpApp(tester, backend: backend);

      expect(
        (
          faces: searchFaces.evaluate().length,
          balls: searchBall.evaluate().length,
        ),
        (faces: 9, balls: 0),
      );
    });
  });

  group('Given Search with twelve members at work, on the desktop,', () {
    late FakeBackend backend;

    setUp(() {
      backend = searchWith(workingMembers(12));
    });

    testWidgets(
      'when the window opens, '
      "then Search's row shows eight faces, then a ball in Larch's colour holding +4.",
      (tester) async {
        await pumpApp(tester, backend: backend);

        expect(
          (faces: searchFaces.evaluate().length, ball: ballOf(tester)),
          (
            faces: 8,
            ball: (
              label: '+4',
              colour: AvatarPalettes.dotOf(ChatState.search.palette),
            ),
          ),
        );
      },
    );

    testWidgets(
      'when the window opens and the ball is followed over its rise and fall, '
      'then it stands at more than one height.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        final rises = <double>[];
        final step = Motion.full.bob ~/ 4;
        for (var at = 0; at < 8; at++) {
          await tester.pump(step);
          rises.add(riseOf(tester, searchBall));
        }

        expect(rises.toSet().length, greaterThan(1));
      },
    );

    testWidgets("when Search's team strip opens, "
        'then it lists all twelve.', (tester) async {
      await openStrip(tester, ChatState.search.id, backend: backend);

      expect(find.byType(StripRow), findsNWidgets(12));
    });
  });

  group('Given Search with twelve members at work, on the phone,', () {
    late FakeBackend backend;

    setUp(() {
      backend = searchWith(workingMembers(12));
    });

    testWidgets(
      'when Home opens, '
      "then Search's row shows eight faces, then a ball in Larch's colour holding +4.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        expect(
          (faces: searchFaces.evaluate().length, ball: ballOf(tester)),
          (
            faces: 8,
            ball: (
              label: '+4',
              colour: AvatarPalettes.dotOf(ChatState.search.palette),
            ),
          ),
        );
      },
    );
  });

  // A row's counts and time end at its right edge, however many faces its
  // foot shows (L453; shell.md, *One row per chat, its counts before its
  // time*).
  group(
    'Given Search with twelve members at work, its row showing eight faces and a ball, on the desktop,',
    () {
      late List<Chat> members;
      late FakeBackend backend;

      setUp(() {
        members = workingMembers(12);
        backend = searchWith(members);
      });

      testWidgets('when the window opens, '
          "then Search's time ends where its faces end.", (tester) async {
        await pumpApp(tester, backend: backend);

        expect(
          timeEndOf(tester, ChatState.search),
          tester.getRect(minisOf(ChatState.search.id)).right,
        );
      });

      testWidgets('when the window opens, '
          "then Search's time ends where Design pages' time ends.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        expect(
          timeEndOf(tester, ChatState.search),
          timeEndOf(tester, ChatState.designPages),
        );
      });

      testWidgets(
        "when Search's agent asks an Allow? and its count opens in whole, "
        "then Search's time ends where it ended.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          final ended = timeEndOf(tester, ChatState.search);

          backend.chats = [
            for (final chat in backend.chats)
              chat.id == ChatState.search.id ? searchAsking(members) : chat,
          ];
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(timeEndOf(tester, ChatState.search), ended);
        },
      );
    },
  );

  group('Given Search with no members at work, on the desktop,', () {
    late FakeBackend backend;

    setUp(() {
      backend = searchWith(const []);
    });

    testWidgets('when the window opens, '
        "then Search's time ends where Design pages' time ends.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      expect(
        timeEndOf(tester, ChatState.search),
        timeEndOf(tester, ChatState.designPages),
      );
    });
  });
}
