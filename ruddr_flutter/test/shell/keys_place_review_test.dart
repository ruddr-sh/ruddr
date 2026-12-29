import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_composer.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart';

import '../support/app.dart';
import '../support/keys.dart';
import '../support/keys_place.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';

/// Where you write in the chat.
final _chatField = find.descendant(
  of: find.byType(ChatComposer),
  matching: find.byType(EditableText),
);

/// The changes [backend] was asked to mark, by their names, in order.
List<String> _marksOf(FakeBackend backend) => [
  for (final mark in backend.reviewMarks) mark.changes.join(' '),
];

void main() {
  group('Given a chat with the keys in no box,', () {
    late FakeBackend backend;

    setUp(() => backend = StopsReview.backend());

    testWidgets('when its review opens beside it and Space is pressed, '
        "then the review's first change is marked.", (tester) async {
      await startWithReview(
        tester,
        backend,
        frame: FakeFrame(),
        size: besideWindow,
      );

      await openReviewDocked(tester);
      await pressKey(tester, LogicalKeyboardKey.space);
      await letPageSettle(tester);

      expect(_marksOf(backend), ['s1']);
    });

    testWidgets('when its review opens beside it, and j and Space are pressed, '
        "then the review's second change is marked.", (tester) async {
      await startWithReview(
        tester,
        backend,
        frame: FakeFrame(),
        size: besideWindow,
      );

      await openReviewDocked(tester);
      await pressKey(tester, LogicalKeyboardKey.keyJ);
      await letPageSettle(tester);
      await pressKey(tester, LogicalKeyboardKey.space);
      await letPageSettle(tester);

      expect(_marksOf(backend), ['s2']);
    });
  });

  testWidgets('Given a message begun in a chat, '
      'when its review opens beside it, '
      'then the keys and your cursor stay in your message.', (tester) async {
    await startWithReview(
      tester,
      StopsReview.backend(),
      frame: FakeFrame(),
      size: besideWindow,
    );
    await writeIn(tester, _chatField, 'Draw the rail', cursor: 4);

    await openReviewDocked(tester);

    expect(boxWithKeys(tester), (
      of: BoxOf.chat,
      words: 'Draw the rail',
      cursor: 4,
    ));
  });

  group(
    "Given a note begun on a review's line beside its chat, with your cursor after its first word,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsReview.backend());

      Future<void> begin(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: FakeFrame(),
          size: besideWindow,
        );
        await openReviewDocked(tester);
        await tester.tap(codeLine(StopsReview.line(StopsReview.added.first)));
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.keyC);
        await letPageSettle(tester);
        await writeIn(
          tester,
          find.descendant(
            of: find.byType(ReviewPane),
            matching: find.byType(EditableText),
          ),
          'Name the stop',
          cursor: 4,
        );
      }

      testWidgets(
        "when the window narrows to a phone's width, "
        'then the review stands in front, the keys and your cursor in your note.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);

          expect(_chatField.hitTestable(), findsNothing);
          expect(boxWithKeys(tester), (
            of: BoxOf.review,
            words: 'Name the stop',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        "when the window narrows to a phone's width and Enter is pressed at once, "
        'then your note goes on the review, and nothing to the chat.',
        (tester) async {
          await begin(tester);

          await resizeNow(tester, narrowWindow);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            [for (final (_, note) in backend.pageNotes) note.words],
            ['Name the stop'],
          );
          expect(backend.sent, isEmpty);
        },
      );

      testWidgets(
        "when the window narrows to a phone's width and widens back, "
        'then the review stands beside its chat, the keys and your cursor in your note.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);
          await resizeTo(tester, besideWindow);
          await letPageSettle(tester);

          expect(_chatField.hitTestable(), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.review,
            words: 'Name the stop',
            cursor: 4,
          ));
        },
      );
    },
  );
}
