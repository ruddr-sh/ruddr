import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import 'focus.dart';
import 'fixtures.dart';

// A question its agent put back on you, which waits since then and not since
// it was asked (A626; shell.md, *Needs you is what blocks*).

/// Search's question, waiting on you since it was asked at 14:15.
final searchAsks = Decision(
  id: const DecisionId(71),
  project: ChatState.search.projectId!,
  topic: 'search',
  code: 'p1',
  chat: ChatState.search.id,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 14, 15),
  waitsSince: DateTime(2026, 11, 6, 14, 15),
);

/// Observações' P2, asked at 13:00, which it put back on you at [again], or
/// at a time the server doesn't say.
Decision p2Back({required DateTime? again}) => Decision(
  id: ObservacoesWaits.p2.id,
  project: ObservacoesWaits.p2.project,
  topic: ObservacoesWaits.p2.topic,
  code: ObservacoesWaits.p2.code,
  chat: ObservacoesWaits.p2.chat,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  openedAt: DateTime(2026, 11, 6, 13),
  waitsSince: again,
);

/// Observações' P3, waiting on you since it was asked at 14:12.
final p3Waits = ObservacoesWaits.p3.copyWith(
  waitsSince: () => DateTime(2026, 11, 6, 14, 12),
);

/// The shell page's chats at rest with [decisions].
FakeBackend waiting(List<Decision> decisions) =>
    ObservacoesWaits.backend(decisions: decisions);

/// The [chats] in the list of chats, in its order.
List<String> chatsIn(WidgetTester tester, List<String> chats) => [
  for (final line in focusLines(tester))
    if (chats.contains(line)) line,
];

/// The words of [questions] that [within] shows, from its top.
List<String> asksIn(
  WidgetTester tester,
  Finder within,
  List<String> questions,
) {
  final shown = [
    for (final question in questions)
      for (final element
          in find
              .descendant(
                of: within,
                matching: find.text(question, findRichText: true),
              )
              .evaluate()
              .take(1))
        (tester.getTopLeft(find.byWidget(element.widget).first).dy, question),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, question) in shown) question];
}
