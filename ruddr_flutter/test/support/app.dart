import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart' show ServerReach;
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show NewChatCard;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show AvatarButton;
import 'package:ruddr_flutter/src/shell/new_chat_face.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_terminals.dart'
    show startTerminalsProvider;
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show startFilesPlacesProvider, startFilesSpotsProvider;
import 'package:ruddr_flutter/src/shell/in_turn.dart' show turnsProvider;
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show startCodeShowsProvider;
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/list_spots.dart'
    show startChatsStandProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/review_left.dart'
    show startReviewSpotsProvider;
import 'package:ruddr_flutter/src/shell/review_state.dart'
    show startReviewPlacesProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/reduced_motion.dart';
import 'package:ruddr_flutter/src/shell/time.dart';
import 'package:ruddr_flutter/src/shell/system_hours.dart';
import 'package:ruddr_flutter/src/shell/trail.dart' show startTrailProvider;
import 'package:ruddr_flutter/src/shell/view_keeper.dart'
    show startArgsProvider;
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;
import 'package:ruddr_flutter/src/widgets/state_fade.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';
import 'motion.dart';

/// Starts the app on [backend], in a desktop window when it has a [frame],
/// telling the time by [clock], or by the page's when none is given, and
/// drawing new avatars from [seeds] when given, with any other [overrides].
/// It stands for the phone when [onPhone] says so, else as its window
/// starts ([startsOnPhone]); with [asItsPlatform], as the platform it runs
/// on says, as the app does ([onPhoneProvider]). A chat opens whole in its
/// first frame, or a part a frame, as the app opens it, [inTurn]
/// ([turnsProvider]). [motion] is what the
/// system's runner says of motion, where it's one that says it
/// ([SystemMotion]), and [hours] what the system says of its own, as the app
/// follows them ([SystemHours]); without it they're those it draws first.
/// [corners] is how round the phone says its screen's own are, which a test's
/// window never says.
Future<void> pumpApp(
  WidgetTester tester, {
  Backend? backend,
  WindowFrame? frame,
  Clock? clock,
  String Function()? seeds,
  bool? onPhone,
  bool asItsPlatform = false,
  bool inTurn = false,
  ValueListenable<bool>? motion,
  ValueListenable<bool>? hours,
  BorderRadius? corners,
  List<Override> overrides = const [],
}) async {
  final app = ReducedMotion(
    system: motion,
    child: ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend ?? FakeBackend()),
        if (!inTurn) turnsProvider.overrideWithValue(null),
        windowFrameProvider.overrideWithValue(frame),
        clockProvider.overrideWithValue(clock ?? drawingClock()),
        if (seeds != null) seedProvider.overrideWithValue(seeds),
        if (!asItsPlatform)
          onPhoneProvider.overrideWithValue(onPhone ?? startsOnPhone(tester)),
        ...overrides,
      ],
      child: corners == null
          ? const RuddrApp()
          : Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).applyDisplayCornerRadii(corners),
                child: const RuddrApp(),
              ),
            ),
    ),
  );
  await tester.pumpWidget(
    hours == null ? app : FollowsHours(system: hours, child: app),
  );
  // The backend's first list arrives after the first frame.
  await tester.pump();
}

/// Draws [seeds] in turn as new avatars' seeds, for [pumpApp]: the first
/// for the first face drawn, the next for the next, the last once they've
/// all been drawn.
String Function() seedsInTurn(List<String> seeds) {
  var drawn = 0;
  return () => seeds[drawn < seeds.length ? drawn++ : seeds.length - 1];
}

/// Whether the app a test starts stands for the phone: one whose window
/// starts at a phone's size, upright or sideways, as the phone's screen
/// does, else the desktop. Every test runs on Android's platform, whichever
/// it stands for.
bool startsOnPhone(WidgetTester tester) =>
    FormFactor.ofSize(
      tester.view.physicalSize / tester.view.devicePixelRatio,
    ) ==
    FormFactor.phone;

/// A clock that reads the time the page's rows were drawn at when the test
/// starts, or [at] when given, and moves on with the test's own time.
Clock drawingClock([DateTime? at]) {
  final start = clock.now();
  final drawn = at ?? ChatState.drawnAt;
  return Clock(() => drawn.add(clock.now().difference(start)));
}

/// Lets what the backend just reported reach the window: its stream delivers
/// it in one frame, and the window builds with it in the next.
Future<void> deliver(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// Tells [backend] that chat [id] changed as [change] makes it anew, and
/// lets it reach the window, its rows to their places.
Future<void> changeChat(
  WidgetTester tester,
  FakeBackend backend,
  ChatId id,
  Chat Function(Chat chat) change,
) async {
  backend.chats = [
    for (final chat in backend.chats) chat.id == id ? change(chat) : chat,
  ];
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Turns a mouse's wheel over [at] by [by], up when it is less than zero, as
/// Flutter's embedder makes a notch of it.
Future<void> turnWheel(WidgetTester tester, Offset at, double by) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(at));
  await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
  await tester.pump();
}

/// A mouse in the window, at its top left until it moves, there until the
/// test ends.
Future<TestGesture> mouseIn(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  return mouse;
}

/// Opens [chat] in the window, or pushes it on the phone.
void openChat(WidgetTester tester, ChatId chat) {
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(openChatIdProvider.notifier).open(chat);
}

/// Lets the decisions reach the window after the app starts: their list
/// comes a frame after the chats', each one's question a frame after it,
/// and then their rows open in.
Future<void> readDecisions(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens [decision] in the side panel, as its row does, giving it the whole
/// window when [expanded].
void openDecision(
  WidgetTester tester,
  DecisionId decision, {
  bool expanded = false,
}) {
  final panel = ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(sidePanelProvider.notifier)..open(decision);
  if (expanded) panel.expand();
}

/// Closes the side panel, what it shows going, as its door does, and lets
/// it go.
Future<void> closeSidePanel(WidgetTester tester) async {
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(sidePanelProvider.notifier).close();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Holds every answer and note of yours [backend] takes on a decision, and
/// what it tells with it, for as long as the test runs or until it
/// completes, as a slow server does (A425): made in the test's own zone,
/// where its frames run.
Completer<void> holdAnswers(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.decidedAfter = held.future;
  return held;
}

/// Holds every chat [backend] starts, and what it tells of it, for as long
/// as the test runs or until it completes, as a slow machine does (A425):
/// made in the test's own zone, where its frames run.
Completer<void> holdLaunches(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.launchesAfter = held.future;
  return held;
}

/// Holds every thread [backend] starts, writes in or resolves, and what it
/// tells with it, for as long as the test runs or until it completes, as a
/// slow server does (A425): made in the test's own zone, where its frames
/// run.
Completer<void> holdThreadActs(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.threadsAfter = held.future;
  return held;
}

/// Holds every act of yours on a chat [backend] takes, and what it tells
/// with it, for as long as the test runs or until it completes, as a slow
/// server does (A426): a rename, a pause, a pick, a pin, Archive, Delete,
/// an Allow? answered and the rest; made in the test's own zone, where its
/// frames run.
Completer<void> holdChatActs(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.chatActsAfter = held.future;
  return held;
}

/// Holds the server from taking what you press on a page or in a review for
/// as long as the test runs, as over a slow connection (A519), or until it
/// completes, made in the test's own zone, where its frames run.
Completer<void> holdPageActs(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.pageActsAfter = held.future;
  return held;
}

/// The window of [backend] loses its server: what you press on a page or in
/// a review from now on loses its answer ([takePageActsAgain]).
void losePageActs(FakeBackend backend) => backend
  ..pageActFailure = TimeoutException('lost')
  ..reach.value = ServerReach.lost(since: DateTime(2026, 11, 6, 14, 30));

/// [backend]'s server answers its window again, and takes what comes.
void takePageActsAgain(FakeBackend backend) => backend
  ..pageActFailure = null
  ..reachServer();

/// Holds each decision's latest version [backend] sends on its way, for as
/// long as the test runs or until it completes, made in the test's own
/// zone, where its frames run.
Completer<void> holdDecisionViews(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.decisionViewHeld = held.future;
  return held;
}

/// Opens [chat] as [openChat] does, and lets its opening end.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// A desktop window snapped to half of a 1920 px screen: narrower than the
/// side panel needs beside the chat (`SideWidths.besideFrom`), so that a
/// decision docked there takes the chat's place.
const halfScreenWindow = Size(960, 800);

/// What the chat area draws of [text], such as its chat's name in its
/// header.
Finder inChatArea(String text) =>
    find.descendant(of: find.byType(ChatArea), matching: find.text(text));

/// + in the head of a project's Notes, or in the phone's app bar over them,
/// which opens a new note (navigation.md, *Doors, menus and keys*, rule 3).
Finder get notesPlus => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'New note',
);

/// Opens [project] in the rail's Projects, on [page], its Overview unless
/// given, as its name in a chat's header and its views do, or on none, its
/// views and chats alone, as the phone's Projects opens; and lets the
/// opening end.
Future<void> showProject(
  WidgetTester tester,
  ProjectId project, {
  ProjectPage? page = ProjectPage.overview,
}) async {
  final rail = ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(railProvider.notifier);
  // Opened on its Overview only for that, which would be a screen of its own
  // under the page on the phone.
  rail.openProject(project, overview: page == ProjectPage.overview);
  if (page != null && page != ProjectPage.overview) rail.openPage(page);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// A new chat's avatar in its header, which draws it another face
/// (polish.md, *6*; A262).
Finder get newChatFace => find.descendant(
  of: find.byType(NewChatFace),
  matching: find.byType(AvatarButton),
);

/// The new chat's card, which stands in its chat area from the start
/// (picker.md, *A new chat*; A262).
Finder get newChatCard => find.byType(NewChatCard);

/// The menus and sheets that float over the window, the new chat's card
/// standing in its chat area left out (A262).
Finder get floatingMenus =>
    find.byWidgetPredicate((widget) => widget is MenuPanel && widget.raised);

/// The open chat's composer's field.
Finder get composerField => find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);

/// The line under a message you queued: Queued, with ↑ to edit it on the
/// desktop, then Interrupt and send.
Finder get queuedLineWords =>
    find.textContaining(RegExp(r'^Queued( \(↑ to edit\))? · '));

/// Where the open chat's thread draws the message that holds [text]: your
/// bubble, or the agent's words on the page, with the room around them. Its
/// dim, for a message you queued, holds just that.
Finder messageOf(String text) => find
    .descendant(
      of: find.ancestor(
        of: find.descendant(
          of: find.byType(ThreadView),
          matching: find.text(text),
        ),
        matching: find.byType(BubbleView),
      ),
      matching: find.byType(StateFade),
    )
    .first;

/// Writes [text] in the open chat's composer.
Future<void> writeInComposer(WidgetTester tester, String text) =>
    tester.enterText(composerField, text);

/// Presses Enter with Ctrl held, which sends from the composer that has the
/// keys, on the desktop and the phone (chat.md, *Enter sends on the desktop,
/// Shift+Enter writes*).
Future<void> ctrlEnter(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
}

/// Writes [text] in the open chat's composer, and sends it with Ctrl+Enter.
Future<void> sendFromComposer(WidgetTester tester, String text) async {
  await writeInComposer(tester, text);
  await ctrlEnter(tester);
}

/// Clicks + in Chats, or taps it on the phone, which opens a new chat at
/// once, and lets the frame after it come, in which the new chat's composer
/// takes the focus.
Future<void> tapPlus(WidgetTester tester) async {
  await chooseNewChat(tester);
  await tester.pump();
  await tester.pump();
}

/// + in the rail's head, or in the phone's app bar over Home: New chat in
/// Chats, New project in Projects (navigation.md, *One + per page*).
Finder get plusButton => find.descendant(
  of: find.byType(RailPlus),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.glyph == Glyphs.plus,
  ),
);

/// Bring in's own button, beside + in Chats.
Finder get railBringIn => find.descendant(
  of: find.byType(RailPlus),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.glyph == Glyphs.bringIn,
  ),
);

/// Chooses New chat: clicks + in Chats, or taps it on the phone, which
/// opens one at once.
Future<void> chooseNewChat(WidgetTester tester) => tester.tap(plusButton);

/// Finds where [data] is drawn.
Finder findGlyph(GlyphData data) =>
    find.byWidgetPredicate((widget) => widget is Glyph && widget.data == data);

/// What the title bar, or a notification's Open, can ask of the window.
enum FrameCall {
  startDragging,
  minimize,
  toggleMaximized,
  doubleClickHead,
  bringForward,
  close,
  quit,
}

/// A desktop window frame that records what the title bar asked of it,
/// [maximized] and [focused] as the test sets them, and that keeps the
/// rail's and the panel's widths for the next app started on it, the drawn
/// ones unless given. With [lights], it is a Mac's, whose own three reach
/// that far from the window's edge.
class FakeFrame implements WindowFrame {
  FakeFrame({
    bool maximized = false,
    bool focused = true,
    this.sideWidths = const SideWidths(),
    double? lights,
  }) : lights = lights == null ? null : ValueNotifier(lights),
       maximized = ValueNotifier(maximized),
       focused = ValueNotifier(focused);

  final calls = <FrameCall>[];

  /// The widths kept last, which the next app started on it opens with.
  @override
  SideWidths sideWidths;

  @override
  void keepSideWidths(SideWidths widths) {
    if (keeps) sideWidths = widths;
  }

  @override
  final ValueNotifier<double>? lights;

  @override
  bool keeps = true;

  @override
  final ValueNotifier<bool> maximized;

  @override
  final ValueNotifier<bool> focused;

  @override
  void startDragging() => calls.add(FrameCall.startDragging);

  @override
  void minimize() => calls.add(FrameCall.minimize);

  @override
  Future<void> toggleMaximized() async => calls.add(FrameCall.toggleMaximized);

  @override
  Future<void> doubleClickHead() async {
    if (lights == null) return toggleMaximized();
    calls.add(FrameCall.doubleClickHead);
  }

  @override
  Future<void> bringForward() async => calls.add(FrameCall.bringForward);

  @override
  void close() => calls.add(FrameCall.close);

  @override
  void quit() => calls.add(FrameCall.quit);

  @override
  bool goesOn = false;

  @override
  final ValueNotifier<bool> closed = ValueNotifier(false);

  @override
  Future<bool> closedNow() async => closed.value;
}

/// An install whose `ruddr.build` names [build], or none, until [install]
/// names another, and that records what it is asked to start the app with,
/// failing each start with [failure] when given. Each it starts is up at once,
/// or, with [comesUp] false, stands as its test says ([starting]).
class FakeInstall implements Install {
  FakeInstall({
    String? build,
    this.failure,
    this.carries = const [],
    this.comesUp = true,
  }) : _first = build;

  final bool comesUp;

  /// Each version it started, the last of them last.
  final starting = <FakeStartingApp>[];

  final String? _first;
  final Object? failure;
  final _later = StreamController<String?>();

  /// The changes the build installed carries, in its asset.
  List<Change> carries;

  /// None, as an install that only its build names: the Microsoft Store's
  /// name one.
  @override
  Future<String?> version() async => null;

  @override
  Future<List<Change>> changes() async => carries;

  /// What each start was asked to start the app with.
  final starts = <List<String>>[];

  /// Installs [build], as the install writes its `ruddr.build`.
  void install(String? build) => _later.add(build);

  @override
  Stream<String?> get build async* {
    yield _first;
    yield* _later.stream;
  }

  @override
  Future<StartingApp?> start(List<String> args, {bool closed = false}) async {
    if (failure case final failure?) throw failure;
    starts.add([if (closed) InstalledApp.startsClosed, ...args]);
    final app = FakeStartingApp();
    if (comesUp) app.saysUp();
    starting.add(app);
    return app;
  }
}

/// A new version that [FakeInstall] started.
class FakeStartingApp implements StartingApp {
  final _up = Completer<void>();
  final _ended = Completer<void>();

  /// Its window is drawn, which it says.
  void saysUp() => _up.complete();

  /// Whether it runs: it hasn't ended, and nobody ended it.
  bool get runs => !_ended.isCompleted;

  @override
  Future<void> get up => _up.future;

  @override
  Future<void> get ended => _ended.future;

  @override
  void end() {
    if (runs) _ended.complete();
  }
}

/// Runs the app as build [own], installed where [install] is.
List<Override> runningBuild(String own, {required FakeInstall install}) => [
  ownBuildProvider.overrideWithValue(own),
  installProvider.overrideWithValue(install),
];

/// Starts the app as `main` starts it with [args], as Reopen gives them, or
/// as the last window kept them: opening to the view they hand over.
List<Override> startedWith(List<String> args) {
  final start = startViewOf(args);
  return [
    startArgsProvider.overrideWithValue(args),
    startChatProvider.overrideWithValue(start.chat),
    startChatArchivedProvider.overrideWithValue(start.archived),
    startNewChatProvider.overrideWithValue(start.newChat),
    startRailProvider.overrideWithValue(start.rail),
    startChatsStandProvider.overrideWithValue(start.list),
    startCodeShowsProvider.overrideWithValue(start.code),
    startFilesPlacesProvider.overrideWithValue(start.files),
    startPanelsProvider.overrideWithValue(start.panels),
    startReviewPlacesProvider.overrideWithValue(start.places),
    startReviewSpotsProvider.overrideWithValue(start.spots),
    startFilesSpotsProvider.overrideWithValue(start.fileSpots),
    startTerminalsProvider.overrideWithValue(start.terminals),
    startTrailProvider.overrideWithValue(start.trail),
  ];
}
