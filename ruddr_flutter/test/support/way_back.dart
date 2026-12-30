import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show filesPlaceProvider;
import 'package:ruddr_flutter/src/shell/issue_view.dart'
    show issueOpenedProvider;
import 'package:ruddr_flutter/src/shell/phone_line.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show CodeShows, codeShowsProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/trail.dart' show PlaceKind;
import 'package:ruddr_flutter/src/shell/window_keys.dart' show boxHasCursor;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import 'calls.dart' show containerOf;
import 'motion.dart' show eachFrame;
import 'pages.dart' show letPageSettle, theSheet;

// The way back from what you opened, as the window says it at each step, for
// the table of every way to open something (A520).

/// Presses Escape until it changes nothing: what the desktop shows before
/// the first, and after each, as `P8 beside Design pages`, then
/// `Design pages`.
Future<List<String>> escapeToTheEnd(WidgetTester tester) async {
  final shown = [desktopShows(tester)];
  while (true) {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await letPageSettle(tester);
    final now = desktopShows(tester);
    if (now == shown.last) return shown;
    shown.add(now);
  }
}

/// Presses Escape [times]: what the desktop shows before the first, and after
/// each, as [escapeToTheEnd] has it, and whether you're [typing] in a box
/// then, which Escape leaves before it goes anywhere.
Future<List<({String shows, bool typing})>> escapes(
  WidgetTester tester,
  int times,
) async {
  ({String shows, bool typing}) now() =>
      (shows: desktopShows(tester), typing: boxHasCursor());
  final shown = [now()];
  for (var press = 1; press <= times; press++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await letPageSettle(tester);
    shown.add(now());
  }
  return shown;
}

/// Presses Android's Back until Home shows: what the phone's screen shows
/// before the first, and after each, as `P8`, `Design pages`, then `Home`.
Future<List<String>> backToHome(WidgetTester tester) async {
  final shown = [phoneShows(tester)];
  while (shown.last != 'Home') {
    // Every way back there is ends within these.
    if (shown.length > 9) throw StateError('Never Home: $shown');
    await tester.binding.handlePopRoute();
    await letPageSettle(tester);
    shown.add(phoneShows(tester));
  }
  return shown;
}

/// Presses Android's Back [times], one press [apart] from the next, and waits
/// out what they moved.
Future<void> backsInARow(
  WidgetTester tester,
  int times, {
  required Duration apart,
}) async {
  for (var press = 1; press <= times; press++) {
    if (press > 1) await passFrames(tester, apart);
    await tester.binding.handlePopRoute();
  }
  await letPageSettle(tester);
}

/// Taps the ← of the screen that shows [times], one tap [apart] from the
/// next, and waits out what they moved.
Future<void> arrowsInARow(
  WidgetTester tester,
  int times, {
  required Duration apart,
}) async {
  for (var tap = 1; tap <= times; tap++) {
    if (tap > 1) await passFrames(tester, apart);
    await tester.tap(screenBack);
  }
  await letPageSettle(tester);
}

/// Draws [time]'s frames, the first for what was just asked for.
Future<void> passFrames(WidgetTester tester, Duration time) async {
  await tester.pump();
  await eachFrame(tester, time, () => null);
}

/// The ← of the phone's screen that shows.
Finder get screenBack => find
    .descendant(
      of: find.byType(PhoneAppBar),
      matching: find.byWidgetPredicate(
        (widget) => widget is IconButtonGhost && widget.glyph == Glyphs.back,
      ),
    )
    .hitTestable();

/// Hears each time the app leaves for the phone's own home screen, as
/// Android's Back on Home does, until the test ends.
List<String> hearLeaving(WidgetTester tester) {
  final left = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.pop') left.add(call.method);
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return left;
}

/// What the desktop shows: what its chat area does, and what the side panel
/// holds beside it, while it's open.
String desktopShows(WidgetTester tester) {
  final window = containerOf(tester);
  final area = _area(window);
  final panel = _panel(
    window,
    threads: window.read(sidePanelProvider).pageThreads,
  );
  final expanded = window.read(sidePanelProvider).expanded;
  return switch (panel) {
    final panel? when expanded => '$panel, given the window, over $area',
    final panel? => '$panel beside $area',
    null => area,
  };
}

/// What the phone's screen shows: what the side panel holds there, a page's
/// threads up in its sheet, else an issue, a file or a chat's agent's screen,
/// else the chat or the project's view, or Home. Its file reads semantics,
/// which name the sheet.
String phoneShows(WidgetTester tester) {
  final window = containerOf(tester);
  return switch (window.read(phoneTopProvider).place) {
    (PlaceKind.issue, (_, final int number)) => '#$number',
    (PlaceKind.file, _) => window.read(phoneTopProvider).file!,
    (PlaceKind.agentScreen, final ChatId chat) =>
      "${_of(_chat(window, chat))} agent's screen",
    _ =>
      _panel(window, threads: theSheet.evaluate().isNotEmpty) ?? _area(window),
  };
}

String _area(ProviderContainer window) =>
    switch (window.read(panelOwnerProvider)) {
      final ChatId chat => _chat(window, chat),
      (final ProjectId project, final ProjectPage page)
          when window.read(issueOpenedProvider(project))?.from == page =>
        '#${window.read(issueOpenedProvider(project))!.number} in '
            '${_of(_project(window, project))} ${page.label}',
      (final ProjectId project, ProjectPage.code)
          when window.read(codeShowsProvider(project)) == CodeShows.files =>
        '${_of(_project(window, project))} Files',
      (final ProjectId project, final ProjectPage page) =>
        '${_of(_project(window, project))} ${page.label}',
      _ => 'Home',
    };

/// What the side panel holds; a page's [threads] up beside or over it.
String? _panel(ProviderContainer window, {required bool threads}) {
  final panel = window.read(sidePanelProvider);
  if (!panel.open) return null;
  return switch (panel) {
    SidePanel(decisionShown: final id?, :final page) => switch (page) {
      PanelPage.decision => _decision(window, id),
      PanelPage.history => "${_decision(window, id)}'s history",
      PanelPage.version => '${_decision(window, id)} as it was',
    },
    SidePanel(decisionsShown: final chat?) =>
      '${_of(_chat(window, chat))} Decisions',
    SidePanel(pageShown: final id?, :final pageShows) => switch (pageShows) {
      PageQuestionShows(:final question) =>
        '${_decision(window, question)} on ${_page(window, id)}',
      PageNoteShows() => 'a thread on ${_page(window, id)}',
      PageList() when threads => "${_page(window, id)}'s threads",
      PageList() => _page(window, id),
    },
    SidePanel(pagesShown: final chat?) => '${_of(_chat(window, chat))} Pages',
    SidePanel(webShown: final site?) => '$site',
    SidePanel(reviewPageShown: != null) => 'a review',
    SidePanel(namedShown: final file?) =>
      window.read(filesPlaceProvider(file)).file!.split('/').last,
    SidePanel(codeShown: final chat?) => '${_of(_chat(window, chat))} Code',
    SidePanel(issueShown: final issue?) => switch (issue.shows) {
      PageNoteShows() => 'a thread on #${issue.number}',
      _ when issue.threads => "#${issue.number}'s threads",
      _ => '#${issue.number}',
    },
    SidePanel(routines: (:final of, :final name), routinesShown: != null) =>
      name ?? '${_of(_chat(window, of))} routines',
    // The chat at one its Find found shows as itself (A550).
    SidePanel(find: FindHeld(inChat: true)) => null,
    SidePanel(findShown: final chat?) => '${_of(_chat(window, chat))} Find',
    _ => panel.shows.name,
  };
}

String _chat(ProviderContainer window, ChatId id) =>
    window.read(chatsProvider).value!.firstWhere((each) => each.id == id).name;

String _project(ProviderContainer window, ProjectId id) => window
    .read(projectsProvider)
    .value!
    .firstWhere((each) => each.id == id)
    .name;

String _decision(ProviderContainer window, DecisionId id) => window
    .read(decisionsProvider)
    .value!
    .firstWhere((each) => each.id == id)
    .codeLabel;

String _page(ProviderContainer window, PageId id) => window
    .read(agentPagesProvider)
    .value!
    .firstWhere((each) => each.id == id)
    .titleLabel;

/// [name] as what's its is said, as `kestrel's` or `Design pages'`.
String _of(String name) => name.endsWith('s') ? "$name'" : "$name's";
