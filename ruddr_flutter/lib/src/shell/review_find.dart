import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/page.dart' show PageId;
import '../model/review.dart';
import '../theme/motion.dart';
import '../widgets/none_found.dart';
import '../widgets/wheel_glide.dart'
    show GlideScrollView, useWheelGlideController;
import 'code_wrap.dart' show codeWrapsProvider;
import 'find_field.dart' show FindField, FindText;
import 'on_its_way.dart'
    show OnItsWayLine, ViewFailed, ViewReading, WaitsFor, useOnItsWay;
import 'project_work.dart' show codeColumnSide;
import 'review_checks.dart' show ChecksLeft, findACheck;
import 'review_code.dart' show CodePeekLines, CodePeekRead, ReviewSheetPeek;
import 'review_go_to.dart';
import 'review_state.dart'
    show ReviewKey, reviewListPlacesProvider, reviewPlaceProvider;

// Find in a review on the phone (A658; review.md, *On the phone: the next
// change, Copy and Find*; design page 134): first on its list, as Files' is,
// it finds what the desktop's Ctrl+K does, the lines that hold your words in
// the same list, where the desktop asks for a #.

/// What the Find of review [PageId]'s list looks for, while its pane shows.
final reviewFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, PageId>((_) => FindText());

/// Keeps what Find finds in [review] over [child], the review's list and its
/// code, whichever of them shows: Back from what you opened brings what it
/// found as you left it, with nothing to look for again. Typing builds what
/// reads it alone ([_Finds]).
class ReviewFinds extends HookConsumerWidget {
  const ReviewFinds({
    super.key,
    required this.review,
    this.comes = false,
    required this.child,
  });

  final Review review;

  /// Whether its files are still on their way: Find looks once they're in.
  final bool comes;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(reviewFindProvider(review.page)).trim();
    final looks = words.isEmpty || comes ? null : words;
    final named = useReviewNamed(ref, review, looks);
    final lines = useReviewLines(ref, review, looks);
    return _Finds(
      words: words,
      // The lines come after what has your words in its name, under it, so
      // that neither moves the other.
      found: [
        ...named,
        if (!lines.own || named.every((group) => group.own)) lines,
      ],
      looking: comes || !lines.own || named.any((group) => !group.own),
      child: child,
    );
  }
}

/// What Find holds now: your [words], none while they're empty, what they
/// [found], and whether it's still [looking].
class _Finds extends InheritedWidget {
  const _Finds({
    required this.words,
    required this.found,
    required this.looking,
    required super.child,
  });

  final String words;
  final List<ReviewFound> found;
  final bool looking;

  static _Finds of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Finds>()!;

  @override
  bool updateShouldNotify(_Finds oldWidget) =>
      words != oldWidget.words ||
      looking != oldWidget.looking ||
      !identical(found, oldWidget.found);
}

/// Find over [list], the review's list on the phone (design page 134's
/// `.ff`), and, while it holds words, what they find in the list's place,
/// each row opening what it found by [onPick]. While the list is on [review]'s
/// checks it finds one of them there instead, its words those of what you left of
/// them, [checks] (design page 155, *On the phone*). [footRoom] is what stands
/// over the list's foot, as Post review.
class ReviewListFind extends HookConsumerWidget {
  const ReviewListFind({
    super.key,
    required this.page,
    required this.review,
    required this.checks,
    required this.list,
    required this.onPick,
    this.footRoom = 0,
  });

  final PageId page;
  final Review review;
  final ChecksLeft checks;
  final Widget list;
  final ValueChanged<GoToPick> onPick;
  final double footRoom;

  static const hint = 'Find in this review';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useListenable(checks);
    final inChecks = ref.watch(
      reviewPlaceProvider(page).select(
        (place) =>
            place.keyedIn(review, ask: checks.asking) == ReviewKey.checks,
      ),
    );
    final words = ref.watch(reviewFindProvider(page));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReviewFindBox(
          key: ValueKey(inChecks),
          hint: inChecks ? findACheck : hint,
          words: inChecks ? checks.typed : words,
          onChanged: inChecks
              ? checks.look
              : ref.read(reviewFindProvider(page).notifier).look,
        ),
        Expanded(
          child: inChecks || _Finds.of(context).words.isEmpty
              ? list
              : _Found(page: page, onPick: onPick, footRoom: footRoom),
        ),
      ],
    );
  }
}

/// What Find found, from the review's names to its lines, scrolled where you
/// left it; Ruddr's face while nothing has come, once that has taken a while
/// (loading.md), and No results once nothing will.
class _Found extends HookConsumerWidget {
  const _Found({
    required this.page,
    required this.onPick,
    required this.footRoom,
  });

  final PageId page;
  final ValueChanged<GoToPick> onPick;
  final double footRoom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final _Finds(:words, :found, :looking) = _Finds.of(context);
    final scroll = useWheelGlideController(
      spot: ref.watch(reviewListPlacesProvider(page)).foundFor(words),
    );
    final rows = [
      for (final group in found) ...foundRowsOf(group, onPick: onPick),
    ];
    // The lines, on their way still under what has your words in its name.
    final linesLate =
        useOnItsWay(looking && rows.isNotEmpty ? true : null) != null;
    return WaitsFor(
      wait: looking && rows.isEmpty
          ? ViewReading('Looking for “$words”')
          : null,
      builder: (context) => Semantics(
        container: true,
        label: 'What Find found',
        child: GlideScrollView(
          controller: scroll,
          padding: EdgeInsets.only(bottom: 16 + footRoom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (rows.isEmpty)
                const NoneFound(
                  'No results',
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                ),
              ...rows,
              if (linesLate)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: OnItsWayLine(what: 'Looking in the files'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What Find found outside the review's own files, or in one whose code
/// doesn't reach it, in the page's sheet: the desktop's peek of [place],
/// [name]'s ([ReviewSheetPeek]), read by [read] as it comes up, and its lines
/// past those by [readLines]. A failed read says why, a tap reading again.
class ReviewFoundPeek extends HookConsumerWidget {
  const ReviewFoundPeek({
    super.key,
    required this.place,
    required this.name,
    required this.read,
    required this.readLines,
    required this.onClose,
  });

  final ReviewDefinition place;
  final String name;
  final Future<CodePeekRead?> Function() read;
  final Future<CodePeekLines> Function(int from, int to)? Function(
    CodePeekRead? read,
  )
  readLines;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tries = useState(0);
    final came = useFuture(
      useMemoized(read, [place, tries.value]),
      preserveState: false,
    );
    // Its lines fade in where its bars stood, as the desktop's do.
    final comes = useAnimationController();
    comes.duration = Motion.of(context).medium;
    final settle = useMemoized(() => Motion.curved(comes), [comes]);
    useEffect(() => settle.dispose, [settle]);
    useEffect(() {
      if (came.hasData) comes.forward();
      return null;
    }, [came.hasData]);
    return ReviewSheetPeek(
      read: came.data,
      name: name,
      settle: settle,
      failed: switch (came.error) {
        final error? => ViewFailed.of(
          "Couldn't read ${place.path.split('/').last}",
          error,
          again: () => tries.value++,
        ),
        null => null,
      },
      wraps: ref.watch(codeWrapsProvider),
      readLines: readLines(came.data),
      onClose: onClose,
    );
  }
}

/// The box of the phone's Find over a review's list (design page 134's
/// `.ff`), holding [words], and saying [hint] while it holds none.
class ReviewFindBox extends StatelessWidget {
  const ReviewFindBox({
    super.key,
    this.hint = ReviewListFind.hint,
    required this.words,
    required this.onChanged,
  });

  final String hint;
  final String words;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    // As Files' stands over its tree.
    padding: const EdgeInsets.fromLTRB(codeColumnSide, 10, codeColumnSide, 6),
    child: FindField(
      hint: hint,
      text: words,
      maxWidth: double.infinity,
      onChanged: onChanged,
    ),
  );
}
