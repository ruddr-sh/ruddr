import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/asks.dart' as asks;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/in_column.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/rested_row.dart';
import '../widgets/state_fade.dart';
import '../widgets/turning.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'ask_agent.dart';
import 'list_groups.dart' show FoldChevron, ListButton;
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart';
import 'pages_state.dart' show agentPageProvider;
import 'review_state.dart' show pullNumberOf;
import 'time.dart';

// A PR's checks in its review (A488; github-prs/p5 A; design page 98's
// `#pr-checks` and page 116's `#ph-checks`): what failed first, each with the
// step it failed at, then what was cancelled (S897), then what runs, then what
// ended well or was left out, each kind on a line that opens.

/// What Ask an agent's box starts from on [check], of PR [number]: why it
/// failed or was cancelled, how it ends while it runs, else what its log says.
String checkAskOf(ReviewChecksRow check, int? number) => switch (check.state) {
  ReviewChecksState.failed => asks.failedCheckAsk(check.name, number),
  ReviewChecksState.cancelled => asks.cancelledCheckAsk(check.name, number),
  ReviewChecksState.running => asks.runningCheckAsk(check.name, number),
  ReviewChecksState.passed ||
  ReviewChecksState.skipped ||
  ReviewChecksState.neutral => asks.endedCheckAsk(check.name, number),
};

/// How many of [checks] failed, were cancelled and run, as the lane counts
/// them, `3 failed, 2 cancelled, 1 running`; once each ended and none did
/// either, how they ended, `14 passed, 1 skipped`. Empty for none.
String checksCountsOf(ReviewChecks checks) {
  String line(List<(int, String)> counts) => [
    for (final (count, words) in counts)
      if (count > 0) '$count $words',
  ].join(', ');
  final open = line([
    (checks.failedChecks, 'failed'),
    (checks.cancelledChecks, 'cancelled'),
    (checks.runningChecks, 'running'),
  ]);
  if (open.isNotEmpty) return open;
  return line([
    for (final state in _folded) (checks.standing(state).length, state.name),
  ]);
}

/// What the head says of [checks] after its name: the commit they're of, its
/// last unless [head], the review's, has moved past them, and their counts
/// ([checksCountsOf]).
String checksHeadOf(ReviewChecks checks, {required String head}) => [
  'on ${shortSha(checks.head)}${checks.head == head ? ', its last commit' : ''}',
  if (checksCountsOf(checks) case final counts when counts.isNotEmpty) counts,
].join(' · ');

/// The same on the phone, under its screen's name (design page 116): `1
/// failed, 1 running · c2c2c2c`.
String checksUnderOf(ReviewChecks checks) => [
  if (checksCountsOf(checks) case final counts when counts.isNotEmpty) counts,
  shortSha(checks.head),
].join(' · ');

/// What stands on a line that opens, in their order.
const _folded = [
  ReviewChecksState.passed,
  ReviewChecksState.skipped,
  ReviewChecksState.neutral,
];

/// The mark of a check that stands as [state], in the lane's own: ✕ in the
/// negative's ink, for one cancelled too, ✓, or – for one that says nothing; and a ring that turns
/// while GitHub runs it (motion.md, *Nothing else moves*), each in the same
/// room.
class CheckMark extends StatelessWidget {
  const CheckMark(this.state, {super.key});

  final ReviewChecksState state;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final room = phone ? 14.0 : 13.0;
    return SizedBox(
      width: room,
      child: Center(
        child: switch (state) {
          ReviewChecksState.running => Semantics(
            label: state.name,
            child: TurningRing(
              size: room - 1,
              ring: palette.line2,
              lead: palette.ink2,
            ),
          ),
          _ => Text(
            switch (state) {
              ReviewChecksState.failed || ReviewChecksState.cancelled => '✕',
              ReviewChecksState.passed => '✓',
              _ => '–',
            },
            semanticsLabel: state.name,
            style: TextStyle(
              fontSize: room - 1,
              fontWeight: FontWeight.w600,
              height: 1.35,
              color: switch (state) {
                ReviewChecksState.failed ||
                ReviewChecksState.cancelled => palette.negative,
                _ => palette.ink3,
              },
            ),
          ),
        },
      ),
    );
  }
}

/// [review]'s checks, a PR's, in the code's place, and on the phone on a
/// screen of their own: each that failed, each that was cancelled, each that
/// runs, then how many passed, were skipped or say nothing, each a line that opens on its own
/// downward (motion.md, *Lists*). One that ends while you look goes to where
/// it stands now, but for the one you ask about: it stays where it is, its
/// sheet over it, until that closes. A new commit's take the place of the one
/// before it, and one with none yet says so under the still face, until the
/// first comes.
class ReviewChecksView extends HookWidget {
  const ReviewChecksView({super.key, required this.review});

  final Review review;

  /// How wide its rows stand at the most on the desktop (design page 98's
  /// `.cks`).
  static const _width = 744.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final open = useState(const <ReviewChecksState>{});
    // The one whose sheet is open, and the place it stands at until it closes.
    final asked =
        useState<({ReviewChecksRow row, ReviewChecksState under, int at})?>(
          null,
        );
    final checks = review.checks;
    // What stands under [state], the one you ask about where it stood.
    List<ReviewChecksRow> under(ReviewChecksState state) {
      final rows = checks?.standing(state) ?? const [];
      final held = asked.value;
      if (held == null) return rows;
      final now = checks?.rows.where((row) => row.id == held.row.id);
      final others = [
        for (final row in rows)
          if (row.id != held.row.id) row,
      ];
      if (held.under != state) return others;
      return others..insert(
        math.min(held.at, others.length),
        now?.firstOrNull ?? held.row,
      );
    }

    // The phone's as wide as its screen, or a tablet's column in its middle
    // (A655, L724).
    Widget part(Key key, Widget child) => KeyedSubtree(
      key: key,
      child: phone
          ? InColumn(child: child)
          : Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _width),
                child: child,
              ),
            ),
    );
    List<Widget> lines(ReviewChecksState state, List<ReviewChecksRow> rows) => [
      for (final (at, row) in rows.indexed)
        part(
          ValueKey(('check', row.id)),
          CheckLine(
            review: review,
            row: row,
            onAsking: (asking) =>
                asked.value = asking ? (row: row, under: state, at: at) : null,
          ),
        ),
    ];
    return Semantics(
      container: true,
      label: 'Checks',
      child: ColoredBox(
        color: palette.page,
        child: WaitsFor(
          wait: switch (checks) {
            null => const ViewReading('Reading its checks'),
            ReviewChecks(checks: 0) when asked.value == null => const ViewNone(
              'No checks yet',
            ),
            _ => null,
          },
          builder: (context) {
            if (checks == null) return const SizedBox.shrink();
            final folds = [
              for (final state in _folded)
                if (under(state) case final rows when rows.isNotEmpty)
                  (state, rows),
            ];
            return GlideScrollView.slivers(
              scrollbar: true,
              padding: phone
                  ? const EdgeInsets.fromLTRB(16, 4, 16, 24)
                  : const EdgeInsets.fromLTRB(16, 6, 16, 28),
              slivers: [
                GlideList(
                  children: [
                    for (final (state, name) in const [
                      (ReviewChecksState.failed, 'Failed'),
                      (ReviewChecksState.cancelled, 'Cancelled'),
                      (ReviewChecksState.running, 'Running'),
                    ])
                      if (under(state) case final rows
                          when rows.isNotEmpty) ...[
                        part(ValueKey(state), _Heading(name)),
                        ...lines(state, rows),
                      ],
                    if (folds.isNotEmpty)
                      SizedBox(
                        key: const ValueKey(#rest),
                        height: phone ? 8 : 12,
                      ),
                    for (final (state, rows) in folds) ...[
                      part(
                        ValueKey(state),
                        _FoldedChecks(
                          words: '${rows.length} ${state.name}',
                          open: open.value.contains(state),
                          onTap: () => open.value = {
                            for (final each in _folded)
                              if (open.value.contains(each) != (each == state))
                                each,
                          },
                        ),
                      ),
                      if (open.value.contains(state)) ...lines(state, rows),
                    ],
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The name over what failed, what was cancelled, and what runs (design page 98's `.ck-g`).
class _Heading extends StatelessWidget {
  const _Heading(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(0, 14, 0, 2)
          : const EdgeInsets.fromLTRB(10, 14, 10, 4),
      child: Text(
        name,
        style: TextStyle(
          fontSize: phone ? 13 : 12,
          color: Palette.of(context).ink3,
        ),
      ),
    );
  }
}

/// How many ended one way, as `11 passed`, on a line as tall as a check's,
/// which a click opens on them (design page 98's `.ck-d`); under a hairline
/// on the phone.
class _FoldedChecks extends HookWidget {
  const _FoldedChecks({
    required this.words,
    required this.open,
    required this.onTap,
  });

  final String words;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final line = Row(
      spacing: phone ? 12 : 10,
      children: [
        FoldChevron(open: open, size: phone ? 14 : 13, color: palette.ink3),
        Expanded(
          child: Text(
            words,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: phone ? FontSizes.l : FontSizes.m,
              color: palette.ink2,
            ),
          ),
        ),
      ],
    );
    return ListButton(
      hovered: hovered,
      label: words,
      expanded: open,
      onTap: onTap,
      child: phone
          ? Container(
              height: 50,
              decoration: BoxDecoration(
                border: PixelBorder.of(
                  context,
                  top: BorderSide(color: palette.line),
                ),
              ),
              child: line,
            )
          : StateFade(
              on: hovered.value,
              builder: (context, t, child) => Container(
                height: CheckLine.height,
                padding: CheckLine.padding,
                decoration: ControlDecoration(
                  color: palette.hover.withValues(alpha: palette.hover.a * t),
                ),
                child: child,
              ),
              child: line,
            ),
    );
  }
}

/// One check of [review]'s PR (design page 98's `.ck`): its mark, its name,
/// the step it failed at, and how long it took, or has run so far, which
/// counts on as it runs. Resting on it shows Ask an agent, whose ask is about
/// it ([checkAskOf]), and GitHub's door, at its end, in the room they keep
/// there, so that nothing in the row moves; they stay while the ask's sheet
/// is open. On the phone its step stands under its name, and a long press
/// opens the two in a sheet ([AskRowMenu]).
class CheckLine extends HookConsumerWidget {
  const CheckLine({
    super.key,
    required this.review,
    required this.row,
    this.onAsking,
  });

  final Review review;
  final ReviewChecksRow row;

  /// Told as its ask's sheet, or its menu on the phone, opens and closes.
  final ValueChanged<bool>? onAsking;

  /// How tall it stands on the desktop, and the room at its sides.
  static const height = 34.0;
  static const padding = EdgeInsets.symmetric(horizontal: 10);

  /// How long it took, or has run at [now]; null for one that was skipped,
  /// waits its turn, or whose start GitHub doesn't keep.
  static String? timeOf(ReviewChecksRow row, DateTime now) => switch (row) {
    ReviewChecksRow(state: ReviewChecksState.skipped) => null,
    ReviewChecksRow(state: ReviewChecksState.running, :final startedAt?) =>
      soFarLabel(startedAt, now),
    ReviewChecksRow(:final startedAt?, :final endedAt?)
        when !endedAt.isBefore(startedAt) =>
      tookLabel(endedAt.difference(startedAt)),
    _ => null,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final asking = useState(false);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => switch (row) {
        ReviewChecksRow(state: ReviewChecksState.running, :final startedAt?) =>
          soFarLabelChanges(startedAt, now),
        _ => null,
      },
    );
    final time = timeOf(row, now);
    final step = switch (row.step) {
      final step? => 'failed at $step',
      null => null,
    };
    final project = ref.watch(
      agentPageProvider(review.page).select((page) => page?.project),
    );
    final number = pullNumberOf(review.url);
    final onGitHub = switch (Uri.tryParse(row.url ?? '')) {
      final url? when url.hasScheme => (WidgetRef ref) => unawaited(
        ref.read(launchLinkProvider)(url, mode: LaunchMode.externalApplication),
      ),
      _ => null,
    };
    void opens(bool open) {
      if (context.mounted) asking.value = open;
      onAsking?.call(open);
    }

    Widget? ask({
      Object? openOn,
      required Widget Function(VoidCallback toggle) button,
    }) => project == null
        ? null
        : AskAgentButton(
            page: review.page,
            project: project,
            number: number,
            about: AskAbout(id: row.id, words: checkAskOf(row, number)),
            onOpen: opens,
            openOn: openOn,
            button: button,
          );
    final nameStyle = TextStyle(
      fontSize: phone ? FontSizes.l : FontSizes.m,
      fontWeight: FontWeight.w500,
      color: palette.ink,
    );
    final small = TextStyle(
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: phone ? 13 : FontSizes.s,
      color: palette.ink3,
    );
    Widget cut(InlineSpan words) => Text.rich(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
    if (phone) {
      return RightClickMenu(
        menu: (context, ref, asked) => AskRowMenu(
          openOn: asked,
          onOpen: opens,
          title: row.name,
          under: TextSpan(text: [step ?? row.state.name, ?time].join(' · ')),
          onGitHub: onGitHub == null ? null : () => onGitHub(ref),
          ask: project == null
              ? null
              : (openOn) => ask(
                  openOn: openOn,
                  button: (_) => const SizedBox.shrink(),
                )!,
        ),
        child: RestedRow(
          child: Container(
            constraints: BoxConstraints(minHeight: step == null ? 46 : 58),
            // Taken anywhere on its row.
            color: palette.page,
            child: Row(
              spacing: 12,
              children: [
                CheckMark(row.state),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      cut(TextSpan(text: row.name, style: nameStyle)),
                      if (step != null) cut(TextSpan(text: step, style: small)),
                    ],
                  ),
                ),
                if (time != null) Text(time, maxLines: 1, style: small),
              ],
            ),
          ),
        ),
      );
    }
    final shown = hovered.value || asking.value;
    return Control(
      says: ControlSays.words,
      restsOnMove: true,
      opaque: true,
      hoversByKeys: true,
      onHover: (over) => hovered.value = over,
      child: StateFade(
        on: shown,
        builder: (context, t, child) => Container(
          height: height,
          padding: padding,
          decoration: ControlDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: child,
        ),
        child: Row(
          spacing: 10,
          children: [
            CheckMark(row.state),
            Expanded(
              child: cut(
                TextSpan(
                  children: [
                    TextSpan(text: row.name, style: nameStyle),
                    if (step != null) TextSpan(text: '  $step', style: small),
                  ],
                ),
              ),
            ),
            if (time != null) Text(time, maxLines: 1, style: small),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                ask(
                      button: (toggle) => IconButtonGhost(
                        glyph: Glyphs.agent,
                        label: AskAgentSheet.title,
                        shown: shown,
                        onPressed: toggle,
                      ),
                    ) ??
                    const _NoButton(),
                if (onGitHub != null)
                  IconButtonGhost(
                    glyph: Glyphs.external,
                    label: 'Open on GitHub',
                    shown: shown,
                    onPressed: () => onGitHub(ref),
                  )
                else
                  const _NoButton(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The room of a button a check doesn't have, so that each row's time stands
/// under the one over it.
class _NoButton extends StatelessWidget {
  const _NoButton();

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: IconButtonGhost.sideOf(small: true));
}
