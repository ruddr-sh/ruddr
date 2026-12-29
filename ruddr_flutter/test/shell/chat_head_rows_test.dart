import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/model/chat.dart' show AgentState;
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionState;
import 'package:ruddr_flutter/src/model/live_terminal.dart' show ChatTerminal;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/work.dart' show WorkKind, WorkRow;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadsFind;
import 'package:ruddr_flutter/src/shell/project_work.dart' show CodeShows;
import 'package:ruddr_flutter/src/shell/screen_view.dart' show KeyedTerminal;
import 'package:ruddr_flutter/src/shell/window_bar.dart' show WindowDrag;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show PagesFind;
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/project_decisions.dart'
    show ChatDecisionsFind;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/fixtures.dart' show Projects;
import '../support/large_team.dart' show headFaces;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone_head_fixtures.dart';
import '../support/semantics.dart';
import 'window_bar_test.dart' show headerRowOf, panelHeadOf;

// On the desktop, a chat's head takes the phone's two rows where one line
// would cut its name short of the whole of it, or of its first 26
// characters for a longer one: its name over its project with Pause and ⋯,
// then its team's faces and doors in a row under it (phone.md, *A chat's
// head, in two rows*; L188). It goes back to one line once the name fits
// there with a little room to spare. Conflict resolution v2 has a team of
// eight and its three doors; on one line, its name needs the room every
// kind of door leaves, the Code, Terminals and Routines doors' too, which it
// hasn't (A131; A156's answer A; terminal/p5 D; schedules/p2 A), each its
// icon at every width (newchat/p1 A), which a window 1150 wide gives it.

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

/// How far below the side panel's head the first row [row] finds in it
/// stands.
double belowHead(WidgetTester tester, Finder row) =>
    tester
        .getTopLeft(
          find.descendant(of: find.byType(SidePanelView), matching: row).first,
        )
        .dy -
    panelHeadOf(tester).bottom;

/// How far below the side panel's head the paddings that hold the row [row]
/// finds in it, and not the head, put it: the room the panel gives its
/// first row itself, in the window's points.
double roomAbove(WidgetTester tester, Finder row) {
  final panel = find.byType(SidePanelView);
  final overHead = <Element>{};
  tester
      .element(find.descendant(of: panel, matching: find.byType(WindowDrag)))
      .visitAncestorElements((element) => overHead.add(element));
  var room = 0.0;
  tester
      .element(find.descendant(of: panel, matching: row).first)
      .visitAncestorElements((element) {
        if (overHead.contains(element)) return false;
        room += switch (element.widget) {
          Padding(:final padding) || SliverPadding(:final padding) =>
            padding.resolve(TextDirection.ltr).top,
          _ => 0,
        };
        return true;
      });
  return room * Shell.zoom;
}

/// Code's switch, between its Work and its Files.
final codeSwitch = find.byWidgetPredicate(
  (widget) => widget is Tabs<CodeShows>,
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

void main() {
  readsSemantics();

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
    'Given Conflict resolution v2 with a team of twenty, twelve of them at work, and three doors, in a window 1280 wide, whose twenty faces took its head two rows, '
    'when it opens, '
    'then its head keeps one line, eight faces and 12 on it (small-r8/p1 D).',
    (tester) async {
      final backend = PhoneHead.backend(team: 20, doors: PhoneHead.allDoors);
      backend.chats = [
        for (final (index, chat) in backend.chats.indexed)
          index < 1 || index > 12
              ? chat
              : chat.copyWith(
                  state: AgentState.working,
                  word: 'working',
                  machineAtWork: true,
                ),
      ];

      await openInWindow(tester, backend, width: 1280);

      expect(
        (
          two: twoRows(),
          faces: headFaces(tester).length,
          atWork: find
              .descendant(
                of: find.byType(TeamButton),
                matching: find.text('12'),
              )
              .evaluate()
              .length,
        ),
        (two: false, faces: 8, atWork: 1),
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
    "Given Conflict resolution v2's head in two rows in a window 1136 wide, just short of one line's room, "
    'when the window widens to 1152, past the room by less than its margin, '
    'then the head keeps its two rows.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1136);

      resizeWindow(tester, 1152);
      await tester.pump();
      await tester.pump();

      expect(twoRows(), isTrue);
    },
  );

  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, in a window 1152 wide, '
    'when it opens, '
    'then its head keeps one line, and its whole name reads.',
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1152);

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
    'Given Conflict resolution v2 with a team of eight and three doors, its decision settled, in a window 1141 wide, just short of one line\'s room, the decisions read, '
    'when it opens and its decision then comes to wait on you, '
    'then every frame draws its head in two rows, as its width alone says, its Decisions door counting the decision in the end.',
    (tester) async {
      final backend = teamOfEight()
        ..decisions = [
          PhoneHead.restart.copyWith(state: DecisionState.settled),
        ];
      resizeWindow(tester, 1141);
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
        'when it opens in a window 1192 wide, where one line leaves it more than its first 26 characters but not all 46, '
        'then its head keeps one line, its name cut short.',
        (tester) async {
          await openInWindow(tester, renamed(), width: 1192);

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
  // The side panel's head is one row, whatever the chat's head beside it
  // takes: the panel is a column on its own ground, and what it holds
  // starts right under its head, with no band between them, in each of its
  // panels (A344, which replaced A249's level borders): its first row
  // stands below the head by the room its own padding gives it alone.
  group(
    'Given Conflict resolution v2 with a team of eight, its work in pebble_sync and a terminal of yours, bash, in a window 1400 wide, its head in two rows,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = teamOfEight()
          ..tellWork(Projects.pebbleSync.id, [
            WorkRow(
              key: 'chat:${PhoneHead.alone.id.value}',
              kind: WorkKind.chat,
              chat: PhoneHead.alone.id,
              faces: [PhoneHead.alone.id],
              group: ReviewGroup.toReview,
            ),
          ])
          ..addChatTerminal(
            ChatTerminal(
              address: 't-bash',
              chat: PhoneHead.alone.id,
              name: 'bash',
              startedAt: PhoneHead.at(21, 40),
            ),
          );
      });

      testWidgets(
        'when its Pages door is clicked, '
        "then Pages' Find stands right under the panel's one-row head, by its own padding alone.",
        (tester) async {
          await openInWindow(tester, backend, width: 1400);

          await goThrough(tester, PanelKind.pages);

          expect(twoRows(), isTrue);
          expect(
            belowHead(tester, find.byType(PagesFind)),
            moreOrLessEquals(roomAbove(tester, find.byType(PagesFind))),
          );
        },
      );

      testWidgets(
        'when its Decisions door is clicked, '
        "then Decisions' Find stands right under the panel's one-row head, by its own padding alone.",
        (tester) async {
          await openInWindow(tester, backend, width: 1400);

          await goThrough(tester, PanelKind.decisions);

          expect(twoRows(), isTrue);
          expect(
            belowHead(tester, find.byType(ChatDecisionsFind)),
            moreOrLessEquals(roomAbove(tester, find.byType(ChatDecisionsFind))),
          );
        },
      );

      testWidgets(
        'when its Threads door is clicked, '
        "then Threads' Find stands right under the panel's one-row head, by its own padding alone.",
        (tester) async {
          await openInWindow(tester, backend, width: 1400);

          await goThrough(tester, PanelKind.threads);

          expect(twoRows(), isTrue);
          expect(
            belowHead(tester, find.byType(ThreadsFind)),
            moreOrLessEquals(roomAbove(tester, find.byType(ThreadsFind))),
          );
        },
      );

      testWidgets(
        'when its Code door is clicked, '
        "then Code's switch stands right under the panel's one-row head, by its own padding alone.",
        (tester) async {
          await openInWindow(tester, backend, width: 1400);

          await goThrough(tester, PanelKind.code);

          expect(twoRows(), isTrue);
          expect(
            belowHead(tester, codeSwitch),
            moreOrLessEquals(roomAbove(tester, codeSwitch)),
          );
        },
      );

      testWidgets(
        'when its Terminals door is clicked, '
        "then bash stands right under the panel's one-row head, by its own padding alone.",
        (tester) async {
          await openInWindow(tester, backend, width: 1400);

          await goThrough(tester, PanelKind.terminals);

          expect(twoRows(), isTrue);
          expect(
            belowHead(tester, find.byType(KeyedTerminal)),
            moreOrLessEquals(roomAbove(tester, find.byType(KeyedTerminal))),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Conflict resolution v2's head in two rows beside its Decisions in the side panel, in a window 1400 wide, "
    'when it opens, '
    "then the panel's head is a one-line header's height, ending above the chat's head.",
    (tester) async {
      await openInWindow(tester, teamOfEight(), width: 1400);

      await goThrough(tester, PanelKind.decisions);

      final head = panelHeadOf(tester);
      expect(twoRows(), isTrue);
      expect(head.height, moreOrLessEquals(ChatArea.header * Shell.zoom));
      expect(head.bottom, lessThan(headerRowOf(tester).bottom));
    },
  );
}
