import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import 'app.dart';
import 'decision_fixtures.dart';
import 'motion.dart';

// A decision you read as its agent changes it, on the desktop and on the
// phone: how a harbor's lamps are listed, its blocks each as many
// paragraphs long as a test says, and where one of them stands frame by
// frame while a change comes in.

/// The decision, waiting on you.
final lamps = DecisionsPage.p8;

/// The titles of its options.
const bySize = 'By size';
const byName = 'By name';
const byQuay = 'By quay';
const byColour = 'By colour';

/// [count] paragraphs, each three or four lines long in the side panel.
String paragraphs(String about, int count) => [
  for (var at = 1; at <= count; at++)
    '$about, $at: the ferries leave at the half hour and come back with the '
        'tide, so the list says which quay each lamp stands on and when it '
        'was last seen lit.',
].join('\n\n');

/// The decision at [version], its context and its options A to C as many
/// paragraphs long as each says, with option D after them where [d] says
/// how long, and [talk] in its thread.
DecisionView lampsView({
  int version = 1,
  required int context,
  required int a,
  required int b,
  required int c,
  int? d,
  List<DecisionEntry> talk = const [],
}) => DecisionView(
  version: version,
  blocks: [
    const DecisionBlock(id: 'q', text: 'How are the lamps listed?'),
    DecisionBlock(id: 'ctx', text: paragraphs('Why it matters', context)),
    DecisionBlock(id: 'A', title: bySize, text: paragraphs('Size', a)),
    DecisionBlock(id: 'B', title: byName, text: paragraphs('Name', b)),
    DecisionBlock(id: 'C', title: byQuay, text: paragraphs('Quay', c)),
    if (d != null)
      DecisionBlock(id: 'D', title: byColour, text: paragraphs('Colour', d)),
  ],
  thread: talk,
);

/// Its agent's reply [number] in its thread, as many paragraphs long as
/// [long] says.
DecisionEntry lampsReply(int number, {required int long}) => DecisionEntry(
  id: 'n$number',
  kind: DecisionEntryKind.reply,
  at: DateTime(2026, 11, 6, 14, 30 + number),
  text: paragraphs('Reply $number', long),
);

/// The app's world with the decision at [view], the one open.
FakeBackend lampsBackend(DecisionView view) =>
    DecisionsPage.backend(decisions: [lamps], views: {lamps.id: view});

/// The decision's agent patches [block], which makes it [view], as the
/// server tells it: the patch in its thread first, then the version it made.
Future<void> agentPatches(
  WidgetTester tester,
  FakeBackend backend,
  String block, {
  required DecisionView from,
  required DecisionView view,
}) async {
  final patch = DecisionEntry(
    kind: DecisionEntryKind.patch,
    at: DateTime(2026, 11, 6, 14, 50),
    block: block,
    version: view.version,
  );
  backend.tellView(lamps.id, from.copyWith(thread: [...from.thread, patch]));
  await deliver(tester);
  backend.patch(lamps.id, view.copyWith(thread: [...view.thread, patch]));
  await deliver(tester);
}

/// Your answer of [option] to the decision, read as [view], comes from your
/// other device: its row, on its agent, and its thread's entry.
void answeredElsewhere(FakeBackend backend, DecisionView view, String option) {
  backend
    ..tellView(
      lamps.id,
      view.gained(
        DecisionEntry(
          id: 'n9',
          kind: DecisionEntryKind.answer,
          at: DateTime(2026, 11, 6, 14, 44),
          version: view.version,
          options: [option],
        ),
      ),
    )
    ..decisions = [
      lamps.copyWith(
        waitsOn: () => WaitsOn.agent,
        waitsSince: () => null,
        answered: () => [TitledOption(option, byQuay)],
      ),
    ];
}

/// Where [what]'s top stands in the window in each frame from now until
/// nothing moves any more.
Future<List<double>> topsOf(WidgetTester tester, Finder what) async {
  const frame = Duration(milliseconds: 16);
  final tops = [tester.getTopLeft(what).dy];
  for (var passed = Duration.zero; passed < motionLimit; passed += frame) {
    await tester.pump(frame);
    tops.add(tester.getTopLeft(what).dy);
  }
  await settle(tester);
  return tops..add(tester.getTopLeft(what).dy);
}

/// Matches tops that stand at [top] in every frame.
Matcher allAt(double top) => everyElement(moreOrLessEquals(top, epsilon: .01));

/// The scroll [what] is read in, and its view in the window.
({ScrollPosition position, Rect view}) scrollOf(
  WidgetTester tester,
  Finder what,
) {
  final scroll = find
      .ancestor(of: what, matching: find.byType(Scrollable))
      .first;
  return (
    position: tester.state<ScrollableState>(scroll).position,
    view: tester.getRect(scroll),
  );
}

/// Scrolls to where [what]'s top stands [under] its view's, and lets it
/// settle.
Future<void> readAt(
  WidgetTester tester,
  Finder what, {
  required double under,
}) async {
  final (:position, :view) = scrollOf(tester, what);
  await _scrollTo(
    tester,
    position,
    position.pixels + tester.getTopLeft(what).dy - view.top - under,
  );
}

/// Scrolls what [what] is in to [short] of its foot, and lets it settle.
Future<void> readNearFoot(
  WidgetTester tester,
  Finder what, {
  required double short,
}) async {
  final (:position, view: _) = scrollOf(tester, what);
  await _scrollTo(tester, position, position.maxScrollExtent - short);
}

Future<void> _scrollTo(
  WidgetTester tester,
  ScrollPosition position,
  double to,
) async {
  if (to <= position.minScrollExtent || to > position.maxScrollExtent) {
    throw StateError(
      'It scrolls from ${position.minScrollExtent} to '
      '${position.maxScrollExtent}, not to $to.',
    );
  }
  position.jumpTo(to);
  await settle(tester);
}
