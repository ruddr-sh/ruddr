import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';
import 'issues.dart';
import 'pull_asks.dart' show HarborAsk;

/// Has Release notes' agent ask P1, Which berth goes first?, on [topic], its
/// card in the chat (A755).
void askOn(FakeBackend backend, String topic) {
  const id = DecisionId(41);
  final at = HarborIssues.ago(const Duration(minutes: 5));
  backend
    ..decisions = [
      ...backend.decisions,
      Decision(
        id: id,
        project: MadeUp.harbor.id,
        topic: topic,
        code: 'p1',
        chat: HarborAsk.releaseNotes.id,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 1,
        question: 'Which berth goes first?',
        openedAt: at,
      ),
    ]
    ..write(HarborAsk.releaseNotes.id, [
      DecisionCard(id: 'decision:${id.value}', at: at, decision: id),
    ]);
}
