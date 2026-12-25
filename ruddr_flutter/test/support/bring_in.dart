import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/found.dart';
import 'package:ruddr_flutter/src/phone/bring_in_screen.dart';
import 'package:ruddr_flutter/src/shell/bring_in_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'app.dart';
import 'captures.dart';
import 'fixtures.dart';
import 'motion.dart';
import 'phone.dart';

/// Design page 17's first start and Bringing in (`design/agents/index.html`
/// v4) in its own words: four sessions running in three repositories, beside
/// 27 that aren't, five of kestrel's, nine of pebble_sync's and thirteen of
/// Basalt upkeep's. Its projects are the shell page's.
abstract final class BringInPage {
  /// When the page was drawn: 01:10 on 14 November 2026, as its phone's
  /// clock says.
  static final drawnAt = DateTime(2026, 11, 14, 1, 10);

  /// Claude in herdr's terminal 4, idle.
  static final designPages = FoundAgent(
    kind: AgentKind.claude,
    session: 'design-pages',
    folder: '~/code/kestrel',
    title: 'Design pages',
    lastActivityAt: DateTime(2026, 11, 14, 1, 2),
    state: FoundState.idle,
    place: FoundPlace.herdr,
    placeName: 'terminal 4',
    seed: 'aa53',
  );

  /// Codex in Orca's worktree review-pages of kestrel, open there.
  static final reviewPages = FoundAgent(
    kind: AgentKind.codex,
    session: 'review-pages',
    folder: '~/orca/worktrees/review-pages',
    via: FoundVia.worktree,
    title: "Review the server's pages",
    lastActivityAt: DateTime(2026, 11, 14, 0, 58),
    state: FoundState.open,
    place: FoundPlace.orca,
    placeName: 'review-pages',
    seed: 'a3kd',
  );

  /// Claude in Orca's worktree sync-v2 of pebble_sync, busy.
  static final syncV2 = FoundAgent(
    kind: AgentKind.claude,
    session: 'sync-v2',
    folder: '~/orca/worktrees/sync-v2',
    via: FoundVia.worktree,
    title: 'Sync v2: conflict resolution',
    lastActivityAt: DateTime(2026, 11, 14, 1, 9),
    state: FoundState.busy,
    place: FoundPlace.orca,
    placeName: 'sync-v2',
    seed: 'a5y2',
  );

  /// Claude in a terminal of your own, in a clone of basalt's, idle.
  static final poolTest = FoundAgent(
    kind: AgentKind.claude,
    session: 'pool-test',
    folder: '~/scratch/basalt',
    via: FoundVia.clone,
    title: 'Why the pool test flakes',
    lastActivityAt: DateTime(2026, 11, 14, 0, 40),
    state: FoundState.idle,
    place: FoundPlace.terminal,
    seed: 'a9fl',
  );

  /// Claude in a terminal of your own in kestrel, idle, started after the
  /// page was drawn: what a newer read finds (S174).
  static final flakyTest = FoundAgent(
    kind: AgentKind.claude,
    session: 'flaky-test',
    folder: '~/code/kestrel',
    title: 'Fix the flaky test',
    lastActivityAt: DateTime(2026, 11, 14, 1, 12),
    state: FoundState.idle,
    place: FoundPlace.terminal,
    seed: 'a7fk',
  );

  /// [count] sessions of [folder] that aren't running, titled
  /// `[name]'s session 1` on, each written a day before the one before.
  static List<FoundAgent> resting(String name, String folder, int count) => [
    for (var each = 1; each <= count; each++)
      FoundAgent(
        kind: AgentKind.claude,
        session: '$name-$each',
        folder: folder,
        title: "$name's session $each",
        lastActivityAt: drawnAt.subtract(Duration(days: each)),
        state: FoundState.notRunning,
        seed: '$name$each',
      ),
  ];

  static final kestrel = FoundRepository(
    name: Projects.kestrel.name,
    folder: Projects.kestrel.folder,
    projectId: Projects.kestrel.id,
    agents: [
      designPages,
      reviewPages,
      ...resting('kestrel', Projects.kestrel.folder, 5),
    ],
  );

  static final pebbleSync = FoundRepository(
    name: Projects.pebbleSync.name,
    folder: Projects.pebbleSync.folder,
    projectId: Projects.pebbleSync.id,
    agents: [syncV2, ...resting('pebble_sync', Projects.pebbleSync.folder, 9)],
  );

  static final basalt = FoundRepository(
    name: Projects.basalt.name,
    folder: Projects.basalt.folder,
    projectId: Projects.basalt.id,
    agents: [poolTest, ...resting('basalt', Projects.basalt.folder, 13)],
  );

  /// Kestrel with [count] sessions at rest and none running.
  static FoundRepository kestrelAtRest(int count) => FoundRepository(
    name: Projects.kestrel.name,
    folder: Projects.kestrel.folder,
    projectId: Projects.kestrel.id,
    agents: resting('kestrel', Projects.kestrel.folder, count),
  );

  /// Every repository, as Bring in lists them.
  static final found = [kestrel, pebbleSync, basalt];

  /// Two repositories with no session at rest: kestrel's Design pages and
  /// Review the server's pages, and pebble_sync's Sync v2.
  static final twoRepositories = [
    FoundRepository(
      name: Projects.kestrel.name,
      folder: Projects.kestrel.folder,
      projectId: Projects.kestrel.id,
      agents: [designPages, reviewPages],
    ),
    FoundRepository(
      name: Projects.pebbleSync.name,
      folder: Projects.pebbleSync.folder,
      projectId: Projects.pebbleSync.id,
      agents: [syncV2],
    ),
  ];

  /// A first start's server: no chat, the shell page's projects, and what
  /// Bring in finds, [found] unless given.
  static FakeBackend backend({
    List<Chat> chats = const [],
    List<FoundRepository>? found,
  }) => FakeBackend(
    chats: chats,
    projects: Projects.all,
    found: found ?? BringInPage.found,
    clock: drawingClock(drawnAt),
  );
}

/// Starts the app on [backend] in a desktop window the size of a drawing,
/// at one pixel a point, at the time page 17 was drawn, letting what comes
/// in come.
Future<void> showBringInPage(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(BringInPage.drawnAt),
  );
  await letBringInCome(tester);
}

/// As [showBringInPage], on the phone, at the size of its drawing.
Future<void> showBringInPageOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(BringInPage.drawnAt),
  );
  await letBringInCome(tester);
}

/// Pumps the frames that let what Bring in asked for come, and what moved
/// end.
Future<void> letBringInCome(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Bring in, on the desktop or on the phone.
Finder get bringInShown => find.byWidgetPredicate(
  (widget) => widget is BringInView || widget is BringInScreen,
);

/// The words of a heading in Bring in, its own or a repository's, on the
/// desktop or on the phone.
Finder heading(String words) =>
    find.descendant(of: bringInShown, matching: find.text(words));

/// The row of the session named [name] in Bring in's list.
Finder foundRowOf(String name) => find.byWidgetPredicate(
  (widget) => widget is FoundRow && widget.agent.title == name,
);

/// Finds what [finder] finds in the row of the session named [name].
Finder inFoundRow(String name, Finder finder) =>
    find.descendant(of: foundRowOf(name), matching: finder);

/// The button labelled [label] in Bring in, its rows' and its foot's.
Finder bringInButton(String label) => find.descendant(
  of: bringInShown,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// What the row of the session named [name] says under its name.
String foundLineOf(WidgetTester tester, String name) => tester
    .widgetList<Text>(inFoundRow(name, find.byType(Text)))
    .map((text) => text.textSpan?.toPlainText(includePlaceholders: false))
    .firstWhere(
      (line) => line != null && line.contains(' · '),
      orElse: () => null,
    )!;

/// Drags the row of the session named [name] by its middle to [to], over a
/// few moves of a mouse, lets it go there and takes the mouse away.
Future<void> dragRowTo(WidgetTester tester, String name, Offset to) async {
  final from = tester.getCenter(foundRowOf(name));
  final gesture = await tester.startGesture(
    from,
    kind: PointerDeviceKind.mouse,
  );
  for (var step = 1; step <= 4; step++) {
    await gesture.moveTo(Offset.lerp(from, to, step / 4)!);
    await tester.pump();
  }
  await gesture.up();
  await gesture.removePointer();
  await tester.pump();
}

/// Drags the row of the session named [name] onto the row of the one named
/// [onto], and lets it go there.
Future<void> dragRowOnto(WidgetTester tester, String name, String onto) =>
    dragRowTo(tester, name, tester.getCenter(foundRowOf(onto)));

/// The names of the sessions Bring in's list shows, in their order, each
/// member's after `↳ `.
List<String> foundRows(WidgetTester tester) => [
  for (final row in tester.widgetList<FoundRow>(find.byType(FoundRow)))
    '${row.coordinator == null ? '' : '↳ '}${row.agent.title}',
];
