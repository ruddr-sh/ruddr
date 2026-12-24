import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show Fonts;

import 'pull_requests.dart';

// A pull request's or an issue's title as GitHub reads one (L583, L587),
// its code apart, wherever the app draws it.

/// harbor's open PR [number], [title] its title, closing [closes].
PullRequest pullTitled(
  int number,
  String title, {
  List<PullRequestIssue> closes = const [],
}) => PullRequest(
  number: number,
  title: title,
  author: 'mira-k',
  closes: closes,
  lane: PullRequestLane.collaborators,
  move: 'Review requested',
  onYou: true,
  lines: 329,
  files: 7,
  checks: 481,
  openedAt: HarborPulls.daysAgo(126),
);

/// The text in [place] that holds [words].
Finder titleIn(Finder place, String words) =>
    find.descendant(of: place, matching: find.textContaining(words));

RenderParagraph _paragraphOf(WidgetTester tester, Finder text) =>
    tester.renderObject(
      find.descendant(
        of: text,
        matching: find.byType(RichText),
        matchRoot: true,
      ),
    );

/// The runs [text] draws, in order, each its words and whether they're
/// drawn as code.
List<(String, {bool code})> runsDrawn(WidgetTester tester, Finder text) {
  final runs = <(String, {bool code})>[];
  _paragraphOf(tester, text).text.visitChildren((span) {
    if (span case TextSpan(
      text: final words?,
      :final style,
    ) when words.isNotEmpty) {
      runs.add((words, code: style?.fontFamily == Fonts.code));
    }
    return true;
  });
  return runs;
}

/// Whether [text] ends in … short of its room, and how tall it stands.
({bool cut, double height}) lineOf(WidgetTester tester, Finder text) {
  final paragraph = _paragraphOf(tester, text);
  return (cut: paragraph.didExceedMaxLines, height: paragraph.size.height);
}
