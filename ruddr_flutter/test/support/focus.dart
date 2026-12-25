import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show LensTabs;
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:ruddr_flutter/src/widgets/section_label.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import 'app.dart';
import 'decision_fixtures.dart';
import 'descendant.dart';
import 'fixtures.dart';
import 'motion.dart';

// What waits on you riding on each chat's row, and Chats' Focus lens
// gathering it (shell.md, *What waits rides on its chat's row, and Focus
// gathers it*; needs-you/p2 E).

/// The row of the chat named [name], in the list of chats.
Finder chatRowOf(String name) => find.descendant(
  of: find.byType(ChatList),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

/// What the list of chats reads, from its top: each part's label, as it is
/// written before it's set in capitals, and each row's chat's name.
List<String> focusLines(WidgetTester tester) {
  final list = find.byType(ChatList);
  final lines = [
    for (final element
        in find
            .descendant(of: list, matching: find.byType(SectionLabel))
            .evaluate())
      (
        tester.getTopLeft(find.byWidget(element.widget)).dy,
        (element.widget as SectionLabel).text,
      ),
    for (final element
        in find.descendant(of: list, matching: find.byType(ChatRow)).evaluate())
      (
        tester.getTopLeft(find.byWidget(element.widget)).dy,
        (element.widget as ChatRow).chat.name,
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, line) in lines) line];
}

/// The counts on the row of the chat named [name], in their order, each
/// as `gold 2` or `ring 2`; empty with none.
String countsOn(WidgetTester tester, String name) => [
  for (final badge in tester.widgetList<CountBadge>(
    find.descendant(of: chatRowOf(name), matching: find.byType(CountBadge)),
  ))
    '${badge.gold ? 'gold' : 'ring'} ${badge.count}',
].join(', ');

/// How far the gold count on the row of the chat named [name] stands open
/// across: 1 once whole, less while it opens in or folds away.
double goldOpen(WidgetTester tester, String name) => tester
    .widget<SizeTransition>(
      find
          .ancestor(
            of: find.descendant(
              of: chatRowOf(name),
              matching: find.byWidgetPredicate(
                (widget) => widget is CountBadge && widget.gold,
              ),
            ),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .sizeFactor
    .value;

/// The dot the avatar of the row of the chat named [name] carries, if any:
/// its own, the first, before its team's faces.
AvatarMark? dotOn(WidgetTester tester, String name) => tester
    .widget<Avatar>(
      find.descendant(of: chatRowOf(name), matching: find.byType(Avatar)).first,
    )
    .mark;

/// What the row of the chat named [name] says under its name, and its time.
({String line, String time}) rowReads(WidgetTester tester, String name) {
  final texts = [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: chatRowOf(name), matching: find.byType(Text)),
    ))
      text.data ?? text.textSpan!.toPlainText(),
  ];
  // Its name, its counts, its time, then its line.
  return (line: texts.last, time: texts[texts.length - 2]);
}

/// What the row of the chat named [name] says to a screen reader, whole, in a
/// file whose tests build the semantics (`readsSemantics`).
String rowHeard(WidgetTester tester, String name) => tester
    .getSemantics(
      find
          .descendant(
            of: chatRowOf(name),
            matching: find.textContaining(name, findRichText: true),
          )
          .first,
    )
    .label;

/// What Chats' lenses read, from the left: each one's words, any count
/// among them.
List<String> lensWords(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(LensTabs), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Shows Chats through its lens named [lens], All or Focus, as a click on
/// it does, and lets the list's rows glide to their places.
Future<void> lookThrough(WidgetTester tester, String lens) async {
  await tester.tap(find.text(lens));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Lets what the server told come in, and the list's rows glide to their
/// places.
Future<void> letRowsGlide(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Rests a mouse on the row of the chat named [name] until the card of
/// what waits on it shows, whole.
Future<void> restOnRow(WidgetTester tester, String name) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(chatRowOf(name)));
  await tester.pump(Motion.hoverDelay);
  await tester.pump(motionLimit);
}

/// [finder] in the card beside a row.
Finder inRowsCard(Finder finder) =>
    descendant(of: find.byType(NeedCard), matching: finder);

/// What the card beside a row reads, from its top, its times among it.
List<String> cardLines(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(NeedCard), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Observações with two questions waiting on you and two checks its agent
/// goes on without, at the shell page's 14:31.
abstract final class ObservacoesWaits {
  /// Its empty state, asked at 14:10.
  static final p2 = Decision(
    id: const DecisionId(42),
    project: Projects.fieldNotebook.id,
    topic: 'observacoes',
    code: 'p2',
    chat: ChatState.observacoes.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 10),
  );

  static const p2Question = 'Which empty state does the list show?';

  /// Its filters, asked at 14:12.
  static final p3 = Decision(
    id: const DecisionId(43),
    project: Projects.fieldNotebook.id,
    topic: 'observacoes',
    code: 'p3',
    chat: ChatState.observacoes.id,
    state: DecisionState.waiting,
    kind: DecisionKind.several,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 12),
  );

  static const p3Question = 'Which filters stand over the list?';

  /// Its two questions, and the card state's two checks of its screen.
  static final decisions = [
    p2,
    p3,
    DecisionsPage.screenCheck,
    DecisionsPage.releaseCheck,
  ];

  static final views = {
    p2.id: DecisionView(
      version: 1,
      blocks: const [
        DecisionBlock(id: 'q', text: p2Question),
        DecisionBlock(id: 'A', title: 'A blank list', recommended: true),
        DecisionBlock(id: 'B', title: 'Last month'),
      ],
    ),
    p3.id: DecisionView(
      version: 1,
      blocks: const [
        DecisionBlock(id: 'q', text: p3Question),
        DecisionBlock(id: '1', title: 'By month', recommended: true),
        DecisionBlock(id: '2', title: 'By category'),
      ],
    ),
    ...DecisionsPage.views,
  };

  /// A backend with [chats], the shell page's at rest unless given, and
  /// [decisions], Observações' unless given, with their views.
  static FakeBackend backend({List<Chat>? chats, List<Decision>? decisions}) =>
      FakeBackend(
        chats: chats ?? ChatState.atRest,
        projects: Projects.all,
        decisions: decisions ?? ObservacoesWaits.decisions,
        decisionViews: views,
      );
}
