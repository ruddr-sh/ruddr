import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/review.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/tip.dart';
import 'time.dart';

// Blame on the cursor's line (A153; review.md, *Round 4*): who wrote it,
// when, and its commit's subject, a line Ruddr's team landed naming its
// member and its unit; a hover opens the commit's card, whose one button
// opens it in History. You talk to the coordinator, so the card has no chat
// or unit button (n16). The review's code and Files' alike.
//
// A land names its member by its name alone (S199), and a team's names are
// its coordinator's own: two teams of a project can each have an
// app-implementer, and a team's member of a name can be another chat by
// now. So no face is drawn for it, never one of another chat.

/// Who a blamed [commit] names: the member of the unit that landed it,
/// else its git author; none for one not committed yet.
String? blameWhoOf(CodeBlameCommit commit) =>
    commit.landed.firstOrNull?.member ?? commit.author;

/// The units that landed [commit], as its blame says them, `S163`, or
/// `S163, S164` for a land of two; with [rounds], as its card says them,
/// each with its round, `S163, round 4 · S164, round 1`.
String blameUnitsOf(CodeBlameCommit commit, {bool rounds = false}) => rounds
    ? [
        for (final landed in commit.landed)
          '${landed.unit}, round ${landed.round}',
      ].join(' · ')
    : [for (final landed in commit.landed) landed.unit].join(', ');

/// The blame at the end of the cursor's line (round 4's `.tx .bl`), past
/// its code: a unit's member, its unit, when and its commit's subject; a
/// commit no land of the team made, its author, when and its subject; and
/// Not committed yet for what isn't committed. A rest on it opens its
/// commit's card ([CodeBlameCard]), but for what isn't committed, which has
/// none: [onHistory] its one button, where the code's History holds the
/// commit.
class CodeBlameEnd extends HookConsumerWidget {
  const CodeBlameEnd({super.key, required this.commit, this.onHistory});

  final CodeBlameCommit commit;
  final VoidCallback? onHistory;

  /// How far past the code it stands.
  static const gap = 34.0;

  /// Its type, and its name's.
  static const _style = TextStyle(
    fontFamily: Fonts.ui,
    fontSize: 11.5,
    height: 1,
    fontWeight: FontWeight.w400,
  );
  static const _nameWeight = FontWeight.w500;

  /// What it says of [commit] at [now], its name in [nameInk].
  static InlineSpan _wordsOf(
    CodeBlameCommit commit,
    DateTime now, {
    Color? nameInk,
  }) {
    final who = blameWhoOf(commit);
    if (commit.uncommitted || who == null) {
      return const TextSpan(text: 'Not committed yet');
    }
    final at = commit.at;
    return TextSpan(
      children: [
        TextSpan(
          text: who,
          style: TextStyle(fontWeight: _nameWeight, color: nameInk),
        ),
        if (commit.landed.isNotEmpty)
          TextSpan(text: ' · ${blameUnitsOf(commit)}'),
        if (at != null) TextSpan(text: ' · ${blameLabel(at, now)}'),
        if (commit.subject case final subject?) TextSpan(text: ' · $subject'),
      ],
    );
  }

  /// How much room it takes past its line's text, saying [commit] at [now]
  /// at [scaler]: whole, what the code's lines scroll sideways to take in,
  /// as the widest's text does; and its [lead], its first words', who it
  /// names or Not committed yet, which a wrapped line's last row holds or
  /// gives a row of its own.
  static ({double room, double lead}) roomOf(
    CodeBlameCommit commit,
    DateTime now,
    TextScaler scaler,
  ) {
    double widthOf(InlineSpan span) {
      final painter = TextPainter(
        text: TextSpan(style: _style, children: [span]),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final who = blameWhoOf(commit);
    final words = _wordsOf(commit, now);
    return (
      room: gap + widthOf(words),
      lead:
          gap +
          (commit.uncommitted || who == null
              ? widthOf(words)
              : widthOf(
                  TextSpan(
                    text: who,
                    style: const TextStyle(fontWeight: _nameWeight),
                  ),
                )),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inks = Palette.of(context).codeInks;
    final now = useTime(ref.watch(clockProvider), archivedLabelChanges);
    final line = Padding(
      padding: const EdgeInsets.only(left: gap),
      child: Text.rich(
        _wordsOf(commit, now, nameInk: Color.lerp(inks.blame, inks.ink, .3)),
        style: _style.copyWith(color: inks.blame),
        maxLines: 1,
        softWrap: false,
      ),
    );
    final semantics = Semantics(container: true, label: 'Blame', child: line);
    if (commit.uncommitted || blameWhoOf(commit) == null) return semantics;
    return Popover(
      hover: true,
      anchor: (context, _) =>
          MouseRegion(cursor: SystemMouseCursors.basic, child: semantics),
      panel: (context, close) => CodeBlameCard(
        commit: commit,
        now: now,
        onHistory: switch (onHistory) {
          final onHistory? => () {
            close();
            onHistory();
          },
          null => null,
        },
      ),
    );
  }
}

/// A blamed commit's card (round 4's `.bcard`): a unit's member over its
/// unit and round, else its git author; its commit's subject; then its
/// short sha and when it landed, or was committed, and its one button,
/// [onHistory], opening it in History, where History holds it.
class CodeBlameCard extends StatelessWidget {
  const CodeBlameCard({
    super.key,
    required this.commit,
    required this.now,
    this.onHistory,
  });

  final CodeBlameCommit commit;
  final DateTime now;
  final VoidCallback? onHistory;

  /// Its width, as the page draws it.
  static const width = 380.0;

  /// What its button says, in its tip.
  static const historyLabel = 'Open the commit in History';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final landed = commit.landed.firstOrNull;
    final at = commit.at;
    final when = at == null ? null : blameLabel(at, now);
    return PopPanel(
      width: width,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 3,
          children: [
            Text(
              blameWhoOf(commit) ?? '',
              style: TextStyle(
                fontSize: FontSizes.s,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
            if (landed != null)
              Text(
                blameUnitsOf(commit, rounds: true),
                style: TextStyle(fontSize: 12, color: palette.ink3),
              ),
          ],
        ),
        if (commit.subject case final subject?)
          Text(
            subject,
            style: TextStyle(
              fontFamily: Fonts.code,
              fontSize: 12,
              height: 1.4,
              fontWeight: FontWeight.w500,
              color: palette.ink,
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.line)),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              spacing: 8,
              children: [
                Text(
                  shortSha(commit.sha),
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 12,
                    color: palette.ink2,
                  ),
                ),
                if (when != null)
                  Text(
                    landed != null ? 'landed $when' : 'committed $when',
                    style: TextStyle(fontSize: 12, color: palette.ink3),
                  ),
                const Spacer(),
                if (onHistory case final onHistory?)
                  Tip(
                    tip: historyLabel,
                    child: IconButtonGhost(
                      glyph: Glyphs.commit,
                      label: historyLabel,
                      onPressed: onHistory,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
