import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart' show PageId;
import '../model/pull_request.dart' show PullRequest;
import '../model/review.dart';
import '../model/review_arrival.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart' show TextSize;
import '../theme/tokens.dart';
import '../widgets/control.dart';
import '../widgets/cross_fade.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/reported.dart';
import '../widgets/said_aloud.dart' show SaidAloud;
import '../widgets/share_bar.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/turning.dart';
import 'list_groups.dart' show ChangedLines;
import 'menu_toast.dart' show menuToastProvider;
import 'on_its_way.dart'
    show TriesAgain, againAfter, onItsWayAfter, readingOf, whyOf;
import 'out_of_reach.dart' show FootWords, serverReachProvider;
import 'pages_state.dart' show agentPageProvider, pageViewProvider;
import 'project_prs.dart' show pullRequestsKeptProvider, thousandsLabel;
import 'review_list.dart' show ReviewRingCheck, inReviewOf, leftToReviewSpans;
import 'review_state.dart';
import 'time.dart';

// How a review comes (S875; A662; github.md, *It shows each part as it
// comes* and *Its steps stand in its list*; design page 138): its steps, how
// far each is, and where they stand: in its list, where its files will, over
// a pull request's conversation where the list is folded away, and on the
// phone. What differs is the room.

/// A step of a review's coming: its [name], and its [share] of the whole, as
/// long as it usually takes beside the others.
enum ReviewStep {
  talk('Conversation and checks', 10),
  code('Code', 43),
  files('Files', 7),
  packages('Packages', 40);

  const ReviewStep(this.name, this.share);

  final String name;
  final int share;
}

/// Where a step stands.
enum ReviewStepStands { toCome, going, done, failed }

/// One step as it stands: since when it goes, and when it ended; how many of
/// how many it counts, none before it knows; and the first count it told,
/// which its pace is read from.
@immutable
class ReviewStepNow {
  const ReviewStepNow(
    this.step,
    this.stands, {
    this.began,
    this.ended,
    this.count,
    this.of,
    this.first,
  });

  final ReviewStep step;
  final ReviewStepStands stands;
  final DateTime? began;
  final DateTime? ended;
  final int? count;
  final int? of;
  final ({DateTime at, int count})? first;

  /// How long it took, once it ended; null for one that had ended before
  /// anything was told of it.
  Duration? get took => switch ((began, ended)) {
    (final began?, final ended?) => ended.difference(began),
    _ => null,
  };

  /// How much of it is done, from 0 to 1.
  double get done => switch (stands) {
    ReviewStepStands.done => 1,
    ReviewStepStands.toCome => 0,
    _ => switch ((count, of)) {
      (final count?, final of?) when of > 0 => (count / of).clamp(0, 1),
      _ => 0,
    },
  };

  /// About how long it has left at [now], at the pace it went so far, once
  /// that's known: after [_pacedAfter] and a tenth of its count.
  Duration? leftAt(DateTime now) {
    if (stands != ReviewStepStands.going) return null;
    final (began, count, of, first) = (
      this.began,
      this.count,
      this.of,
      this.first,
    );
    if (began == null || count == null || of == null || first == null) {
      return null;
    }
    final counted = count - first.count;
    if (now.difference(began) < _pacedAfter ||
        count * 10 < of ||
        count >= of ||
        counted <= 0) {
      return null;
    }
    return now.difference(first.at) * ((of - count) / counted);
  }

  static const _pacedAfter = Duration(seconds: 2);

  /// As it goes on [gap] after it stood still, its pace read anew.
  ReviewStepNow _after(Duration gap) => stands != ReviewStepStands.going
      ? this
      : ReviewStepNow(
          step,
          stands,
          began: began?.add(gap),
          count: count,
          of: of,
        );

  @override
  bool operator ==(Object other) =>
      other is ReviewStepNow &&
      other.step == step &&
      other.stands == stands &&
      other.began == began &&
      other.ended == ended &&
      other.count == count &&
      other.of == of &&
      other.first == first;

  @override
  int get hashCode => Object.hash(step, stands, began, ended, count, of, first);
}

/// A review's steps as they stand, [from] the click that opened it.
@immutable
class ReviewStepsNow {
  const ReviewStepsNow({
    required this.from,
    required this.steps,
    this.shows = false,
    this.gaveWay = false,
    this.share = _least,
    this.stopped,
    this.error,
    this.failed = const [],
    this.whyFailed = const {},
    this.whyNoFolder,
    this.waitsFor,
    this.said,
    this.still,
  });

  /// A pull request's at the click, its server asked for its review alone, or
  /// out of reach since [still].
  ReviewStepsNow.asked(DateTime from, {DateTime? still})
    : this(
        from: from,
        shows: true,
        still: still,
        steps: [
          for (final step in ReviewStep.values)
            step == ReviewStep.talk || step == ReviewStep.code
                ? ReviewStepNow(step, ReviewStepStands.going, began: from)
                : ReviewStepNow(step, ReviewStepStands.toCome),
        ],
      );

  /// How little of its bar it fills from the first, for it to be seen.
  static const _least = .03;

  final DateTime from;
  final List<ReviewStepNow> steps;

  /// Whether they stand for the review, its files not in: its server tells
  /// them, or, a pull request's, is known to. A chat's work and a unit's that
  /// its server tells none of waits with its one line.
  final bool shows;

  /// Whether they stood until the server told none, and today's one line
  /// takes their place.
  final bool gaveWay;

  /// How much of the whole is done, from 0 to 1. It never goes back.
  final double share;

  /// When it stopped, and why, as a step of it failed.
  final DateTime? stopped;
  final Object? error;

  /// The packages that couldn't be prepared, by their folders' paths, once
  /// the others are.
  final List<String> failed;

  /// Why each of [failed] couldn't be, by its path; empty from a server that
  /// doesn't say, which can't prepare them again either (L725).
  final Map<String, String> whyFailed;

  /// Why the folder they're prepared in couldn't be made, which leaves none of
  /// them (S933); null for one that was.
  final String? whyNoFolder;

  /// Whose code it is, while its packages wait for your word (S961); null for
  /// one that waits for nothing.
  final String? waitsFor;

  /// What a screen reader is told as a step ends: the last that did.
  final String? said;

  /// Since when they stand still, the server out of reach (loading.md, *Out
  /// of reach*): no time counts and nothing turns until it answers, from
  /// where they go on. Null while it's reached.
  final DateTime? still;

  /// Whether a step of it failed, and says so: one that did is as one that
  /// waits while the server is out of reach, as it's read again by itself
  /// once it answers.
  bool get broke => stopped != null && still == null;

  /// The time their clocks read at [now].
  DateTime clockAt(DateTime now) => still ?? now;

  /// When the whole ended: as it stopped, or as its files came; null while it
  /// goes on.
  DateTime? get ended => switch (this[ReviewStep.files]) {
    _ when broke => stopped,
    ReviewStepNow(stands: ReviewStepStands.done, :final ended) => ended,
    _ => null,
  };

  ReviewStepNow? operator [](ReviewStep step) =>
      steps.where((each) => each.step == step).firstOrNull;

  /// Whether they're a pull request's, which GitHub talks of and git fetches:
  /// a review read off this disk alone has its files and its packages.
  bool get ofPull => this[ReviewStep.talk] != null;

  /// The step that says the server is waited for, while they stand [still]:
  /// the last of those under way.
  ReviewStep? get waits => still == null
      ? null
      : steps
            .where(
              (each) =>
                  each.stands == ReviewStepStands.going ||
                  each.stands == ReviewStepStands.failed,
            )
            .lastOrNull
            ?.step;

  /// As they go on [gap] after they stood still: each clock from where it
  /// stood, and the pace read anew.
  ReviewStepsNow _after(Duration gap) => ReviewStepsNow(
    from: stopped == null ? from.add(gap) : from,
    steps: [for (final step in steps) step._after(gap)],
    shows: shows,
    gaveWay: gaveWay,
    share: share,
    stopped: stopped,
    error: error,
    failed: failed,
    whyFailed: whyFailed,
    whyNoFolder: whyNoFolder,
    waitsFor: waitsFor,
    said: said,
  );

  /// Whether it says that its packages wait for your word: its files are in,
  /// whose list's foot does.
  bool get _saysWaits =>
      waitsFor != null &&
      this[ReviewStep.files]?.stands == ReviewStepStands.done;

  /// Whether its list's foot says how its packages go: while they do, while
  /// they wait for your word, and once one couldn't be prepared, or their
  /// folder made.
  bool get packagesStand =>
      waitsFor != null ||
      whyNoFolder != null ||
      failed.isNotEmpty ||
      this[ReviewStep.packages]?.stands == ReviewStepStands.going;

  /// When what they show next changes after [now], what [going] of them shows
  /// alone: as each comes to show, then at each next whole second of a time.
  DateTime? changesAfter(DateTime now, {ReviewStep? going}) {
    if (stopped != null || still != null) return null;
    DateTime? next;
    void at(DateTime when) {
      if (when.isAfter(now) && (next == null || when.isBefore(next!))) {
        next = when;
      }
    }

    void ticks(DateTime since) {
      at(since.add(reviewStepsAfter));
      at(elapsedLabelChanges(since, now));
    }

    if (going == null && ended == null) ticks(from);
    for (final step in steps) {
      if (step.stands != ReviewStepStands.going) continue;
      if (going != null && step.step != going) continue;
      if (step.began case final began?) ticks(began);
    }
    return next;
  }
}

/// How long a step goes before it shows that it does, and the steps before
/// they stand at all: one that ends sooner never flashes.
const reviewStepsAfter = Duration(milliseconds: 200);

/// When each review was asked for, by its page, as the click that opened it
/// waited for the page: its steps count from it, once ([ReviewStepsLog]).
final reviewAskedAtProvider = Provider<Map<PageId, DateTime>>((_) => {});

/// Whether review [page] is in, its notes with it, as its pane draws it; its
/// failure, or on its way.
final reviewInProvider = Provider.autoDispose.family<AsyncValue<void>, PageId>((
  ref,
  page,
) {
  final read = ref.watch(reviewScopedProvider(page).select(readingOf));
  return read.hasValue
      ? ref.watch(pageViewProvider(page).select(readingOf))
      : read;
});

/// What came of review [page] so far, while its pane shows
/// ([Backend.watchReviewArrival]).
final reviewArrivalProvider = StreamProvider.autoDispose
    .family<ReviewArrival, PageId>(
      (ref, page) => ref.watch(backendProvider).watchReviewArrival(page),
      retry: (_, _) => null,
    );

/// The open pull request that review [page] is of, as its project's list last
/// told it, and its repository: nothing is read for it.
final reviewPullKeptProvider = Provider.autoDispose
    .family<({PullRequest pull, String? repository})?, PageId>((ref, page) {
      final row = ref.watch(agentPageProvider(page));
      final number = pullOfTopic(row?.topic);
      if (row == null || number == null) return null;
      final kept = ref.read(pullRequestsKeptProvider)[row.project];
      final pull = kept?.rows
          .where((pull) => pull.number == number)
          .firstOrNull;
      return pull == null ? null : (pull: pull, repository: kept?.repository);
    });

/// Review [page]'s steps, while its pane shows.
final reviewStepsProvider = NotifierProvider.autoDispose
    .family<ReviewStepsLog, ReviewStepsNow, PageId>(ReviewStepsLog.new);

/// Keeps how review [page]'s steps stand, and since when: from what its server
/// tells ([reviewArrivalProvider]), and whether it's in ([reviewInProvider]).
class ReviewStepsLog extends Notifier<ReviewStepsNow> {
  ReviewStepsLog(this.page);

  final PageId page;

  /// Waits for a server that never said whether it tells steps to tell one.
  Timer? _waits;
  var _gaveWay = false;

  /// How far its code came as last told: a connection that drops and opens
  /// again tells it anew, and loses none of it meanwhile.
  ReviewComing? _coming;

  @override
  ReviewStepsNow build() {
    ref
      ..listen(reviewArrivalProvider(page), (_, _) => _moves())
      ..listen(reviewInProvider(page), (_, _) => _moves())
      ..listen(reviewPullKeptProvider(page), (_, _) => _moves())
      ..listen(
        serverReachProvider.select((reach) => reach.lost),
        (was, lost) => _reaches(back: was == true && !lost),
      )
      ..onDispose(() => _waits?.cancel());
    if (ref.read(backendProvider).tellsReviewSteps == null) {
      _waits = Timer(onItsWayAfter, () {
        if (_told) return;
        _gaveWay = true;
        _moves();
      });
    }
    return _now(null);
  }

  ReviewArrival get _arrival =>
      ref.read(reviewArrivalProvider(page)).value ?? const ReviewArrival();

  /// Whether its server told how it comes.
  bool get _told => _coming != null || _arrival.github != null;

  void _moves() => state = _now(state);

  /// The server went out of reach, or came [back], as which a reading that
  /// failed is read again by itself.
  void _reaches({required bool back}) {
    _moves();
    final error = state.error;
    if (!back || !state.shows || error == null) return;
    if (againAfter(error, readAgain) case final again?) {
      scheduleMicrotask(() {
        if (ref.mounted) again();
      });
    }
  }

  /// Reads it again, once its reading failed: its notes, where they alone did.
  void readAgain() => ref.read(reviewScopedProvider(page)).hasValue
      ? ref.invalidate(pageViewProvider(page))
      : ref.invalidate(reviewProvider(page));

  /// Prepares its packages that couldn't be again, those alone (L725), or
  /// makes their folder, where that couldn't be (S933). An ask that doesn't
  /// reach the server leaves their line as it is, to ask again.
  void preparePackagesAgain() => unawaited(
    quietly(
      ref.read(backendProvider).preparePackagesAgain(page),
      'while preparing packages again',
    ),
  );

  /// Prepares its packages, which waited for your word (S961). An ask that
  /// doesn't reach the server leaves their line as it is, to ask again.
  void preparePackages() => _preparePackages(ref.read(backendProvider), page);

  ReviewStepsNow _now(ReviewStepsNow? before) {
    final now = ref.read(clockProvider).now();
    final lost = ref.read(serverReachProvider).lost;
    // Back in reach, each clock goes on from where it stood.
    final was = switch (before?.still) {
      final still? when !lost => before!._after(now.difference(still)),
      _ => before,
    };
    final arrival = _arrival;
    final coming = _coming = arrival.coming ?? _coming;
    final kept = ref.read(reviewPullKeptProvider(page)) != null;
    final read = ref.read(reviewInProvider(page));
    final isIn = read.hasValue;
    final error = isIn || read.isLoading ? null : read.error;
    final of = ref.read(agentPageProvider(page));
    final ofPull =
        kept ||
        arrival.github != null ||
        coming?.step == ReviewComingStep.fetch ||
        pullOfTopic(of?.topic) != null;
    // Read again after it failed: it goes on from what stands.
    final again = was?.stopped != null && error == null && !isIn;
    final from = again
        ? now
        : was?.from ?? ref.read(reviewAskedAtProvider).remove(page) ?? now;
    // What ends while they stand still ends as they stopped.
    final still = lost ? was?.still ?? now : null;
    final at = still ?? now;

    final talked = arrival.github != null && arrival.checks != null;
    final coded =
        isIn || coming != null && coming.step != ReviewComingStep.fetch;
    ReviewStepStands goesOr(bool ended) => ended
        ? ReviewStepStands.done
        : error == null
        ? ReviewStepStands.going
        : ReviewStepStands.failed;
    ReviewStepStands standsOf(ReviewStep step) => switch (step) {
      // What GitHub says of it comes no more once its reading failed.
      ReviewStep.talk when !isIn && !talked && error != null =>
        ReviewStepStands.toCome,
      ReviewStep.talk => goesOr(isIn || talked),
      ReviewStep.code => goesOr(coded),
      ReviewStep.files when !coded => ReviewStepStands.toCome,
      ReviewStep.files => goesOr(isIn),
      ReviewStep.packages => switch (coming?.step) {
        ReviewComingStep.packages when error == null => ReviewStepStands.going,
        ReviewComingStep.ready when coming?.waitsFor == null =>
          ReviewStepStands.done,
        _ => ReviewStepStands.toCome,
      },
    };
    final steps = [
      for (final step in ReviewStep.values)
        if (ofPull || step == ReviewStep.files || step == ReviewStep.packages)
          _stepAt(
            step,
            standsOf(step),
            before: was?[step],
            coming: coming,
            from: from,
            now: at,
          ),
    ];
    if (_told) _gaveWay = false;
    final tells = ref.read(backendProvider).tellsReviewSteps ?? true;
    final whole = steps.fold(0, (sum, each) => sum + each.step.share);
    final done = steps.fold(
      0.0,
      (sum, each) => sum + each.step.share * each.done,
    );
    final (failed, whyFailed, whyNoFolder) = switch (coming) {
      ReviewComing(
        step: ReviewComingStep.ready,
        :final failed,
        :final whyFailed,
        :final whyNoFolder,
      ) =>
        (failed, whyFailed, whyNoFolder),
      _ => (const <String>[], const <String, String>{}, null),
    };
    return ReviewStepsNow(
      from: from,
      steps: steps,
      shows: !isIn && !_gaveWay && (_told || kept && tells && error == null),
      gaveWay: _gaveWay,
      share: math.max(was?.share ?? ReviewStepsNow._least, done / whole),
      stopped: error == null ? null : was?.stopped ?? at,
      error: error,
      failed: failed,
      whyFailed: whyFailed,
      whyNoFolder: whyNoFolder,
      waitsFor: coming?.waitsFor,
      said:
          _said(
            was,
            steps,
            error: lost ? null : error,
            waits:
                isIn && coming?.waitsFor != null && !(was?._saysWaits ?? false),
            packages: whyNoFolder != null
                ? noFolderLabel
                : failed.isNotEmpty
                ? navigationPartialLabel
                : null,
          ) ??
          was?.said,
      still: still,
    );
  }

  /// [step], which [stands] so at [now], as it stood [before], of steps that
  /// count [from] a click.
  static ReviewStepNow _stepAt(
    ReviewStep step,
    ReviewStepStands stands, {
    required ReviewStepNow? before,
    required ReviewComing? coming,
    required DateTime from,
    required DateTime now,
  }) {
    if (stands == ReviewStepStands.toCome) return ReviewStepNow(step, stands);
    final (count, of) = switch (step) {
      ReviewStep.code => (coming?.received, coming?.objects),
      ReviewStep.packages => (coming?.prepared, coming?.packages),
      _ => (null, null),
    };
    final counts = count != null && of != null && of > 0;
    final stood = before?.stands == stands;
    if (stands != ReviewStepStands.going) {
      return ReviewStepNow(
        step,
        stands,
        began: before?.began,
        ended: stood ? before?.ended : now,
        count: counts ? count : before?.count,
        of: counts ? of : before?.of,
      );
    }
    return ReviewStepNow(
      step,
      stands,
      // One that goes as they first stand goes since the click.
      began: stood
          ? before?.began
          : before == null
          ? from
          : now,
      count: counts ? count : null,
      of: counts ? of : null,
      first: !counts
          ? null
          : switch (before?.first) {
              // One counted anew, as after a push, has a pace of its own.
              final first?
                  when stood && before?.of == of && count >= first.count =>
                first,
              _ => (at: now, count: count),
            },
    );
  }

  /// What a screen reader is told of the steps that ended since [was], each
  /// once: none for one too short to have shown. [packages] is what couldn't
  /// be of its packages, told as they end; and where they wait for your word
  /// from now on, [waits], it's told so.
  static String? _said(
    ReviewStepsNow? was,
    List<ReviewStepNow> steps, {
    required Object? error,
    required bool waits,
    required String? packages,
  }) {
    bool ended(ReviewStepNow each, ReviewStepStands stands) =>
        each.stands == stands &&
        was?[each.step]?.stands == ReviewStepStands.going &&
        (each.took ?? Duration.zero) >= reviewStepsAfter;
    final done = [
      for (final each in steps)
        if (ended(each, ReviewStepStands.done)) each.step,
    ];
    final broke = steps
        .where((each) => ended(each, ReviewStepStands.failed))
        .firstOrNull;
    final words = [
      if (done.isNotEmpty)
        '${done.map((step) => step.name).join(' and ')} done',
      if (done.contains(ReviewStep.packages)) ?packages,
      if (waits) notPreparedLabel,
      if (broke != null && error != null) stepFailedLabel(broke.step, error),
    ];
    return words.isEmpty ? null : words.join('. ');
  }
}

/// Whether review [page]'s packages wait for your word (S961): its names have no
/// card, no definition and no places until you turn code navigation on.
final reviewWaitsProvider = Provider.autoDispose.family<bool, PageId>(
  (ref, page) => ref.watch(
    reviewArrivalProvider(
      page,
    ).select((arrival) => arrival.value?.coming?.waitsFor != null),
  ),
);

/// Whether review [page]'s packages are prepared, as far as they could be. The
/// server has its files' code only since, of one whose packages waited for your
/// word (S961), and nothing else tells: what shows a file shows it again as
/// this turns ([Backend.showReviewFile]).
final reviewPreparedProvider = Provider.autoDispose.family<bool, PageId>(
  (ref, page) => ref.watch(
    reviewArrivalProvider(page).select((arrival) {
      final coming = arrival.value?.coming;
      return coming?.step == ReviewComingStep.ready && coming?.waitsFor == null;
    }),
  ),
);

/// What came of review [page] while its files are on their way (design page
/// 138, 3), as a review of none yet: a pull request's conversation and its
/// checks, once GitHub says them. Null once it's in, and while its steps
/// don't stand for it ([ReviewStepsNow.shows]).
final reviewEarlyProvider = Provider.autoDispose.family<Review?, PageId>((
  ref,
  page,
) {
  final (:shows, :ofPull) = ref.watch(
    reviewStepsProvider(
      page,
    ).select((steps) => (shows: steps.shows, ofPull: steps.ofPull)),
  );
  if (!shows) return null;
  final arrival =
      ref.watch(reviewArrivalProvider(page)).value ?? const ReviewArrival();
  final row = ref.watch(agentPageProvider(page));
  final kept = ref.watch(reviewPullKeptProvider(page));
  return Review(
    page: page,
    source: ofPull ? ReviewSource.pr : ReviewSource.branch,
    url: switch (kept) {
      (:final pull, :final repository?) =>
        'https://github.com/$repository/pull/${pull.number}',
      _ => arrival.github?.talk.firstOrNull?.url,
    },
    title: row?.title,
    branch: '',
    baseBranch: '',
    base: '',
    head: arrival.checks?.head ?? '',
    state: ReviewState(head: ''),
    github: arrival.github,
    checks: arrival.checks,
    pullStanding: arrival.pullStanding ?? kept?.pull.standing,
    closes: arrival.closes,
  );
});

/// Why [step] failed with [error], in the server's own words where it gave
/// some.
String stepFailedLabel(ReviewStep step, Object? error) =>
    (error == null ? null : whyOf(error)) ??
    (step == ReviewStep.code
        ? "GitHub didn't send its code."
        : "Its files couldn't be read.");

/// That a review's packages wait for your word (S961; design page 147): what you
/// go without meanwhile, not what Ruddr hasn't done (L768).
const notPreparedLabel = 'Code navigation is off';

/// What Turn on gives, and what it runs, as the tip of their line says it.
const _notPreparedWhy =
    "Turn it on to see a name's card and open its definition. It needs this "
    "pull request's packages, and getting them can run its code on your PC.";

void _preparePackages(Backend backend, PageId page) => unawaited(
  quietly(backend.preparePackages(page), 'while preparing packages'),
);

/// Says that code navigation is off in review [page], as you ask what only its
/// packages give, with Turn on (design page 147).
void sayNotPrepared(WidgetRef ref, PageId page) {
  // The review may have closed by the time you press it.
  final backend = ref.read(backendProvider);
  ref
      .read(menuToastProvider.notifier)
      .show(
        'Code navigation is off here',
        action: (
          label: _turnOnLabel,
          onTap: () => _preparePackages(backend, page),
        ),
      );
}

const _turnOnLabel = 'Turn on';

/// That the folder a review's packages are prepared in couldn't be made.
const noFolderLabel = "Its folder couldn't be made";

/// That some of a review's packages couldn't be prepared: which names open
/// without them is its tip's ([packagesWhyLabel]; L768).
const navigationPartialLabel = 'Code navigation is partial';

/// Which names open where the packages [failed], among [of] of them, couldn't
/// be prepared, then why they couldn't, as the tip of their line says it, by
/// [why] of each: a line each, led by its folder, [_mostWhys] of them, and how
/// many more. One alone is led by its folder unless its reason begins with that
/// name, or the review has no other package. A server that doesn't say why has
/// the first alone.
String packagesWhyLabel(
  List<String> failed,
  Map<String, String> why, {
  required int? of,
}) {
  final told = [
    for (final package in failed)
      if (why[package] case final why?)
        (
          package.isEmpty ? 'The package at its top' : package.split('/').last,
          why,
        ),
  ];
  return [
    "Names of the same package open. Those of other packages don't.",
    if (told case [
      (final name, final why),
    ] when of == 1 || why.startsWith(RegExp('${RegExp.escape(name)}\\b')))
      why
    else
      for (final (name, why) in told.take(_mostWhys)) '$name: $why',
    if (told.length > _mostWhys) 'and ${told.length - _mostWhys} more',
  ].join('\n');
}

const _mostWhys = 5;

/// How long a step took, as its row says it: to the tenth of a second within
/// the minute, `0.9 s`, then as a check's, `1 min 12 s`.
String stepTookLabel(Duration span) => span < const Duration(minutes: 1)
    ? '${(math.max(1, span.inMilliseconds ~/ 100) / 10).toStringAsFixed(1)} s'
    : tookLabel(span);

/// About how long is left, as the step that goes says it: `about 3 s left`,
/// then in minutes.
String aboutLeftLabel(Duration left) {
  final seconds = math.max(1, (left.inMilliseconds / 1000).ceil());
  return seconds < 60
      ? 'about $seconds s left'
      : 'about ${(seconds / 60).round()} min left';
}

/// Where the steps stand, which their sizes go by: in the desktop's list, on
/// a card over a conversation, or in the phone's list.
enum ReviewStepsIn { list, card, phone }

/// A review's [steps] while it's read (design page 138's `.stp`), the one
/// piece that draws them wherever they stand, [where] saying which: what it
/// reads and since when, one bar for the whole, then each step, one done with
/// the time it took, the one that goes with its count and about how long is
/// left, one to come an empty ring. One that failed says why, with Try again,
/// [onAgain]. While the server is out of reach they stand still, the one under
/// way waiting for it ([ReviewStepsNow.still]). They come in once the review
/// has taken [reviewStepsAfter], so that one that's in sooner never flashes
/// them.
class ReviewSteps extends HookConsumerWidget {
  const ReviewSteps({
    super.key,
    required this.steps,
    required this.where,
    this.onAgain,
  });

  final ReviewStepsNow steps;
  final ReviewStepsIn where;
  final VoidCallback? onAgain;

  static const title = 'Reading the review';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = steps.clockAt(
      useTime(ref.watch(clockProvider), steps.changesAfter),
    );
    final phone = where == ReviewStepsIn.phone;
    final broke = steps.broke;
    final still = steps.still != null;
    // Once they stand they stay, as while it's read again after it failed.
    final stood = useRef(false);
    stood.value |=
        broke || still || now.difference(steps.from) >= reviewStepsAfter;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: phone ? 14 : 12.5,
                        fontWeight: FontWeight.w500,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  Text(
                    elapsedLabel(steps.from, steps.ended ?? now),
                    style: _timeStyle(palette, phone: phone),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ShareBar(
                share: steps.share,
                cause: ShareCause.itsOwn,
                fill: broke ? palette.negative : palette.accent,
                height: 4,
                sweeps: !still && steps.ended == null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        for (final step in steps.steps)
          _StepRow(
            key: ValueKey(step.step),
            step: step,
            stands: switch (step.stands) {
              ReviewStepStands.failed when !broke => ReviewStepStands.going,
              // One that ends sooner never shows that it goes.
              ReviewStepStands.going
                  when !still &&
                      now.difference(step.began ?? now) < reviewStepsAfter =>
                ReviewStepStands.toCome,
              final stands => stands,
            },
            still: still,
            waits: step.step == steps.waits,
            now: now,
            where: where,
            why: broke && step.stands == ReviewStepStands.failed
                ? stepFailedLabel(step.step, steps.error)
                : null,
            onAgain: onAgain,
          ),
      ],
    );
    return StateFade(
      on: stood.value,
      builder: (context, t, child) => ExcludeSemantics(
        excluding: t == 0,
        child: Opacity(opacity: t, child: child),
      ),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: title,
        child: where == ReviewStepsIn.card
            ? Container(
                padding: const EdgeInsets.fromLTRB(6, 11, 6, 8),
                decoration: BoxDecoration(
                  color: palette.page,
                  borderRadius: BorderRadius.circular(Radii.card),
                  border: Border.all(color: palette.line2),
                ),
                child: column,
              )
            : column,
      ),
    );
  }

  static TextStyle _timeStyle(Palette palette, {required bool phone}) =>
      TextStyle(
        fontFamily: Fonts.mono,
        fontSize: phone ? 12.5 : 11.5,
        color: palette.ink3,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// One step of [ReviewSteps] (design page 138's `.stp li`): its mark, its
/// name and its time, then what it counts, that it [waits] for the server, or
/// [why] it failed, opening under them on a ground of its own.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.step,
    required this.stands,
    required this.still,
    required this.waits,
    required this.now,
    required this.where,
    required this.why,
    required this.onAgain,
  });

  final ReviewStepNow step;

  /// How it's drawn standing.
  final ReviewStepStands stands;

  /// Whether nothing of it moves, the server out of reach.
  final bool still;
  final bool waits;
  final DateTime now;
  final ReviewStepsIn where;
  final String? why;
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = where == ReviewStepsIn.phone;
    final why = this.why;
    final goes = stands == ReviewStepStands.going;
    final time = switch (stands) {
      ReviewStepStands.going => elapsedLabel(
        step.began ?? now,
        step.ended ?? now,
      ),
      ReviewStepStands.done || ReviewStepStands.failed => switch (step.took) {
        final took? => stepTookLabel(took),
        null => '',
      },
      ReviewStepStands.toCome => '',
    };
    final counted = switch ((step.step, step.count, step.of)) {
      _ when !goes => null,
      _ when waits => 'Waiting for the server',
      (ReviewStep.code, final count?, final of?) =>
        '${thousandsLabel(count)} of ${thousandsLabel(of)} objects',
      (_, final count?, final of?) => '$count of $of',
      _ => null,
    };
    final left = switch (step.leftAt(now)) {
      final left? when !still => aboutLeftLabel(left),
      _ => null,
    };
    final under = TextStyle(
      fontSize: phone ? 12.5 : 11.5,
      color: palette.ink3,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final size = phone ? 14.0 : 13.0;
    // Its name's, and its time's.
    final ink = switch (stands) {
      ReviewStepStands.toCome => palette.ink3,
      ReviewStepStands.done => palette.ink2,
      _ => palette.ink,
    };
    return Semantics(
      container: true,
      explicitChildNodes: why != null,
      excludeSemantics: why == null,
      label: [
        step.step.name,
        switch (stands) {
          ReviewStepStands.toCome => 'to come',
          ReviewStepStands.going => 'going',
          ReviewStepStands.done => 'done',
          ReviewStepStands.failed => 'failed',
        },
        ?counted,
        ?left,
      ].join(', '),
      child: StateFade.two(
        on: goes,
        also: why != null,
        builder: (context, going, failed, child) => DecoratedBox(
          decoration: ControlDecoration(
            color: Color.alphaBlend(
              palette.negativeSoft.withValues(
                alpha: palette.negativeSoft.a * failed,
              ),
              palette.surface.withValues(alpha: palette.surface.a * going),
            ),
          ),
          child: child,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: phone ? 12 : 8,
            vertical: switch (where) {
              ReviewStepsIn.list => 5,
              ReviewStepsIn.card => 4,
              ReviewStepsIn.phone => 9,
            },
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: 8,
                children: [
                  ExcludeSemantics(child: _StepMark(stands, still: still)),
                  Expanded(
                    child: Text(
                      step.step.name,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: size,
                        fontWeight: goes ? FontWeight.w500 : FontWeight.w400,
                        color: ink,
                      ),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Text(
                      time,
                      style: ReviewSteps._timeStyle(
                        palette,
                        phone: phone,
                      ).copyWith(color: ink),
                    ),
                  ),
                ],
              ),
              Fold(
                fades: true,
                child: why == null && counted == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(
                          ReviewRingCheck.side + 8,
                          5,
                          0,
                          2,
                        ),
                        child: why != null
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 10,
                                children: [
                                  Expanded(child: Text(why, style: under)),
                                  if (onAgain case final onAgain?)
                                    TryAgainWords(onTap: onAgain, style: under),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: 5,
                                children: [
                                  if (step.of != null)
                                    ShareBar(
                                      share: step.done,
                                      cause: ShareCause.itsOwn,
                                      fill: palette.accent,
                                      height: 3,
                                    ),
                                  Row(
                                    spacing: 10,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          counted!,
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          style: under,
                                        ),
                                      ),
                                      if (left != null)
                                        Text(left, style: under),
                                    ],
                                  ),
                                ],
                              ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Try again at the end of what failed, in its [style] but underlined, in the
/// ink: a step of a review's, and a check's log (A750).
class TryAgainWords extends StatelessWidget {
  const TryAgainWords({
    super.key,
    required this.onTap,
    required this.style,
    this.label = 'Try again',
  });

  final VoidCallback onTap;
  final TextStyle style;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TriesAgain(
      onTap: onTap,
      line: true,
      tip: null,
      child: Text(
        label,
        style: style.copyWith(
          fontWeight: FontWeight.w500,
          color: palette.ink,
          decoration: TextDecoration.underline,
          decorationColor: palette.line2,
        ),
      ),
    );
  }
}

/// A step's mark (design page 138's `.mk`): an empty ring to come, one that
/// turns while it goes, unless it stands [still], a check in it once it's
/// done, and ✕ once it failed.
class _StepMark extends StatelessWidget {
  const _StepMark(this.stands, {required this.still});

  final ReviewStepStands stands;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return CrossFade(
      child: KeyedSubtree(
        key: ValueKey(stands),
        child: switch (stands) {
          ReviewStepStands.toCome || ReviewStepStands.going => TurningRing(
            size: ReviewRingCheck.side,
            ring: palette.line2,
            lead: stands == ReviewStepStands.going
                ? palette.accent
                : palette.line2,
            turning: stands == ReviewStepStands.going && !still,
          ),
          ReviewStepStands.done => ReviewRingCheck(
            ring: palette.ink4,
            check: palette.ink3,
          ),
          ReviewStepStands.failed => ReviewRingCheck(
            ring: palette.negative,
            check: palette.negative,
            mark: Glyphs.close,
          ),
        },
      ),
    );
  }
}

/// How the packages of a review that's in go on behind it (design page 138's
/// `.pkg`), one line at its list's foot, which leaves as they end: how many
/// are prepared, and since when. Where some couldn't be, it says that code
/// navigation is partial (L768), which names open and why in its tip, with Try
/// again, which prepares those that failed alone (L725); with neither why nor
/// Try again from a server that doesn't say why. Their folder that
/// couldn't be made is told as one of them is (S933). Those that wait for your
/// word say that code navigation is off, with Turn on (design page 147; S961).
class ReviewPackagesLine extends HookConsumerWidget {
  const ReviewPackagesLine({super.key, required this.page});

  final PageId page;

  /// How tall it stands, which the list's foot leaves it.
  static const height = 38.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final steps = ref.watch(reviewStepsProvider(page));
    final still = steps.still != null;
    final now = steps.clockAt(
      useTime(
        ref.watch(clockProvider),
        (now) => steps.changesAfter(now, going: ReviewStep.packages),
      ),
    );
    final packages = steps[ReviewStep.packages]!;
    final began = packages.began;
    // Prepared again after one failed, it goes on where it stands.
    final stood = useRef(false);
    final goes =
        packages.stands == ReviewStepStands.going &&
        began != null &&
        (still || stood.value || now.difference(began) >= reviewStepsAfter);
    final done = packages.stands == ReviewStepStands.done;
    final noFolder = done ? steps.whyNoFolder : null;
    final failed = done ? steps.failed : const <String>[];
    final broke = noFolder != null || failed.isNotEmpty;
    final waits = steps.waitsFor != null;
    stood.value = goes || broke || waits;
    final saysWhy = noFolder != null || failed.any(steps.whyFailed.containsKey);
    final small = TextStyle(fontSize: 12.5, color: palette.ink2);
    // Whole on two lines where the list is too narrow for one beside the
    // button, as at its least: its height holds two of the text's own size
    // (L768).
    Widget says(String words) => Text(
      words,
      maxLines: TextSize.larger(context) ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: small.copyWith(height: 1.25),
    );
    final Widget? line = goes
        ? Row(
            key: const ValueKey(ReviewStepStands.going),
            spacing: 9,
            children: [
              TurningRing(
                size: ReviewRingCheck.side,
                ring: palette.line2,
                lead: palette.accent,
                turning: !still,
              ),
              Expanded(
                child: Text(
                  switch ((packages.count, packages.of)) {
                    _ when still =>
                      '${ReviewStep.packages.name}, waiting for the server',
                    (final count?, final of?) =>
                      '${ReviewStep.packages.name}, $count of $of',
                    _ => ReviewStep.packages.name,
                  },
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
              ),
              Text(
                elapsedLabel(began, now),
                style: ReviewSteps._timeStyle(palette, phone: false),
              ),
            ],
          )
        : waits
        ? Row(
            key: const ValueKey(ReviewStepStands.toCome),
            spacing: 10,
            children: [
              Expanded(
                child: Tip(
                  tip: _notPreparedWhy,
                  above: true,
                  onPhoneTap: true,
                  widest: FootWords.widestTip,
                  child: Row(
                    spacing: 9,
                    children: [
                      TurningRing(
                        size: ReviewRingCheck.side,
                        ring: palette.line2,
                        lead: palette.line2,
                        turning: false,
                      ),
                      Expanded(child: says(notPreparedLabel)),
                    ],
                  ),
                ),
              ),
              TryAgainWords(
                style: small,
                label: _turnOnLabel,
                onTap: ref
                    .read(reviewStepsProvider(page).notifier)
                    .preparePackages,
              ),
            ],
          )
        : broke
        ? Row(
            key: const ValueKey(ReviewStepStands.failed),
            spacing: 10,
            children: [
              Expanded(
                child: Tip(
                  tip:
                      noFolder ??
                      packagesWhyLabel(
                        failed,
                        steps.whyFailed,
                        of: packages.of,
                      ),
                  above: true,
                  onPhoneTap: true,
                  widest: FootWords.widestTip,
                  child: Row(
                    spacing: 9,
                    children: [
                      ReviewRingCheck(
                        ring: palette.negative,
                        check: palette.negative,
                        mark: Glyphs.close,
                      ),
                      Expanded(
                        child: says(
                          noFolder != null
                              ? noFolderLabel
                              : navigationPartialLabel,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (saysWhy)
                TryAgainWords(
                  style: small,
                  onTap: ref
                      .read(reviewStepsProvider(page).notifier)
                      .preparePackagesAgain,
                ),
            ],
          )
        : null;
    return Fold(
      fades: true,
      child: line == null
          ? null
          : Container(
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: palette.page,
                border: Border(top: BorderSide(color: palette.line)),
              ),
              child: CrossFade(alignment: Alignment.centerLeft, child: line),
            ),
    );
  }
}

/// The review's list in one line over a pull request's conversation, where
/// the list is folded away (design page 138's `.door`): how many of its
/// changes are left to review, and its files and their lines. A click opens
/// the list, [onOpen].
class ReviewListDoor extends HookWidget {
  const ReviewListDoor({super.key, required this.review, required this.onOpen});

  final Review review;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (:left, :all) = progressOf(review);
    final (:files, :added, :removed) = useMemoized(() => inReviewOf(review), [
      review.listed,
    ]);
    return Control(
      onTap: onOpen,
      opaque: true,
      builder: (context, look, child) => Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 0),
        decoration: ControlDecoration(
          color: palette.hover.withValues(alpha: palette.hover.a * look.hover),
          border: Border.all(color: palette.line2),
        ),
        child: child,
      ),
      child: Row(
        spacing: 5,
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: leftToReviewSpans(
                  left: left,
                  all: all,
                  strong: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: palette.ink2),
            ),
          ),
          ChangedLines(
            files: files,
            added: added,
            removed: removed,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: 10.6,
              color: palette.ink3,
            ),
          ),
          Glyph(Glyphs.chevronRight, size: 12, color: palette.ink3),
        ],
      ),
    );
  }
}

/// What stands over a pull request's conversation where its review's list is
/// folded away: its [steps] while it's read, which fold into the one line
/// that opens its list ([ReviewListDoor]) as its files come, once no pointer
/// rests on them.
class ReviewOverTalk extends HookConsumerWidget {
  const ReviewOverTalk({
    super.key,
    required this.steps,
    required this.review,
    required this.onAgain,
    required this.onOpen,
  });

  /// Its steps while its files are on their way; null once they're in.
  final ReviewStepsNow? steps;
  final Review review;
  final VoidCallback? onAgain;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rests = useState(false);
    // Whether its card stands, its files in or not.
    final stood = useRef(false);
    stood.value = steps != null || stood.value && rests.value;
    final shown =
        steps ??
        (stood.value ? ref.watch(reviewStepsProvider(review.page)) : null);
    return Padding(
      // Beside the conversation's faces, as its cards stand.
      padding: const EdgeInsetsDirectional.only(start: 36, bottom: 2),
      child: MouseRegion(
        onEnter: (_) => rests.value = true,
        onExit: (_) => rests.value = false,
        child: GlideSize(
          alignment: Alignment.topLeft,
          // As it folds into its line alone: what opens in a step moves by
          // itself, and the card shows whole around it.
          glidesOn: shown == null,
          duration: Motion.of(context).medium,
          child: CrossFade(
            alignment: Alignment.topLeft,
            child: switch (shown) {
              final steps? => ReviewSteps(
                key: const ValueKey(ReviewSteps),
                steps: steps,
                where: ReviewStepsIn.card,
                onAgain: onAgain,
              ),
              null => ReviewListDoor(
                key: const ValueKey(ReviewListDoor),
                review: review,
                onOpen: onOpen,
              ),
            },
          ),
        ),
      ),
    );
  }
}

/// What a screen reader hears of review [page]'s steps as they end, each
/// once ([ReviewStepsNow.said]): it stands while the review does, so that the
/// last of them is heard as its files take their place.
class ReviewStepsSaid extends ConsumerWidget {
  const ReviewStepsSaid({super.key, required this.page});

  final PageId page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final said = ref.watch(
      reviewStepsProvider(page).select((steps) => steps.said),
    );
    return said == null
        ? const SizedBox.shrink()
        : SaidAloud(words: said, child: const SizedBox.square(dimension: 1));
  }
}
