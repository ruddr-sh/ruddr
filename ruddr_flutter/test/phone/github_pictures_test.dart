import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart' show WholeImage;
import 'package:ruddr_flutter/src/widgets/coming_picture.dart';

import '../support/github_pictures.dart';
import '../support/github_tags.dart';
import '../support/motion.dart';
import '../support/phone_issues.dart';
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import 'answer_lost_test.dart' show openGitHubThreadOnPhone;

// The pictures in words on GitHub on the phone (A813; github.md, *GitHub's words*;
// design page 162's `#phone`): the desktop's own pieces, in the phone's width, by a
// touch.

void main() {
  group(
    "Given #6150 on the phone, its post's picture 1440 by 560 on its way, a fold under it,",
    () {
      late FakeBackend backend;
      late OnItsWay way;

      setUp(() {
        backend = backendOfIssue(tideChartPost);
        way = backend.onItsWay(chart);
      });

      testWidgets(
        'when it comes, '
        'then it stands in the place its words held, inside the screen, and the fold under it where it was.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          final place = tester.getRect(picture('The chart with no depths'));
          final fold = wordsAt(tester, 'What the log says');

          await way.sends(tester, pictureOf(chartSize));

          expect(tester.getRect(picture('The chart with no depths')), place);
          expect(wordsAt(tester, 'What the log says'), fold);
          expect(fold.top, greaterThan(place.bottom));
          expect(
            (Offset.zero &
                    tester.view.physicalSize / tester.view.devicePixelRatio)
                .contains(place.centerRight),
            isTrue,
          );
        },
      );
    },
  );

  testWidgets(
    "Given #6150's post on the phone with a picture of no known size on its way, and its words read far enough under it that it's out of sight, "
    'when the picture comes, '
    'then what you read stays where it was.',
    (tester) async {
      final backend = backendOfIssue(
        '![The tall chart]($chart)\n\n'
        '${[for (var at = 1; at <= 60; at++) 'Reading $at.'].join('\n\n')}',
      );
      final way = backend.onItsWay(chart);
      await openLocalDatabaseOnPhone(tester, backend);
      await scrollPast(tester, 'The tall chart', 300);
      final read = wordsAt(tester, 'Reading 20.').top;

      await way.sends(tester, pictureOf(phoneShotSize));

      expect(wordsAt(tester, 'Reading 20.').top, moreOrLessEquals(read));
      expect(
        tester.getRect(picture('The tall chart')).bottom,
        lessThan(wordsAt(tester, 'Reading 1.').top),
      );
    },
  );

  group("Given #6150 on the phone, whose post's picture GitHub didn't send,", () {
    late FakeBackend backend;
    late OnItsWay way;

    setUp(() {
      backend = backendOfIssue('![The chart]($chart)\n\nUnder it.');
      way = backend.onItsWay(chart);
    });

    testWidgets('when its line is read, '
        'then it says so, with Try again and its door, inside its card.', (
      tester,
    ) async {
      await openLocalDatabaseOnPhone(tester, backend);

      await way.fails(tester, passes: true);

      expect(saidOnLine(tester, 'The chart'), [
        "GitHub didn't send it",
        'Try again',
        'Open on GitHub',
      ]);
      expect(
        tester.getRect(picture('The chart')).right,
        lessThan(
          tester.getRect(inIssue(find.byType(CustomScrollView)).first).right,
        ),
      );
    });

    testWidgets(
      'when its line is laid out, '
      'then what it says stands under its words, and its two buttons side by side under that.',
      (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);

        await way.fails(tester, passes: true);

        final words = wordsAt(tester, 'The chart');
        final why = wordsAt(tester, "GitHub didn't send it");
        final again = tester.getRect(buttonOnLine('The chart', 'Try again'));
        final door = tester.getRect(
          buttonOnLine('The chart', 'Open on GitHub'),
        );
        expect(why.top, greaterThanOrEqualTo(words.bottom));
        expect(again.top, greaterThanOrEqualTo(why.bottom));
        expect(door.center.dy, moreOrLessEquals(again.center.dy));
        expect(door.left, greaterThan(again.right));
      },
    );

    testWidgets('when you tap Try again and GitHub sends it, '
        'then the picture stands in its place.', (tester) async {
      await openLocalDatabaseOnPhone(tester, backend);
      await way.fails(tester, passes: true);

      await tester.tap(buttonOnLine('The chart', 'Try again'));
      await settle(tester);
      await way.sends(tester, pictureOf(chartSize));

      expect(saidOnLine(tester, 'The chart'), isEmpty);
      expect(
        find.descendant(
          of: picture('The chart'),
          matching: find.byType(ComingPicture),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    "Given PR #212 on the phone, tvaldez's comment on its lines longer than the screen with a picture of no known size on its way at its start, read far under it in its sheet, "
    'when the picture comes, '
    'then what you read stays where it was.',
    (tester) async {
      final backend = backendOfPull(
        description: 'Tide tables.',
        comments: [
          '![The tall chart]($chart)\n\n'
              '${[for (var at = 1; at <= 60; at++) 'Reading $at.'].join('\n\n')}',
        ],
        page: PullReview.url,
      );
      final way = backend.onItsWay(chart);
      await openGitHubThreadOnPhone(tester, backend);
      await readAt(tester, 'Reading 20.', under: 100);
      final read = wordsAt(tester, 'Reading 20.').top;

      await way.sends(tester, pictureOf(phoneShotSize));

      expect(wordsAt(tester, 'Reading 20.').top, moreOrLessEquals(read));
    },
  );

  testWidgets("Given #6150 on the phone with its post's picture shown, "
      'when you tap it and go Back, '
      'then it opened whole, and the issue shows again.', (tester) async {
    final backend = backendOfIssue('![The chart]($chart)')
      ..sends(chart, pictureOf(chartSize));
    await openLocalDatabaseOnPhone(tester, backend);
    // It's asked for once the screen stands, and comes after that.
    await settle(tester);

    await tester.tap(picture('The chart'));
    await settle(tester);
    final whole = find.byType(WholeImage).evaluate().length;
    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(whole, 1);
    expect(find.byType(WholeImage), findsNothing);
    expect(picture('The chart'), findsOneWidget);
  });

  testWidgets(
    "Given #6150's post on the phone with a table, a wide picture in a cell of it beside one of words, "
    'when it opens, '
    'then the picture stands in its column, beside the words.',
    (tester) async {
      final backend = backendOfIssue(
        '| Before | It says |\n| --- | --- |\n'
        '| ![The chart]($chart) | No depths |',
      )..sends(chart, pictureOf(chartSize));

      await openLocalDatabaseOnPhone(tester, backend);

      final shown = tester.getRect(picture('The chart'));
      final words = wordsAt(tester, 'No depths');
      expect(shown.right, lessThanOrEqualTo(words.left));
      expect(shown.top, lessThan(words.bottom));
    },
  );
}
