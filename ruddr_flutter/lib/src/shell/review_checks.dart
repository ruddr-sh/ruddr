import 'dart:async';
import 'dart:math' as math;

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
import '../widgets/glyph.dart';
import '../widgets/kept_heads.dart' show RowHeads;
import '../widgets/none_found.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/rested_row.dart';
import '../widgets/state_fade.dart';
import '../widgets/turning.dart';
import 'ask_agent.dart';
import 'check_log_state.dart' show checkLogsLackProvider;
import 'check_log_view.dart';
import 'list_groups.dart' show FoldChevron, ListButton;
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart';
import 'pages_state.dart' show agentPageProvider;
import 'review_state.dart' show pullNumberOf;
import 'time.dart';

// A PR's checks in its review (A488, A750; github-prs/p5 A; review-list/p1 A;
// design pages 98, 149 and 155), under their own key in its list: what failed
// first, then what was cancelled (S897), then what runs, then what ended well or
// was left out, each kind on a line that opens; and the log of the one you pick, in
// the code's place.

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

/// What you left of a review's checks, for them to stand so again (A750): what you
/// opened and folded of their list, what its Find looks for, and what you left of
/// each log. Their list hears it ([checkRowsOf]).
class ChecksLeft extends ChangeNotifier {
  final _open = <Object, bool>{};
  final _whole = <Object>{};
  var _typed = '';
  final _logs = <String, CheckLogLeft>{};

  /// The check whose sheet is open, and the place it stands at until it closes.
  ({ReviewChecksRow row, ReviewChecksState under, int at})? _asked;

  /// The check whose log is open, and how it stood, as the list last had it.
  (String?, ReviewChecksState?) _shown = (null, null);

  CheckLogLeft logOf(String check) => _logs[check] ??= CheckLogLeft();

  /// [check]'s row, by its id: as [checks] has it, else as it stood while you read
  /// its log, which stays as a new commit's checks take the place of its own.
  ReviewChecksRow? rowOf(String? check, ReviewChecks? checks) =>
      checks?.rows.where((row) => row.id == check).firstOrNull ??
      _logs[check]?.row;

  /// What the list's Find looks for.
  String get typed => _typed;
  void look(String words) {
    if (words == _typed) return;
    _typed = words;
    notifyListeners();
  }

  bool _opens(Object key) => _open[key] ?? false;

  /// Opens what [key] names of the list, or folds it.
  void _turn(Object key) {
    _open[key] = !_opens(key);
    notifyListeners();
  }

  /// Shows the rest of what [key] names of it.
  void _shows(Object key) {
    _whole.add(key);
    notifyListeners();
  }

  /// Whether the sheet that asks about one of them is open, hung from its row in
  /// the list.
  bool get asking => _asked != null;

  void _asks(({ReviewChecksRow row, ReviewChecksState under, int at})? of) {
    _asked = of;
    notifyListeners();
  }

  /// Opens what holds the check of [checks] whose log is open, [shown], as
  /// another's opens: its kind, and how many ended as it did; and its kind alone
  /// as it comes to stand another way.
  void _holds(String? shown, ReviewChecks checks) {
    final row = checks.rows.where((row) => row.id == shown).firstOrNull;
    final (was, stood) = _shown;
    _shown = (shown, row?.state);
    if (row == null || (was == shown && stood == row.state)) return;
    final state = row.state;
    final kinds = checkKindsOf(checks, state);
    final at = kinds.indexWhere(
      (kind) => kind.rows.any((each) => each.id == row.id),
    );
    if (at < 0) return;
    if (_folded.contains(state)) {
      if (was == shown) return;
      _open[state] = true;
      if (at >= _kindsShown) _whole.add(state);
    }
    final kind = kinds[at];
    if (kind.alone) return;
    _open[(state, kind.name)] = true;
    if (kind.rows.indexWhere((each) => each.id == row.id) >= _checksShown) {
      _whole.add((state, kind.name));
    }
  }
}

/// How many of a kind's checks show as it opens, and how many kinds of those
/// that passed, were skipped or say nothing.
const _checksShown = 5;
const _kindsShown = 10;

/// The first of what failed of [checks], as their list has it.
String? firstFailedOf(ReviewChecks checks) =>
    checkKindsOf(checks, ReviewChecksState.failed).firstOrNull?.rows.first.id;

/// The log of a pull request's [check] in the code's place, and on the phone on a
/// screen of its own (A750; design pages 149 and 155), one fading in over the
/// last as you pick another in the list's Checks.
///
/// With none to show, as a door that leads to them opens, or one that's gone
/// since, it tells [onCheck] the first that failed once they're read, for its log
/// to open, or null where none did, or where the server reads no logs.
///
/// A log you read stays as a new commit's checks take the place of the ones it is
/// of, until you pick another.
class ReviewChecksView extends ConsumerStatefulWidget {
  const ReviewChecksView({
    super.key,
    required this.review,
    required this.check,
    required this.onCheck,
    this.onBack,
    required this.files,
    required this.left,
  });

  final Review review;

  /// The check whose log is open, by its row's id; null for the first that
  /// failed.
  final String? check;
  final ValueChanged<String?> onCheck;

  /// Goes back to the list it covers; null where that stands beside it, and on
  /// the phone, whose bar has its own.
  final VoidCallback? onBack;
  final CheckLogFiles files;
  final ChecksLeft left;

  @override
  ConsumerState<ReviewChecksView> createState() => _ReviewChecksViewState();
}

class _ReviewChecksViewState extends ConsumerState<ReviewChecksView> {
  @override
  Widget build(BuildContext context) {
    final checks = widget.review.checks;
    final lacks = ref.watch(checkLogsLackProvider);
    final row = lacks ? null : widget.left.rowOf(widget.check, checks);
    if (row == null && (checks != null || lacks)) {
      final first = lacks ? null : firstFailedOf(checks!);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCheck(first);
      });
    }
    return Semantics(
      container: true,
      label: "The check's log",
      child: ColoredBox(
        color: Palette.of(context).page,
        child: AnimatedSwitcher(
          duration: Motion.of(context).short,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.reverseCurve,
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: row == null
              ? WaitsFor(
                  key: const ValueKey(#none),
                  wait: checks == null && !lacks
                      ? const ViewReading('Reading its checks')
                      : null,
                  builder: (_) => const SizedBox.shrink(),
                )
              : CheckLogView(
                  review: widget.review,
                  row: row,
                  files: widget.files,
                  left: widget.left.logOf(row.id),
                  shows: () => mounted && widget.check == row.id,
                  onBack: widget.onBack,
                ),
        ),
      ),
    );
  }
}

/// Over how many of [checks] their list has a Find of its own; the phone's one
/// Find finds them whatever their number.
bool checksFound(CheckCounts? checks) => (checks?.checks ?? 0) > 20;

/// What the Find in a review's checks says while it's empty.
const findACheck = 'Find a check';

/// The rows of a review's checks in its list, each with its key, and what each
/// stands under, by its key ([RowHeads]).
typedef CheckRows = ({List<Widget> rows, Map<Key, RowHeads> heads});

/// What names a check's row in the list, by its row's id.
Key checkKeyOf(String check) => ValueKey(('check', check));

/// The list of [review]'s checks, a pull request's, under its key (A488, A750;
/// design pages 149 and 155): each that failed, each that was cancelled, each that
/// runs, then how many passed, were skipped or say nothing, each a line that opens
/// on its own downward (motion.md, *Lists*). Those of one kind that stand one way
/// are on one line, with how many of them there are, which opens on them
/// ([checkKindsOf]). A click on one opens its log, [onCheck]; [shown] is the one
/// open, whose kind stands open as it opens.
///
/// One that ends while you look goes to where it stands now, but for the one you
/// ask about: it stays where it is, its sheet over it, until that closes. A new
/// commit's take the place of the one before it, and with none [checks] yet they're
/// said to be read. [flat], each check has a row, as a server that reads no logs
/// has it, with no [onCheck].
CheckRows checkRowsOf(
  Review review, {
  required ReviewChecks? checks,
  required ChecksLeft left,
  required bool flat,
  required bool phone,
  required String? shown,
  required ValueChanged<String>? onCheck,
}) {
  final all = <Widget>[];
  final heads = <Key, RowHeads>{};
  void add(Widget row, {Key? part, Key? kind}) {
    all.add(row);
    heads[row.key!] = [part, kind, null];
  }

  if (checks == null) {
    add(const _ChecksComing(key: ValueKey(#coming)));
    return (rows: all, heads: heads);
  }
  if (!flat) left._holds(shown, checks);
  final asked = left._asked;
  // What stands under a state, the one you ask about where it stood.
  List<ReviewChecksRow> under(ReviewChecksState state) {
    final rows = checks.standing(state);
    if (asked == null) return rows;
    final now = checks.rows.where((row) => row.id == asked.row.id);
    final others = [
      for (final row in rows)
        if (row.id != asked.row.id) row,
    ];
    if (asked.under != state) return others;
    return others
      ..insert(math.min(asked.at, others.length), now.firstOrNull ?? asked.row);
  }

  final words = FindWords.of(left._typed);
  final finds = !words.isEmpty;
  List<ReviewChecksRow> found(ReviewChecksState state) => [
    for (final row in under(state))
      if (!finds || words.heldBy(row.name)) row,
  ];

  void addKinds(
    ReviewChecksState state,
    List<ReviewChecksRow> rows, {
    required Key part,
  }) {
    Widget rowOf(ReviewChecksRow row, {String? sub}) =>
        flat || phone && sub == null
        ? CheckLine(
            key: checkKeyOf(row.id),
            review: review,
            row: row,
            byKind: !flat,
            onTap: onCheck == null ? null : () => onCheck(row.id),
            onAsking: (asking) => left._asks(
              asking ? (row: row, under: state, at: rows.indexOf(row)) : null,
            ),
          )
        : _CheckRow(
            key: checkKeyOf(row.id),
            row: row,
            sub: sub,
            selected: row.id == shown,
            onTap: () => onCheck?.call(row.id),
          );
    if (flat) {
      for (final row in rows) {
        add(rowOf(row), part: part);
      }
      return;
    }
    final folded = _folded.contains(state);
    final kinds = checkKindsOf(checks, state, rows: rows);
    final whole =
        finds ||
        !folded ||
        left._whole.contains(state) ||
        kinds.length <= _kindsShown + 1;
    final shownKinds = whole ? kinds : kinds.sublist(0, _kindsShown);
    final rest = kinds.sublist(shownKinds.length);
    for (final kind in shownKinds) {
      if (kind.alone) {
        final row = kind.rows.first;
        add(rowOf(row, sub: folded && !phone ? row.name : null), part: part);
        continue;
      }
      final of = (state, kind.name);
      final open = finds || left._opens(of);
      final key = ValueKey(('kind', state, kind.name));
      add(
        _KindLine(
          key: key,
          kind: kind,
          state: state,
          counts: !finds,
          open: open,
          onTap: () => left._turn(of),
        ),
        part: part,
        kind: open ? key : null,
      );
      if (!open) continue;
      // The first few of them until you ask for the rest.
      final every =
          finds || left._whole.contains(of) || kind.count <= _checksShown + 1;
      for (final row in every ? kind.rows : kind.rows.take(_checksShown)) {
        add(
          rowOf(row, sub: checkNameOf(row.name).which ?? row.name),
          part: part,
          kind: key,
        );
      }
      if (!every) {
        add(
          _SubLine(
            key: ValueKey(('more', of)),
            words: '${kind.count - _checksShown} more',
            onTap: () => left._shows(of),
          ),
          part: part,
          kind: key,
        );
      }
    }
    if (rest.isNotEmpty) {
      add(
        _SubLine(
          key: ValueKey(('more', state)),
          words: '${rest.length} more kinds',
          count: '${rest.fold(0, (all, kind) => all + kind.count)}',
          onTap: () => left._shows(state),
        ),
        part: part,
      );
    }
  }

  for (final (state, name) in const [
    (ReviewChecksState.failed, 'Failed'),
    (ReviewChecksState.cancelled, 'Cancelled'),
    (ReviewChecksState.running, 'Running'),
  ]) {
    if (found(state) case final rows when rows.isNotEmpty) {
      final part = ValueKey(state);
      add(
        _Heading(name, count: rows.length, key: part),
        part: part,
      );
      addKinds(state, rows, part: part);
    }
  }
  final folds = [
    for (final state in _folded)
      if (found(state) case final rows when rows.isNotEmpty) (state, rows),
  ];
  if (finds && all.isEmpty && folds.isEmpty) {
    add(
      const NoneFound(
        'No results',
        key: ValueKey(#none),
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
    );
  }
  if (folds.isNotEmpty) {
    add(SizedBox(key: const ValueKey(#rest), height: phone ? 8 : 12));
  }
  for (final (state, rows) in folds) {
    final open = finds || left._opens(state);
    final part = ValueKey(state);
    add(
      _FoldedChecks(
        key: part,
        words: '${rows.length} ${state.name}',
        open: open,
        onTap: () => left._turn(state),
      ),
      part: open ? part : null,
    );
    if (open) addKinds(state, rows, part: part);
  }
  return (rows: all, heads: heads);
}

/// What stands in a review's checks' place until they're read, once that has
/// taken a while (loading.md).
class _ChecksComing extends HookWidget {
  const _ChecksComing({super.key});

  @override
  Widget build(BuildContext context) => useOnItsWay(true) == null
      ? const SizedBox(width: double.infinity)
      : const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: OnItsWayLine(what: 'Reading its checks'),
        );
}

/// The name over what failed, what was cancelled, and what runs (design page 98's
/// `.ck-g`), with how many there are at its end (page 149's `.kh`).
class _Heading extends StatelessWidget {
  const _Heading(this.name, {super.key, required this.count});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: FormFactor.of(context) == FormFactor.phone ? 13 : 12,
      color: Palette.of(context).ink3,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        children: [
          Expanded(child: Text(name, style: style)),
          Text('$count', style: style),
        ],
      ),
    );
  }
}

/// A line of the list that opens on what's under it, or folds it: its chevron,
/// then [name], and its [count] at its end.
class _OpensLine extends HookWidget {
  const _OpensLine({
    required this.label,
    required this.name,
    this.count,
    required this.open,
    required this.onTap,
  });

  final String label;
  final Widget name;
  final Widget? count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    return ListButton(
      hovered: hovered,
      label: label,
      expanded: open,
      onTap: onTap,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, child) => Container(
          height: phone ? 50 : CheckLine.height,
          padding: CheckLine.padding,
          decoration: ControlDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: child,
        ),
        child: Row(
          spacing: phone ? 12 : 8,
          children: [
            FoldChevron(open: open, size: phone ? 14 : 13, color: palette.ink3),
            Expanded(child: name),
            ?count,
          ],
        ),
      ),
    );
  }
}

/// How many ended one way, as `11 passed`, on a line as tall as a check's,
/// which a click opens on them (design page 98's `.ck-d`).
class _FoldedChecks extends StatelessWidget {
  const _FoldedChecks({
    super.key,
    required this.words,
    required this.open,
    required this.onTap,
  });

  final String words;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _OpensLine(
    label: words,
    open: open,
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
    super.key,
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
    super.key,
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
          padding: EdgeInsets.only(left: phone ? 34 : 29, right: 8),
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
    super.key,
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
          padding: CheckLine.padding,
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
  static const padding = EdgeInsets.symmetric(horizontal: 8);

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
        padding: padding,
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
