import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/github_lines.dart'
    show itsLinesChanged, nearAChange, suggestionCut;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/count_label.dart';
import '../model/file_names.dart';
import '../model/page.dart' show PageEntry, PageId;
import '../model/project.dart' show ProjectId;
import '../model/pull_request.dart' show sameLogin;
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/github_face.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeyList;
import '../widgets/least_height.dart' show GiveWay;
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/popover.dart';
import '../widgets/wheel_glide.dart' show KeptInSight;
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import 'ask_agent.dart' show AskAgentButton, AskAgentSheet;
import 'box_first.dart';
import 'collaborators_list.dart' show collaboratorsKeptProvider;
import 'composer.dart';
import 'draft_sync.dart';
import 'github_words.dart' show NamesYourFolder, WordsForGitHub;
import 'info_run.dart' show FileName;
import 'kept_boxes.dart';
import 'list_groups.dart' show ListRowGround;
import 'message_text.dart' show MessageLine;
import 'on_its_way.dart';
import 'page_acts.dart' show postingDrafts;
import 'page_pane.dart' show ToSendRest;
import 'pages_state.dart'
    show agentPageProvider, pageNotesToSendProvider, pageViewProvider;
import 'pc_press.dart';
import 'review_code.dart' show CodeLines;
import 'review_conversation.dart' show DraftSummaryButton;
import 'review_state.dart';
import 'review_steps.dart' show reviewEarlyProvider;
import 'standing_card.dart';
import 'time.dart' show clockProvider;

// Post review (S258; review.md, *Its head* and *Round 2*: "Post review is
// the GitHub page's Post: the drafted comments on their lines, your pending
// review's words and your verdict"): its button, and the card it opens (A725),
// which reads what it sends again from GitHub as it opens and sends it on your
// click.

/// Who opened [review]'s pull request, by their GitHub login; null until its
/// Conversation is read.
String? _openedBy(Review? review) => review?.github?.talk
    .where((item) => item.kind == ReviewTalkKind.description)
    .firstOrNull
    ?.who;

/// Whether [review]'s pull request is somebody else's, as its Conversation and
/// your login on GitHub say; false while either isn't known.
bool _anothers(Review review) =>
    switch ((_openedBy(review), review.github?.login)) {
      (final author?, final login?) => !sameLogin(author, login),
      _ => false,
    };

/// Post review, on a PR's review (review.md, *Its head*): in ink with round
/// ends, as Send (p4 A), counting the comments on lines and the replies it
/// sends ([ReviewToPost]). On a PR of yours it's faded while nothing waits; on
/// somebody else's it opens with nothing drafted too, so that you can approve
/// at once (A784; design page 153). It opens the review's
/// one Post card ([ReviewPostSheetHost]) from itself, and closes it, a sheet on
/// the phone; as [wide] as its place at a phone's list's foot (round 2's
/// `pfoot`), or the code's, where [onPress] goes back to the sheet, floating
/// over either ([Button.floats]); [small] at
/// your review's foot in Conversation (round 4's `.cnv-rf`), where it stands
/// faded while the review's files are on their way (design page 138). None for a
/// review of no PR, nor for one closed (S291; review/p7 A).
class PostReviewButton extends ConsumerWidget {
  const PostReviewButton({
    super.key,
    required this.page,
    this.small = false,
    this.wide = false,
    this.onPress,
  });

  final PageId page;
  final bool small;
  final bool wide;
  final VoidCallback? onPress;

  /// How wide it stands in a bar, with a count of two figures, so that nothing
  /// beside it goes as it counts.
  static double widthIn(BuildContext context) => Button.widthOf(
    context,
    '${PostReviewSheet.title} 99',
    small: true,
  ).ceilToDouble();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(reviewClosedProvider(page)) != null) {
      return const SizedBox.shrink();
    }
    final review = ref.watch(reviewProvider(page)).value;
    if (review == null) {
      final comes =
          small &&
          ref.watch(
            reviewEarlyProvider(page).select((early) => early?.ofPull ?? false),
          );
      if (!comes) return const SizedBox.shrink();
      return const Button(
        label: PostReviewSheet.title,
        look: ButtonLook.ink,
        small: true,
        onPressed: null,
      );
    }
    if (!review.ofPull) return const SizedBox.shrink();
    final toPost = ReviewToPost.of(
      review,
      ref.watch(pageViewProvider(page)).value?.thread ?? const <PageEntry>[],
    );
    return Button(
      label: PostReviewSheet.title,
      look: ButtonLook.ink,
      small: small,
      wide: wide,
      floats: wide,
      count: toPost.count > 0 ? toPost.count : null,
      onPressed: toPost.waits || _anothers(review)
          ? onPress ?? () => _PostAsks.of(context)?.ask(context)
          : null,
    );
  }
}

/// What lost [send]'s answer, as a connection that dropped; none for one
/// answered. The server's refusal ([Refused]) throws on.
Future<({Object error, StackTrace stack})?> _answerOr(Future<void> send) async {
  try {
    await send;
    return null;
  } on Refused {
    rethrow;
  } catch (error, stack) {
    return (error: error, stack: stack);
  }
}

/// Review [page]'s one Post card in its pane, which [child] is
/// ([PostReviewSheet]), whichever Post review in it asks for it, its bar's,
/// its phone list's foot's or your review's in Conversation
/// ([PostReviewButton]): on the desktop a card that grows from the button you
/// press, the bar's beside the code, which [stands] opens and closes and the
/// pane makes room by ([StandingCard]; review.md, *Post review, from its
/// button*); on the phone a sheet, which [asks] opens. It stands while the pane
/// does, never inside
/// what holds the button, so that a close of the review, which takes every
/// Post review away, Conversation's with it, leaves it open, where a Post
/// shows the server's refusal, in its words (S291; review/p7 A). Nothing shows
/// of it until it opens.
class ReviewPostSheetHost extends StatefulWidget {
  const ReviewPostSheetHost({
    super.key,
    required this.page,
    required this.stands,
    required this.asks,
    required this.covers,
    required this.onGo,
    required this.child,
  });

  final PageId page;
  final CardStands stands;
  final PopoverAsks asks;

  /// Whether the card stands over the code, asked as you click a comment in
  /// it ([PostReviewSheet.covers]).
  final ValueGetter<bool> covers;
  final ValueChanged<PostGoes> onGo;
  final Widget child;

  /// How much of the code's room the card takes beside it, and the least it
  /// leaves the code: with less, it stands over it (design page 145).
  static const room = PostReviewSheet.width + StandingCard.margin;
  static const codeLeast = 480.0;

  @override
  State<ReviewPostSheetHost> createState() => _ReviewPostSheetHostState();
}

class _ReviewPostSheetHostState extends State<ReviewPostSheetHost> {
  /// Where the bar has its Post review, or a closed review's Reopen: what the
  /// card stands under.
  final _place = GlobalKey();
  var _phone = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _phone = FormFactor.of(context) == FormFactor.phone;
  }

  RenderBox? get _bars => switch (_place.currentContext?.findRenderObject()) {
    final RenderBox box => box,
    _ => null,
  };

  void _ask(BuildContext button) {
    if (_phone) return widget.asks.ask();
    final pressed = button.findRenderObject();
    widget.stands.toggle(
      from: pressed is RenderBox && !identical(pressed, _bars) ? pressed : null,
    );
  }

  Widget _sheet(VoidCallback close) => PostReviewSheet(
    page: widget.page,
    covers: () => _phone || widget.covers(),
    onGo: widget.onGo,
    close: close,
  );

  @override
  Widget build(BuildContext context) => _PostAsks(
    ask: _ask,
    place: _place,
    child: StandingCard(
      stands: widget.stands,
      from: () => _bars,
      card: (context, close) => _sheet(close),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            child: Popover(
              asks: widget.asks,
              anchor: (context, toggle) => const SizedBox.shrink(),
              panel: (context, close) => _sheet(close),
            ),
          ),
        ],
      ),
    ),
  );
}

/// What asks for the pane's one Post card, and where its bar has the button
/// the card stands under ([ReviewPostSheetHost]).
class _PostAsks extends InheritedWidget {
  const _PostAsks({
    required this.ask,
    required this.place,
    required super.child,
  });

  /// Asks for it from the button given.
  final ValueChanged<BuildContext> ask;
  final Key place;

  /// Those of the pane [context] is in, none outside one.
  static _PostAsks? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PostAsks>();

  @override
  bool updateShouldNotify(_PostAsks oldWidget) => place != oldWidget.place;
}

/// Reopen, on a closed review (S334; review/p7 A: "Reopen brings its code
/// back, read live"): it opens the review again, its coming back in its
/// thread, as its agent's `ruddr review open` does, its code read again; as
/// [wide] as its place at a phone's list's foot. Faded while it goes; one that
/// doesn't go says why in the toast ([PcPress]).
class ReopenReviewButton extends HookConsumerWidget {
  const ReopenReviewButton({super.key, required this.page, this.wide = false});

  final PageId page;
  final bool wide;

  /// Its words.
  static const label = 'Reopen';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final going = useState(false);
    return Button(
      label: label,
      wide: wide,
      floats: wide,
      onPressed: going.value
          ? null
          : () async {
              going.value = true;
              await ref
                  .read(pcPressProvider)
                  .goes(
                    (backend) => backend.reopenReview(page),
                    'while reopening a review',
                    of: label,
                  );
              if (context.mounted) going.value = false;
            },
    );
  }
}

/// Where Post review stands, a PR's review's, and where Reopen stands, a
/// closed review's, in its place (S291; review/p7 A); as [wide] as its
/// place at a phone's list's foot. Nothing for an open review of no PR. In the
/// desktop's bar, the review's Post card stands under it, whichever it holds
/// ([ReviewPostSheetHost]).
class ReviewPostPlace extends ConsumerWidget {
  const ReviewPostPlace({super.key, required this.page, this.wide = false});

  final PageId page;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) => KeyedSubtree(
    key: wide ? null : _PostAsks.of(context)?.place,
    child: ref.watch(reviewClosedProvider(page)) != null
        ? ReopenReviewButton(page: page, wide: wide)
        : PostReviewButton(page: page, wide: wide),
  );
}

/// A PR's review's foot on the phone, over its list (round 2's `pfoot`):
/// Post review across it, or a closed one's Reopen ([ReviewPostPlace]); and
/// while no agent holds an open one, Ask an agent beside it, each as wide
/// (github.md, *Pull requests on the phone*; design page 116's `.rv-foot`),
/// with how many of your notes would go. Once an agent holds it, Ask an
/// agent folds away and Post review takes its room (motion.md, *The rule*).
class PhoneReviewFoot extends ConsumerWidget {
  const PhoneReviewFoot({super.key, required this.page, this.comes = false});

  final PageId page;

  /// Whether the review's files are still on their way (design page 138's
  /// `#phone`): Ask an agent stands alone, across it, until they're in.
  final bool comes;

  /// The room between the two.
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(agentPageProvider(page));
    final number = ref.watch(reviewPullNumberProvider(page));
    final notes = ref.watch(pageNotesToSendProvider(page));
    final closed = ref.watch(reviewClosedProvider(page)) != null;
    return WidthBuilder(
      builder: (context, width) => Row(
        children: [
          Fold(
            axis: Axis.horizontal,
            fades: true,
            child: switch (row) {
              final held? when held.chat == null && !closed && number != null =>
                Padding(
                  padding: EdgeInsetsDirectional.only(end: comes ? 0 : _gap),
                  child: SizedBox(
                    width: comes ? width : (width - _gap) / 2,
                    // A long press lists those notes (A710).
                    child: ToSendRest(
                      page: held,
                      label: AskAgentSheet.title,
                      anchor: (rest) => AskAgentButton(
                        page: page,
                        project: held.project,
                        number: number,
                        onOpen: rest.onCovered,
                        button: (toggle) => GestureDetector(
                          onLongPress: rest.onLongPress,
                          child: Button(
                            label: AskAgentSheet.title,
                            glyph: Glyphs.agent,
                            wide: true,
                            count: notes == 0 ? null : notes,
                            onPressed: toggle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              _ => null,
            },
          ),
          Expanded(
            child: comes
                ? const SizedBox.shrink()
                : ReviewPostPlace(page: page, wide: true),
          ),
        ],
      ),
    );
  }
}

/// Where a comment or a reply that Post sends stands, for the code to go to it
/// from its line on Post's card: the thread it's drafted in, by its [note] on
/// the review's page; or, for one of a review begun on GitHub, its [lines] in
/// the file at [path], none for one on the whole file.
typedef PostGoes = ({String? note, String path, CodeLines? lines});

/// What Post's card for a review keeps while it's closed, until you post: your
/// verdict, and the comment you last went to from it, by its key; and where it
/// asked a review to open at, until that's there. How far down it stood is its
/// notifier's ([PostKeeps.down]).
@immutable
class PostKept {
  const PostKept({
    this.verdict = ReviewVerdict.comment,
    this.picked,
    this.asked,
  });

  final ReviewVerdict verdict;
  final Object? picked;
  final PostGoes? asked;
}

/// [PostKept], by the review's page. Your summary is kept as every box's words
/// are ([postSummaryKey]).
final postKeptProvider = NotifierProvider.family<PostKeeps, PostKept, PageId>(
  PostKeeps.new,
);

class PostKeeps extends Notifier<PostKept> {
  PostKeeps(this.page);

  final PageId page;

  /// How far down the card's list stands, or stood as it closed.
  double down = 0;

  /// Your summary as drafted when the card last opened: emptied since, it stays
  /// so until it's drafted anew.
  String? drafted;

  /// What the card listed as a click on a comment closed it to show it: it
  /// opens on it again, once.
  ReviewPostSheet? _left;

  /// On the phone, once that click opened the review itself, as from a project's
  /// Unposted, what goes back there, to the sheet as you left it.
  VoidCallback? _back;

  @override
  PostKept build() => const PostKept();

  void choose(ReviewVerdict verdict) => state = PostKept(
    verdict: verdict,
    picked: state.picked,
    asked: state.asked,
  );

  void pick(Object item) => state = PostKept(
    verdict: state.verdict,
    picked: item,
    asked: state.asked,
  );

  /// The card closes at [sheet] for the code to show the comment you clicked.
  void leave(ReviewPostSheet sheet) => _left = sheet;

  /// What it was left at ([leave]), told once.
  ReviewPostSheet? back() {
    final left = _left;
    _left = null;
    return left;
  }

  /// The review opens from a comment's click, at [goes], which [back] goes back
  /// from.
  void opensAt(PostGoes goes, {VoidCallback? back}) {
    _back = back;
    if (goes.note != null) return;
    state = PostKept(verdict: state.verdict, picked: state.picked, asked: goes);
  }

  /// What goes back to where a comment's click opened the review from, told once.
  VoidCallback? tookOpening() {
    final back = _back;
    _back = null;
    return back;
  }

  /// Where it was asked to open at, told once, as the code goes there.
  PostGoes? tookAsk() {
    final asked = state.asked;
    if (asked != null) {
      state = PostKept(verdict: state.verdict, picked: state.picked);
    }
    return asked;
  }

  /// GitHub has it: the next review starts anew.
  void posted() {
    _left = null;
    down = 0;
    drafted = null;
    state = const PostKept();
  }
}

/// Post's card for PR review [page] (review.md, *Post review, from its
/// button*; design page 145), read from GitHub as it opens, its agent's face
/// while that's on its way a while, or why it couldn't be:
///
/// - your verdict first, Comment alone on a PR of yours (round 4's "A PR of
///   yours posts as a comment"), then your summary, starting as drafted;
/// - with your review begun on GitHub, that it goes first, and how many of
///   your drafts on lines here wait for your next Post review (S258);
/// - each comment, and each reply to one of GitHub's threads, by its first two
///   lines, under its file's name: one that can't go first, saying why, as its
///   lines changed since it was written, which stops Post, or GitHub shows none
///   of them, so that it stays a draft as the rest goes (A723); and one whose
///   file a later commit changes saying so. A click takes the code to it
///   ([onGo]), and
///   ↓ and ↑ there to the next. Where the card [covers] the code, as the
///   phone's sheet does, the click closes it, to open again as you left it;
/// - by its button, who it's sent as, or, once the PR's head is past the commit
///   it lands on, how many commits came since.
///
/// It reads it all again as a draft of it changes, a commit comes, or your
/// review begun on GitHub does, and stands as it was until that's in.
///
/// Post review sends it once ([Backend.postReview]) and closes it once
/// GitHub has it. One refused, or lost on its way, stays open, saying why over
/// the button, and reads the sheet again, which renews what it lists. Your
/// summary and verdict are yours until GitHub confirms a Post, the card closed
/// or not ([PostKept]): the summary is seeded as drafted as it opens, and no
/// read, refusal or failure after touches either (the owner's ruling on A190).
/// While none is drafted and its box is empty, Draft comment stands in it
/// ([DraftSummaryButton]; A784), and what its agent drafts then comes into the
/// box, unless you've written there by then.
class PostReviewSheet extends HookConsumerWidget {
  const PostReviewSheet({
    super.key,
    required this.page,
    this.covers = _always,
    required this.onGo,
    required this.close,
  });

  final PageId page;

  /// Whether a click on a comment closes it, to show it: it stands over the
  /// code.
  final ValueGetter<bool> covers;
  final ValueChanged<PostGoes> onGo;
  final VoidCallback close;

  static bool _always() => true;

  /// How wide it is on the desktop.
  static const width = PostSheet.width;

  /// The words of what opens it, and of what sends it.
  static const title = 'Post review';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final backend = ref.read(backendProvider);
    final sync = ref.read(draftSyncProvider);
    final keeps = ref.read(postKeptProvider(page).notifier);
    final kept = ref.watch(postKeptProvider(page));
    // The verdict it went with, which it folds away on.
    final went = useRef<ReviewVerdict?>(null);
    // As a click on a comment left it.
    final left = useMemoized(keeps.back);
    // As far down as it stood when it closed, the phone's by its sheet's own
    // scroll, once what it lists is there.
    final down = useMemoized(() => keeps.down);
    final own = useScrollController(initialScrollOffset: down);
    final scroll = Popover.scrollOf(context) ?? own;
    void scrollBack() {
      if (scroll == own || down == 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!scroll.hasClients) return;
        scroll.jumpTo(math.min(down, scroll.position.maxScrollExtent));
      });
    }

    useEffect(() {
      if (left != null) scrollBack();
      void told() {
        if (scroll.hasClients) keeps.down = scroll.offset;
      }

      scroll.addListener(told);
      return () => scroll.removeListener(told);
    }, [scroll]);
    // Your summary, written in the one message box (A70), kept by its key as
    // every box's is once you change it; until then it's as drafted when the
    // sheet opened, by the first read that comes. No read after it, whatever
    // the Post before it met, touches your summary or your verdict.
    final summaryKey = postSummaryKey(page);
    final project = ref.watch(
      agentPageProvider(page).select((row) => row?.project),
    );
    final drafted = useState<String?>(left?.review.summary);
    final seeded = useRef(false);
    // Whether you wrote in it, or emptied it, before that read came.
    final edited = useRef(false);
    ref.listen(
      composerDraftsProvider.select((all) => all[summaryKey]),
      (_, _) => edited.value = true,
    );
    final words = DraftWords(summaryKey, from: drafted.value ?? '');
    final summary = ref.watch(words.kept);
    final review = ref.watch(reviewProvider(page)).value;
    final thread = ref.watch(pageViewProvider(page)).value?.thread;
    // A PR of yours posts as a comment: GitHub takes no other verdict of
    // its author.
    final author = _openedBy(review);
    bool yoursIn(ReviewPostSheet sheet) =>
        author != null && sameLogin(author, sheet.login);
    ReviewVerdict chosenIn(ReviewPostSheet sheet) =>
        yoursIn(sheet) ? ReviewVerdict.comment : went.value ?? kept.verdict;
    final small = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return PostSheet<ReviewPostSheet>(
      glyph: Glyphs.review,
      titleOf: (sheet) => switch (sheet?.number ?? pullNumberOf(review?.url)) {
        null => 'Post your review',
        final number => 'Post your review of #$number',
      },
      postLabel: title,
      scroll: scroll,
      stood: left,
      again: _useChanges(review, thread),
      read: () => backend.reviewPostSheet(page),
      onRead: (sheet) {
        final now = sheet.review.summary ?? '';
        if (seeded.value) {
          // The first drafted since it opened, into a box with none of yours:
          // the box is told, as it reads what it starts from but once.
          final had = keeps.drafted ?? '';
          if (now.isEmpty ||
              had.isNotEmpty ||
              words.read(ref).trim().isNotEmpty) {
            return;
          }
          ref.read(composerDraftsProvider.notifier).take(summaryKey, now);
          keeps.drafted = now;
          return;
        }
        seeded.value = true;
        if (left == null) scrollBack();
        // One you emptied stays empty, until another is drafted while the card
        // is closed.
        if (!edited.value &&
            keeps.drafted != now &&
            words.read(ref).trim().isEmpty) {
          ref.read(composerDraftsProvider.notifier).take(summaryKey, '');
        }
        keeps.drafted = now;
        // Once you've done something in it, what stands behind it stays too.
        if (!edited.value || drafted.value == null) drafted.value = now;
      },
      // What it sends, as the server reads it: nothing while no draft, no
      // summary, no review begun on GitHub and no reply goes, and Comment
      // says nothing.
      sends: (sheet) =>
          !sheet.moved &&
          (sheet.review.pendingId != null ||
              sheet.going.isNotEmpty ||
              sheet.replies.isNotEmpty ||
              words.read(ref).trim().isNotEmpty ||
              chosenIn(sheet) != ReviewVerdict.comment),
      countOf: (sheet) => sheet.count > 0 ? sheet.count : null,
      wordsOf: (sheet) => [
        for (final comment in sheet.going) comment.body,
        for (final reply in sheet.replies) reply.body,
        summary,
      ].join('\n'),
      goesAs: (sheet) => (
        login: sheet.login,
        url:
            _yourFaceIn(review, sheet.login) ??
            keptFaceOf(ref, project, sheet.login),
        label: sheet.review.past > 0
            ? commitsCameLabel(sheet.review.past)
            : postedAsLabel(sheet.login),
      ),
      // Each comment it sends stands in its thread as posted from here on
      // (A724). The box takes your words while GitHub answers, and the answer
      // empties it of the summary that went alone (A613).
      post: (sheet) async {
        // As it stands, drawn yet or not.
        final summary = words.read(ref);
        final verdict = chosenIn(sheet);
        final lost = await ref
            .read(actsProvider.notifier)
            .act(
              [postingDrafts(page, sheet, at: ref.read(clockProvider).now())],
              () => _answerOr(
                sync.sending(summaryKey)(
                  (box) => backend.postReview(
                    page,
                    verdict: verdict,
                    summary: summary.trim(),
                    stamp: sheet.stamp,
                    box: box,
                  ),
                ),
              ),
              // An answer lost settles nothing here: its comments are drafts
              // again as the server has them, which the sheet reads now, and
              // finds on GitHub if they went.
              landed: (lost) => lost == null ? null : const [],
            );
        if (lost case (:final error, :final stack)?) {
          Error.throwWithStackTrace(error, stack);
        }
        sync.empties(summaryKey, summary);
        went.value = verdict;
        keeps.posted();
      },
      close: close,
      body: (sheet, room, post) {
        final yours = yoursIn(sheet);
        final files = _postFilesOf(sheet);
        final asksDraft =
            review?.closed == null &&
            (sheet.review.summary ?? '').trim().isEmpty &&
            summary.trim().isEmpty;
        return [
          PostInset(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Tabs<ReviewVerdict>(
                values: yours
                    ? const [ReviewVerdict.comment]
                    : ReviewVerdict.values,
                chosen: chosenIn(sheet),
                labelOf: (verdict) => verdict.label,
                height: phone ? 36 : 26,
                onChosen: keeps.choose,
              ),
            ),
          ),
          if (yours)
            PostInset(
              child: Text(
                'GitHub takes only comments on your own PR',
                style: small,
              ),
            ),
          // The one message box (A70), with no Send of its own: Post review
          // sends it, and Ctrl+Enter presses it.
          PostInset(
            child: Semantics(
              label: 'Your summary',
              child: WordsForGitHub(
                project: project,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: room),
                  child: BoxInRoom(
                    child: MessageBox(
                      draft: summaryKey,
                      words: words,
                      hint: 'A word for the whole review…',
                      look: BoxLook.quickNote.upTo(phone ? 4 : 6),
                      takesImages: false,
                      clip: false,
                      chips: false,
                      send: BoxSend.none,
                      enterSends: false,
                      onEnter: post,
                      ground: palette.page,
                      foot: (_) => Align(
                        alignment: AlignmentDirectional.centerEnd,
                        heightFactor: 1,
                        child: DraftSummaryButton(page: page),
                      ),
                      footAtRest: true,
                      footGone: !asksDraft,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (sheet.waiting > 0)
            PostInset(
              child: Text(
                'The review you began on GitHub is posted first. '
                '${countLabel(sheet.waiting, 'draft')} here '
                '${sheet.waiting == 1 ? 'stays' : 'stay'} for the next one.',
                style: small,
              ),
            ),
          if (files.isNotEmpty)
            _PostFiles(
              files: files,
              picked: kept.picked,
              onPick: (item) {
                keeps.pick(item.key);
                if (covers()) {
                  keeps.leave(sheet);
                  close();
                }
                onGo(item.goes);
              },
            ),
        ];
      },
    );
  }

  /// What the sheet reads again for as it changes: [review]'s head, your
  /// review begun on GitHub, and the drafts of its page's [thread], with their
  /// words. None for a closed review's, whose Post says why it goes no more
  /// (S291), nor for what comes in as it opens.
  static int _useChanges(Review? review, List<PageEntry>? thread) {
    final last = useRef<(String, ReviewPending?, String)?>(null);
    final changes = useRef(0);
    if (review != null && review.closed == null && thread != null) {
      final now = (
        review.head,
        review.github?.pending,
        [
          for (final MapEntry(key: note, value: draft) in reviewDraftsOf(
            thread,
          ).entries)
            '$note ${draft.id} ${draft.words}',
        ].join('\n'),
      );
      if (last.value != null && last.value != now) changes.value++;
      last.value = now;
    }
    return changes.value;
  }

  /// Your GitHub face, as [login], where [review] has you among its people;
  /// null for your initials.
  static String? _yourFaceIn(Review? review, String login) => switch (review) {
    Review(:final github?) => [
      for (final item in github.talk)
        if (sameLogin(item.who, login)) ?item.avatarUrl,
      for (final thread in github.threads)
        for (final comment in thread.comments)
          if (sameLogin(comment.who, login)) ?comment.avatarUrl,
    ].firstOrNull,
    _ => null,
  };
}

/// Who Post sends as, beside its button: "As [login]" (post-review/p1's n1).
String postedAsLabel(String login) => 'As $login';

/// The address of [login]'s GitHub face, as [project]'s Collaborators list last
/// told it; null for its initials.
String? keptFaceOf(WidgetRef ref, ProjectId? project, String login) => ref
    .read(collaboratorsKeptProvider)[project]
    ?.where((each) => sameLogin(each.login, login))
    .firstOrNull
    ?.avatarUrl;

/// How many commits the PR's head is past the one Post's review lands on,
/// which stands in that place once some came (review.md, *Post review, from
/// its button*).
String commitsCameLabel(int past) => '${countLabel(past, 'commit')} came since';

/// Post's card, as a review's Post review and Unposted's Post reply… open it
/// from their buttons (github.md, *Post shows what leaves*; A397; review.md,
/// *Post review, from its button*), and the phone's sheet: read as it opens,
/// [read], and again as [again] changes, its wait's face while that's on its
/// way a while, or why it couldn't be read, under its title, [titleOf], the
/// sheet read or not yet, and its × on the desktop; then what [body] lists of
/// it, which scrolls between its head and its foot; then, once [wordsOf], the
/// words it sends, name a folder on your computer, that they do
/// ([NamesYourFolder]); then who it [goesAs] and [postLabel], with [countOf]'s
/// count, taking a click while the sheet read [sends].
///
/// Each read it shows is told [onRead] as it comes. [postLabel] sends it once,
/// [post], and closes it once GitHub has it. One refused, or lost on its way,
/// stays open, the line over the button saying why, in GitHub's words or the
/// server's, and reads the sheet again, which renews what it lists; it stands
/// as it was until the new read comes, and as [stood], as it was left, until
/// the first. A read that fails then leaves what it lists, says so there, and
/// offers another.
class PostSheet<T extends Object> extends HookWidget {
  const PostSheet({
    super.key,
    required this.glyph,
    required this.titleOf,
    required this.postLabel,
    this.scroll,
    this.stood,
    this.again = 0,
    required this.read,
    this.onRead,
    required this.sends,
    required this.countOf,
    required this.wordsOf,
    required this.goesAs,
    required this.post,
    this.onPosted,
    required this.close,
    required this.body,
  });

  /// The phone's sheet's, before its title.
  final GlyphData glyph;
  final String Function(T? sheet) titleOf;
  final String postLabel;
  final ScrollController? scroll;
  final T? stood;
  final int again;
  final Future<T> Function() read;
  final void Function(T sheet)? onRead;
  final bool Function(T sheet) sends;
  final int? Function(T sheet) countOf;
  final String Function(T sheet) wordsOf;

  /// Your GitHub face, by its address and your login, and what stands by it.
  final ({String login, String? url, String label}) Function(T sheet) goesAs;
  final Future<void> Function(T sheet) post;

  /// Told once GitHub has it and the card closed, which gave the keys back to
  /// what had them as it opened; not of a card you closed.
  final VoidCallback? onPosted;
  final VoidCallback close;

  /// What it lists of the sheet read, in a view [room] tall, no box in it
  /// taller, so that what you write there scrolls inside its box (L647), and
  /// what a box there does on Ctrl+Enter: [press], which presses [postLabel],
  /// and does nothing while that takes no click. Each is [PostInset], but for
  /// rows whose ground reaches past their words.
  final List<Widget> Function(T sheet, double room, VoidCallback press) body;

  /// How wide it is on the desktop (design page 145's `.pc`).
  static const width = 440.0;

  @override
  Widget build(BuildContext context) {
    // Each read of the sheet, the first as it opens, another after a Post
    // that failed, a click on its line's again, or as what it lists changes,
    // but for what a Post on its way changes.
    final reads = useState(0);
    final posting = useState(false);
    final changes = useRef(again);
    if (!posting.value) changes.value = again;
    final latest = useRef<Object?>(null);
    final asked = useMemoized(() {
      final ask = latest.value = Object();
      return read().then((sheet) {
        // One that another took the place of on its way isn't shown.
        if (context.mounted && identical(latest.value, ask)) {
          onRead?.call(sheet);
        }
        return sheet;
      });
    }, [reads.value, changes.value]);
    // A sheet read again stands as it was until the new one comes, or for as
    // long as none does.
    final snapshot = useFuture(asked);
    final last = useRef<T?>(stood);
    if (snapshot.data case final read?) last.value = read;
    final sheet = last.value;
    final reading = snapshot.connectionState != ConnectionState.done;
    final failed = !reading && snapshot.hasError;
    final refusal = useState<String?>(null);
    final ready = sheet != null && !reading && !failed && sends(sheet);

    Future<void> send() async {
      final read = sheet;
      if (read == null || posting.value || !ready) return;
      posting.value = true;
      refusal.value = null;
      try {
        await post(read);
      } on Object catch (error) {
        // Refused, or lost on its way: why, over the button, and the sheet
        // read again, what went no longer in it.
        if (!context.mounted) return;
        posting.value = false;
        refusal.value = whyNotPosted(error);
        reads.value++;
        return;
      }
      if (!context.mounted) return;
      close();
      onPosted?.call();
    }

    const couldnt = "Couldn't read what Post sends";
    return _PostCard(
      glyph: glyph,
      title: titleOf(sheet),
      close: close,
      scroll: scroll,
      // Until the sheet is read, the wait's face once it's been on its way a
      // while, or why it couldn't be read.
      waits: sheet == null
          ? WaitsFor(
              wait: waitOf(
                switch (snapshot) {
                  AsyncSnapshot(:final error?, :final stackTrace) =>
                    AsyncError<void>(error, stackTrace ?? StackTrace.empty),
                  _ => const AsyncLoading<void>(),
                },
                reading: 'Reading what Post sends',
                failed: couldnt,
                again: () => reads.value++,
              ),
              expand: false,
              builder: (_) => const SizedBox(),
            )
          : null,
      body: (room) => [
        if (sheet != null) ...body(sheet, room, () => unawaited(send())),
      ],
      why: switch (refusal.value) {
        final refused? => refused,
        null when failed && sheet != null => whyOf(snapshot.error!) ?? couldnt,
        null => null,
      },
      onAgain: failed && sheet != null ? () => reads.value++ : null,
      words: sheet == null ? '' : wordsOf(sheet),
      as: sheet == null ? null : goesAs(sheet),
      button: (tall) => Button(
        label: postLabel,
        firstClickOnly: true,
        look: ButtonLook.ink,
        tall: tall,
        count: sheet == null ? null : countOf(sheet),
        onPressed: ready && !posting.value ? () => unawaited(send()) : null,
      ),
    );
  }
}

/// What stands under words that go to GitHub, by the button that posts them, on
/// Post's card and on the card your reply waits on (A804): [why] the last press
/// didn't go, in GitHub's words or the server's, with what tries again,
/// [onAgain]; whether the [words] name a folder on your computer
/// ([NamesYourFolder]); then who they go [as] beside its [button].
class PostFoot extends StatelessWidget {
  const PostFoot({
    super.key,
    required this.why,
    this.onAgain,
    required this.words,
    required this.as,
    required this.button,
  });

  final String? why;
  final VoidCallback? onAgain;
  final String words;
  final Widget? as;
  final Widget button;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      // Opening in and folding away.
      Fold(
        fades: true,
        child: switch (why) {
          final why? => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    why,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: Palette.of(context).negative,
                    ),
                  ),
                ),
                if (onAgain case final again?)
                  Button(label: 'Try again', small: true, onPressed: again),
              ],
            ),
          ),
          null => null,
        },
      ),
      NamesYourFolder(words: words, gap: 10),
      Row(
        spacing: 12,
        children: [
          Expanded(child: as ?? const SizedBox.shrink()),
          button,
        ],
      ),
    ],
  );
}

/// Who what you post goes to GitHub as, beside the button that posts it: the
/// face of [login] there, from [url], and what stands by it, [label], cut short
/// with … where it doesn't fit.
class GoesAs extends StatelessWidget {
  const GoesAs({
    super.key,
    required this.login,
    required this.url,
    required this.label,
  });

  final String login;
  final String? url;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 7,
    children: [
      GitHubFace(login: login, url: url, size: 18),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: Palette.of(context).ink3),
        ),
      ),
    ],
  );
}

/// The room a part of Post's card keeps from its sides past its rows'
/// grounds ([PostSheet.body]).
class PostInset extends StatelessWidget {
  const PostInset({super.key, required this.child});

  final Widget child;

  /// That room, and how far in from the card's edge a row's ground stands.
  static const side = 8.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: side),
    child: child,
  );
}

/// How Post's card stands (design page 145's `.pc`), on the page's ground in
/// the light theme and the surface's in the dark, and the phone's sheet: its
/// title, over its [body], which scrolls, or what [waits] there; and at its
/// foot, under a line, whole whatever the room (L686), [why] it stays, with
/// what reads it again, whether its [words] name your folder, and who it goes
/// [as] beside its [button].
class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.glyph,
    required this.title,
    required this.close,
    required this.scroll,
    required this.waits,
    required this.body,
    required this.why,
    required this.onAgain,
    required this.words,
    required this.as,
    required this.button,
  });

  final GlyphData glyph;
  final String title;
  final VoidCallback close;
  final ScrollController? scroll;
  final Widget? waits;
  final List<Widget> Function(double room) body;
  final String? why;
  final VoidCallback? onAgain;
  final String words;
  final ({String login, String? url, String label})? as;
  final Widget Function(bool tall) button;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final as = this.as;
    return BoxSheet(
      width: PostSheet.width,
      padding: EdgeInsets.zero,
      phoneSides: SheetSizes.side - PostInset.side,
      onPage: Theme.of(context).brightness == Brightness.light,
      line: palette.line2,
      child: GiveWay(
        fills: false,
        top: phone
            ? OverBox(
                gap: 12,
                child: PostInset(
                  child: SheetHead(glyph: glyph, title: title),
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 9, 9, 9),
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: RouteTitle(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                    IconButtonGhost(
                      glyph: Glyphs.x,
                      label: 'Close',
                      small: false,
                      color: palette.ink3,
                      onPressed: close,
                    ),
                  ],
                ),
              ),
        body:
            waits ??
            LayoutBuilder(
              builder: (context, room) => SingleChildScrollView(
                controller: scroll ?? Popover.scrollOf(context),
                padding: phone
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(horizontal: PostInset.side),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: phone ? 12 : 10,
                  children: body(room.maxHeight),
                ),
              ),
            ),
        foot: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // The room over them, and under their line, gives way before
              // they do, and the line goes while the box has all the room.
              Flexible(child: SizedBox(height: BoxHasAll.of(context) ? 2 : 12)),
              Flexible(
                child: BoxHasAll.of(context)
                    ? const SizedBox.shrink()
                    : Container(
                        decoration: BoxDecoration(
                          border: PixelBorder.of(
                            context,
                            top: BorderSide(color: palette.line),
                          ),
                        ),
                        child: SizedBox(height: phone ? 12 : 10),
                      ),
              ),
              Padding(
                padding: phone
                    ? const EdgeInsets.symmetric(horizontal: PostInset.side)
                    : const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: PostFoot(
                  why: why,
                  onAgain: onAgain,
                  words: words,
                  as: as == null
                      ? null
                      : GoesAs(login: as.login, url: as.url, label: as.label),
                  button: button(phone),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sheet that posts a note as an issue on GitHub: its [glyph] and its
/// [title], then its [body] in the room there is, which
/// scrolls between its head and its [buttons], as the phone's keyboard takes
/// the room under it, or what stands there while it [waits]; then, once
/// [words], those it sends, name a folder on your computer, that they do
/// ([NamesYourFolder]); then its buttons, [gap] under it all, whole whatever
/// the room (L686).
class PostFrame extends StatelessWidget {
  const PostFrame({
    super.key,
    required this.width,
    required this.glyph,
    required this.title,
    this.waits,
    required this.body,
    required this.words,
    this.gap = 12,
    required this.buttons,
  });

  final double width;
  final GlyphData glyph;
  final String title;
  final Widget? waits;

  /// What it holds, in a view [room] tall.
  final List<Widget> Function(double room) body;
  final String words;
  final double gap;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => BoxSheet(
    width: width,
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    child: GiveWay(
      fills: false,
      top: OverBox(
        gap: 12,
        child: SheetHead(glyph: glyph, title: title),
      ),
      body:
          waits ??
          LayoutBuilder(
            builder: (context, room) => SingleChildScrollView(
              controller: Popover.scrollOf(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: body(room.maxHeight),
              ),
            ),
          ),
      foot: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // The room over them gives way before they do.
            Flexible(child: SizedBox(height: BoxHasAll.of(context) ? 2 : gap)),
            NamesYourFolder(words: words, gap: 12),
            FootButtons(children: buttons),
          ],
        ),
      ),
    ),
  );
}

/// A comment on lines Post sends, or a [reply] to one of GitHub's threads, as
/// its line on the card has it.
class _PostItem {
  _PostItem.of(ReviewPostComment comment)
    : key = comment.note ?? comment.id ?? (comment.path, comment.line),
      goes = (
        note: comment.note,
        path: comment.path,
        lines: switch (comment.line) {
          final line? => (
            file: comment.path,
            first: comment.startLine ?? line,
            last: line,
            side: comment.side,
          ),
          null => null,
        },
      ),
      line = comment.line,
      first = comment.startLine ?? comment.line,
      body = comment.body,
      reply = false,
      touched = comment.touched && !comment.moved,
      why = switch (comment) {
        ReviewPostComment(moved: true) => itsLinesChanged,
        ReviewPostComment(outside: true, shown: (:final first, :final last)) =>
          suggestionCut(first, last),
        ReviewPostComment(outside: true) =>
          '$nearAChange: this one stays a draft',
        _ => null,
      };

  _PostItem.ofReply(ReviewPostReply answer)
    : key = answer.note,
      goes = (note: answer.note, path: answer.path, lines: null),
      line = answer.line,
      first = answer.line,
      body = answer.body,
      reply = true,
      touched = false,
      why = null;

  /// Its thread's note, else its id on GitHub.
  final Object key;
  final PostGoes goes;

  /// Its last line, and its first; none for one on the whole file, or on lines
  /// that aren't there any more.
  final int? line;
  final int? first;
  final String body;
  final bool reply;

  /// Whether a later commit changes its file.
  final bool touched;

  /// Why it can't go: its lines changed since it was written, which stops
  /// Post; or GitHub shows none of them, or only some of a suggestion's, so
  /// that it stays a draft as the rest goes (A723). Null for one that goes.
  final String? why;

  /// Its lines, as `58–60`.
  String get lines => switch ((first, line)) {
    (final first?, final last?) => first == last ? '$last' : '$first–$last',
    _ => '',
  };
}

/// A file with what Post sends on it.
typedef _PostFile = ({String path, List<_PostItem> items});

/// What [sheet] sends, by its files, in the order the server has them, each
/// file's comments and replies down its lines: what can't go before all else,
/// its file first (review.md, *Post review, from its button*).
List<_PostFile> _postFilesOf(ReviewPostSheet sheet) {
  final files = <String, List<_PostItem>>{};
  for (final item in [
    for (final comment in sheet.review.comments) _PostItem.of(comment),
    for (final reply in sheet.replies) _PostItem.ofReply(reply),
  ]) {
    files.putIfAbsent(item.goes.path, () => []).add(item);
  }
  int last(_PostItem item) => item.why == null ? 1 : 0;
  for (final items in files.values) {
    mergeSort(
      items,
      compare: (one, other) {
        final stays = last(one).compareTo(last(other));
        if (stays != 0) return stays;
        return switch ((one.first, other.first)) {
          (final one?, final other?) => one.compareTo(other),
          (null, null) => 0,
          (null, _) => 1,
          (_, null) => -1,
        };
      },
    );
  }
  final listed = [
    for (final MapEntry(key: path, value: items) in files.entries)
      (path: path, items: items),
  ];
  mergeSort(
    listed,
    compare: (one, other) =>
        last(one.items.first).compareTo(last(other.items.first)),
  );
  return listed;
}

/// What Post sends, on its card (design page 145's `.fl` and `.ls`): each of
/// [files] by its name, its folders giving way first, and how many of each it
/// has, then a line for each. A click on one picks it ([onPick]), and it stays
/// lit, [picked]; ↓ and ↑ then pick the next and the one before. By the
/// keyboard it's a list, where Enter picks ([KeyList]).
class _PostFiles extends HookWidget {
  const _PostFiles({
    required this.files,
    required this.picked,
    required this.onPick,
  });

  final List<_PostFile> files;
  final Object? picked;
  final ValueChanged<_PostItem> onPick;

  /// The least room its lines' numbers take, and what follows it.
  static const _numbers = 46.0;
  static const _gap = 8.0;

  static final _mono = TextStyle(
    fontFamily: Fonts.mono,
    fontFamilyFallback: Fonts.fallback,
    fontSize: 11.5,
    height: 19 / 11.5,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final node = useFocusNode(
      debugLabel: "Post's comments",
      skipTraversal: true,
    );
    final items = [for (final file in files) ...file.items];
    void pick(_PostItem item) {
      onPick(item);
      // The arrows go on from it, over what the code took them for.
      if (!phone && node.context != null) node.requestFocus();
    }

    KeyEventResult step(FocusNode node, KeyEvent event) {
      final by = switch (event.logicalKey) {
        LogicalKeyboardKey.arrowDown => 1,
        LogicalKeyboardKey.arrowUp => -1,
        _ => null,
      };
      final keyboard = HardwareKeyboard.instance;
      if (by == null ||
          event is KeyUpEvent ||
          !node.hasPrimaryFocus ||
          keyboard.isControlPressed ||
          keyboard.isAltPressed ||
          keyboard.isMetaPressed ||
          keyboard.isShiftPressed) {
        return KeyEventResult.ignored;
      }
      final at = items.indexWhere((item) => item.key == picked);
      final to = at < 0 ? 0 : at + by;
      if (to >= 0 && to < items.length) pick(items[to]);
      return KeyEventResult.handled;
    }

    final numbers = items.fold(
      _numbers,
      (wide, item) =>
          math.max(wide, lineWidthOf(context, item.lines, style: _mono)),
    );
    return Focus(
      focusNode: node,
      includeSemantics: false,
      onKeyEvent: step,
      child: KeyList.whole(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            for (final file in files)
              Column(
                key: ValueKey(file.path),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 2,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PostInset.side,
                      4,
                      PostInset.side,
                      4,
                    ),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: FileName(
                            name: fileNameOf(file.path),
                            folder: switch (parentOf(file.path)) {
                              '' => null,
                              final folder => folder,
                            },
                            ink: palette.ink,
                          ),
                        ),
                        Text(
                          _countOf(file.items),
                          style: TextStyle(fontSize: 11.5, color: palette.ink3),
                        ),
                      ],
                    ),
                  ),
                  for (final item in file.items)
                    _PostLine(
                      key: ValueKey(item.key),
                      item: item,
                      numbers: numbers,
                      picked: item.key == picked,
                      onTap: () => pick(item),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// How many comments [items] are, and how many replies.
  static String _countOf(List<_PostItem> items) {
    final replies = items.where((item) => item.reply).length;
    final comments = items.length - replies;
    return [
      if (comments > 0) countLabel(comments, 'comment'),
      if (replies > 0) countLabel(replies, 'reply', 'replies'),
    ].join(', ');
  }
}

/// A comment or a reply on Post's card (design page 145's `.pl`): its lines,
/// then its words' first two lines; over them why it can't go, or under them,
/// faint, that its file changed since. Its ground is lit while it's [picked],
/// when it comes in sight.
class _PostLine extends HookWidget {
  const _PostLine({
    super.key,
    required this.item,
    required this.numbers,
    required this.picked,
    required this.onTap,
  });

  final _PostItem item;
  final double numbers;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final small = TextStyle(
      fontSize: FontSizes.xs,
      height: 17 / FontSizes.xs,
      color: palette.ink3,
    );
    final was = useRef(picked);
    useEffect(() {
      final comes = picked && !was.value;
      was.value = picked;
      if (!comes) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) KeptInSight.show(context);
      });
      return null;
    }, [picked]);
    return ListRowGround(
      padding: const EdgeInsets.symmetric(
        horizontal: PostInset.side,
        vertical: 7,
      ),
      selected: picked,
      ground: picked ? palette.ink.withValues(alpha: .07) : null,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _PostFiles._gap,
        children: [
          SizedBox(
            width: numbers,
            child: Text(
              item.lines,
              maxLines: 1,
              softWrap: false,
              style: _PostFiles._mono.copyWith(
                color: picked ? palette.ink : palette.ink3,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.why case final why?)
                  Text(why, style: small.copyWith(color: palette.negative)),
                MessageLine(
                  item.body,
                  onGitHub: true,
                  lead: item.reply ? 'Reply · ' : '',
                  leadStyle: TextStyle(color: palette.ink3),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 19 / 13,
                    color: palette.ink,
                  ),
                ),
                if (item.touched) Text('Its file changed since', style: small),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The key Post's summary for PR review [page] is kept by, among the
/// message boxes' words.
KeptBox postSummaryKey(PageId page) =>
    PlaceBox(DraftPlace.page(page, 'summary'));
