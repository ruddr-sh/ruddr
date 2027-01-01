import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/asks.dart' as asks;
import 'package:ruddr_client/find_words.dart';

import '../model/check_jobs.dart';
import '../model/page.dart' show PageId;
import '../model/project.dart' show ProjectId;
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/cross_fade.dart';
import '../widgets/found_words.dart';
import '../widgets/glyph.dart';
import '../widgets/kept_heads.dart' show RowHeads;
import '../widgets/middle_cut.dart' show EndCut, MiddleCut, lineWidthOf;
import '../widgets/none_found.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/rested_row.dart';
import '../widgets/run_squares.dart';
import '../widgets/state_fade.dart';
import '../widgets/turning.dart';
import '../widgets/width_builder.dart';
import 'ask_agent.dart';
import 'check_log_state.dart' show checkLogsLackProvider;
import 'check_log_view.dart';
import 'github_door.dart' show GitHubDoor;
import 'list_groups.dart' show FoldChevron, ListButton;
import 'message_text.dart' show openOutside;
import 'on_its_way.dart';
import 'pages_state.dart' show agentPageProvider;
import 'review_state.dart' show pullNumberOf;
import 'time.dart';

// A PR's checks in its review (A488, A750, A814; github-prs/p5 A; review-list/p1 A;
// checks-list/p1 A; design pages 98, 149, 155 and 163), under their own key in its
// list: by job, what failed first, then what runs, a square for each of a job's
// runs, and what failed or runs of it listed under them; and the log of the one you
// pick, in the code's place.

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

/// What stands on a line that opens where a server reads no logs, in their order.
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
  var _typed = '';
  final _logs = <String, CheckLogLeft>{};

  /// The check whose sheet is open, which stays in its row until it closes, and
  /// where that stood under its state.
  ({ReviewChecksRow row, ReviewChecksState under, int at})? _asked;

  /// Whether the pointer is on the list.
  var _rested = false;

  /// How the jobs stood as it last listed them.
  List<_JobListed> _listed = const [];

  /// The job you just opened or folded, listed anew though the rest holds.
  String? _anew;

  /// What a click on a run, or on its square, does, as the list was last built: a row
  /// that's kept asks here, not what it was built with.
  ValueChanged<String>? _onCheck;
  void _opensRun(String id) => _onCheck?.call(id);

  /// The rows it was last built of, each with what it says; and those of the build
  /// going on.
  var _rows = <Key, ({Object says, Widget row})>{};
  var _building = <Key, ({Object says, Widget row})>{};

  /// [row], or the one that stood under its key where that [says] the same: Flutter
  /// builds none it's handed again, so that as a few of hundreds of checks end, their
  /// rows alone are built.
  Widget _kept(Widget row, Object says) {
    final was = _rows[row.key!];
    final now = was != null && was.says == says ? was : (says: says, row: row);
    return (_building[row.key!] = now).row;
  }

  /// The list is built: the rows it no longer has go.
  void _built() {
    _rows = _building;
    _building = {};
  }

  /// Whether its checks moved while it held, so that some may stand elsewhere once it
  /// doesn't.
  var _moved = false;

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
    if (key is String) _anew = key;
    notifyListeners();
  }

  /// Whether the sheet that asks about one of them is open, hung from its row in
  /// the list.
  bool get asking => _asked != null;

  void _asks(({ReviewChecksRow row, ReviewChecksState under, int at})? of) {
    _asked = of;
    notifyListeners();
  }

  /// Tells it whether the pointer is on the list, which holds each row in its place
  /// while it is: as it leaves, they go to where they stand by then.
  void rests(bool rested) {
    if (rested == _rested) return;
    _rested = rested;
    if (!rested && _moved && !asking) notifyListeners();
  }

  /// The jobs of [checks] as the list has them now: in the order they stand in, each
  /// with what it lists, or as they last stood while it holds, each run where it was
  /// however it stands now.
  List<_JobListed> _arrange(ReviewChecks checks) {
    final holds = _rested || asking;
    final jobs = checkJobsOf(checks);
    final left = {for (final job in jobs) job.name: job};
    final asked = switch (_asked) {
      (:final row, under: _, at: _)
          when checks.rows.every((each) => each.id != row.id) =>
        row,
      _ => null,
    };
    _listed = [
      if (holds)
        for (final was in _listed)
          if (left.remove(was.job.name) case final job?)
            job.name == _anew ? _JobListed.of(job) : was.as(job, asked: asked)
          else if (asked != null && was.holds(asked.id))
            was.as(CheckJob(was.job.name, [asked]), asked: asked),
      for (final job in jobs)
        if (left.containsKey(job.name)) _JobListed.of(job),
    ];
    _anew = null;
    _moved = holds;
    return _listed;
  }

  /// Forgets how they stood, as another commit's are read, or as the list shows
  /// something else, so that they come back in the places they have by then; but for
  /// the one you ask about.
  void drops() {
    if (!asking) _listed = const [];
  }
}

/// A job as the list has it: its [all] runs as it's listed open, and what it lists
/// under its squares until then, [failed] and [going], by their ids, with whether
/// there were more of each.
@immutable
class _JobListed {
  const _JobListed._(
    this.job, {
    required this.all,
    required this.failed,
    required this.going,
    required this.moreFailed,
    required this.moreGoing,
    required this.tall,
    this.asked,
  });

  factory _JobListed.of(CheckJob job) {
    final (:failed, :going) = job.told;
    int more(bool Function(ReviewChecksRow run) of, int told) =>
        job.runs.where(of).length - told;
    return _JobListed._(
      job,
      all: [for (final run in job.listed) run.id],
      failed: [for (final run in failed) run.id],
      going: [for (final run in going) run.id],
      moreFailed: more((run) => run.notSuccessful, failed.length) > 0,
      moreGoing: more(_goes, going.length) > 0,
      tall: {
        for (final run in job.runs)
          if (run.step != null) run.id,
      },
    );
  }

  final CheckJob job;
  final List<String> all;
  final List<String> failed;
  final List<String> going;
  final bool moreFailed;
  final bool moreGoing;

  /// Those with a line under their name for the step they failed at. While the list
  /// holds, a row keeps the height it had, so that none under it moves: one that fails
  /// says its step as the pointer leaves.
  final Set<String> tall;

  /// The one you ask about, as it stood, where another commit's took its place.
  final ReviewChecksRow? asked;

  static bool _goes(ReviewChecksRow run) =>
      run.state == ReviewChecksState.running && !run.waiting;

  bool holds(String run) => all.contains(run);

  /// The run [id] names; null for one that's gone.
  ReviewChecksRow? runOf(String id) => id == asked?.id ? asked : job.byId[id];

  /// How many more failed than it lists, and how many more go.
  int get failedMore => _more((run) => run.notSuccessful);
  int get goingMore => _more(_goes);
  int _more(bool Function(ReviewChecksRow run) of) => job.runs
      .where(
        (run) => of(run) && !failed.contains(run.id) && !going.contains(run.id),
      )
      .length;

  /// It with [now]'s runs in the places it had for them, one asked again where the
  /// one before it stood, and those that came since last of [all].
  _JobListed as(CheckJob now, {required ReviewChecksRow? asked}) {
    final had = all.toSet();
    final again = <String, List<String>>{};
    for (final run in now.runs) {
      if (!had.contains(run.id)) (again[run.name] ??= []).add(run.id);
    }
    final became = <String, String>{};
    for (final id in all) {
      if (now.byId.containsKey(id) || id == asked?.id) {
        became[id] = id;
      } else if (again[runOf(id)?.name] case [final next, ...]) {
        became[id] = next;
        again[runOf(id)!.name]!.removeAt(0);
      }
    }
    if (asked != null) again.remove(asked.name);
    List<String> still(Iterable<String> ids) => [
      for (final id in ids) ?became[id],
    ];
    final came = [for (final ids in again.values) ...ids];
    return _JobListed._(
      now,
      all: [...still(all), ...came],
      failed: still(failed),
      going: still(going),
      moreFailed: moreFailed,
      moreGoing: moreGoing,
      tall: {
        ...still(tall),
        for (final id in came)
          if (now.byId[id]?.step != null) id,
      },
      asked: asked,
    );
  }
}

/// The first of what failed of [checks], as their list has it.
String? firstFailedOf(ReviewChecks checks) => checkJobsOf(checks)
    .expand((job) => job.told.failed)
    .where((run) => run.state == ReviewChecksState.failed)
    .firstOrNull
    ?.id;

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

/// The list of [review]'s checks, a pull request's, under its key (A488, A814;
/// github.md, *The Checks list says how far they are, then each job*; design pages
/// 155 and 163): its jobs, what failed first, then what runs, then the rest
/// ([checkJobsOf]); under each a square for each of its runs, then those that failed
/// or were cancelled and those that go ([CheckJob.told]), or, once a click on it
/// opens it, every one ([CheckJob.listed]). A job of a few runs lists them, with no
/// squares, and a check alone is one row. A click on a run, or on its square, opens
/// its log, [onCheck]; [shown] is the one open, listed under its job while it is.
///
/// While the pointer is on it, and while you ask about one of them, each row holds
/// its place, however its run stands by then ([ChecksLeft.rests]). A new commit's
/// take the place of the one before it, and with none [checks] yet they're said to be
/// read. [flat], each check has a row under how it stands, as a server that reads no
/// logs has it, with no [onCheck].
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
  void add(Widget row, {Key? under, Object? says}) {
    all.add(says == null ? row : left._kept(row, says));
    heads[row.key!] = [under, null, null];
  }

  if (checks == null) {
    left.drops();
    add(const _ChecksComing(key: ValueKey(#coming)));
    return (rows: all, heads: heads);
  }
  if (flat) {
    _addByState(add, review, checks, left, phone: phone);
    return (rows: all, heads: heads);
  }
  left._onCheck = onCheck;
  final page = review.page;
  final number = pullNumberOf(review.url);
  final words = FindWords.of(left._typed);
  final finds = !words.isEmpty;
  for (final listed in left._arrange(checks)) {
    final job = listed.job;
    void addRuns(Iterable<String> ids, {Key? under}) {
      for (final id in ids) {
        final run = listed.runOf(id);
        if (run == null) continue;
        add(
          _RunRow(
            key: checkKeyOf(id),
            page: page,
            number: number,
            run: run,
            job: job,
            tall: listed.tall.contains(id),
            selected: id == shown,
            onTap: () => left._opensRun(id),
            onAsking: (asking) =>
                left._asks(asking ? (row: run, under: run.state, at: 0) : null),
          ),
          under: under,
          says: (
            run,
            listed.tall.contains(id),
            id == shown,
            page,
            number,
            job.names,
          ),
        );
      }
    }

    final found = !finds
        ? listed.all
        : [
            for (final id in listed.all)
              if (words.heldBy(listed.runOf(id)?.name ?? '')) id,
          ];
    if (found.isEmpty) continue;
    if (job.alone) {
      addRuns(found);
      continue;
    }
    final head = ValueKey(('job', job.name));
    final open = finds || left._opens(job.name);
    void turns() => left._turn(job.name);
    void addMore(String what, int many) => add(
      _MoreLine(
        key: ValueKey(('more', what, job.name)),
        words: '$many more $what',
        onTap: turns,
      ),
      under: head,
    );
    add(
      _JobLine(
        key: head,
        job: job,
        counts: !finds,
        open: open,
        onTap: job.squared && !finds ? turns : null,
      ),
      under: head,
      says: (job, finds, open),
    );
    if (finds || !job.squared) {
      addRuns(found, under: head);
    } else {
      add(
        Padding(
          key: ValueKey(('squares', job.name)),
          padding: phone
              ? const EdgeInsets.fromLTRB(9, 6, 9, 5)
              : const EdgeInsets.fromLTRB(8, 4, 8, 3),
          child: RunSquares(
            job: job.name,
            runs: job.runs,
            said: _runSaid,
            onRun: left._opensRun,
            onWhole: turns,
          ),
        ),
        under: head,
        says: (job, phone),
      );
      if (open) {
        addRuns(listed.all, under: head);
      } else {
        addRuns(listed.failed, under: head);
        if (listed.moreFailed) addMore('failed', listed.failedMore);
        addRuns(listed.going, under: head);
        if (listed.moreGoing) addMore('running', listed.goingMore);
        // The one whose log is open, where it's none of them.
        if (shown != null &&
            listed.holds(shown) &&
            !listed.failed.contains(shown) &&
            !listed.going.contains(shown)) {
          addRuns([shown], under: head);
        }
      }
    }
    add(
      SizedBox(key: ValueKey(('foot', job.name)), height: phone ? 8 : 6),
      under: head,
    );
  }
  if (finds && all.isEmpty) add(const _NoneFound(key: ValueKey(#none)));
  left._built();
  return (rows: all, heads: heads);
}

/// What a square says of its [run], and a screen reader hears of it: its whole name,
/// how it stands, and how long it took or has gone.
String _runSaid(BuildContext context, WidgetRef ref, ReviewChecksRow run) {
  final how = switch (run) {
    ReviewChecksRow(waiting: true) => 'waits its turn',
    ReviewChecksRow(state: ReviewChecksState.running, :final startedAt?) =>
      'running for ${roundTookLabel(ref.watch(clockProvider).now().difference(startedAt))}',
    ReviewChecksRow(:final state, :final took?) => switch (state) {
      ReviewChecksState.failed || ReviewChecksState.cancelled =>
        '${state.name} after ${roundTookLabel(took)}',
      _ => '${state.name} in ${roundTookLabel(took)}',
    },
    _ => run.state.name,
  };
  return '${run.name} · $how';
}

/// A job's line in the list (design page 163's `.jb > button`): its name, then at
/// its end how many of its runs are done of how many, how many failed before that in
/// red, or, once they all ended well, how many there are. A click on one with
/// squares, [onTap], lists every run of it, or folds them, as its chevron says.
class _JobLine extends HookWidget {
  const _JobLine({
    super.key,
    required this.job,
    required this.counts,
    required this.open,
    required this.onTap,
  });

  final CheckJob job;

  /// Whether it says how many: not over those a Find found, which may be fewer.
  final bool counts;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final name = Text(
      job.name,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: phone ? 15.5 : 13,
        height: phone ? 24 / 15.5 : 18 / 13,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
    );
    final line = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Row(
              spacing: 5,
              children: [
                Flexible(
                  child: FoundWords(item: job.name, child: name),
                ),
                if (onTap != null)
                  FoldChevron(
                    open: open,
                    size: phone ? 13 : 11,
                    color: palette.ink3,
                  ),
              ],
            ),
          ),
          if (counts) _JobCount(job),
        ],
      ),
    );
    final label = [
      job.name,
      if (counts) ...[
        '${job.done} of ${job.runs.length} done',
        for (final state in const [
          ReviewChecksState.failed,
          ReviewChecksState.cancelled,
          ReviewChecksState.skipped,
        ])
          if (job.standing(state) case final count when count > 0)
            '$count ${state.name}',
      ],
    ].join(', ');
    return Padding(
      padding: EdgeInsets.only(top: phone ? 6 : 4),
      child: switch (onTap) {
        final onTap? => ListButton(
          hovered: hovered,
          label: label,
          expanded: open,
          onTap: onTap,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, child) => DecoratedBox(
              decoration: ControlDecoration(
                color: palette.hover.withValues(alpha: palette.hover.a * t),
              ),
              child: child,
            ),
            child: line,
          ),
        ),
        null => Semantics(
          container: true,
          label: label,
          child: ExcludeSemantics(child: line),
        ),
      },
    );
  }
}

/// How far a [job] is, at its line's end (design page 163's `.jb em`).
class _JobCount extends StatelessWidget {
  const _JobCount(this.job);

  final CheckJob job;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final all = job.runs.length;
    final failed = job.standing(ReviewChecksState.failed);
    final cancelled = job.standing(ReviewChecksState.cancelled);
    final skipped = job.standing(ReviewChecksState.skipped);
    final going = job.running > 0;
    final wrong = failed > 0
        ? '$failed failed'
        : cancelled > 0
        ? '$cancelled cancelled'
        : null;
    return Text.rich(
      TextSpan(
        children: [
          if (wrong != null) ...[
            TextSpan(
              text: wrong,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: palette.negative,
              ),
            ),
            TextSpan(text: going ? ' · ${job.done} of $all' : ' of $all'),
          ] else if (going) ...[
            TextSpan(
              text: '${job.done}',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: palette.ink2,
              ),
            ),
            TextSpan(text: ' of $all'),
          ] else if (skipped == all)
            TextSpan(text: '$all skipped')
          else if (skipped > 0)
            TextSpan(text: '$skipped skipped of $all')
          else
            TextSpan(text: '$all'),
        ],
      ),
      maxLines: 1,
      style: _countStyle(context),
    );
  }
}

/// The words at a row's end: a job's count, and how long a run took.
TextStyle _countStyle(BuildContext context) => TextStyle(
  fontSize: FormFactor.of(context) == FormFactor.phone ? 13.4 : 11.5,
  fontFeatures: const [FontFeature.tabularFigures()],
  color: Palette.of(context).ink3,
);

/// How many more of a job failed or go than it lists, which a click lists with the
/// rest of it (design page 163's `.jr.mo`).
class _MoreLine extends StatelessWidget {
  const _MoreLine({super.key, required this.words, required this.onTap});

  final String words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _RunFace(
    label: words,
    onTap: onTap,
    mark: null,
    name: Text(
      words,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    ),
    ink: Palette.of(context).ink3,
  );
}

/// A run of a job, or a check alone, in the list (design page 163's `.jr`): its
/// mark, its name, what tells it from its [job]'s others staying where that's too long
/// ([_RunName]), and how long it took or has gone; and the step it failed at under
/// them. A click opens its log, [onTap]. On the phone a long press opens what can be done with it
/// ([_CheckActs.menu]).
class _RunRow extends HookConsumerWidget {
  const _RunRow({
    super.key,
    required this.page,
    required this.number,
    required this.run,
    required this.job,
    required this.tall,
    required this.selected,
    required this.onTap,
    required this.onAsking,
  });

  /// The review's page, and its pull request's number, for what asks an agent.
  final PageId page;
  final int? number;
  final ReviewChecksRow run;

  final CheckJob job;

  /// Whether it has a line under its name, for the step it failed at
  /// ([_JobListed.tall]).
  final bool tall;
  final bool selected;
  final VoidCallback onTap;

  /// Told as its menu on the phone, or its ask's sheet, opens and closes.
  final ValueChanged<bool> onAsking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => CheckLine.timeChanges(run, now),
    );
    final time = switch (run) {
      ReviewChecksRow(state: ReviewChecksState.running, :final startedAt?)
          when !run.waiting =>
        roundTookLabel(now.difference(startedAt)),
      ReviewChecksRow(:final took?) => roundTookLabel(took),
      _ => null,
    };
    final step = run.step;
    // Null for a check alone, which stands by its own.
    final name = job.alone ? null : job.namedApart(run);
    Widget face(VoidCallback? openMenu) => _RunFace(
      label: [
        run.name,
        step != null
            ? 'failed at $step'
            : run.waiting
            ? 'waits its turn'
            : run.state.name,
        ?CheckLine.timeOf(run, now),
      ].join(', '),
      onTap: onTap,
      onLongPress: openMenu,
      alone: name == null,
      selected: selected,
      mark: _RunMark(run),
      name: FoundWords(
        item: run.id,
        child: name == null ? MiddleCut(run.name) : _RunName(name),
      ),
      under: tall ? step ?? '' : null,
      time: time,
      ink: name == null || selected ? palette.ink : palette.ink2,
    );
    if (FormFactor.of(context) != FormFactor.phone) return face(null);
    final acts = _CheckActs(ref, run, page: page, number: number);
    return RightClickMenu.forRow(
      menu: (context, ref, asked) => acts.menu(
        ref,
        asked,
        time: CheckLine.timeOf(run, now),
        hasLog: true,
        onOpen: onAsking,
      ),
      buildRow: face,
    );
  }
}

/// A run's name on one line, what tells it from its job's others kept whole where the
/// rest is cut ([CheckJob.namedApart]), or, too long for that too, cut in its middle.
class _RunName extends StatelessWidget {
  const _RunName(this.name);

  final ({String start, String end}) name;

  @override
  Widget build(BuildContext context) => WidthBuilder(
    builder: (context, width) => lineWidthOf(context, '…${name.end}') <= width
        ? EndCut(name.start, kept: name.end)
        : MiddleCut('${name.start}${name.end}'),
  );
}

/// A row under a job as it's drawn, its [mark] in the lane of the others', then its
/// [name] in [ink], its [time] at its end, and [under] them what's smaller.
class _RunFace extends HookWidget {
  const _RunFace({
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.alone = false,
    this.selected,
    required this.mark,
    required this.name,
    this.under,
    this.time,
    required this.ink,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool alone;
  final bool? selected;
  final Widget? mark;
  final Widget name;
  final String? under;
  final String? time;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final size = phone
        ? 14.6
        : alone
        ? 13.0
        : 12.5;
    return ListButton(
      hovered: hovered,
      label: label,
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      child: StateFade(
        on: hovered.value && !(selected ?? false),
        builder: (context, t, child) => Container(
          constraints: BoxConstraints(
            minHeight: phone
                ? 38
                : alone
                ? 30
                : 26,
          ),
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: alone ? 4 : 3),
          decoration: ControlDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: child,
        ),
        child: Row(
          spacing: phone ? 11 : 8,
          crossAxisAlignment: under == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: phone ? 14 : 13,
              height: under == null ? null : size * _lineHeight,
              child: Center(child: mark),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            fontSize: size,
                            height: _lineHeight,
                            color: ink,
                          ),
                          child: name,
                        ),
                      ),
                      if (time case final time?)
                        Text(time, maxLines: 1, style: _countStyle(context)),
                    ],
                  ),
                  if (under case final under?)
                    Text(
                      under,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: phone ? 13 : 12,
                        height: 4 / 3,
                        color: palette.ink3,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _lineHeight = 1.44;
}

/// The mark of a [run] in the list: as [CheckMark] has it, but a ✓ in green, and one
/// that waits its turn a ring that doesn't turn. Another crosses in over it as it
/// ends.
class _RunMark extends StatelessWidget {
  const _RunMark(this.run);

  final ReviewChecksRow run;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return CrossFade(
      child: KeyedSubtree(
        key: ValueKey((run.state, run.waiting)),
        child: switch (run.state) {
          ReviewChecksState.passed => Glyph(
            Glyphs.check,
            size: phone ? 14 : 12,
            color: palette.positive,
          ),
          ReviewChecksState.running when run.waiting => TurningRing(
            size: phone ? 13 : 12,
            ring: palette.line2,
            lead: palette.line2,
            turning: false,
          ),
          final state => CheckMark(state),
        },
      ),
    );
  }
}

/// What a Find that found none says.
class _NoneFound extends StatelessWidget {
  const _NoneFound({super.key});

  @override
  Widget build(BuildContext context) => const NoneFound(
    'No results',
    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
  );
}

/// Adds to the list each of [checks] on a row of its own, as a server that reads no
/// logs has them: what failed, what was cancelled and what runs, then how many ended
/// each other way, on a line that opens. The one you ask about stays where it stood
/// until its sheet closes.
void _addByState(
  void Function(Widget row, {Key? under}) add,
  Review review,
  ReviewChecks checks,
  ChecksLeft left, {
  required bool phone,
}) {
  final asked = left._asked;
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

  void addRows(ReviewChecksState state, List<ReviewChecksRow> rows, Key part) {
    for (final (at, row) in rows.indexed) {
      add(
        CheckLine(
          key: checkKeyOf(row.id),
          review: review,
          row: row,
          onAsking: (asking) =>
              left._asks(asking ? (row: row, under: state, at: at) : null),
        ),
        under: part,
      );
    }
  }

  for (final (state, name) in const [
    (ReviewChecksState.failed, 'Failed'),
    (ReviewChecksState.cancelled, 'Cancelled'),
    (ReviewChecksState.running, 'Running'),
  ]) {
    if (under(state) case final rows when rows.isNotEmpty) {
      final part = ValueKey(state);
      add(
        _Heading(name, count: rows.length, key: part),
        under: part,
      );
      addRows(state, rows, part);
    }
  }
  final folds = [
    for (final state in _folded)
      if (under(state) case final rows when rows.isNotEmpty) (state, rows),
  ];
  if (folds.isNotEmpty) {
    add(SizedBox(key: const ValueKey(#rest), height: phone ? 8 : 12));
  }
  for (final (state, rows) in folds) {
    final open = left._opens(state);
    final part = ValueKey(state);
    add(
      _FoldedChecks(
        key: part,
        words: '${rows.length} ${state.name}',
        open: open,
        onTap: () => left._turn(state),
      ),
      under: open ? part : null,
    );
    if (open) addRows(state, rows, part);
  }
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
/// then [name].
class _OpensLine extends HookWidget {
  const _OpensLine({
    required this.label,
    required this.name,
    required this.open,
    required this.onTap,
  });

  final String label;
  final Widget name;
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
    final step = switch (row.step) {
      final step? => 'failed at $step',
      null => null,
    };
    final acts = _CheckActs(
      ref,
      row,
      page: review.page,
      number: pullNumberOf(review.url),
    );
    final onGitHub = acts.onGitHub;
    void opens(bool open) {
      if (context.mounted) asking.value = open;
      onAsking?.call(open);
    }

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
      final face = Container(
        constraints: BoxConstraints(minHeight: step == null ? 46 : 58),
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
                  cut(TextSpan(text: row.name, style: nameStyle)),
                  if (step != null) cut(TextSpan(text: step, style: small)),
                ],
              ),
            ),
            if (time != null) Text(time, maxLines: 1, style: small),
          ],
        ),
      );
      return RightClickMenu(
        menu: (context, ref, asked) =>
            acts.menu(ref, asked, time: time, hasLog: false, onOpen: opens),
        child: RestedRow(child: face),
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
                acts.ask(
                      hasLog: false,
                      onOpen: opens,
                      button: (toggle) => IconButtonGhost(
                        glyph: Glyphs.agent,
                        label: AskAgentSheet.title,
                        shown: shown,
                        onPressed: toggle,
                      ),
                    ) ??
                    const _NoButton(),
                if (onGitHub != null)
                  GitHubDoor(shown: shown, onPressed: () => onGitHub(ref))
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

/// What can be done with [run], a check of the PR that [page] reviews, beside reading its log: Ask
/// an agent, whose ask is about it ([checkAskOf]), and GitHub's door.
class _CheckActs {
  _CheckActs(
    WidgetRef ref,
    this.run, {
    required this.page,
    required this.number,
  }) : project = ref.watch(
         agentPageProvider(page).select((page) => page?.project),
       );

  final PageId page;
  final ReviewChecksRow run;

  /// The project its review is of; null until it's known, when none can be asked.
  final ProjectId? project;
  final int? number;

  void Function(WidgetRef ref)? get onGitHub =>
      switch (Uri.tryParse(run.url ?? '')) {
        final url? when url.hasScheme => (ref) => openOutside(ref, url),
        _ => null,
      };

  /// Ask an agent, by [button], or its sheet as [openOn] changes, telling [onOpen] as
  /// that opens and closes; [hasLog], the one asked reads its log.
  Widget? ask({
    Object? openOn,
    required bool hasLog,
    required ValueChanged<bool> onOpen,
    required Widget Function(VoidCallback toggle) button,
  }) => switch (project) {
    final project? => AskAgentButton(
      page: page,
      project: project,
      number: number,
      about: AskAbout(
        id: run.id,
        words: checkAskOf(run, number),
        check: hasLog ? run.id : null,
      ),
      onOpen: onOpen,
      openOn: openOn,
      button: button,
    ),
    null => null,
  };

  /// The two in the sheet a long press opens on the phone, by [asked].
  Widget menu(
    WidgetRef ref,
    int asked, {
    required String? time,
    required bool hasLog,
    required ValueChanged<bool> onOpen,
  }) => AskRowMenu(
    openOn: asked,
    onOpen: onOpen,
    title: run.name,
    under: TextSpan(
      text: [
        switch (run.step) {
          final step? => 'failed at $step',
          null => run.waiting ? 'waits its turn' : run.state.name,
        },
        ?time,
      ].join(' · '),
    ),
    onGitHub: switch (onGitHub) {
      final opens? => () => opens(ref),
      null => null,
    },
    ask: project == null
        ? null
        : (openOn) => ask(
            openOn: openOn,
            hasLog: hasLog,
            onOpen: onOpen,
            button: (_) => const SizedBox.shrink(),
          )!,
  );
}

/// The room of a button a check doesn't have, so that each row's time stands
/// under the one over it.
class _NoButton extends StatelessWidget {
  const _NoButton();

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: IconButtonGhost.sideOf(small: true));
}
