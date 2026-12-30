import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/shown_fade.dart';
import 'time.dart';

// GitHub out of reach, as a project's lists of what it holds say it, its
// PRs' lanes and its issues' tabs, and an issue opened from them (github.md,
// *Reads and refresh*): what they show is the server's copy, and since when
// it stands ([GitHubCopy.outOfReachSince]).

/// The line over what a list, or an issue, shows from the server's copy while
/// GitHub is out of reach: since when it stands, [since], as the time passes.
class GitHubOutOfReach extends HookConsumerWidget {
  const GitHubOutOfReach({super.key, required this.since, this.side = 8});

  final DateTime since;

  /// The room at its sides, a list's rows' own unless given, for it to stand
  /// where the faces under it do.
  final double side;

  /// Why a list couldn't read what it never read, GitHub not reached.
  static const why = 'GitHub is out of reach';

  /// Its words, as read [ago] ago.
  static String labelOf(String ago) => '$why · as read $ago ago';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(
      ref.watch(clockProvider),
      (now) => waitLabelChanges(since, now),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 6, side, 4),
      child: Text(
        labelOf(spanLabel(now.difference(since))),
        style: TextStyle(
          fontSize: FontSizes.xs,
          color: Palette.of(context).ink3,
        ),
      ),
    );
  }
}

/// A list's [face], in its place where it holds nothing, under the line of
/// [GitHubOutOfReach] while GitHub is out of reach [since] then, none for
/// null: [padding] in from the list's edges, as the line stands over its
/// rows. It fades in and out over the face, which stays where it stands.
class UnderGitHubReach extends HookWidget {
  const UnderGitHubReach({
    super.key,
    required this.since,
    required this.padding,
    required this.face,
  });

  final DateTime? since;
  final EdgeInsets padding;
  final Widget face;

  @override
  Widget build(BuildContext context) {
    // As it last said it, while it fades out.
    final last = useRef(since);
    if (since != null) last.value = since;
    return Stack(
      fit: StackFit.expand,
      children: [
        face,
        Positioned(
          left: padding.left,
          top: padding.top,
          right: padding.right,
          child: ShownFade(
            shown: since != null,
            rest: const SizedBox.shrink(),
            child: switch (last.value) {
              final said? => GitHubOutOfReach(since: said),
              null => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }
}
