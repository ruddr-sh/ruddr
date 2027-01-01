import 'package:flutter/widgets.dart';

import '../model/pull_standing.dart';
import '../model/review.dart' show ReviewSize;
import '../model/review_checks.dart' show CheckCountsEnd;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'decision_view.dart' show DecisionPill, DecisionStands;
import 'list_groups.dart' show ChangedLines;
import 'project_prs.dart' show checksOf;

// What a review says of itself where it isn't open, the same in its card in the
// chat and in its row in Work (A796; review-card/p1 A; review.md, *A PR's card
// in the chat says how it stands*, *Its row in Work says the same*; design page
// 158): its pull request's checks and its size on one line, and whose move it
// is. Its state is [PullStateSaid].

/// How the line of what a review changes is drawn, on its card and in its row
/// (page 158's `.fac` and `.n2`).
TextStyle reviewFactsStyle(Palette palette) =>
    TextStyle(fontSize: 11.5, height: 15 / 11.5, color: palette.ink3);

/// What a review's card and its row in Work say of what it changes: how its
/// [pull] request's checks stand, "✕ 3 of 48 checks failed", once they're known
/// and it has any; then its [size], "9 files +412 −96", unless it changes no
/// file, as one that a server before S1022 emptied as it closed says.
List<InlineSpan> reviewFactsOf(
  Palette palette, {
  required ReviewPull? pull,
  required ReviewSize? size,
}) => [
  if (pull?.checks case final checks? when checks.checks > 0)
    switch (checksOf(checks)) {
      (:final mark, :final said, words: _, under: _, line: _) => TextSpan(
        children: [
          if (mark != null)
            TextSpan(
              text: '$mark ',
              style: TextStyle(
                color: checks.notSuccessful
                    ? palette.negative
                    : palette.positive,
              ),
            ),
          TextSpan(text: said),
        ],
      ),
    },
  if (size case (:final files, :final added, :final removed) when files > 0)
    ChangedLines.spanOf(
      palette,
      files: files,
      added: added,
      removed: removed,
      figures: const TextStyle(fontFamily: Fonts.mono, fontSize: FontSizes.xs),
    ),
];

/// [parts] on one line, a dot between each two.
TextSpan dotted(List<InlineSpan> parts) => TextSpan(
  children: [
    for (final (index, part) in parts.indexed) ...[
      if (index > 0) const TextSpan(text: ' · '),
      part,
    ],
  ],
);

/// Whose move a review's pull request is, [move], as a decision's pill says
/// whom it waits on: gold while it's yours, green once it's approved.
class PullMovePill extends StatelessWidget {
  const PullMovePill({super.key, required this.pull, required this.move});

  final ReviewPull pull;
  final String move;

  @override
  Widget build(BuildContext context) => DecisionPill(
    words: move,
    look: pull.yourMove
        ? DecisionStands.waits
        : pull.approved
        ? DecisionStands.done
        : DecisionStands.answered,
  );
}
