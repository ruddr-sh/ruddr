import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionState;
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone_head_fixtures.dart';
import 'window_bar_test.dart' show headerRowOf, panelHeadOf;

// On the desktop, a chat's head takes the phone's two rows where one line
// would cut its name short of the whole of it, or of its first 26
// characters for a longer one: its name over its project with Pause and ⋯,
// then its team's faces and doors in a row under it (phone.md, *A chat's
// head, in two rows*; L188). It goes back to one line once the name fits
// there with a little room to spare. Conflict resolution v2 has a team of
// eight and its three doors; on one line, its name needs the room every
// kind of door leaves, the Code and Terminals doors' too, which it hasn't
// (A131; A156's answer A; terminal/p5 D), each its icon at every width
// (newchat/p1 A), which a window 1108 wide gives it.

/// Starts the desktop app in a window [width] wide on [backend], and opens
/// Conflict resolution v2.
Future<void> openInWindow(
  WidgetTester tester,
  FakeBackend backend, {
  required double width,
}) async {
  resizeWindow(tester, width);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await showChat(tester, PhoneHead.alone.id);
  await settle(tester);
}

/// Makes the window [width] wide, as tall as the desktop's drawing.
void resizeWindow(WidgetTester tester, double width) {
  tester.view
    ..physicalSize = Size(width, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Whether the head stands in two rows.
bool twoRows() => find.byType(DoorsRow).evaluate().isNotEmpty;

/// The head's name, [name], as it lays out.
RenderParagraph headName(WidgetTester tester, String name) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: find.byType(ChatName), matching: find.text(name)),
    );

/// Conflict resolution v2's server, with a team of eight and its three
/// doors.
FakeBackend teamOfEight() =>
    PhoneHead.backend(team: 8, doors: PhoneHead.allDoors);

/// The head's form in each of the next [frames] frames: whether it stands
/// in two rows, and its doors, in their order.
Future<List<({bool two, String doors})>> formsIn(
  WidgetTester tester, {
  required int frames,
}) async => [
  for (var frame = 0; frame < frames; frame++)
    await tester
        .pump(const Duration(milliseconds: 16))
        .then(
          (_) => (
            two: twoRows(),
            doors: [
              for (final door in tester.widgetList<ChatDoor>(
                find.byType(ChatDoor),
              ))
                door.kind.label,
            ].join(', '),
          ),
        ),
];

/// Where the chat's head and the side panel's end, in each of the next
/// [frames] frames.
Future<List<({double chat, double panel})>> headEndsIn(
  WidgetTester tester, {
  required int frames,
}) async => [
  for (var frame = 0; frame < frames; frame++)
    await tester
        .pump(const Duration(milliseconds: 16))
        .then(
          (_) => (
            chat: headerRowOf(tester).bottom,
            panel: panelHeadOf(tester).bottom,
          ),
        ),
];

void main() {
  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, in a window 1000 wide, '
    'when it opens, '
    'then its head takes two rows, and its whole name reads.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1000);

      expect(
        (
          two: twoRows(),
          cut: headName(tester, PhoneHead.alone.name).didExceedMaxLines,
        ),
        (two: true, cut: false),
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, in a window 1280 wide, '
    'when it opens, '
    'then its head keeps one line, and its whole name reads.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1280);

      expect(
        (
          two: twoRows(),
          cut: headName(tester, PhoneHead.alone.name).didExceedMaxLines,
        ),
        (two: false, cut: false),
      );
    },
  );

  testWidgets(
    "Given Conflict resolution v2's head in two rows in a window 1000 wide, "
    'when the window widens to 1280, '
    'then by the next frame the head takes one line again, with nothing moving between.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1000);

      resizeWindow(tester, 1280);
      await tester.pump();
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(twoRows(), isFalse);
    },
  );

  testWidgets(
    "Given Conflict resolution v2's head on one line in a window 1280 wide, "
    'when the window narrows to 1000, '
    'then by the next frame the head takes two rows, with nothing moving between.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1280);

      resizeWindow(tester, 1000);
      await tester.pump();
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(twoRows(), isTrue);
    },
  );

  testWidgets(
    "Given Conflict resolution v2's head in two rows in a window 1094 wide, just short of one line's room, "
    'when the window widens to 1110, past the room by less than its margin, '
    'then the head keeps its two rows.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1094);

      resizeWindow(tester, 1110);
      await tester.pump();
      await tester.pump();

      expect(twoRows(), isTrue);
    },
  );

  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, in a window 1110 wide, '
    'when it opens, '
    'then its head keeps one line, and its whole name reads.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1110);

      expect(
        (
          two: twoRows(),
          cut: headName(tester, PhoneHead.alone.name).didExceedMaxLines,
        ),
        (two: false, cut: false),
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, in a window 1000 wide, the decisions read, '
    'when it opens, '
    'then every frame from the first draws its head in two rows, with Pages, Decisions and Threads.',
    (tester) async {
      resizeWindow(tester, 1000);
      await pumpApp(tester, backend: teamOfEight(), frame: FakeFrame());
      await readDecisions(tester);

      openChat(tester, PhoneHead.alone.id);
      final forms = await formsIn(tester, frames: 30);

      expect(forms.toSet(), {(two: true, doors: 'Pages, Decisions, Threads')});
    },
  );

  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, its decision settled, in a window 1099 wide, just short of one line\'s room, the decisions read, '
    'when it opens and its decision then comes to wait on you, '
    'then every frame draws its head in two rows, as its width alone says, its Decisions door counting the decision in the end.',
    (tester) async {
      final backend = teamOfEight()
        ..decisions = [
          PhoneHead.restart.copyWith(state: DecisionState.settled),
        ];
      resizeWindow(tester, 1099);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await readDecisions(tester);

      openChat(tester, PhoneHead.alone.id);
      final before = await formsIn(tester, frames: 10);
      backend.decisions = [PhoneHead.restart];
      final after = await formsIn(tester, frames: 30);

      expect(
        (
          everyTwo: [...before, ...after].every((form) => form.two),
          waiting: tester.widget<ChatDoor>(doorTo(PanelKind.decisions)).waiting,
        ),
        (everyTwo: true, waiting: 1),
      );
    },
  );

  group(
    'Given the chat renamed Conflict resolutions for offline photo uploads, 46 characters, with a team of eight and three doors,',
    () {
      const name = 'Conflict resolutions for offline photo uploads';

      FakeBackend renamed() => teamOfEight()
        ..chats = [
          PhoneHead.withTeam(8).copyWith(name: name),
          ...PhoneHead.members.take(8),
        ];

      testWidgets(
        'when it opens in a window 1150 wide, where one line leaves it more than its first 26 characters but not all 46, '
        'then its head keeps one line, its name cut short.',
        (tester) async {
          await openInWindow(tester, renamed(), width: 1150);

          expect(
            (two: twoRows(), cut: headName(tester, name).didExceedMaxLines),
            (two: false, cut: true),
          );
        },
      );

      testWidgets(
        'when it opens in a window 1000 wide, where one line leaves it fewer than its first 26 characters, '
        'then its head takes two rows.',
        (tester) async {
          await openInWindow(tester, renamed(), width: 1000);

          expect(twoRows(), isTrue);
        },
      );
    },
  );

  group(
    "Given Conflict resolution v2's head in two rows in a window 1000 wide,",
    () {
      testWidgets('when its Decisions door is clicked, '
          'then the side panel shows its Decisions.', (tester) async {
        await openInWindow(tester, teamOfEight(), width: 1000);

        await goThrough(tester, PanelKind.decisions);

        expect(panelNamed('Decisions'), findsOneWidget);
      });

      testWidgets('when it opens, '
          'then its Decisions door counts the one decision waiting on you.', (
        tester,
      ) async {
        await openInWindow(tester, teamOfEight(), width: 1000);

        expect(tester.widget<ChatDoor>(doorTo(PanelKind.decisions)).waiting, 1);
      });

      testWidgets("when its team's faces are clicked, "
          "then the team's strip opens under the head.", (tester) async {
        await openInWindow(tester, teamOfEight(), width: 1000);

        await tester.tap(find.byType(TeamButton));
        await settle(tester);

        expect(find.byType(TeamStrip), findsOneWidget);
      });
    },
  );
  // A249: the side panel's head stands as tall as the chat's beside it, in
  // two rows too, so that their borders end on one line (L99), in every
  // frame, whichever of them changes.
  group(
    'Given Conflict resolution v2 with a team of eight and three doors, its head on one line in a window 1400 wide,',
    () {
      testWidgets(
        'when its Decisions door is clicked, '
        "then the panel opens beside it, its head taking two rows, and the panel's head ends level with it.",
        (tester) async {
          await openInWindow(tester, teamOfEight(), width: 1400);

          await goThrough(tester, PanelKind.decisions);

          expect(
            (
              two: twoRows(),
              level: panelHeadOf(tester).bottom == headerRowOf(tester).bottom,
            ),
            (two: true, level: true),
          );
        },
      );

      testWidgets(
        'when its Decisions door is clicked, '
        "then in every frame of the panel's coming, the panel's head ends level with the chat's.",
        (tester) async {
          await openInWindow(tester, teamOfEight(), width: 1400);

          await tester.tap(doorTo(PanelKind.decisions));
          final ends = await headEndsIn(tester, frames: 30);

          expect(ends.where((end) => end.panel != end.chat), isEmpty);
        },
      );
    },
  );

  testWidgets(
    "Given Conflict resolution v2's head in two rows beside its Decisions in the side panel, in a window 1500 wide, "
    'when it is renamed Sync, '
    "then in every frame from the rename the panel's head ends level with the chat's, which comes back to one line.",
    (tester) async {
      final backend = teamOfEight();
      await openInWindow(tester, backend, width: 1500);
      await goThrough(tester, PanelKind.decisions);

      await backend.rename(PhoneHead.alone.id, 'Sync');
      final ends = await headEndsIn(tester, frames: 10);

      expect(
        (
          apart: ends.where((end) => end.panel != end.chat).length,
          two: twoRows(),
        ),
        (apart: 0, two: false),
      );
    },
  );

  testWidgets(
    "Given Conflict resolution v2's head in two rows beside its Decisions in the side panel, in a window 1400 wide, "
    "when the panel's Expand is clicked, "
    "then once the panel has grown over the whole window, its head is a one-line header's height.",
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1400);
      await goThrough(tester, PanelKind.decisions);

      await tester.tap(find.bySemanticsLabel('Expand'));
      await letPageSettle(tester);

      expect(
        panelHeadOf(tester).height,
        moreOrLessEquals(ChatArea.header * Shell.zoom),
      );
    },
  );
}
