import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show desktopDrawing;
import '../support/focus.dart';
import '../support/pages.dart';
import '../support/work_fixtures.dart';

// A review that waits on you counts on its chat's row, as what's not
// blocking (A188; review.md, *A review that waits on you*; shell.md, *What
// waits rides on its chat's row, and Focus gathers it*): once in its
// chat's ring, under Not blocking in the card a rest shows, titled with
// what waits, and under Focus's Not blocking; a click opens it in the
// chat's Code door. It leaves once the server says nothing waits.

/// Starts the app as a desktop drawing on [backend], telling the time by
/// Code's drawing ([CodeWork.now]), with Chats listed.
Future<void> startOnChats(WidgetTester tester, FakeBackend backend) async {
  tester.view
    ..physicalSize = desktopDrawing
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(CodeWork.now),
    overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
  );
  await letRowsGlide(tester);
}

/// The rows the list of chats holds under [label], one of Focus's parts,
/// down to the next part's label.
List<String> focusPartOf(WidgetTester tester, String label) {
  final lines = focusLines(tester);
  final rows = lines.skip(lines.indexOf(label) + 1);
  return [
    ...rows.takeWhile(
      (line) =>
          !['Needs you', 'Not blocking', 'Working and new'].contains(line),
    ),
  ];
}

void main() {
  group("Given Brief, whose review of its branch \"projects\" has waited on you since 15:41 for its agent's answers to your notes, which you haven't read, "
      'and nothing else waiting on Brief,', () {
    late FakeBackend backend;

    setUp(() {
      backend = CodeWork.backend(
        work: [CodeWork.briefAnswered],
        pages: [
          CodeWork.briefRow.copyWith(
            title: 'projects',
            waitsOnYou: () => WorkWaits.answer,
            waitsOnYouSince: () => DateTime(2026, 11, 19, 15, 41),
          ),
        ],
      );
    });

    testWidgets('when the desktop lists All, '
        "then Brief's row counts the review in its ring, ring 1.", (
      tester,
    ) async {
      await startOnChats(tester, backend);

      expect(countsOn(tester, 'Brief'), 'ring 1');
    });

    testWidgets(
      'when the mouse rests on its row, '
      'then the card lists the review under Not blocking: "Answered your note", 1 min, then "Review · projects".',
      (tester) async {
        await startOnChats(tester, backend);

        await restOnRow(tester, 'Brief');

        expect(cardLines(tester), [
          'Brief',
          '1 not blocking',
          'NOT BLOCKING',
          'Answered your note',
          '1 min',
          'Review · projects',
        ]);
      },
    );

    testWidgets('when the desktop lists Focus, '
        'then Brief stands under Not blocking.', (tester) async {
      await startOnChats(tester, backend);

      await lookThrough(tester, 'Focus');

      expect(focusPartOf(tester, 'Not blocking'), ['Brief']);
    });

    testWidgets(
      'when the desktop lists Focus, '
      "then Brief's row reads the line it reads in All, the review adding no words to it.",
      (tester) async {
        await startOnChats(tester, backend);
        final inAll = rowReads(tester, 'Brief').line;

        await lookThrough(tester, 'Focus');

        expect(rowReads(tester, 'Brief').line, inAll);
      },
    );

    testWidgets(
      'when the server tells its review waiting on you for nothing, as once you read the answers, '
      "then Brief's row stands in All with no ring.",
      (tester) async {
        await startOnChats(tester, backend);

        backend.agentPages = [
          for (final page in backend.agentPages)
            page.id == CodeWork.briefReview
                ? page.copyWith(
                    waitsOnYou: () => null,
                    waitsOnYouSince: () => null,
                  )
                : page,
        ];
        await letRowsGlide(tester);

        expect(
          (
            rows: chatRowOf('Brief').evaluate().length,
            counts: countsOn(tester, 'Brief'),
          ),
          (rows: 1, counts: ''),
        );
      },
    );

    testWidgets(
      'when the mouse rests on its row and the review\'s entry in the card is clicked, '
      'then Brief opens with the review in its Code door, beside the chat.',
      (tester) async {
        await startOnChats(tester, backend);
        await restOnRow(tester, 'Brief');

        await tester.tap(inRowsCard(find.text('Answered your note')));
        await letPageSettle(tester);

        final container = containerOf(tester);
        final panel = container.read(sidePanelProvider);
        expect(
          (
            chat: container.read(openChatIdProvider),
            kind: panel.kind,
            review: panel.code.review,
            expanded: panel.expanded,
          ),
          (
            chat: CodeWork.brief.id,
            kind: PanelKind.code,
            review: CodeWork.briefReview,
            expanded: false,
          ),
        );
      },
    );
  });
}
