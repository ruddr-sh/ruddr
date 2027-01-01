import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/github_door.dart' show GitHubDoor;
import 'package:ruddr_flutter/src/shell/github_picture.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart' show WholeImage;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, PreviewToggle;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/widgets/coming_picture.dart';
import 'package:ruddr_flutter/src/widgets/svg_picture.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/fixtures.dart' show MadeUp;
import '../support/github_pictures.dart';
import '../support/github_tags.dart';
import '../support/glances.dart';
import '../support/issue_threads.dart';
import '../support/keys.dart' show tipSays;
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pages.dart' show siteWeb;
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart' show openConversation;
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;
import 'review_github_threads_test.dart' show openGitHubThread;

// The pictures in words on GitHub, each in its place (A813; github.md, *GitHub's
// words*; design page 162): read as it comes into sight, its place held on its way,
// and what can't come saying so. The phone's are test/phone's.

/// Words long enough to read down under a picture, a paragraph each.
String paragraphs(int count) =>
    [for (var at = 1; at <= count; at++) 'Reading $at.'].join('\n\n');

void main() {
  group(
    "Given #6150 open, its post's picture 1440 by 560 on its way, a fold under it,",
    () {
      late FakeBackend backend;
      late OnItsWay way;

      setUp(() {
        backend = backendOfIssue(
          tideChartPost,
          comments: const [tideChartComment],
        )..sends(phoneShot, pictureOf(phoneShotSize));
        way = backend.onItsWay(chart);
      });

      testWidgets(
        'when nothing has come, '
        'then its words stand in a place of its shape, as wide as the words around it.',
        (tester) async {
          await openLocalDatabase(tester, backend);

          final place = tester.getRect(picture('The chart with no depths'));

          expect(
            place.width / place.height,
            moreOrLessEquals(chartSize.aspectRatio, epsilon: .01),
          );
          expect(
            wordsAt(tester, 'The chart with no depths').center.dx,
            moreOrLessEquals(place.center.dx, epsilon: 20),
          );
        },
      );

      testWidgets('when it comes, '
          'then it stands in that place, and the fold under it where it was.', (
        tester,
      ) async {
        await openLocalDatabase(tester, backend);
        final place = tester.getRect(picture('The chart with no depths'));
        final fold = wordsAt(tester, 'What the log says');

        await way.sends(tester, pictureOf(chartSize));

        expect(tester.getRect(picture('The chart with no depths')), place);
        expect(wordsAt(tester, 'What the log says'), fold);
        expect(fold.top, greaterThan(place.bottom));
        expect(
          tester
              .widget<ComingPicture>(
                find.descendant(
                  of: picture('The chart with no depths'),
                  matching: find.byType(ComingPicture),
                ),
              )
              .bytes,
          pictureOf(chartSize),
        );
      });
    },
  );

  group(
    "Given #6150 open, its post's picture on its way, its size nowhere in its words,",
    () {
      late FakeBackend backend;
      late OnItsWay way;

      setUp(() {
        backend = backendOfIssue(
          'The chart:\n![The tall chart]($chart)\nIt comes after the sync.',
        );
        way = backend.onItsWay(chart);
      });

      testWidgets('when nothing has come, '
          'then its words stand on one line, over those after it.', (
        tester,
      ) async {
        await openLocalDatabase(tester, backend);

        final line = tester.getRect(picture('The tall chart'));

        expect(line.top, greaterThan(wordsAt(tester, 'The chart:').bottom));
        expect(
          line.bottom,
          lessThan(wordsAt(tester, 'It comes after the sync.').top),
        );
        expect(
          line.height,
          lessThan(2 * wordsAt(tester, 'It comes after the sync.').height),
        );
        expect(saidOnLine(tester, 'The tall chart'), isEmpty);
      });

      testWidgets('when it comes, 390 by 844, '
          'then it stands as tall as a picture may, its shape kept.', (
        tester,
      ) async {
        await openLocalDatabase(tester, backend);

        await way.sends(tester, pictureOf(phoneShotSize));

        final shown = tester.getRect(picture('The tall chart'));
        expect(
          wordsAt(tester, 'It comes after the sync.').top,
          greaterThan(shown.bottom),
        );
        expect(
          shown.width / shown.height,
          moreOrLessEquals(phoneShotSize.aspectRatio, epsilon: .01),
        );
        expect(
          tester
              .getSize(
                find.descendant(
                  of: picture('The tall chart'),
                  matching: find.byType(ComingPicture),
                ),
              )
              .height,
          PictureWritten.tallest,
        );
      });
    },
  );

  testWidgets(
    "Given #6150's post with a picture of no known size on its way, and its words read far enough under it that it's out of sight, "
    'when the picture comes, '
    'then what you read stays where it was.',
    (tester) async {
      final backend = backendOfIssue(
        '![The tall chart]($chart)\n\n${paragraphs(60)}',
      );
      final way = backend.onItsWay(chart);
      await openLocalDatabase(tester, backend);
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

  testWidgets(
    "Given #6150's post, a quote longer than the view with a picture of no known size on its way at its start, read far under it, "
    'when the picture comes, '
    'then what you read stays where it was.',
    (tester) async {
      final backend = backendOfIssue(
        [
          '![The tall chart]($chart)',
          for (var at = 1; at <= 60; at++) 'Reading $at.',
        ].map((said) => '> $said').join('\n>\n'),
      );
      final way = backend.onItsWay(chart);
      await openLocalDatabase(tester, backend);
      await readAt(tester, 'Reading 20.', under: 100);
      final read = wordsAt(tester, 'Reading 20.').top;

      await way.sends(tester, pictureOf(phoneShotSize));

      expect(wordsAt(tester, 'Reading 20.').top, moreOrLessEquals(read));
    },
  );

  testWidgets(
    "Given #6150's post, a list longer than the view with a picture of no known size on its way in its first item, read far under it, "
    'when the picture comes, '
    'then what you read stays where it was.',
    (tester) async {
      final backend = backendOfIssue(
        [
          '- ![The tall chart]($chart)',
          for (var at = 1; at <= 60; at++) '- Reading $at.',
        ].join('\n'),
      );
      final way = backend.onItsWay(chart);
      await openLocalDatabase(tester, backend);
      await readAt(tester, 'Reading 20.', under: 100);
      final read = wordsAt(tester, 'Reading 20.').top;

      await way.sends(tester, pictureOf(phoneShotSize));

      expect(wordsAt(tester, 'Reading 20.').top, moreOrLessEquals(read));
    },
  );

  testWidgets(
    "Given #6150's post, a table longer than the view with a picture of no known size on its way in its first row, read far under it, "
    'when the picture comes, '
    'then what you read stays where it was.',
    (tester) async {
      final backend = backendOfIssue(
        [
          '| Station | Depth |',
          '|---|---|',
          '| ![The tall chart]($chart) | 4 m |',
          for (var at = 1; at <= 60; at++) '| Reading $at. | 4 m |',
        ].join('\n'),
      );
      final way = backend.onItsWay(chart);
      await openLocalDatabase(tester, backend);
      await readAt(tester, 'Reading 20.', under: 100);
      final read = wordsAt(tester, 'Reading 20.').top;

      await way.sends(tester, pictureOf(phoneShotSize));

      expect(wordsAt(tester, 'Reading 20.').top, moreOrLessEquals(read));
    },
  );

  testWidgets(
    "Given #6150's post, a table in a list longer than the view with a picture of no known size on its way in its first row, read far under it, "
    'when the picture comes, '
    'then what you read stays where it was.',
    (tester) async {
      final backend = backendOfIssue(
        [
          '- Depths:',
          '',
          '  | Station | Depth |',
          '  |---|---|',
          '  | ![The tall chart]($chart) | 4 m |',
          for (var at = 1; at <= 60; at++) '  | Reading $at. | 4 m |',
        ].join('\n'),
      );
      final way = backend.onItsWay(chart);
      await openLocalDatabase(tester, backend);
      await readAt(tester, 'Reading 20.', under: 100);
      final read = wordsAt(tester, 'Reading 20.').top;

      await way.sends(tester, pictureOf(phoneShotSize));

      expect(wordsAt(tester, 'Reading 20.').top, moreOrLessEquals(read));
    },
  );

  group(
    "Given PR #212, tvaldez's comment on its lines longer than the view with a picture of no known size on its way at its start, read far under it,",
    () {
      late FakeBackend backend;
      late OnItsWay way;

      setUp(() {
        backend = backendOfPull(
          description: 'Tide tables.',
          comments: ['![The tall chart]($chart)\n\n${paragraphs(60)}'],
          page: PullReview.url,
        );
        way = backend.onItsWay(chart);
      });

      testWidgets('when the picture comes, '
          'then what you read stays where it was.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        await readAt(tester, 'Reading 20.', under: 200);
        final read = wordsAt(tester, 'Reading 20.').top;

        await way.sends(tester, pictureOf(phoneShotSize));

        expect(wordsAt(tester, 'Reading 20.').top, moreOrLessEquals(read));
      });

      testWidgets('when the picture comes with your pointer on some words, '
          'then those words stay where they were.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);
        await readAt(tester, 'Reading 20.', under: 200);
        await restOn(tester, find.text('Reading 22.', findRichText: true));
        final read = wordsAt(tester, 'Reading 22.').top;

        await way.sends(tester, pictureOf(phoneShotSize));

        expect(wordsAt(tester, 'Reading 22.').top, moreOrLessEquals(read));
      });
    },
  );

  testWidgets(
    "Given #6150's post read with the line of a picture on its way at the view's top, "
    'when the picture comes, 420 tall, '
    'then the words under it stay where they were.',
    (tester) async {
      final backend = backendOfIssue(
        '${paragraphs(10)}\n\n![The tall chart]($chart)\n\nUnder it.\n\n'
        '${paragraphs(60)}',
      );
      final way = backend.onItsWay(chart);
      await openLocalDatabase(tester, backend);
      final view = tester.getRect(inIssue(find.byType(CustomScrollView)).first);
      final line = tester.getRect(picture('The tall chart'));
      await scrollPast(tester, 'The tall chart', line.top - view.top - 4);
      final read = wordsAt(tester, 'Under it.').top;

      await way.sends(tester, pictureOf(phoneShotSize));

      expect(wordsAt(tester, 'Under it.').top, moreOrLessEquals(read));
      expect(tester.getRect(picture('The tall chart')).bottom, lessThan(read));
    },
  );

  group("Given #6150 open, whose post's picture GitHub didn't send,", () {
    late FakeBackend backend;
    late OnItsWay way;
    late OpenedLinks links;

    setUp(() {
      backend = backendOfIssue('![The chart]($chart)\n\nUnder it.');
      way = backend.onItsWay(chart);
      links = OpenedLinks();
    });

    Future<void> opensWithout(WidgetTester tester) async {
      await openLocalDatabase(
        tester,
        backend,
        overrides: [
          links.override,
          pageWebProvider.overrideWithValue(siteWeb()),
        ],
      );
      await way.fails(tester, passes: true);
    }

    testWidgets('when its line is read, '
        'then it says so, with Try again and its door.', (tester) async {
      await opensWithout(tester);

      expect(saidOnLine(tester, 'The chart'), [
        "GitHub didn't send it",
        'Try again',
        'Open on GitHub',
      ]);
    });

    testWidgets('when you press Try again and GitHub sends it, '
        'then the picture stands in its place, and its line says nothing.', (
      tester,
    ) async {
      await opensWithout(tester);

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
      expect(backend.gitHubPicturesAsked, [chart, chart]);
    });

    testWidgets('when you press Open on GitHub, '
        'then the issue opens there, in your browser.', (tester) async {
      await opensWithout(tester);

      await tester.tap(buttonOnLine('The chart', 'Open on GitHub'));
      await settle(tester);

      expect(links.opened, [
        (Uri.parse(issueOf('').url), LaunchMode.externalApplication),
      ]);
    });

    testWidgets(
      'when you click Open on GitHub with Shift, '
      'then the issue there stands at a glance over the pane the picture is in, and the browser opens nothing (A808).',
      (tester) async {
        await opensWithout(tester);

        await shiftClick(tester, buttonOnLine('The chart', 'Open on GitHub'));

        expect(
          (glanced: glanced(tester), browser: links.opened.length),
          (glanced: '${issueOf('').url} over the chat area', browser: 0),
        );
      },
    );

    testWidgets(
      'when the pointer rests on Open on GitHub, '
      'then its tip says so, and after it "Shift+click: at a glance" (A808).',
      (tester) async {
        await opensWithout(tester);

        await restOn(tester, buttonOnLine('The chart', 'Open on GitHub'));

        expect(
          tipSays(
            buttonOnLine('The chart', 'Open on GitHub'),
            GitHubDoor.label,
            keys: GitHubDoor.glancesLabel,
          ),
          findsOneWidget,
        );
      },
    );
  });

  testWidgets("Given #6150's post with a picture that GitHub no longer has, "
      'when it opens, '
      'then its line says why, with its door and nothing to try again.', (
    tester,
  ) async {
    final backend = backendOfIssue('![The chart]($chart)');

    await openLocalDatabase(tester, backend);

    expect(saidOnLine(tester, 'The chart'), [
      'GitHub no longer has this picture.',
      'Open on GitHub',
    ]);
  });

  testWidgets("Given #6150 open with its post's picture shown, "
      'when you press it, '
      'then it opens whole, over the window.', (tester) async {
    final backend = backendOfIssue('![The chart]($chart)')
      ..sends(chart, pictureOf(chartSize));
    await openLocalDatabase(tester, backend);

    await tester.tap(picture('The chart'));
    await settle(tester);

    expect(find.byType(WholeImage), findsOneWidget);
  });

  testWidgets(
    "Given #6150 open with its post's badge shown, an SVG that is a link, "
    'when you press it, '
    'then its link opens, and the badge stays in its place.',
    (tester) async {
      const badge = 'https://github.com/harbor-dev/harbor/actions/badge.svg';
      final links = OpenedLinks();
      final backend =
          backendOfIssue(
              'Its build [![passing]($badge)](https://github.com/harbor-dev/harbor/issues/6158) tonight.',
            )
            ..sends(badge, badgeOf(90))
            ..tellIssue(MadeUp.harbor.id, grpcGlance);
      await openLocalDatabase(tester, backend, overrides: [links.override]);
      final svg = find.descendant(
        of: picture('passing'),
        matching: find.byType(SvgDrawn),
      );
      expect(svg, findsOneWidget);

      await tester.tap(picture('passing'));
      await settle(tester);

      expect(find.byType(WholeImage), findsNothing);
      expect(find.text(grpcGlance.title), findsWidgets);
    },
  );

  testWidgets(
    "Given #6150's post with a picture for the light theme and one for the dark, and the dark theme on, "
    'when it opens, '
    'then the one for the dark alone is asked for, and shows.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      const night = 'https://github.com/user-attachments/assets/night';
      final backend = backendOfIssue(
        '<picture>'
        '<source media="(prefers-color-scheme: dark)" srcset="$night 1x, $night-2x 2x">'
        '<source media="(prefers-color-scheme: light)" srcset="$chart">'
        '<img alt="The chart" src="$phoneShot"></picture>',
      )..sends(night, pictureOf(chartSize));

      await openLocalDatabase(tester, backend);

      expect(backend.gitHubPicturesAsked, [night]);
      expect(saidOnLine(tester, 'The chart'), isEmpty);
    },
  );

  testWidgets(
    "Given #6150's post with a table, a wide picture in a cell of it beside one of words, "
    'when it opens, '
    'then the picture stands in its column, beside the words, inside the card.',
    (tester) async {
      final backend = backendOfIssue(
        '| Before | What it says |\n| --- | --- |\n'
        '| ![The chart]($chart) | No depths for Harbor Point |',
      )..sends(chart, pictureOf(chartSize));

      await openLocalDatabase(tester, backend);

      final shown = tester.getRect(picture('The chart'));
      final words = wordsAt(tester, 'No depths for Harbor Point');
      expect(shown.right, lessThanOrEqualTo(words.left));
      expect(shown.top, lessThan(words.bottom));
      expect(
        words.right,
        lessThan(
          tester.getRect(inIssue(find.byType(CustomScrollView)).first).right,
        ),
      );
      expect(
        shown.width / shown.height,
        moreOrLessEquals(chartSize.aspectRatio, epsilon: .01),
      );
    },
  );

  testWidgets(
    "Given #6150's post with a table, a picture GitHub no longer has in a cell of it beside one of words, "
    'when it opens, '
    'then its line stands in its column, beside the words.',
    (tester) async {
      final backend = backendOfIssue(
        '| Before | What it says |\n| --- | --- |\n'
        '| ![The chart]($chart) | No depths for Harbor Point |',
      );

      await openLocalDatabase(tester, backend);

      final line = tester.getRect(picture('The chart'));
      final words = wordsAt(tester, 'No depths for Harbor Point');
      expect(saidOnLine(tester, 'The chart'), [
        'GitHub no longer has this picture.',
        'Open on GitHub',
      ]);
      expect(line.right, lessThanOrEqualTo(words.left));
      expect(line.top, lessThan(words.bottom));
    },
  );

  testWidgets(
    "Given #6150's post with a picture among a sentence's words, taller than its line, "
    'when it opens, '
    'then it stands in that line, which is as tall as it, over the paragraph after it.',
    (tester) async {
      final backend = backendOfIssue(
        'The gauge <img alt="The dial" width="200" src="$chart"> reads the tide.\n\n'
        'Under it.',
      )..sends(chart, pictureOf(chartSize));

      await openLocalDatabase(tester, backend);

      final dial = tester.getRect(picture('The dial'));
      final sentence = tester.getRect(
        find.textContaining('reads the tide.', findRichText: true),
      );
      expect(sentence.top, lessThanOrEqualTo(dial.top));
      expect(sentence.bottom, greaterThanOrEqualTo(dial.bottom));
      expect(dial.left, greaterThan(sentence.left));
      expect(wordsAt(tester, 'Under it.').top, greaterThan(dial.bottom));
    },
  );

  group('Given #6150 with 200 comments, a picture on its way in each,', () {
    late FakeBackend backend;

    setUp(() {
      backend = backendOfIssue(
        'The first.',
        comments: [
          for (var at = 1; at <= 200; at++)
            'Comment $at.\n\n![Shot $at](https://github.com/user-attachments/assets/$at)',
        ],
      );
      for (var at = 1; at <= 200; at++) {
        backend.onItsWay('https://github.com/user-attachments/assets/$at');
      }
    });

    testWidgets('when it opens, '
        'then only the pictures in sight are asked for.', (tester) async {
      await openLocalDatabase(tester, backend);

      final view = tester.getRect(inIssue(find.byType(CustomScrollView)).first);
      final inSight = [
        for (final each in tester.widgetList<GitHubPicture>(
          find.byType(GitHubPicture),
        ))
          if (tester.getRect(find.byWidget(each)).overlaps(view))
            each.written.address,
      ];
      expect(inSight, isNotEmpty);
      expect(backend.gitHubPicturesAsked, unorderedEquals(inSight));
    });
  });

  testWidgets(
    "Given #6150's post with a picture whose size its words give, and a PC older than the app, which reads no picture of GitHub's, "
    'when it opens, '
    'then the picture is its line, with its page on GitHub.',
    (tester) async {
      final backend = backendOfIssue(
        '<img src="$chart" width="1440" height="560" alt="The chart">',
      );
      backend.gitHubPictures[chart] = () async =>
          throw const ServerLacks('pictures.readGitHub');

      await openLocalDatabase(tester, backend);

      expect(buttonOnLine('The chart', 'Open on GitHub'), findsOneWidget);
      expect(buttonOnLine('The chart', 'Try again'), findsNothing);
    },
  );

  testWidgets('Given a comment for #6150 being written, a picture in it, '
      'when you press Preview, '
      'then the picture stands as its line, and nothing asks for it.', (
    tester,
  ) async {
    final backend = backendOfIssue('The first.');
    await openLocalDatabase(tester, backend);
    await turnBoxTo(tester, BoxSwitch.commentLabel);
    await writeInBox(tester, 'As here: ![The chart]($chart)');

    await tester.tap(inIssue(find.byType(PreviewToggle)));
    await settle(tester);

    expect(picture('The chart'), findsOneWidget);
    expect(saidOnLine(tester, 'The chart'), isEmpty);
    expect(backend.gitHubPicturesAsked, isEmpty);
  });

  group(
    "Given PR #212, its description with a picture and tvaldez's comment on its lines with another,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            backendOfPull(
                description: '![The chart]($chart)',
                comments: const ['![The phone]($phoneShot)'],
                page: PullReview.url,
              )
              ..sends(chart, pictureOf(chartSize))
              ..sends(phoneShot, pictureOf(phoneShotSize));
      });

      testWidgets('when its Conversation opens, '
          "then the description's picture is asked for, and shows.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openConversation(tester);

        expect(backend.gitHubPicturesAsked, [chart]);
        expect(
          find.descendant(
            of: picture('The chart'),
            matching: find.byType(ComingPicture),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when tvaldez's thread is opened on the lines, "
          "then the comment's picture is asked for, and shows.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');

        await openGitHubThread(tester);

        expect(backend.gitHubPicturesAsked, contains(phoneShot));
        expect(
          find.descendant(
            of: picture('The phone'),
            matching: find.byType(ComingPicture),
          ),
          findsOneWidget,
        );
      });
    },
  );
}
