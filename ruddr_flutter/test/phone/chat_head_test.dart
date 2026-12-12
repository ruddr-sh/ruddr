import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionState;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatBody;
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/chat_doors_test.dart' show drawnInDoor;
import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/pages.dart' show doorTo;
import '../support/phone_head_fixtures.dart';
import '../support/system.dart' show setReducedMotion;
import 'compaction_test.dart' show openOnPhone;

// A chat's head in two rows on the phone (A95; design page 21, Two rows and
// A long team; phone/p1 A): its name, project and ⋮, Pause in ⋮, and its
// doors in a row of their own under it.

/// Opens Conflict resolution v2 on the phone, on [backend].
Future<void> openTheChat(WidgetTester tester, FakeBackend backend) =>
    openOnPhone(tester, backend, now: PhoneHead.drawnAt, row: PhoneHead.row);

/// What [finder] finds on the open chat's screen.
Finder onScreen(Finder finder) =>
    find.descendant(of: find.byType(ChatScreen), matching: finder);

/// The open chat's doors, in their order across the row.
String doorsOf(WidgetTester tester) {
  final doors = tester.widgetList<ChatDoor>(onScreen(find.byType(ChatDoor)));
  final placed = [
    for (final door in doors)
      (tester.getRect(find.byWidget(door)).left, door.kind.label),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return placed.map((door) => door.$2).join(', ');
}

/// How Pages, on the open chat's screen, stands in each of the next
/// [frames] frames: `named`, `icon` for its icon alone, or `none` when the
/// screen has no Pages door.
Future<List<String>> pagesDoorIn(
  WidgetTester tester, {
  required int frames,
}) async => [
  for (var frame = 0; frame < frames; frame++)
    await tester.pump(const Duration(milliseconds: 16)).then((_) {
      final door = onScreen(doorTo(PanelKind.pages));
      if (door.evaluate().isEmpty) return 'none';
      final named = find
          .descendant(of: door, matching: find.text(PanelKind.pages.label))
          .hitTestable();
      return named.evaluate().isEmpty ? 'icon' : 'named';
    }),
];

void main() {
  testWidgets(
    'Given Conflict resolution v2 on the phone, with its team of eight, which leaves its doors their icons alone, three pages, two threads and its decision settled, open, '
    'when its decision comes to wait on you, '
    'then every frame draws its doors as their icons, as its width alone says, Decisions counting the decision in the end.',
    (tester) async {
      final backend = PhoneHead.backend(
        team: 8,
        doors: PhoneHead.allDoors,
      )..decisions = [PhoneHead.restart.copyWith(state: DecisionState.settled)];
      await openTheChat(tester, backend);

      backend.decisions = [PhoneHead.restart];
      final pages = await pagesDoorIn(tester, frames: 40);

      expect(
        (
          pages: pages.toSet().join(', '),
          waiting: tester
              .widget<ChatDoor>(onScreen(doorTo(PanelKind.decisions)))
              .waiting,
        ),
        (pages: 'icon', waiting: 1),
      );
    },
  );

  group(
    'Given Conflict resolution v2 on the phone, with its team of three, three pages, two threads and a decision waiting on you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      );

      testWidgets(
        'when it opens, '
        'then its app bar holds its name, pebble_sync under it, and ⋮ at its end, with no Pause.',
        (tester) async {
          await openTheChat(tester, backend);

          final bar = tester.getRect(onScreen(find.byType(PhoneAppBar)));
          final name = tester.getRect(onScreen(find.byType(ChatName)));
          final project = tester.getRect(onScreen(find.text('pebble_sync')));
          final more = tester.getRect(onScreen(headerMenu));
          expect(
            (
              inBar: bar.contains(name.center) && bar.contains(more.center),
              under: project.top >= name.bottom,
              moreLast: more.left > name.right && more.left > project.right,
              pauses: onScreen(find.byType(PauseButton)).evaluate().length,
            ),
            (inBar: true, under: true, moreLast: true, pauses: 0),
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then under its app bar its team's faces stand at the row's start, and its doors at its end, Pages, Decisions and Threads.",
        (tester) async {
          await openTheChat(tester, backend);

          final bar = tester.getRect(onScreen(find.byType(PhoneAppBar)));
          final row = tester.getRect(onScreen(find.byType(NameAndDoors)));
          final team = tester.getRect(onScreen(find.byType(TeamButton)));
          final threads = tester.getRect(doorTo(PanelKind.threads));
          expect(
            (
              under: row.top >= bar.bottom,
              start: (team.left - row.left).abs() < precisionErrorTolerance,
              end: (threads.right - row.right).abs() < precisionErrorTolerance,
              doors: doorsOf(tester),
            ),
            (
              under: true,
              start: true,
              end: true,
              doors: 'Pages, Decisions, Threads',
            ),
          );
        },
      );

      testWidgets(
        'when it opens, '
        'then Decisions counts the one waiting on you, and Pages and Threads, with none waiting, show their names alone.',
        (tester) async {
          await openTheChat(tester, backend);

          expect(
            (
              decisions: drawnInDoor(
                PanelKind.decisions,
                '1',
              ).evaluate().length,
              pages: find
                  .descendant(
                    of: doorTo(PanelKind.pages),
                    matching: find.byType(Text),
                  )
                  .hitTestable()
                  .evaluate()
                  .length,
              threads: find
                  .descendant(
                    of: doorTo(PanelKind.threads),
                    matching: find.byType(Text),
                  )
                  .hitTestable()
                  .evaluate()
                  .length,
            ),
            (decisions: 1, pages: 1, threads: 1),
          );
        },
      );

      testWidgets(
        'when you open ⋮, '
        'then its menu holds Pause with New thread, New page, New terminal, Rename, Save as a template…, Start fresh, Review its work and Terminal, and past a line Archive and Delete….',
        (tester) async {
          await openTheChat(tester, backend);

          await tester.tap(onScreen(headerMenu));
          await settle(tester);

          expect(
            menuOf(tester),
            'New thread, New page, New terminal, Rename, Save as a template…, Start fresh, Review its work, Terminal, Pause, —, Archive, Delete…',
          );
        },
      );

      testWidgets('when you choose Pause in ⋮, '
          'then the server is asked to pause it.', (tester) async {
        await openTheChat(tester, backend);

        await chooseInChatMenu(tester, 'Pause');

        expect(backend.pauses, [PhoneHead.alone.id]);
      });
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone, with its team of ten, three pages, two threads and a decision waiting on you, '
    'when it opens, '
    "then its doors are their icons at the row's end, Threads last, Decisions' still counting the one waiting on you.",
    (tester) async {
      await openTheChat(
        tester,
        PhoneHead.backend(team: 10, doors: PhoneHead.allDoors),
      );

      final row = tester.getRect(onScreen(find.byType(NameAndDoors)));
      expect(
        (
          words: [
            for (final kind in PhoneHead.allDoors)
              drawnInDoor(kind, kind.label).evaluate().length,
          ].join(' '),
          icons: [
            for (final (kind, glyph) in [
              (PanelKind.pages, Glyphs.pages),
              (PanelKind.decisions, Glyphs.decide),
              (PanelKind.threads, Glyphs.thread),
            ])
              find
                  .descendant(of: doorTo(kind), matching: findGlyph(glyph))
                  .hitTestable()
                  .evaluate()
                  .length,
          ].join(' '),
          count: drawnInDoor(PanelKind.decisions, '1').evaluate().length,
          end:
              (tester.getRect(doorTo(PanelKind.threads)).right - row.right)
                  .abs() <
              precisionErrorTolerance,
        ),
        (words: '0 0 0', icons: '1 1 1', count: 1, end: true),
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone, with its team of twenty, three pages, two threads and a decision waiting on you, '
    'when it opens, '
    'then all twenty faces stand in the row before its doors, stacked closer to fit.',
    (tester) async {
      await openTheChat(
        tester,
        PhoneHead.backend(team: 20, doors: PhoneHead.allDoors),
      );

      final faces = tester
          .widgetList<MemberAvatar>(
            onScreen(
              find.descendant(
                of: find.byType(TeamButton),
                matching: find.byType(MemberAvatar),
              ),
            ),
          )
          .map((face) => tester.getRect(find.byWidget(face)))
          .toList();
      final pages = tester.getRect(doorTo(PanelKind.pages));
      expect(
        (
          faces: faces.length,
          before: faces.every((face) => face.right <= pages.left),
        ),
        (faces: 20, before: true),
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone, with no team and a decision waiting on you, its only door, '
    'when it opens, '
    'then the row under its app bar holds Decisions alone.',
    (tester) async {
      await openTheChat(
        tester,
        PhoneHead.backend(team: 0, doors: {PanelKind.decisions}),
      );

      expect(
        (
          doors: doorsOf(tester),
          team: onScreen(find.byType(TeamButton)).evaluate().length,
        ),
        (doors: 'Decisions', team: 0),
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone, with no team, page, thread or decision, '
    'when it opens, '
    'then no row of doors stands under its app bar.',
    (tester) async {
      await openTheChat(tester, PhoneHead.backend(team: 0, doors: const {}));

      expect(onScreen(find.byType(NameAndDoors)), findsNothing);
    },
  );

  group(
    'Given Conflict resolution v2 on the phone, with no team, page, thread or decision,',
    () {
      late FakeBackend backend;

      setUp(() => backend = PhoneHead.backend(team: 0, doors: const {}));

      testWidgets(
        'when its first decision comes and half a short motion passes, '
        'then the row of doors is opening under its app bar, its thread gliding down under it.',
        (tester) async {
          await openTheChat(tester, backend);
          final before = threadTopOf(tester);

          backend.decisions = [PhoneHead.restart];
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = threadTopOf(tester);
          await settle(tester);
          final after = threadTopOf(tester);

          expect(
            (moves: after > before, between: midway > before && midway < after),
            (moves: true, between: true),
          );
        },
      );

      testWidgets(
        "when its first decision comes and motion.md's limit passes, "
        'then the row of doors stands open under its app bar, its thread under it gliding no more.',
        (tester) async {
          await openTheChat(tester, backend);
          final before = threadTopOf(tester);

          backend.decisions = [PhoneHead.restart];
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();
          final atLimit = threadTopOf(tester);
          await settle(tester);
          final later = threadTopOf(tester);

          expect(
            (moved: atLimit > before, still: atLimit == later),
            (moved: true, still: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone, with no team, page, thread or decision, and reduced motion, '
    'when its first decision comes, '
    'then the row of doors stands open under its app bar at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = PhoneHead.backend(team: 0, doors: const {});
      await openTheChat(tester, backend);
      final before = threadTopOf(tester);

      backend.decisions = [PhoneHead.restart];
      await deliver(tester);
      final atOnce = threadTopOf(tester);
      await settle(tester);
      final later = threadTopOf(tester);

      expect(
        (moved: atOnce > before, still: atOnce == later),
        (moved: true, still: true),
      );
    },
  );

  group(
    'Given Conflict resolution v2 on the phone, with no team and three pages, its only door,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneHead.backend(team: 0, doors: {PanelKind.pages}),
      );

      testWidgets(
        'when its pages are dropped and half a short motion passes, '
        'then the row of doors is folding away under its app bar, its thread gliding up after it.',
        (tester) async {
          await openTheChat(tester, backend);
          final before = threadTopOf(tester);

          backend.agentPages = droppedPagesOf(backend);
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = threadTopOf(tester);
          await settle(tester);
          final after = threadTopOf(tester);

          expect(
            (moves: after < before, between: midway < before && midway > after),
            (moves: true, between: true),
          );
        },
      );

      testWidgets(
        "when its pages are dropped and motion.md's limit passes, "
        'then the row of doors is gone from under its app bar, its thread in its place gliding no more.',
        (tester) async {
          await openTheChat(tester, backend);
          final before = threadTopOf(tester);

          backend.agentPages = droppedPagesOf(backend);
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();
          final atLimit = threadTopOf(tester);
          final rows = onScreen(find.byType(NameAndDoors)).evaluate().length;
          await settle(tester);
          final later = threadTopOf(tester);

          expect(
            (moved: atLimit < before, still: atLimit == later, rows: rows),
            (moved: true, still: true, rows: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone, with no team and three pages, its only door, and reduced motion, '
    'when its pages are dropped, '
    'then the row of doors is gone from under its app bar at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = PhoneHead.backend(team: 0, doors: {PanelKind.pages});
      await openTheChat(tester, backend);
      final before = threadTopOf(tester);

      backend.agentPages = droppedPagesOf(backend);
      await deliver(tester);
      final atOnce = threadTopOf(tester);
      final rows = onScreen(find.byType(NameAndDoors)).evaluate().length;
      await settle(tester);
      final later = threadTopOf(tester);

      expect(
        (moved: atOnce < before, still: atOnce == later, rows: rows),
        (moved: true, still: true, rows: 0),
      );
    },
  );

  group(
    "Given Conflict resolution v2 on the phone, with its team of three, which leaves its doors' words the room, three pages, two threads and a decision waiting on you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      );

      testWidgets('when a fourth member joins and half a short motion passes, '
          'then Pages is gliding along the row to where its icon stands.', (
        tester,
      ) async {
        await openTheChat(tester, backend);
        final before = pagesLeftOf(tester);

        backend.chats = teamChatsOf(4);
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = pagesLeftOf(tester);
        await settle(tester);
        final after = pagesLeftOf(tester);

        expect(
          (moves: after > before, between: midway > before && midway < after),
          (moves: true, between: true),
        );
      });

      testWidgets(
        "when a fourth member joins and motion.md's limit passes, "
        'then the doors stand as their icons with their counts, gliding no more.',
        (tester) async {
          await openTheChat(tester, backend);
          final before = pagesLeftOf(tester);

          backend.chats = teamChatsOf(4);
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();
          final atLimit = pagesLeftOf(tester);
          final words = wordsOf(tester);
          await settle(tester);
          final later = pagesLeftOf(tester);

          expect(
            (moved: atLimit > before, still: atLimit == later, words: words),
            (moved: true, still: true, words: '0 0 0'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Conflict resolution v2 on the phone, with its team of three, which leaves its doors' words the room, three pages, two threads, a decision waiting on you and reduced motion, "
    'when a fourth member joins, '
    'then the doors stand as their icons with their counts at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = PhoneHead.backend(team: 3, doors: PhoneHead.allDoors);
      await openTheChat(tester, backend);
      final before = pagesLeftOf(tester);

      backend.chats = teamChatsOf(4);
      await deliver(tester);
      final atOnce = pagesLeftOf(tester);
      final words = wordsOf(tester);
      await settle(tester);
      final later = pagesLeftOf(tester);

      expect(
        (moved: atOnce > before, still: atOnce == later, words: words),
        (moved: true, still: true, words: '0 0 0'),
      );
    },
  );

  group(
    "Given Conflict resolution v2 on the phone, with its team of four, which leaves its doors their icons alone, three pages, two threads and a decision waiting on you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneHead.backend(team: 4, doors: PhoneHead.allDoors),
      );

      testWidgets(
        'when its fourth member leaves and half a short motion passes, '
        'then Pages is gliding back along the row to where its words stand.',
        (tester) async {
          await openTheChat(tester, backend);
          final before = pagesLeftOf(tester);

          backend.chats = teamChatsOf(3);
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = pagesLeftOf(tester);
          await settle(tester);
          final after = pagesLeftOf(tester);

          expect(
            (moves: after < before, between: midway < before && midway > after),
            (moves: true, between: true),
          );
        },
      );

      testWidgets("when its fourth member leaves and motion.md's limit passes, "
          'then the doors stand with their words again, gliding no more.', (
        tester,
      ) async {
        await openTheChat(tester, backend);
        final before = pagesLeftOf(tester);

        backend.chats = teamChatsOf(3);
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        final atLimit = pagesLeftOf(tester);
        final words = wordsOf(tester);
        await settle(tester);
        final later = pagesLeftOf(tester);

        expect(
          (moved: atLimit < before, still: atLimit == later, words: words),
          (moved: true, still: true, words: '1 1 1'),
        );
      });
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone, with its team of four, which leaves its doors their icons alone, three pages, two threads, a decision waiting on you and reduced motion, '
    'when its fourth member leaves, '
    'then the doors stand with their words again at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = PhoneHead.backend(team: 4, doors: PhoneHead.allDoors);
      await openTheChat(tester, backend);
      final before = pagesLeftOf(tester);

      backend.chats = teamChatsOf(3);
      await deliver(tester);
      final atOnce = pagesLeftOf(tester);
      final words = wordsOf(tester);
      await settle(tester);
      final later = pagesLeftOf(tester);

      expect(
        (moved: atOnce < before, still: atOnce == later, words: words),
        (moved: true, still: true, words: '1 1 1'),
      );
    },
  );
}

/// Where the open chat's thread starts, under its head.
double threadTopOf(WidgetTester tester) =>
    tester.getTopLeft(onScreen(find.byType(ChatBody))).dy;

/// Where the open chat's Pages stands along its doors row.
double pagesLeftOf(WidgetTester tester) =>
    tester.getRect(doorTo(PanelKind.pages)).left;

/// How many of the open chat's Pages, Decisions and Threads show their words,
/// in that order.
String wordsOf(WidgetTester tester) => [
  for (final kind in PhoneHead.allDoors)
    drawnInDoor(kind, kind.label).evaluate().length,
].join(' ');

/// [backend]'s pages, each dropped as the page was drawn.
List<AgentPage> droppedPagesOf(FakeBackend backend) => [
  for (final page in backend.agentPages)
    page.copyWith(droppedAt: () => PhoneHead.drawnAt),
];

/// The chats with the coordinator's team at [size], and its members.
List<Chat> teamChatsOf(int size) => [
  PhoneHead.withTeam(size),
  ...PhoneHead.members.take(size),
];
