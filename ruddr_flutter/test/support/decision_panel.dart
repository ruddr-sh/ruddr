import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_history.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';
import 'package:ruddr_flutter/src/widgets/control.dart';
import 'package:ruddr_flutter/src/widgets/shown_fade.dart';

import 'app.dart';
import 'captures.dart';
import 'decision_fixtures.dart';
import 'descendant.dart';
import 'motion.dart';
import 'keys.dart' show findTip;

// The side panel's decision, as its tests open it, find its parts and give
// it your words.

/// Starts the app as a desktop drawing on [backend], in a desktop window
/// when it has a [frame], telling the time by [clock] when given, with
/// what [overrides] give, as the images a paste finds, and opens
/// [decision] in the side panel, expanded when asked.
Future<void> showDecision(
  WidgetTester tester,
  FakeBackend backend,
  DecisionId decision, {
  bool expanded = false,
  Clock? clock,
  WindowFrame? frame,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock,
    frame: frame,
    overrides: overrides,
  );
  await readDecisions(tester);
  openDecision(tester, decision, expanded: expanded);
  await tester.pump();
  await settle(tester);
}

/// What [finder] finds in the side panel's decision.
Finder inPanel(Finder finder) =>
    descendant(of: find.byType(DecisionPane), matching: finder);

/// The option of the panel's decision whose letter or number and title
/// read [label], as `A. Docked, with Pop out`.
Finder optionOf(String label) => inPanel(find.bySemanticsLabel(label));

/// [words] in the option [label].
Finder inOption(String label, String words) =>
    find.descendant(of: optionOf(label), matching: find.text(words));

/// How much shows of the fold around what [finder] finds, as it opens or
/// folds.
double foldShown(WidgetTester tester, Finder finder) =>
    tester.getSize(foldAround(finder)).height;

/// How much shows across of the fold around what [finder] finds, as it
/// opens or folds across a row.
double foldShownAcross(WidgetTester tester, Finder finder) =>
    tester.getSize(foldAround(finder)).width;

/// The words drawn in what [finder] finds, in reading order, one for each
/// run of text: each label, each paragraph of Markdown, each button's; none
/// of an action hidden until a hover or a tap shows it ([ShownFade], or a
/// [Control] that hides), as a message's Copy on the phone until a tap
/// marks it.
List<String> wordsIn(WidgetTester tester, Finder finder) => [
  for (final element
      in find
          .descendant(of: finder, matching: find.byType(RichText))
          .evaluate())
    if (_drawn(element))
      if ((element.widget as RichText).text.toPlainText() case final words
          when words.isNotEmpty)
        words,
];

/// Whether [element] is drawn: no action's fade around it hides it.
bool _drawn(Element element) {
  var drawn = true;
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget case ShownFade(shown: false) || Control(shown: false)) {
      drawn = false;
    }
    return drawn;
  });
  return drawn;
}

/// Tells, as the server does when P8's agent settles it on A at 14:44, its
/// thread's settle with B's captures deleted, then its row, settled.
void agentSettlesP8OnA(FakeBackend backend) => agentSettlesP8(backend, 'A');

/// P8's agent settles it on [option] at 14:44, which keeps that option's
/// captures alone.
void agentSettlesP8(FakeBackend backend, String option) {
  backend
    ..tellView(
      DecisionsPage.p8.id,
      DecisionsPage.p8View.copyWith(
        captures: [
          for (final name in DecisionsPage.p8Captures)
            if (name.startsWith('${option.toLowerCase()}.')) name,
        ],
        thread: [
          ...DecisionsPage.p8View.thread,
          DecisionEntry(
            kind: DecisionEntryKind.settle,
            at: DateTime(2026, 11, 6, 14, 44),
            options: [option],
          ),
        ],
      ),
    )
    ..decisions = DecisionsPage.decisionsWith(
      DecisionsPage.p8.copyWith(state: DecisionState.settled),
    );
}

/// Tells, as the server does when [decision]'s agent withdraws it at [at]
/// with [reason], none for its page's drop (S83): its thread's withdraw,
/// after [view]'s thread, then its row, withdrawn.
void agentWithdraws(
  FakeBackend backend,
  Decision decision, {
  required DecisionView view,
  required String? reason,
  required DateTime at,
}) {
  backend
    ..tellView(
      decision.id,
      view.copyWith(
        thread: [
          ...view.thread,
          DecisionEntry(kind: DecisionEntryKind.withdraw, at: at, text: reason),
        ],
      ),
    )
    ..decisions = [
      for (final each in backend.decisions)
        each.id == decision.id
            ? decision.copyWith(
                state: DecisionState.withdrawn,
                withdrawnAt: at,
                withdrawnReason: reason,
              )
            : each,
    ];
}

/// The field at the foot of the panel's decision, the docked one's or the
/// expanded one's.
Finder get decisionFoot => inPanel(find.byType(DecisionFoot));

/// What [finder] finds in the field at the panel decision's foot.
Finder inFoot(Finder finder) => descendant(of: decisionFoot, matching: finder);

/// Where you write in the field at the panel decision's foot.
Finder get decisionWords => inFoot(find.byType(EditableText));

/// The foot's button that reads [label], as `Approve` or `Answer A`.
Finder footButton(String label) => inFoot(find.widgetWithText(Button, label));

/// The box's ↑, its Send, which sends your words as a note (A424).
Finder get footSend => inFoot(find.byType(SendButton));

/// How the box's ↑ is drawn at rest: the ground it stands on, and whether
/// it's faded, as with nothing to send.
({Color? ground, bool off}) sendFaceOf(WidgetTester tester) {
  Finder drawn(Type type) =>
      find.descendant(of: footSend, matching: find.byType(type)).first;
  final ground = tester.widget<DecoratedBox>(drawn(DecoratedBox)).decoration;
  return (
    ground: (ground as BoxDecoration).color,
    off: tester.widget<Opacity>(drawn(Opacity)).opacity < 1,
  );
}

/// The box's pin, which says what a note goes on, or that your words go
/// with your answer once you picked one.
Finder get footPin => inFoot(
  find.bySemanticsLabel(
    RegExp(r'^(Pinned to |Your words go with your answer$)'),
  ),
);

/// Writes [words] in the field at the panel decision's foot.
Future<void> writeInDecision(WidgetTester tester, String words) async {
  await tester.enterText(decisionWords, words);
  await tester.pump();
}

/// Clicks what the foot names [label], a button that reads it, or for
/// `Send` the box's ↑, which screen readers call so (A424), and lets what
/// it gives reach the server and come back.
Future<void> clickFoot(WidgetTester tester, String label) async {
  await tester.tap(label == 'Send' ? footSend : footButton(label));
  await deliver(tester);
}

/// What [finder] finds in the panel decision's thread.
Finder inThread(Finder finder) =>
    descendant(of: inPanel(find.byType(DecisionThread)), matching: finder);

/// What [finder] finds in the panel's history of its decision.
Finder inHistory(Finder finder) =>
    descendant(of: find.byType(DecisionHistory), matching: finder);

/// Clicks the History of the panel's decision, in its header, and waits out
/// what it moves.
Future<void> clickHistory(WidgetTester tester) async {
  await tester.tap(inPanel(findTip('History')));
  await tester.pump();
  await settle(tester);
}

/// Clicks what reads [words] in the panel's history, as `Show v1`, and
/// waits out what it moves.
Future<void> clickInHistory(WidgetTester tester, String words) async {
  await tester.tap(inHistory(find.text(words)));
  await tester.pump();
  await settle(tester);
}

/// The lines a decision's history lists, top to bottom, each by what it
/// is, as `v2` or `note`: those under its question, its header's version
/// aside.
List<String> historyLines(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: inHistory(find.byType(GlideColumn)),
      matching: find.byType(Text),
    ),
  ))
    if (text.data case final label?
        when RegExp(r'^(v\d+|note|answer|settle)$').hasMatch(label))
      label,
];

/// Where [words] stand from the top in the panel's history, as its lines
/// are read in order.
double topInHistory(WidgetTester tester, String words) =>
    tester.getTopLeft(inHistory(find.text(words))).dy;
