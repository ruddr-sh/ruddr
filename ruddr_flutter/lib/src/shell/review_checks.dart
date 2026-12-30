import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/asks.dart' as asks;
import 'package:ruddr_client/find_words.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../model/check_kinds.dart';
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/found_words.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/in_column.dart';
import '../widgets/none_found.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/rested_row.dart';
import '../widgets/state_fade.dart';
import '../widgets/turning.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'ask_agent.dart';
import 'check_log_state.dart' show checkLogProvider, checkLogsLackProvider;
import 'check_log_view.dart';
import 'find_field.dart' show FindField;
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
  const CheckMark(this.state, {super.key, this.room});

  final ReviewChecksState state;

  /// How wide it stands; as a check's row has it, unless given.
  final double? room;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final room = this.room ?? (phone ? 14.0 : 13.0);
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

/// What you left of a review's checks as the code took their place, for them to
/// stand so again (A750): what you opened and folded of their list, what its Find
/// looks for, how far down it stood, and what you left of each log.
class ChecksLeft {
  final _open = <Object, bool>{};
  final _whole = <Object>{};
  var _typed = '';
  final _spot = ScrollSpot();
  final _logs = <String, CheckLogLeft>{};

  CheckLogLeft logOf(String check) => _logs[check] ??= CheckLogLeft();

  /// [check]'s row, by its id: as [checks] has it, else as it stood while you read
  /// its log, which stays as a new commit's checks take the place of its own.
  ReviewChecksRow? rowOf(String? check, ReviewChecks? checks) =>
      checks?.rows.where((row) => row.id == check).firstOrNull ??
      _logs[check]?.row;
}

/// [review]'s checks, a PR's, in the code's place, and on the phone on a
/// screen of their own: each that failed, each that was cancelled, each that
/// runs, then how many passed, were skipped or say nothing, each a line that opens on its own
/// downward (motion.md, *Lists*); and the log of the [check] you pick, which is
/// read here (A750; design page 149). With room for both, the log stands beside
/// the list, over the pane's whole height, and what failed first opens by itself
/// as the checks do; with less, and on the phone, it opens over the list, which
/// stays as you left it. A server that reads no logs has the list alone, each
/// check with GitHub's door.
///
/// A log you read stays as a new commit's checks take the place of the ones it
/// is of, until you pick another. As the first of a commit's checks fails with
/// none open, its log opens by itself too, once you've done asking of another.
class ReviewChecksView extends ConsumerStatefulWidget {
  const ReviewChecksView({
    super.key,
    required this.review,
    required this.check,
    required this.onCheck,
    required this.onBack,
    required this.files,
    required this.left,
  });

  final Review review;

  /// The check whose log is open, by its row's id; null for none.
  final String? check;
  final ValueChanged<String> onCheck;

  /// Goes back from a log that covers the list.
  final VoidCallback onBack;
  final CheckLogFiles files;

  /// What you left of them, kept as their place is.
  final ChecksLeft left;

  /// How wide the list stands beside a log, and how wide its place is at the
  /// least for the two (check-logs/p1 A).
  static const listWidth = 288.0;
  static const bothFrom = 760.0;

  @override
  ConsumerState<ReviewChecksView> createState() => _ReviewChecksViewState();
}

class _ReviewChecksViewState extends ConsumerState<ReviewChecksView>
    with SingleTickerProviderStateMixin {
  /// How far the log has come beside the list, or over it.
  late final _comes = AnimationController(vsync: this)
    ..addStatusListener(_rests);
  late final _came = Motion.curved(_comes);

  /// The check whose log shows, or goes, as it last stood.
  ReviewChecksRow? _row;

  /// The commit of whose checks one had failed, to open by itself, and the one it
  /// opened.
  String? _looked;
  String? _opened;

  /// Whether a log is open as last built; null before the first.
  bool? _open;

  /// Whether an ask about one of the list's checks is open, whose row its sheet
  /// hangs from.
  var _asks = false;

  @override
  void dispose() {
    _came.dispose();
    _comes.dispose();
    super.dispose();
  }

  void _rests(AnimationStatus status) {
    // The log has gone.
    if (status == AnimationStatus.dismissed && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open == false && _comes.isDismissed) {
          setState(() => _row = null);
        }
      });
    }
  }

  /// Opens the first of what failed, as the list has it, once for a commit's
  /// checks, as they come or as it fails, where there's room for its log beside
  /// the list and none is open.
  void _opensFirst(ReviewChecks checks, {required bool both}) {
    if (_looked == checks.head) return;
    final first = _firstFailed(checks);
    if (first == null || _asks) return;
    _looked = checks.head;
    _opened = null;
    if (!both || widget.check != null && _row != null) return;
    _opened = first;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _opened == first) widget.onCheck(first);
    });
  }

  /// The first of what failed, as the list has it.
  static String? _firstFailed(ReviewChecks checks) =>
      checkKindsOf(checks, ReviewChecksState.failed).firstOrNull?.rows.first.id;

  /// Moves the log in or out, once this frame is drawn; at once as it opens.
  void _turn({required bool open}) {
    if (open == _open) return;
    final first = _open == null;
    _open = open;
    if (first) {
      _comes.value = open ? 1 : 0;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _comes.duration = Motion.of(context).medium;
      _open! ? _comes.forward() : _comes.reverse();
    });
  }

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final checks = widget.review.checks;
    final lacks = ref.watch(checkLogsLackProvider);
    if (lacks && widget.check != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onBack();
      });
    }
    // The phone reads what failed first ahead, as you go to it next.
    final next = phone && !lacks && checks != null
        ? _firstFailed(checks)
        : null;
    if (next != null) {
      ref.watch(checkLogProvider((page: widget.review.page, check: next)));
    }
    return Semantics(
      container: true,
      label: 'Checks',
      child: ColoredBox(
        color: Palette.of(context).page,
        child: LayoutBuilder(
          builder: (context, room) {
            final both = !phone && room.maxWidth >= ReviewChecksView.bothFrom;
            ReviewChecksRow? rowOf(String? id) => widget.left.rowOf(id, checks);
            if (!lacks) _row = rowOf(widget.check) ?? _row;
            if (checks != null && !lacks) _opensFirst(checks, both: both);
            // Your pick, or what opened by itself until its place has it.
            if (widget.check != null && widget.check == _opened) _opened = null;
            final shown = lacks ? null : rowOf(widget.check) ?? rowOf(_opened);
            _turn(open: shown != null);
            _row = shown ?? _row;
            return _framed(
              context,
              shown: shown,
              both: both,
              room: room.maxWidth,
              list: _ChecksList(
                review: widget.review,
                flat: lacks,
                beside: both && shown != null,
                shown: shown?.id,
                onCheck: lacks ? null : widget.onCheck,
                left: widget.left,
                onAsking: (asks) => setState(() => _asks = asks),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _framed(
    BuildContext context, {
    required ReviewChecksRow? shown,
    required bool both,
    required double room,
    required Widget list,
  }) {
    final palette = Palette.of(context);
    final row = _row;
    final log = row == null
        ? null
        : AnimatedSwitcher(
            duration: Motion.of(context).short,
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.reverseCurve,
            layoutBuilder: (current, previous) =>
                Stack(fit: StackFit.expand, children: [...previous, ?current]),
            child: CheckLogView(
              review: widget.review,
              row: row,
              files: widget.files,
              left: widget.left.logOf(row.id),
              shows: () => mounted && _open == true && _row?.id == row.id,
              onBack: both || FormFactor.of(context) == FormFactor.phone
                  ? null
                  : widget.onBack,
            ),
          );
    final covered = shown != null && !both;
    return AnimatedBuilder(
      animation: _came,
      builder: (context, _) {
        final come = _came.value;
        final over = log == null
            ? null
            : Positioned(
                key: const ValueKey(#log),
                left: both ? ReviewChecksView.listWidth : 0,
                top: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  ignoring: shown == null,
                  child: FadeTransition(
                    // Beside the list, its edge uncovers it.
                    opacity: both ? kAlwaysCompleteAnimation : _came,
                    child: log,
                  ),
                ),
              );
        final under = Positioned(
          key: const ValueKey(#list),
          left: 0,
          top: 0,
          bottom: 0,
          width: both
              ? lerpDouble(room, ReviewChecksView.listWidth, come)
              : room,
          child: Offstage(
            offstage: covered && come == 1,
            child: TickerMode(
              enabled: !covered || come < 1,
              child: ExcludeFocus(
                excluding: covered,
                child: ExcludeSemantics(
                  excluding: covered,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: palette.page),
                    position: DecorationPosition.background,
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: both && come > 0
                            ? PixelBorder.of(
                                context,
                                right: BorderSide(color: palette.line),
                              )
                            : null,
                      ),
                      child: list,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: both ? [?over, under] : [under, ?over],
        );
      },
    );
  }
}

/// The list of [review]'s checks (design page 98's `.cks`; page 149's `.ckl`
/// [beside] a log): those of one kind that stand one way on one line, with how
/// many of them there are, which opens on them ([checkKindsOf]); and over more
/// than [_findOver], Find a check. One that ends while you look goes to where it
/// stands now, but for the one you ask about: it stays where it is, its sheet
/// over it, until that closes. A new commit's take the place of the one before
/// it, and one with none yet says so under the still face, until the first
/// comes. [flat], each check has a row, as a server that reads no logs has it.
class _ChecksList extends StatefulWidget {
  const _ChecksList({
    required this.review,
    required this.flat,
    required this.beside,
    required this.shown,
    required this.onCheck,
    required this.left,
    required this.onAsking,
  });

  final Review review;
  final bool flat;
  final bool beside;

  /// The check whose log is open, by its row's id.
  final String? shown;

  /// Opens a check's log; none where there's none to read.
  final ValueChanged<String>? onCheck;
  final ChecksLeft left;

  /// Told as an ask about one of them opens and closes.
  final ValueChanged<bool> onAsking;

  /// How wide its rows stand at the most on the desktop (design page 98's
  /// `.cks`).
  static const _width = 744.0;

  /// Over how many checks it has a Find.
  static const _findOver = 20;

  /// How many of a kind's checks show as it opens, and how many kinds of those
  /// that passed, were skipped or say nothing.
  static const _checksShown = 5;
  static const _kindsShown = 10;

  @override
  State<_ChecksList> createState() => _ChecksListState();
}

class _ChecksListState extends State<_ChecksList> {
  /// What you opened or folded: how many ended one way, by how; and a kind that
  /// stands one way, by both.
  Map<Object, bool> get _open => widget.left._open;

  /// Those whose rest you asked for.
  Set<Object> get _whole => widget.left._whole;

  /// What Find a check looks for.
  String get _typed => widget.left._typed;

  /// The one whose sheet is open, and the place it stands at until it closes.
  ({ReviewChecksRow row, ReviewChecksState under, int at})? _asked;

  @override
  void initState() {
    super.initState();
    _showsOpen(folds: true);
  }

  @override
  void didUpdateWidget(_ChecksList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown != widget.shown) return _showsOpen(folds: true);
    if (_shownIn(oldWidget)?.state != _shownIn(widget)?.state) {
      _showsOpen(folds: false);
    }
  }

  /// What names a check's row in the list.
  static Key _keyOf(String check) => ValueKey(('check', check));

  static ReviewChecksRow? _shownIn(_ChecksList list) =>
      list.review.checks?.rows.where((row) => row.id == list.shown).firstOrNull;

  /// Opens what holds the check whose log is open: its kind, and with [folds]
  /// how many ended as it did.
  void _showsOpen({required bool folds}) {
    final row = _shownIn(widget);
    if (row == null || widget.flat) return;
    final state = row.state;
    final kinds = checkKindsOf(widget.review.checks!, state);
    final at = kinds.indexWhere(
      (kind) => kind.rows.any((each) => each.id == row.id),
    );
    if (at < 0) return;
    if (_folded.contains(state)) {
      if (!folds) return;
      _open[state] = true;
      if (at >= _ChecksList._kindsShown) _whole.add(state);
    }
    final kind = kinds[at];
    if (kind.alone) return;
    _open[(state, kind.name)] = true;
    if (kind.rows.indexWhere((each) => each.id == row.id) >=
        _ChecksList._checksShown) {
      _whole.add((state, kind.name));
    }
  }

  /// What stands under [state], the one you ask about where it stood.
  List<ReviewChecksRow> _under(ReviewChecksState state) {
    final checks = widget.review.checks;
    final rows = checks?.standing(state) ?? const [];
    final held = _asked;
    if (held == null) return rows;
    final now = checks?.rows.where((row) => row.id == held.row.id);
    final others = [
      for (final row in rows)
        if (row.id != held.row.id) row,
    ];
    if (held.under != state) return others;
    return others
      ..insert(math.min(held.at, others.length), now?.firstOrNull ?? held.row);
  }

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final checks = widget.review.checks;
    final beside = widget.beside;
    // Beside a log as wide as its place; the phone's as wide as its screen, or a
    // tablet's column in its middle (A655, L724).
    Widget part(Key key, Widget child) => KeyedSubtree(
      key: key,
      child: phone
          ? InColumn(child: child)
          : Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: beside ? double.infinity : _ChecksList._width,
                ),
                child: child,
              ),
            ),
    );
    final words = FindWords.of(_typed);
    final finds = !words.isEmpty;
    List<ReviewChecksRow> found(ReviewChecksState state) => [
      for (final row in _under(state))
        if (!finds || words.heldBy(row.name)) row,
    ];

    List<Widget> kindsOf(ReviewChecksState state, List<ReviewChecksRow> rows) {
      Widget rowOf(ReviewChecksRow row, {String? sub}) => part(
        _keyOf(row.id),
        sub != null || beside
            ? _CheckRow(
                row: row,
                sub: sub,
                selected: row.id == widget.shown,
                onTap: () => widget.onCheck?.call(row.id),
              )
            : CheckLine(
                review: widget.review,
                row: row,
                byKind: !widget.flat,
                onTap: switch (widget.onCheck) {
                  final opens? => () => opens(row.id),
                  null => null,
                },
                onAsking: (asking) {
                  setState(
                    () => _asked = asking
                        ? (row: row, under: state, at: rows.indexOf(row))
                        : null,
                  );
                  widget.onAsking(asking);
                },
              ),
      );
      if (widget.flat) return [for (final row in rows) rowOf(row)];
      final folded = _folded.contains(state);
      final kinds = checkKindsOf(widget.review.checks!, state, rows: rows);
      final whole =
          finds ||
          !folded ||
          _whole.contains(state) ||
          kinds.length <= _ChecksList._kindsShown + 1;
      final shown = whole ? kinds : kinds.sublist(0, _ChecksList._kindsShown);
      final rest = kinds.sublist(shown.length);
      return [
        for (final kind in shown)
          if (kind.alone)
            rowOf(
              kind.rows.first,
              sub: folded && beside ? kind.rows.first.name : null,
            )
          else ...[
            part(
              ValueKey(('kind', state, kind.name)),
              _KindLine(
                kind: kind,
                state: state,
                counts: !finds,
                open: finds || (_open[(state, kind.name)] ?? false),
                onTap: () => setState(() {
                  final key = (state, kind.name);
                  _open[key] = !(_open[key] ?? false);
                }),
              ),
            ),
            if (finds || (_open[(state, kind.name)] ?? false))
              ..._checksOf(state, kind, finds: finds, part: part, rowOf: rowOf),
          ],
        if (rest.isNotEmpty)
          part(
            ValueKey(('more', state)),
            _SubLine(
              words: '${rest.length} more kinds',
              count: '${rest.fold(0, (all, kind) => all + kind.count)}',
              onTap: () => setState(() => _whole.add(state)),
            ),
          ),
      ];
    }

    final many = !widget.flat && (checks?.checks ?? 0) > _ChecksList._findOver;
    final list = WaitsFor(
      wait: switch (checks) {
        null => const ViewReading('Reading its checks'),
        ReviewChecks(checks: 0) when _asked == null => const ViewNone(
          'No checks yet',
        ),
        _ => null,
      },
      builder: (context) {
        if (checks == null) return const SizedBox.shrink();
        final folds = [
          for (final state in _folded)
            if (found(state) case final rows when rows.isNotEmpty)
              (state, rows),
        ];
        final open = [
          for (final (state, name) in const [
            (ReviewChecksState.failed, 'Failed'),
            (ReviewChecksState.cancelled, 'Cancelled'),
            (ReviewChecksState.running, 'Running'),
          ])
            if (found(state) case final rows when rows.isNotEmpty)
              (state, name, rows),
        ];
        if (finds && open.isEmpty && folds.isEmpty) {
          return const NoneFound('No results');
        }
        return GlideScrollView.slivers(
          scrollbar: true,
          spot: widget.left._spot,
          padding: phone
              ? const EdgeInsets.fromLTRB(16, 4, 16, 24)
              : beside
              ? const EdgeInsets.fromLTRB(8, 0, 8, 28)
              : const EdgeInsets.fromLTRB(16, 6, 16, 28),
          slivers: [
            GlideList(
              selected: switch (widget.shown) {
                final shown? when beside => _keyOf(shown),
                _ => null,
              },
              selection: ControlDecoration(
                color: Palette.of(context).hoverRaised,
              ),
              children: [
                for (final (state, name, rows) in open) ...[
                  part(
                    ValueKey(state),
                    _Heading(name, count: beside ? rows.length : null),
                  ),
                  ...kindsOf(state, rows),
                ],
                if (folds.isNotEmpty)
                  SizedBox(key: const ValueKey(#rest), height: phone ? 8 : 12),
                for (final (state, rows) in folds) ...[
                  part(
                    ValueKey(state),
                    _FoldedChecks(
                      words: '${rows.length} ${state.name}',
                      open: finds || (_open[state] ?? false),
                      beside: beside,
                      onTap: () => setState(
                        () => _open[state] = !(_open[state] ?? false),
                      ),
                    ),
                  ),
                  if (finds || (_open[state] ?? false)) ...kindsOf(state, rows),
                ],
              ],
            ),
          ],
        );
      },
    );
    return FoundScope(
      words: finds ? words : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (many)
            Padding(
              padding: phone
                  ? const EdgeInsets.fromLTRB(16, 10, 16, 2)
                  : beside
                  ? const EdgeInsets.fromLTRB(8, 8, 8, 2)
                  : const EdgeInsets.fromLTRB(26, 10, 16, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FindField(
                  hint: findLabel,
                  text: _typed,
                  maxWidth: phone || beside ? double.infinity : FindField.width,
                  onChanged: (typed) =>
                      setState(() => widget.left._typed = typed),
                ),
              ),
            ),
          Expanded(child: list),
        ],
      ),
    );
  }

  /// What Find in the list says while it's empty.
  static const findLabel = 'Find a check';

  /// The checks of a [kind] that's open, the first few of them until you ask for
  /// the rest.
  List<Widget> _checksOf(
    ReviewChecksState state,
    CheckKind kind, {
    required bool finds,
    required Widget Function(Key key, Widget child) part,
    required Widget Function(ReviewChecksRow row, {String? sub}) rowOf,
  }) {
    const few = _ChecksList._checksShown;
    final key = (state, kind.name);
    final whole = finds || _whole.contains(key) || kind.count <= few + 1;
    return [
      for (final row in whole ? kind.rows : kind.rows.take(few))
        rowOf(row, sub: checkNameOf(row.name).which ?? row.name),
      if (!whole)
        part(
          ValueKey(('more', key)),
          _SubLine(
            words: '${kind.count - few} more',
            onTap: () => setState(() => _whole.add(key)),
          ),
        ),
    ];
  }
}

/// The name over what failed, what was cancelled, and what runs (design page 98's
/// `.ck-g`), and beside a log how many there are, at its end (page 149's `.kh`).
class _Heading extends StatelessWidget {
  const _Heading(this.name, {this.count});

  final String name;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final style = TextStyle(
      fontSize: phone ? 13 : 12,
      color: Palette.of(context).ink3,
    );
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(0, 14, 0, 2)
          : count == null
          ? const EdgeInsets.fromLTRB(10, 14, 10, 4)
          : const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        children: [
          Expanded(child: Text(name, style: style)),
          if (count case final count?) Text('$count', style: style),
        ],
      ),
    );
  }
}

/// A line of the list that opens on what's under it, or folds it: its chevron,
/// then [name], and its [count] at its end. Under a hairline on the phone.
class _OpensLine extends HookWidget {
  const _OpensLine({
    required this.label,
    required this.name,
    this.count,
    required this.open,
    required this.beside,
    required this.onTap,
  });

  final String label;
  final Widget name;
  final Widget? count;
  final bool open;

  /// Whether it stands beside a log.
  final bool beside;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final line = Row(
      spacing: phone
          ? 12
          : beside
          ? 8
          : 10,
      children: [
        FoldChevron(open: open, size: phone ? 14 : 13, color: palette.ink3),
        Expanded(child: name),
        ?count,
      ],
    );
    return ListButton(
      hovered: hovered,
      label: label,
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
                padding: beside
                    ? const EdgeInsets.symmetric(horizontal: 8)
                    : CheckLine.padding,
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

/// How many ended one way, as `11 passed`, on a line as tall as a check's,
/// which a click opens on them (design page 98's `.ck-d`).
class _FoldedChecks extends StatelessWidget {
  const _FoldedChecks({
    required this.words,
    required this.open,
    required this.beside,
    required this.onTap,
  });

  final String words;
  final bool open;
  final bool beside;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _OpensLine(
    label: words,
    open: open,
    beside: beside,
    onTap: onTap,
    name: Text(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: FormFactor.of(context) == FormFactor.phone
            ? FontSizes.l
            : FontSizes.m,
        color: Palette.of(context).ink2,
      ),
    ),
  );
}

/// The checks of one [kind] that stand as [state], on a line that opens on them
/// (design page 149, *Many failed*): how many of its kind failed, or how many
/// there are of what ended well, whose lines stand under how many did.
class _KindLine extends StatelessWidget {
  const _KindLine({
    required this.kind,
    required this.state,
    required this.counts,
    required this.open,
    required this.onTap,
  });

  final CheckKind kind;
  final ReviewChecksState state;

  /// Whether it says how many of it there are: not over those a Find found, which
  /// may be fewer.
  final bool counts;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (_folded.contains(state)) {
      return _SubLine(
        words: kind.name,
        count: counts ? '${kind.count}' : null,
        open: open,
        onTap: onTap,
      );
    }
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final words = '${kind.count} of ${kind.of}';
    return _OpensLine(
      label: [kind.name, if (counts) '$words ${state.name}'].join(', '),
      open: open,
      beside: true,
      onTap: onTap,
      name: FoundWords(
        item: kind.name,
        child: Text(
          kind.name,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: phone ? FontSizes.l : 13,
            fontWeight: FontWeight.w500,
            color: palette.ink,
          ),
        ),
      ),
      count: !counts
          ? const SizedBox.shrink()
          : Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${kind.count}',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: state == ReviewChecksState.running
                          ? palette.ink2
                          : palette.negative,
                    ),
                  ),
                  TextSpan(text: ' of ${kind.of}'),
                ],
              ),
              maxLines: 1,
              style: TextStyle(
                fontSize: phone ? 13 : 11.5,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: palette.ink3,
              ),
            ),
    );
  }
}

/// A small line under one that's open (design page 149's `.kr.sub`): one check of
/// a kind, by what tells it from the others, a kind of what ended well, or what
/// more there is; with its [count] at its end.
class _SubLine extends HookWidget {
  const _SubLine({
    required this.words,
    this.count,
    this.open,
    this.selected,
    this.label,
    this.item,
    required this.onTap,
  });

  final String words;
  final String? count;

  /// Whether what's under it stands open; null for one with nothing under it.
  final bool? open;
  final bool? selected;

  /// What screen readers say of it, where that's more than it shows.
  final String? label;

  /// The item Find lights its words by; null for words of the list's own.
  final String? item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final chosen = selected ?? false;
    final text = Text(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: phone ? 14 : 12.5,
        color: chosen ? palette.ink : palette.ink2,
      ),
    );
    return ListButton(
      hovered: hovered,
      label: label ?? [words, ?count].join(', '),
      selected: selected,
      expanded: open,
      onTap: onTap,
      child: StateFade(
        on: hovered.value && !chosen,
        builder: (context, t, child) => Container(
          height: phone ? 44 : 28,
          padding: phone
              ? const EdgeInsets.only(left: 26)
              : const EdgeInsets.only(left: 29, right: 8),
          decoration: ControlDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: child,
        ),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: item == null ? text : FoundWords(item: item!, child: text),
            ),
            if (count case final count?)
              Text(
                count,
                maxLines: 1,
                style: TextStyle(
                  fontSize: phone ? 13 : 11.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.ink3,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A check of the list beside its log, which a click opens (design page 149's
/// `.ckl .kr`): its mark, its kind and how long it took, over which of the kind it
/// is; or [sub], what tells it from the others of an open kind.
class _CheckRow extends HookConsumerWidget {
  const _CheckRow({
    required this.row,
    required this.sub,
    required this.selected,
    required this.onTap,
  });

  final ReviewChecksRow row;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => CheckLine.timeChanges(row, now),
    );
    final time = CheckLine.timeOf(row, now);
    final says = [row.name, row.state.name, ?time].join(', ');
    if (sub case final sub?) {
      return _SubLine(
        words: sub,
        label: says,
        item: row.id,
        selected: selected,
        onTap: onTap,
      );
    }
    final (:kind, :which) = checkNameOf(row.name);
    Widget cut(String words, TextStyle style) => FoundWords(
      item: row.id,
      child: Text(
        words,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
    return ListButton(
      hovered: hovered,
      label: says,
      selected: selected,
      onTap: onTap,
      child: StateFade(
        on: hovered.value && !selected,
        builder: (context, t, child) => Container(
          height: which == null ? CheckLine.height : 47,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: ControlDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: child,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 8,
              children: [
                CheckMark(row.state),
                Expanded(
                  child: cut(
                    kind,
                    TextStyle(
                      fontSize: 13,
                      height: 19 / 13,
                      fontWeight: FontWeight.w500,
                      color: palette.ink,
                    ),
                  ),
                ),
                if (time != null)
                  Text(
                    time,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
            if (which != null)
              Padding(
                padding: const EdgeInsets.only(left: 21),
                child: cut(
                  which,
                  TextStyle(fontSize: 12, height: 16 / 12, color: palette.ink3),
                ),
              ),
          ],
        ),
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
    this.byKind = false,
    this.onTap,
    this.onAsking,
  });

  final Review review;
  final ReviewChecksRow row;

  /// Whether the phone's names its kind, and under it which of it it is.
  final bool byKind;

  /// Opens its log; none where there's none to read.
  final VoidCallback? onTap;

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

  /// When [timeOf] of [row] next changes after [now]; null for never.
  static DateTime? timeChanges(ReviewChecksRow row, DateTime now) =>
      switch (row) {
        ReviewChecksRow(state: ReviewChecksState.running, :final startedAt?) =>
          soFarLabelChanges(startedAt, now),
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
      (now) => timeChanges(row, now),
    );
    final time = timeOf(row, now);
    final name = checkNameOf(row.name);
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
            about: AskAbout(
              id: row.id,
              words: checkAskOf(row, number),
              check: onTap == null ? null : row.id,
            ),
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
    Widget cut(InlineSpan words) => FoundWords(
      item: row.id,
      child: Text.rich(
        words,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      ),
    );
    if (phone) {
      final which = byKind ? name.which : null;
      final under = which ?? step;
      Widget menu(BuildContext context, WidgetRef ref, int asked) => AskRowMenu(
        openOn: asked,
        onOpen: opens,
        title: row.name,
        under: TextSpan(text: [step ?? row.state.name, ?time].join(' · ')),
        onGitHub: onGitHub == null ? null : () => onGitHub(ref),
        ask: project == null
            ? null
            : (openOn) =>
                  ask(openOn: openOn, button: (_) => const SizedBox.shrink())!,
      );
      final face = Container(
        constraints: BoxConstraints(
          minHeight: under == null
              ? 46
              : which == null
              ? 58
              : 62,
        ),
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
                  cut(
                    TextSpan(
                      text: which == null ? row.name : name.kind,
                      style: nameStyle,
                    ),
                  ),
                  if (under != null) cut(TextSpan(text: under, style: small)),
                ],
              ),
            ),
            if (time != null) Text(time, maxLines: 1, style: small),
          ],
        ),
      );
      return onTap == null
          ? RightClickMenu(
              menu: menu,
              child: RestedRow(child: face),
            )
          : RightClickMenu.forRow(
              menu: menu,
              buildRow: (openMenu) => Control(
                onTap: onTap,
                onLongPress: openMenu,
                says: ControlSays.words,
                restsOnMove: true,
                opaque: true,
                child: face,
              ),
            );
    }
    final shown = hovered.value || asking.value;
    return Control(
      onTap: onTap,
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
