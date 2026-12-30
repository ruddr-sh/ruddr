import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/decision_card.dart'
    show DecisionCardView;

import '../support/answered.dart';
import '../support/app.dart' show showChat;
import '../support/fixtures.dart';
import '../support/issue_answered.dart';
import '../support/issue_beside.dart' show startOnReleaseNotes;
import '../support/issue_called.dart';
import '../support/motion.dart';
import '../support/pull_asks.dart' show HarborAsk;

// An issue is called by its number wherever a page is called by its topic
// (A755): its note's line, its answer's chip and its chat's row, and a
// decision's card on it. One whose project reads another repository now is
// called with its own before it.

/// The open chat's card of P1, by its line over the question.
Finder _cardSaying(String topic) => find.descendant(
  of: find.byType(DecisionCardView),
  matching: find.text('topic: $topic · P1'),
);

void main() {
  group(
    "Given Release notes working on harbor-dev/harbor's #6150, your note Which berth hits it? on it answered Berth 12.,",
    () {
      late FakeBackend backend;

      setUp(
        () async => backend = await backendAnswering(
          note: 'Which berth hits it?',
          answer: 'Berth 12.',
        ),
      );

      testWidgets(
        'when its chat is opened, '
        "then the answer's chip and your note's line call the issue #6150 (A755).",
        (tester) async {
          await startOnReleaseNotes(tester, backend);

          expect(
            (
              chips: chipsOf(tester).join(', '),
              lines: find
                  .textContaining('Your note on #6150', findRichText: true)
                  .evaluate()
                  .isNotEmpty,
            ),
            (chips: '#6150', lines: true),
          );
        },
      );

      testWidgets(
        'when another chat is opened, '
        "then Release notes' row says Issue · #6150, and who replied (A755).",
        (tester) async {
          await startOnReleaseNotes(tester, backend);
          await showChat(tester, MadeUp.docsPass.id);
          await settle(tester);

          expect(
            find.descendant(
              of: find.byType(ChatRow),
              matching: find.text(
                'Issue · #6150: ${HarborAsk.releaseNotes.agentName} replied',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when harbor reads harbor-owner/harbor from then on, '
        "then the answer's chip calls the issue harbor-dev/harbor#6150 (A755).",
        (tester) async {
          await startOnReleaseNotes(tester, backend);

          backend.pickedGitHub(MadeUp.harbor.id, 'harbor-owner/harbor');
          await settle(tester);

          expect(chipsOf(tester), ['harbor-dev/harbor#6150']);
        },
      );

      testWidgets(
        'when harbor reads no repository from then on, its last remote taken out, '
        "then the answer's chip calls the issue harbor-dev/harbor#6150 (A755).",
        (tester) async {
          await startOnReleaseNotes(tester, backend);

          backend.projects = [
            for (final each in backend.projects)
              each.id == MadeUp.harbor.id ? MadeUp.harbor : each,
          ];
          await settle(tester);

          expect(chipsOf(tester), ['harbor-dev/harbor#6150']);
        },
      );
    },
  );

  group("Given Release notes working on harbor's #6150,", () {
    late FakeBackend backend;

    setUp(
      () async => backend = await backendAnswering(
        note: 'Which berth hits it?',
        answer: 'Berth 12.',
      ),
    );

    testWidgets(
      "when its agent asks P1 on the issue's topic, issue-harbor-6150, and its chat is opened, "
      "then P1's card says topic: #6150 (A755).",
      (tester) async {
        askOn(backend, 'issue-harbor-6150');

        await startOnReleaseNotes(tester, backend);

        expect(_cardSaying('#6150'), findsOneWidget);
      },
    );

    testWidgets(
      "when its agent asks P1 on issue-list-2, no issue's topic, and its chat is opened, "
      "then P1's card says topic: Issue list 2 (A755).",
      (tester) async {
        askOn(backend, 'issue-list-2');

        await startOnReleaseNotes(tester, backend);

        expect(_cardSaying('Issue list 2'), findsOneWidget);
      },
    );

    testWidgets(
      "when its agent asks P1 on the issue's topic, issue-harbor-6150, its chat is opened, and harbor reads no repository from then on, "
      "then P1's card says topic: harbor-dev/harbor#6150 (A755).",
      (tester) async {
        askOn(backend, 'issue-harbor-6150');
        await startOnReleaseNotes(tester, backend);

        backend.projects = [
          for (final each in backend.projects)
            each.id == MadeUp.harbor.id ? MadeUp.harbor : each,
        ];
        await settle(tester);

        expect(_cardSaying('harbor-dev/harbor#6150'), findsOneWidget);
      },
    );
  });
}
