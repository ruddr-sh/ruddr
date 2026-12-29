import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/pause_steps.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';

import 'app.dart';
import 'fixtures.dart' show Projects;
import 'pause_all.dart';
import 'pause_steps_fixtures.dart';

/// A server that stops each agent at its step, takes Resume all, and brings
/// no agent back until a test says so ([comeBack]), telling whom it brings
/// back meanwhile.
class LateReturn extends FakeBackend {
  LateReturn(List<Chat> chats, Clock clock)
    : super(
        chats: chats,
        projects: Projects.all,
        clock: clock,
        machine: const Machine(vm: 'WSL', name: 'Desk'),
        pauseAllTold: PauseStepsPage.told,
      );

  @override
  Future<List<ChatId>> resumeAll() async {
    resumeAlls++;
    final held = [
      for (final chat in chats)
        if (chat.inPauseAll) chat.id,
    ];
    pauseAllTold = pauseAllTold!.bringing(held);
    return held;
  }

  /// The machine restarted at [at]: the server lifts the pause that stands,
  /// bringing back every agent it holds.
  void restarts(DateTime at) => pauseAllTold = pauseAllTold!.bringing([
    for (final chat in chats)
      if (chat.inPauseAll) chat.id,
  ], restartedAt: at);

  /// The terminals of [back] joined, every other agent of [paused] still on
  /// its way; once all have, it brings none back any more.
  void comeBack(List<Chat> paused, {required Set<ChatId> back}) {
    chats = returnedOf(paused, back: back);
    if (back.length == paused.length) {
      pauseAllTold = pauseAllTold!.bringing(const []);
    }
  }

  /// The terminals of all of [paused] joined, none having reported yet: their
  /// rows say they run, and the server that each is still on its way.
  void joins(List<Chat> paused) =>
      chats = returnedOf(paused, back: {for (final chat in paused) chat.id});
}

/// What Pause all's sheet reads as [words].
Finder onSheet(String words) =>
    find.descendant(of: pausingSheet, matching: find.text(words));

/// How Pause all's sheet counts its agents, as `11 of 16 stopped`.
String countOnSheet(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: pausingSheet,
        matching: find.textContaining(RegExp(r'^\d+ of \d+ ')),
      ),
    )
    .textSpan!
    .toPlainText();

/// The face of the agent that Pause all's sheet names [name], a member's
/// with its chat's after it, as `tester · Retry fix`.
Finder faceNamed(String name) => find.byWidgetPredicate((widget) {
  if (widget is! PauseFace) return false;
  final (name: its, :of) = agentNamed(widget.chat, widget.coordinator);
  return [its, ?of].join(' · ') == name;
});

/// The faces on Pause all's sheet, in their order, by their names.
List<String> faceNames(WidgetTester tester) => [
  for (final face in tester.widgetList<PauseFace>(find.byType(PauseFace)))
    [
      agentNamed(face.chat, face.coordinator).name,
      ?agentNamed(face.chat, face.coordinator).of,
    ].join(' · '),
];

/// The names of the faces that stand lit on Pause all's sheet, in order.
List<String> litFaces(WidgetTester tester) => [
  for (final name in faceNames(tester))
    if (!avatarOn(tester, faceNamed(name)).dim) name,
];

/// The avatar what [finder] finds draws.
Avatar avatarOn(WidgetTester tester, Finder finder) => tester.widget<Avatar>(
  find.descendant(of: finder, matching: find.byType(Avatar)),
);

/// The row of the agent still at work that Pause all's sheet names [name].
Finder rowNamed(String name) => find.byWidgetPredicate((widget) {
  if (widget is! AtWorkRow) return false;
  final (name: its, :of) = agentNamed(widget.chat, widget.coordinator);
  return [its, ?of].join(' · ') == name;
});

/// The rows of who's still at work on Pause all's sheet, in order: each
/// one's name and chat, its step and for how long.
List<String> atWorkRows(WidgetTester tester) => [
  for (final row in find.byType(AtWorkRow).evaluate())
    [
      for (final text
          in find
              .descendant(
                of: find.byElementPredicate((each) => identical(each, row)),
                matching: find.byType(RichText),
              )
              .evaluate())
        (text.widget as RichText).text.toPlainText().trim(),
    ].where((words) => words.isNotEmpty).join(' | '),
];

/// The sheet's switch, and whether it reads on.
final resumesSwitch = find.descendant(
  of: find.byType(ResumesAfterRestart),
  matching: find.byType(ToggleSwitch),
);
bool resumesReadsOn(WidgetTester tester) =>
    tester.widget<ToggleSwitch>(resumesSwitch).on;

/// The switch that compacts large contexts first, as Pause all asks, and
/// whether it reads on.
final compactsSwitch = find.descendant(
  of: find.byType(CompactsFirst),
  matching: find.byType(ToggleSwitch),
);
bool compactsReadsOn(WidgetTester tester) =>
    tester.widget<ToggleSwitch>(compactsSwitch).on;

/// Every word Pause all's sheet reads, in order, a line each.
List<String> sheetWords(WidgetTester tester) => [
  for (final element
      in find
          .descendant(of: pausingSheet, matching: find.byType(RichText))
          .evaluate())
    if ((element.widget as RichText).text.toPlainText().trim() case final words
        when words.isNotEmpty)
      words,
];

/// The button on Pause all's sheet that reads [label].
Finder sheetButton(String label) => find.descendant(
  of: pausingSheet,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// Starts the app on [chats], on a server that stops each agent at its step
/// ([PauseStepsPage.backend] unless given), as [showPauseAll] does.
Future<T> showSteps<T extends FakeBackend>(
  WidgetTester tester,
  List<Chat> chats, {
  required T Function(List<Chat> chats, Clock clock) backend,
}) async => await showPauseAll(tester, chats, backend: backend) as T;

/// [chat] once its agent's program exited, its row naming its terminal still,
/// as the server lists it.
Chat exited(Chat chat) =>
    chat.copyWith(state: AgentState.stopped, stop: AgentStop.exited);

/// Tells what [change] makes of [backend]'s chat [id], as a row the server
/// sends, and lets it reach the window, nothing else waited for.
Future<void> tellRow(
  WidgetTester tester,
  FakeBackend backend,
  ChatId id,
  Chat Function(Chat chat) change,
) async {
  backend.chats = [
    for (final chat in backend.chats) chat.id == id ? change(chat) : chat,
  ];
  await deliver(tester);
}
