import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/check_jobs.dart';
import '../model/review_checks.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../widgets/checks_ring.dart';
import '../widgets/cross_fade.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show spanWidthOf;
import '../widgets/width_builder.dart';
import 'time.dart';

/// How far a pull request's checks are, over their list (github.md, *The Checks
/// list says how far they are, then each job*; design page 163's `.jh`): the Code
/// door's ring, larger, with how much of them is done in it, then how many are done
/// of how many, or how many failed first, in red; and under that about how long is
/// left ([checksLeftAt]) and how long it's been. Once they've all ended, ✓ or ✕
/// stands in the ring, with how many passed, failed or were skipped, and how long
/// they took.
///
/// Until each of them is read, null [checks], it says what their [counts] do, in the
/// same room.
class ChecksProgress extends HookConsumerWidget {
  const ChecksProgress({super.key, required this.counts, required this.checks});

  final CheckCounts counts;
  final ReviewChecks? checks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final checks = this.checks;
    final jobs = useMemoized(
      () => checks == null ? null : checkJobsOf(checks),
      [checks],
    );
    final span = useMemoized(
      () => checks == null ? null : checksSpanOf(checks),
      [checks],
    );
    final going = counts.runningChecks > 0;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => going ? _changes(jobs, span?.began, now) : null,
    );

    final across = phone ? 50.0 : 42.0;
    final words = _wordsOf();
    final times = _timesOf(jobs, span, now);
    final failed = counts.notSuccessful;
    final small = TextStyle(
      fontSize: phone ? 13.6 : 12,
      height: phone ? 19 / 13.6 : 17 / 12,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: palette.ink3,
    );
    final said = TextStyle(
      fontSize: phone ? 14.4 : 12.5,
      height: phone ? 23 / 14.4 : 20 / 12.5,
      color: palette.ink2,
    );
    InlineSpan counted(List<(int, String)> parts) => TextSpan(
      children: [
        for (final (index, (count, word)) in parts.indexed)
          if (index == 0) ...[
            TextSpan(
              text: '$count',
              style: TextStyle(
                fontSize: phone ? 20 : 17,
                height: 1,
                fontWeight: FontWeight.w600,
                color: failed ? palette.negative : palette.ink,
              ),
            ),
            TextSpan(text: ' $word'),
          ] else
            TextSpan(text: ', $count $word'),
      ],
    );
    return Semantics(
      container: true,
      label: [
        for (final (count, word) in words) '$count $word',
        ...times,
      ].join(', '),
      child: ExcludeSemantics(
        child: Row(
          spacing: phone ? 14 : 12,
          children: [
            ChecksRing(
              checks: counts,
              across: across,
              stroke: across * _line,
              child: CrossFade(
                child: going
                    ? Text(
                        '${_shareDone(counts)}%',
                        key: const ValueKey(#share),
                        style: TextStyle(
                          fontSize: phone ? 12 : 10.5,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: palette.ink2,
                        ),
                      )
                    : Glyph(
                        failed ? Glyphs.close : Glyphs.check,
                        key: ValueKey(failed),
                        size: 18,
                        color: failed ? palette.negative : palette.positive,
                      ),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 1,
                children: [
                  _FirstThatFits([
                    for (var many = words.length; many > 0; many--)
                      counted(words.sublist(0, many)),
                  ], style: said),
                  // Its room kept while there's nothing to say of it.
                  _FirstThatFits([
                    TextSpan(text: times.join(' · ')),
                    if (times.length > 1) TextSpan(text: times.first),
                  ], style: small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// How wide the ring's line is, of its whole width (`.jg`'s 4.5 of 42).
  static const _line = 4.5 / 42;

  /// How much of [counts] is done, of a hundred, never all while one runs.
  static int _shareDone(CheckCounts counts) {
    final done = counts.checks - counts.runningChecks;
    return (done * 100 / counts.checks).round().clamp(0, 99);
  }

  /// How many there are of each thing it says, from the first.
  List<(int, String)> _wordsOf() {
    final all = counts.checks;
    final done = all - counts.runningChecks;
    final failed = (counts.failedChecks, 'failed');
    final cancelled = (counts.cancelledChecks, 'cancelled');
    if (counts.runningChecks > 0) {
      return [
        if (failed.$1 > 0) failed else if (cancelled.$1 > 0) cancelled,
        (done, 'of $all done'),
      ];
    }
    int standing(ReviewChecksState state) => checks!.standing(state).length;
    return [
      for (final part in [
        failed,
        cancelled,
        if (checks == null)
          (done - failed.$1 - cancelled.$1, 'done')
        else ...[
          (standing(ReviewChecksState.passed), 'passed'),
          (standing(ReviewChecksState.skipped), 'skipped'),
          (standing(ReviewChecksState.neutral), 'neutral'),
        ],
      ])
        if (part.$1 > 0) part,
    ];
  }

  /// About how long is left at [now], and how long it's been; or how long they took.
  List<String> _timesOf(
    List<CheckJob>? jobs,
    ({DateTime? began, DateTime? ended})? span,
    DateTime now,
  ) {
    if (jobs == null) return const [];
    return switch (span) {
      (:final began?, ended: null) => [
        if (checksLeftAt(jobs, now) case final left?)
          'About ${roundTookLabel(Duration(minutes: _minutesOf(left)))} left',
        soFarLabel(began, now),
      ],
      (:final began?, :final ended?) => [
        'In ${roundTookLabel(ended.difference(began))}',
      ],
      _ => const [],
    };
  }

  /// [left] in whole minutes, up, one at the least.
  static int _minutesOf(Duration left) {
    const minute = Duration(minutes: 1);
    final whole = left.inMinutes;
    final up = left > minute * whole ? whole + 1 : whole;
    return up < 1 ? 1 : up;
  }

  /// When what it says of its times next changes after [now].
  static DateTime? _changes(
    List<CheckJob>? jobs,
    DateTime? began,
    DateTime now,
  ) {
    if (jobs == null || began == null) return null;
    final soFar = soFarLabelChanges(began, now);
    final left = checksLeftAt(jobs, now);
    if (left == null || left <= const Duration(minutes: 1)) return soFar;
    final down = now.add(left - Duration(minutes: _minutesOf(left) - 1));
    return down.isBefore(soFar) ? down : soFar;
  }
}

/// The first of [spans] that stands whole on its one line, else the last, cut at its
/// end.
class _FirstThatFits extends StatelessWidget {
  const _FirstThatFits(this.spans, {required this.style});

  final List<InlineSpan> spans;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => WidthBuilder(
    builder: (context, width) => Text.rich(
      spans.firstWhere(
        (span) =>
            spanWidthOf(context, TextSpan(children: [span]), style: style) <=
            width,
        orElse: () => spans.last,
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  );
}
