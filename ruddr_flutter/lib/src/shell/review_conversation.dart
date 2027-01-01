import 'dart:async';

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart' show ChatId;
import '../model/count_label.dart';
import '../model/file_names.dart';
import '../model/page.dart' show PageEntry, PageEntryKind, PageId;
import '../model/picture.dart' show InGitHubWords;
import '../model/project.dart' show ProjectId;
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/follows_foot.dart';
import '../widgets/github_face.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/in_column.dart';
import '../widgets/pending_dim.dart';
import '../widgets/toast.dart' show ToastsKeepClear;
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/reported.dart';
import '../widgets/shown_fade.dart';
import '../widgets/still_list.dart' show StillRow;
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import 'card_in_code.dart' show BoxesCarried;
import 'chat_avatar.dart' show FaceOf;
import 'chat_draws.dart' show drawnOf;
import 'composer.dart' show composerDraftsProvider, sendsFrom;
import 'decision_text.dart';
import 'decisions_state.dart' show agentNameProvider;
import 'github_row.dart' show commentWho;
import 'on_its_way.dart' show ViewReading, WaitsFor;
import 'draft_in_place.dart' show draftEditsProvider;
import 'issue_glance.dart'
    show
        IssueBox,
        IssueReplyCard,
        PullTalk,
        issueBoxSideOf,
        issueBoxSideProvider,
        pullAnswersProvider,
        replyPostProvider,
        useIssueReplyEdit;
import 'issue_phone.dart' show IssueFoot, PullFoot;
import 'message_fold.dart' show FoldsOf;
import 'message_text.dart'
    show SaidOnGitHub, SuggestedLines, messageWordsOf, suggestionFence;
import 'page_pane.dart'
    show
        GitHubThreadTick,
        PageDraftInPlace,
        pageDraftBox,
        replyDraft,
        useNoteDraftEdit;
import 'pages_state.dart'
    show agentPageProvider, noteOnItsWay, pageViewProvider;
import 'review_history.dart' show HistoryMark, HistoryMarkKind;
import 'review_left.dart' show cardLandsAt;
import 'review_post.dart';
import 'review_state.dart';
import 'thread_says.dart' show resolvedHereLabel, resolvedLabel;
import 'review_threads.dart'
    show
        ReviewThread,
        gitHubThreadKey,
        reviewScopedThreadsProvider,
        reviewThreadOpen,
        suggestedLinesOf;
import 'kept_sends.dart' show keptSendsProvider;
import 'margin.dart' show OwnClick;
import 'send_to.dart' show ToReviewSummary;
import 'thread_landing.dart' show CardRing;
import 'time.dart';

// A PR's Conversation (S258; review.md, *The list*: "Conversation is the
// PR's own, as GitHub keeps it: its description, its people's comments and
// reviews, and its pushes, each comment on lines linking to its thread, the
// answers to it under it (A749; design page 148, B).
// Your review waits at its foot, its summary drafted by the coordinator,
// until Post review"), in the code's place, as round 4's `.cnv` draws it.

/// How wide Conversation's items stand at the most on the desktop (round 4's
/// `.cnv-b`).
const conversationWidth = 760.0;

/// The room round the box you write in there as it's kept in sight.
const _roundBox = EdgeInsets.symmetric(vertical: 8);

/// Takes [scroll], the list the box of a new note on review [page] itself
/// stands first in, to its top as Note opens the box, while the list is
/// [here], from wherever it stood, as a landing does ([jumpThenGlide]):
/// from the click itself, so that the first frame draws them both on their
/// way, and under reduced motion both there. The box, [open], takes [focus]
/// once the list is there, so that its field's own reveal never takes the
/// list elsewhere (A159).
void useNoteBoxAtTop(
  WidgetRef ref,
  PageId page, {
  required ScrollController scroll,
  required bool here,
  required bool open,
  required FocusNode? focus,
  required bool Function(ReviewNoteBox card) stands,
}) {
  final context = useContext();
  final stays = useRef(open)..value = open;
  final landing = useRef(false);
  void focuses() {
    if (!context.mounted || !stays.value) return;
    // One you'd begun, open again as the review shows, takes none (A533).
    if (ref.read(reviewCardProvider(page)) case ReviewNoteBox(again: true)) {
      return;
    }
    focus?.requestFocus();
  }

  bool standsHere(ReviewCard? card) => card is ReviewNoteBox && stands(card);
  ref.listen(reviewCardProvider(page), (was, now) {
    if (!here || standsHere(was) || !standsHere(now) || !scroll.hasClients) {
      return;
    }
    final position = scroll.position;
    final top = position.minScrollExtent;
    if (position.pixels <= top) return;
    landing.value = true;
    jumpThenGlide(position, top, Motion.of(context).medium).then((_) {
      landing.value = false;
      focuses();
    });
  });
  useEffect(() {
    if (open && !landing.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => focuses());
    }
    return null;
  }, [open]);
}

/// [review]'s Conversation, a PR's, in the code's place (round 4's `.cnv`):
/// what stands at its [top], the threads on the review itself and Note's
/// box (review.md, *Note*: "its thread stands at the top of Conversation");
/// then its items, oldest first, on one line ([ReviewTalkItem]); then your
/// comment that waits for Post ([IssueReplyCard]), and your review, while it
/// holds anything ([YourReviewCard]; pr-comment/p1 A). Under all of it, always
/// in sight, an issue's box, for a comment of your own there (A784; design page
/// 153; [IssueBox]), one line on the phone ([PullFoot]). What you keep there
/// takes the view to it, as in every thread ([FollowsFoot]). A review's link to one of GitHub's threads
/// opens it, [onThread] (A197); what says that answers came goes to the first
/// of them, which rings as a card does that a chat goes back to
/// ([CardRing]; A749). It scrolls as every list does,
/// its wheel gliding, built only as far as it shows, what comes opening in
/// at its place and what goes folding away (motion.md, *Lists*). Each of
/// [top] needs a key of its own.
class ReviewConversation extends HookConsumerWidget {
  const ReviewConversation({
    super.key,
    required this.review,
    this.top = const [],
    this.noting = false,
    this.newNoteFocus,
    this.onThread,
    this.onNoted,
    this.over,
    this.comes = false,
    this.stopped = false,
  });

  final Review review;
  final List<Widget> top;

  /// What stands over all of it, as the review's list in one line where it's
  /// folded away, or its steps while it's read (design page 138's
  /// `#narrow`): what you read stays where it is as that changes.
  final Widget? over;

  /// Whether what GitHub says of the PR is still on its way: Ruddr's face
  /// stands where it will, unless its reading [stopped], as a step failed.
  final bool comes;
  final bool stopped;

  /// Whether a new note's box stands first in [top], and what takes the
  /// focus in it, once its list is at its top ([useNoteBoxAtTop]).
  final bool noting;
  final FocusNode? newNoteFocus;
  final ValueChanged<ReviewGitHubThread>? onThread;

  /// The box at its foot sent a note on the review itself, whose thread shows
  /// then ([IssueBox.onNoted]).
  final ValueChanged<String>? onNoted;

  /// The room between its parts (round 4's `.cnv-b`).
  static const gap = 14.0;

  /// The room round the box at its foot on the desktop (design page 153's
  /// `.ibx`), and what's left there while you edit your comment where it waits.
  static const _roundFoot = EdgeInsets.fromLTRB(28, 8, 28, 16);
  static const _noFoot = SizedBox(height: 14);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final scroll = useWheelGlideController();
    useNoteBoxAtTop(
      ref,
      review.page,
      scroll: scroll,
      here: true,
      open: noting,
      focus: newNoteFocus,
      stands: (card) => card.onItself,
    );
    final talk = review.github?.conversation ?? const <TalkStanding>[];
    final keys = talkKeysOf([for (final item in talk) item.talk]);
    // Where each answer in it stands, by its comment's id on GitHub, and the
    // one a line went to, ringed for a moment.
    final rows = useMemoized(GlideRows.new);
    final answers = useMemoized(() => <int, GlobalKey>{});
    GlobalKey answerOf(int id) => answers.putIfAbsent(id, GlobalKey.new);
    final ringed = useState<int?>(null);
    final holds = Motion.of(context).short + Motion.holdFor;
    useEffect(() {
      if (ringed.value == null) return null;
      return Timer(holds, () => ringed.value = null).cancel;
    }, [ringed.value]);
    Future<void> goToAnswer(int id) async {
      final card = talk.indexWhere(
        (item) => item.threads.any(
          (thread) => thread.answers.any((answer) => answer.id == id),
        ),
      );
      if (card < 0) return;
      ringed.value = null;
      RenderBox? stands() =>
          answerOf(id).currentContext?.findRenderObject() as RenderBox?;
      // The list builds what shows: its card first, where it's far.
      if (stands() == null) {
        await rows.goTo(ValueKey(keys[card]), under: gap);
        if (!context.mounted) return;
      }
      final answer = stands();
      if (answer == null || !scroll.hasClients) return;
      final position = scroll.position;
      final at = RenderAbstractViewport.of(answer).getOffsetToReveal(answer, 0);
      await jumpThenGlide(
        position,
        clampDouble(
          at.offset -
              cardLandsAt(
                answer.size.height,
                tall: position.viewportDimension,
                under: gap,
              ),
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
        Motion.of(context).medium,
      );
      if (context.mounted) ringed.value = id;
    }

    // Each part at most as wide as round 4's `.cnv-b`, at its start; the
    // phone's as wide as its screen, or a tablet's column in its middle, as a
    // chat's messages are (A655, L724).
    Widget part(Key key, Widget child) => KeyedSubtree(
      key: key,
      child: phone
          ? InColumn(child: child)
          : Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: conversationWidth),
                child: child,
              ),
            ),
    );
    // What it reads fades in as it comes, whole, under what stands over it.
    final long = Motion.of(context).long;
    final shows = useAnimationController(
      duration: long,
      initialValue: comes ? 0 : 1,
    );
    shows.duration = long;
    final fades = useMemoized(() => Motion.curved(shows), [shows]);
    useEffect(() => fades.dispose, [fades]);
    final came = useRef(!comes);
    final comesNow = !comes && !came.value;
    useEffect(() {
      came.value = !comes;
      if (!comes) shows.forward();
      return null;
    }, [comes]);
    Widget fading(Key key, Widget child) =>
        part(key, FadeTransition(opacity: fades, child: child));
    final over = this.over;
    // What you answer in it, once it's in: your comment that waits for Post,
    // and the box, which isn't drawn while you edit that where it stands.
    final pull = comes ? null : pullTalkOf(ref, review);
    final written = pull == null
        ? null
        : ref.watch(pullAnswersProvider(pull.box)).value;
    final editing = useIssueReplyEdit(
      ref,
      pull?.project ?? const ProjectId(0),
      written,
      repository: pull?.repository,
    );
    // As you pressed it, while a Post of it is on its way.
    final reply = pull == null
        ? null
        : ref.watch(replyPostProvider(pull.box)).shown(written?.reply);
    // Whether the box writes a note, whose thread opens over the talk: only a
    // comment takes the view down to it.
    final writesNote =
        pull != null &&
        issueBoxSideOf(
              ref.watch(issueBoxSideProvider(pull.box)),
              written,
              written: ref.watch(
                composerDraftsProvider.select(
                  (all) => (all[pull.box] ?? '').trim().isNotEmpty,
                ),
              ),
            ) ==
            ReviewBox.note;
    // Your review comes once it holds something of yours (pr-comment/p1 A).
    final page = ref.watch(pageViewProvider(review.page)).value;
    final yours =
        !comes &&
        ReviewToPost.of(review, page?.thread ?? const <PageEntry>[]).waits;
    final talked = [
      if (!comes) ...[
        for (final (at, item) in talk.indexed)
          fading(
            ValueKey(keys[at]),
            SaidOnGitHub(
              repository: review.repository,
              at: InGitHubWords.at(item.talk.url),
              child: FoldsOf(
                comment: (review.page, keys[at]),
                child: ReviewTalkItem(
                  item: item,
                  review: review,
                  onThread: onThread,
                  onAnswer: (id) => unawaited(goToAnswer(id)),
                  answerOf: answerOf,
                  ringed: ringed.value,
                  // Its part of the one line its items stand on.
                  line: OnTalkLine.lineAt(at, talk.length),
                ),
              ),
            ),
          ),
        if ((pull, written, reply) case (
          final pull?,
          final written?,
          final reply?,
        ))
          fading(
            const ValueKey('reply'),
            SaidOnGitHub(
              repository: pull.repository,
              child: IssueReplyCard(
                project: pull.project,
                issue: written,
                reply: reply,
                pull: pull,
              ),
            ),
          ),
        if (yours)
          fading(
            const ValueKey('yours'),
            SaidOnGitHub(
              repository: review.repository,
              child: YourReviewCard(review: review),
            ),
          ),
      ],
    ];
    // What came in it since it was first read, with what you wrote for it, which
    // its foot follows: not what it opens with, your review among it, which is
    // known once its page's thread is.
    final opened = useRef<int?>(null);
    if (!comes &&
        review.github != null &&
        page != null &&
        (pull == null || written != null)) {
      opened.value ??= talked.length;
    }
    final foot = pull == null
        ? null
        : editing
        ? _noFoot
        : FadeTransition(
            opacity: fades,
            child: phone
                ? InColumn(
                    around: IssueFoot.side,
                    child: PullFoot(
                      pull: pull,
                      answers: written,
                      onNoted: (note) => onNoted?.call(note),
                    ),
                  )
                : Padding(
                    padding: _roundFoot,
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: conversationWidth,
                        ),
                        child: ToastsKeepClear(
                          child: IssueBox(
                            project: pull.project,
                            number: pull.number,
                            issue: written,
                            pull: pull,
                            onNoted: onNoted,
                          ),
                        ),
                      ),
                    ),
                  ),
          );
    return Semantics(
      container: true,
      label: 'Conversation',
      child: ColoredBox(
        color: palette.page,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: WaitsFor(
                wait: comes && !stopped
                    ? const ViewReading('Reading the conversation')
                    : null,
                rises: true,
                builder: (_) => LayoutBuilder(
                  builder: (_, room) => FollowsFoot.slivers(
                    controller: scroll,
                    entries: opened.value == null
                        ? 0
                        : talked.length - opened.value!,
                    sends: pull == null || writesNote
                        ? null
                        : sendsFrom(ref, pull.box),
                    said: {if (reply != null) ('reply', reply.at)},
                    padding: phone
                        ? const EdgeInsets.fromLTRB(14, 0, 14, 24)
                        : const EdgeInsets.fromLTRB(28, 2, 28, 28),
                    slivers: [
                      GlideList(
                        rows: rows,
                        gap: gap,
                        // Note's box, a thread's and your review's stay built
                        // as they scroll away while they hold the focus.
                        keepsAlive: true,
                        // An answer opens in under the comment it answers, over
                        // what you read by then, in the same card too
                        // ([StillRow]; A749).
                        holdsSight: true,
                        holdsUnder: const ValueKey('over'),
                        whole: comesNow
                            ? {for (final each in talked) each.key!}
                            : const {},
                        children: [
                          if (over != null) part(const ValueKey('over'), over),
                          for (final each in top)
                            part(
                              each.key ?? ValueKey(each),
                              BoxesCarried(
                                covered: () => _roundBox,
                                view: room.maxHeight,
                                child: each,
                              ),
                            ),
                          ...talked,
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ?foot,
          ],
        ),
      ),
    );
  }
}

/// What you answer at the foot of [review]'s Conversation (A784): its pull
/// request, of its own repository, in the project its page is in; null for a
/// review of none, for one that closed, whose Conversation stays on GitHub
/// (review/p7 A), and until its page is known.
PullTalk? pullTalkOf(WidgetRef ref, Review review) {
  final (:project, :chat) = ref.watch(
    agentPageProvider(
      review.page,
    ).select((row) => (project: row?.project, chat: row?.chat)),
  );
  return switch ((project, review.pull)) {
    (final project?, (:final repository, :final number))
        when review.closed == null =>
      PullTalk(
        project: project,
        repository: repository,
        number: number,
        page: review.page,
        chat: chat,
      ),
    _ => null,
  };
}

/// Each of [talk]'s items' keys in Conversation's list: what it is, by
/// whom, when, its address and its commits, numbered among any the same,
/// as two force pushes of one second, which GitHub gives no address.
List<Object> talkKeysOf(List<ReviewTalk> talk) {
  final seen = <Object, int>{};
  final keys = <Object>[];
  for (final item in talk) {
    final what = (
      'talk',
      item.kind,
      item.at,
      item.who,
      item.url,
      item.commits.join(' '),
    );
    keys.add((what, seen.update(what, (n) => n + 1, ifAbsent: () => 0)));
  }
  return keys;
}

/// Where the line an item of Conversation stands on runs through it, from
/// its face's middle or its icon's: none for an item alone, down from it
/// for the first, up to it for the last, through it for the rest.
enum TalkLine { none, below, above, through }

/// One item of a PR's Conversation (round 4's `.ev`): its description, a
/// comment or a review as a card beside its author's face, who and what
/// they did and when, a review's verdict tagged, over its words, drawn as
/// a thread's are, then its threads on lines ([_ThreadsSaid]), a link to each
/// (`.cnv-ln`), [onThread], what others say in it whole under that; a push or
/// a force push as a line (`.ev.sm`), its icon on the line, who pushed which
/// commits, or how many and which a force push replaced, and when at its end;
/// and answers alone that came to comments above as a line too (A749; design
/// page 148's `.evs`), who answered how many, a click on which goes to the
/// first, [onAnswer]. A review that says more says so under its words, in its
/// card.
class ReviewTalkItem extends HookConsumerWidget {
  const ReviewTalkItem({
    super.key,
    required this.item,
    required this.review,
    required this.onThread,
    required this.onAnswer,
    required this.answerOf,
    required this.ringed,
    this.line = TalkLine.none,
  });

  final TalkStanding item;
  final Review review;
  final ValueChanged<ReviewGitHubThread>? onThread;

  /// Goes to an answer in Conversation, by its comment's id on GitHub.
  final ValueChanged<int> onAnswer;

  /// The key each answer stands by, and the one that's ringed; none for none.
  final GlobalKey Function(int id) answerOf;
  final int? ringed;

  /// Its part of the line Conversation's items stand on, behind its face
  /// or its icon, across the room over it to the item before.
  final TalkLine line;

  /// Where its face's middle stands, and its icon's, down from its top.
  static const middle = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      OnTalkLine(line: line, child: _itemOf(context, ref));

  Widget _itemOf(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // Its own time and each answer's are said again as the first of them
    // changes.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelsChange([
        item.at,
        for (final thread in item.threads)
          for (final answer in thread.answers) answer.at,
      ], now),
    );
    final talk = item.talk;
    final day = stampLabel(item.at, now, Hours.of(context));
    final login = talk.who;
    final yours = login != null && (review.github?.isYou(login) ?? false);
    final who = login == null ? null : commentWho(login, yours: yours);
    final mono = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      color: palette.ink2,
    );
    final answered = countLabel(item.answered.length, 'comment');
    final goes = switch (item.first) {
      final first? => () => onAnswer(first),
      null => null,
    };
    switch (talk.kind) {
      case ReviewTalkKind.review when item.line:
        return _Goes(
          onTap: goes,
          child: _TalkRow(
            mark: _onLine(palette, Glyphs.thread),
            words: [
              TextSpan(text: [?who, 'replied to $answered, above'].join(' ')),
            ],
            day: day,
          ),
        );
      case ReviewTalkKind.push || ReviewTalkKind.forcePush:
        final force = talk.kind == ReviewTalkKind.forcePush;
        // A force push, the dashed hollow ring History draws where one
        // replaced commits (round 4's `.tdot.fp`; review.md, *Commits*),
        // names those it replaced (S374), once GitHub says them.
        final commits = force ? talk.replaced : talk.commits;
        String counted(int count) => countLabel(count, 'commit');
        final did = switch ((force, commits.length)) {
          (true, 0) => 'force-pushed',
          (true, final count) => 'force-pushed: ${counted(count)} replaced',
          (false, final count) => 'pushed ${counted(count)}',
        };
        return _TalkRow(
          mark: force
              ? const HistoryMark(kind: HistoryMarkKind.push)
              : _onLine(palette, Glyphs.commit),
          words: [
            TextSpan(text: [?who, did].join(' ')),
            for (final sha in commits) ...[
              const TextSpan(text: ' '),
              TextSpan(text: shortSha(sha), style: mono),
            ],
          ],
          day: day,
        );
      case ReviewTalkKind.description ||
          ReviewTalkKind.comment ||
          ReviewTalkKind.review:
        // An answer whose comment's review isn't here says what it is.
        final did = switch (talk.kind) {
          ReviewTalkKind.description => 'opened it',
          ReviewTalkKind.review when talk.answers => 'replied',
          ReviewTalkKind.review => 'reviewed',
          _ => 'commented',
        };
        return StillRow(
          child: TalkCard(
            face: GitHubFace(login: login ?? '', url: talk.avatarUrl),
            who: login ?? '',
            yours: yours,
            did: did,
            at: item.at,
            now: now,
            tag: talk.answers ? null : talk.state?.label,
            body: DecisionText(talk.body?.trim() ?? ''),
            blank: (talk.body?.trim() ?? '').isEmpty,
            after: [
              if (item.answered.isNotEmpty)
                _Goes(
                  onTap: goes,
                  child: _RepliedAbove('Replied to $answered, above'),
                ),
              if (item.threads.isNotEmpty)
                _ThreadsSaid(
                  threads: item.threads,
                  review: review,
                  now: now,
                  onThread: onThread,
                  answerOf: answerOf,
                  ringed: ringed,
                ),
            ],
          ),
        );
    }
  }

  /// [glyph] on the one line its items stand on, whose ground it cuts.
  static Widget _onLine(Palette palette, GlyphData glyph) => ColoredBox(
    color: palette.page,
    child: Glyph(glyph, size: 14, color: palette.ink3),
  );
}

/// [child], a line of a Conversation's, which a click on takes to what it
/// says, [onTap]; with none, itself alone.
class _Goes extends StatelessWidget {
  const _Goes({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    if (onTap == null) return child;
    return TouchTarget(
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// That a review with more to say also answers comments above, [says], as a
/// line under its words, in its card (A749).
class _RepliedAbove extends StatelessWidget {
  const _RepliedAbove(this.says);

  final String says;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      spacing: 8,
      children: [
        Glyph(Glyphs.thread, size: 14, color: palette.ink3),
        Expanded(
          child: Text(
            says,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: palette.ink3),
          ),
        ),
      ],
    );
  }
}

/// An item of Conversation as one line (round 4's `.ev.sm`): its [mark] on
/// the line its items stand on, its [words], cut short at the room they
/// have, and its [day] at its end.
class _TalkRow extends StatelessWidget {
  const _TalkRow({required this.mark, required this.words, required this.day});

  final Widget mark;
  final List<InlineSpan> words;
  final String day;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 12.5, color: Palette.of(context).ink3);
    return Row(
      spacing: 12,
      children: [
        SizedBox(width: 24, child: Center(child: mark)),
        Expanded(
          child: WholeLine(
            child: Text.rich(
              TextSpan(children: words),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ),
        Text(day, style: style),
      ],
    );
  }
}

/// A review's [threads] on lines in its card in Conversation (A749; design
/// page 148, B): each a link that opens it, [onThread], an outdated one in
/// its file's pile (A197); under it what its review says there where that's
/// another's, whole; then each answer to it, its author's face beside it,
/// another's whole ([_Answer]) and yours one line that opens the thread
/// ([_YourAnswer]), the one [ringed] in its ring. An answer that comes opens in
/// under the last (motion.md, *Lists*), and what you read under it stays where
/// it stands ([StillRow]).
class _ThreadsSaid extends StatelessWidget {
  const _ThreadsSaid({
    required this.threads,
    required this.review,
    required this.now,
    required this.onThread,
    required this.answerOf,
    required this.ringed,
  });

  final List<ThreadStanding> threads;
  final Review review;
  final DateTime now;
  final ValueChanged<ReviewGitHubThread>? onThread;
  final GlobalKey Function(int id) answerOf;
  final int? ringed;

  /// What opens [thread]; null where nothing does.
  VoidCallback? _opening(ReviewGitHubThread thread) => switch (onThread) {
    final onThread? => () => onThread(thread),
    null => null,
  };

  /// The words of [comment], one of [thread]'s, as the thread draws them, a
  /// suggestion among them as the change it makes to its lines.
  Widget _wordsOf(ReviewGitHubThread thread, ReviewGitHubComment comment) {
    final lines = comment.body.contains(suggestionFence)
        ? suggestedLinesOf(ReviewThread.ofGitHub(thread), review)
        : null;
    return SuggestedLines(
      text: lines?.text,
      grammar: lines?.grammar,
      child: SaidOnGitHub(
        repository: review.repository,
        at: InGitHubWords.at(comment.url),
        child: FoldsOf(
          comment: FoldsOf.onLines(review.page, comment.id),
          child: _TalkWords(DecisionText(comment.body.trim())),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GlideColumn(
    still: true,
    children: [
      for (final (at, ThreadStanding(:thread, :said, :answers))
          in threads.indexed) ...[
        // The room between a thread and the next stands in part under its
        // last words, so that none moves but by what comes in.
        Padding(
          key: ValueKey(('thread', thread.id)),
          padding: EdgeInsets.only(top: at == 0 ? 0 : 6),
          child: ThreadLink(
            page: review.page,
            thread: thread,
            first: !said.contains(thread.comments.firstOrNull),
            onTap: _opening(thread),
          ),
        ),
        for (final comment in said)
          Padding(
            key: ValueKey(('said', comment.id)),
            padding: EdgeInsets.only(top: 6, bottom: _underSaid(at)),
            child: _wordsOf(thread, comment),
          ),
        for (final (n, comment) in answers.indexed)
          Padding(
            key: ValueKey(('answer', comment.id)),
            padding: EdgeInsetsDirectional.only(
              start: 32,
              top:
                  8 -
                  (n > 0
                      ? _underAnswer(at)
                      : said.isEmpty
                      ? 0
                      : _underSaid(at)),
              bottom: _underAnswer(at),
            ),
            child: CardRing(
              on: comment.id == ringed,
              child: KeyedSubtree(
                key: answerOf(comment.id),
                child: review.github?.isYou(comment.who) ?? false
                    ? _YourAnswer(
                        comment: comment,
                        now: now,
                        onTap: _opening(thread),
                      )
                    : _Answer(
                        comment: comment,
                        now: now,
                        words: _wordsOf(thread, comment),
                      ),
              ),
            ),
          ),
      ],
    ],
  );

  /// The room under what the review says in thread [at], and under an answer
  /// there, before the next thread's own.
  double _underSaid(int at) => at == threads.length - 1 ? 0 : 6;
  double _underAnswer(int at) => at == threads.length - 1 ? 2 : 4;
}

/// An answer to a comment on lines, under it in Conversation (A749; design
/// page 148's `.und`): its author's small face beside who it is and when,
/// over its [words].
class _Answer extends StatelessWidget {
  const _Answer({
    required this.comment,
    required this.now,
    required this.words,
  });

  final ReviewGitHubComment comment;
  final DateTime now;
  final Widget words;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      GitHubFace(login: comment.who, url: comment.avatarUrl, size: 18),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [
            _WhoDid(
              who: comment.who,
              did: stampLabel(comment.at, now, Hours.of(context)),
            ),
            words,
          ],
        ),
      ),
    ],
  );
}

/// Your answer to a comment on lines, under it in Conversation (A749): your
/// small face, your name, when, and its words cut to the room one line has; a
/// click opens its thread, [onTap].
class _YourAnswer extends StatelessWidget {
  const _YourAnswer({
    required this.comment,
    required this.now,
    required this.onTap,
  });

  final ReviewGitHubComment comment;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Goes(
    onTap: onTap,
    child: Row(
      spacing: 8,
      children: [
        GitHubFace(login: comment.who, url: comment.avatarUrl, size: 18),
        Expanded(
          child: _WhoDid(
            who: commentWho(comment.who, yours: true),
            did: [
              stampLabel(comment.at, now, Hours.of(context)),
              _inOneLine(comment.body),
            ].join(' · '),
          ),
        ),
      ],
    ),
  );
}

/// [words], said on GitHub, on one line as they're read there, with none of
/// their marks or tags (L772), whatever lines and room they hold.
String _inOneLine(String words) => messageWordsOf(
  words,
  onGitHub: true,
).replaceAll(RegExp(r'\s+'), ' ').trim();

/// Who said something in a Conversation, and what they did and when, [did],
/// on one line over their words (round 4's `.ev-h`).
class _WhoDid extends StatelessWidget {
  const _WhoDid({required this.who, required this.did});

  final String who;
  final String did;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: who,
            style: TextStyle(fontWeight: FontWeight.w600, color: palette.ink),
          ),
          TextSpan(text: '  $did'),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
    );
  }
}

/// What someone said in a Conversation, [child], in its type.
class _TalkWords extends StatelessWidget {
  const _TalkWords(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: TextStyle(
      fontSize: FontSizes.m,
      height: 1.5,
      color: Palette.of(context).ink,
    ),
    child: child,
  );
}

/// [child], an item of a Conversation, with its part of the one line its
/// items stand on behind its face or its icon, [line], across the room
/// over it to the item before ([ReviewConversation.gap]): a PR's, and an
/// issue's (A432).
class OnTalkLine extends StatelessWidget {
  const OnTalkLine({super.key, required this.line, required this.child});

  final TalkLine line;
  final Widget child;

  /// Its part for the item at [at] of [count] items.
  static TalkLine lineAt(int at, int count) => count < 2
      ? TalkLine.none
      : at == 0
      ? TalkLine.below
      : at == count - 1
      ? TalkLine.above
      : TalkLine.through;

  @override
  Widget build(BuildContext context) {
    if (line == TalkLine.none) return child;
    final palette = Palette.of(context);
    const middle = ReviewTalkItem.middle;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PositionedDirectional(
          start: 11,
          top: switch (line) {
            TalkLine.below => middle,
            _ => -ReviewConversation.gap,
          },
          bottom: switch (line) {
            TalkLine.above => null,
            _ => 0,
          },
          height: line == TalkLine.above
              ? middle + ReviewConversation.gap
              : null,
          child: Container(width: 2, color: palette.line),
        ),
        child,
      ],
    );
  }
}

/// A card of a Conversation (round 4's `.ev`; design page 106's `.cv-i`):
/// its author's [face] beside it, who wrote it, [who], You for [yours], what
/// they did, [did], and when, [at], as every stamp says it ([stampLabel]), a
/// [tag] after them, as a review's verdict or an issue's
/// author's standing in the repository, then its words, [body], unless
/// they're [blank], and what stands [after] them, as a review's links to
/// its threads. A PR's description, comments and reviews, and an issue's
/// post and comments (A432), are each one.
class TalkCard extends StatelessWidget {
  const TalkCard({
    super.key,
    required this.face,
    required this.who,
    required this.yours,
    required this.did,
    required this.at,
    required this.now,
    this.tag,
    required this.body,
    this.blank = false,
    this.after = const [],
  });

  final Widget face;
  final String who;
  final bool yours;
  final String did;
  final DateTime at;
  final DateTime now;
  final String? tag;
  final Widget body;
  final bool blank;
  final List<Widget> after;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        face,
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: palette.page,
              borderRadius: BorderRadius.circular(Radii.card),
              border: Border.all(color: palette.line2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Row(
                  spacing: 7,
                  children: [
                    Flexible(
                      child: _WhoDid(
                        who: commentWho(who, yours: yours),
                        did: '$did · ${stampLabel(at, now, hours)}',
                      ),
                    ),
                    if (tag case final tag?) _Tag(tag),
                  ],
                ),
                if (!blank) _TalkWords(body),
                ...after,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A review's verdict on its card in Conversation (round 4's `.tg2`).
class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: palette.hoverRaised,
        borderRadius: BorderRadius.circular(Radii.round),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: palette.ink2)),
    );
  }
}

/// A review's link to one of its threads on lines in Conversation (round
/// 4's `.cnv-ln`): its lines, then its file's name and its first comment's
/// words, cut short, and at its end ✓, which resolves it as its card's does
/// ([GitHubThreadTick]; A787), or Resolved once GitHub resolved it (S258's
/// ruling), and Resolved here once you did here alone. A click, [onTap], opens
/// its thread (A197). Where its [first] comment's words stand whole under it,
/// it says its place alone (A749).
class ThreadLink extends ConsumerWidget {
  const ThreadLink({
    super.key,
    required this.page,
    required this.thread,
    this.first = true,
    this.onTap,
  });

  /// The review's page.
  final PageId page;
  final ReviewGitHubThread thread;
  final bool first;
  final VoidCallback? onTap;

  /// The room over and under what it holds, and how tall that is at the least,
  /// ✓'s own, so that nothing under it moves as ✓ goes.
  static const _room = 5.0;
  static final _least = IconButtonGhost.sideOf(small: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // It with your talk in it, by which it stands here.
    final held =
        ref.watch(
          reviewScopedThreadsProvider(
            page,
          ).select((placed) => placed.named(gitHubThreadKey(thread.id))),
        ) ??
        ReviewThread.ofGitHub(thread);
    final open = !thread.resolved && reviewThreadOpen(held);
    final tick = GitHubThreadTick.of(context, page, held);
    final palette = Palette.of(context);
    final at = switch ((thread.line, thread.startLine)) {
      _ when thread.outdated => 'Outdated',
      (null, _) => 'The file',
      (final line?, final start) => linesNamed(start ?? line, line),
    };
    final file = thread.path.split('/').last;
    final words = switch (thread.comments.firstOrNull) {
      final comment? when first => _inOneLine(comment.body),
      _ => null,
    };
    final onTap = this.onTap;
    final line = Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: _room),
      constraints: BoxConstraints(minHeight: _least + 2 * _room),
      decoration: ControlDecoration(color: palette.surface),
      child: Row(
        spacing: 8,
        children: [
          Glyph(Glyphs.review, size: 14, color: palette.ink3),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: at,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: palette.ink2,
                    ),
                  ),
                  TextSpan(text: '  ${[file, ?words].join(' · ')}'),
                ],
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: palette.ink3),
            ),
          ),
          CrossFade(
            alignment: Alignment.centerRight,
            child: Row(
              key: ValueKey((open, thread.resolved, tick != null)),
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (!open) ...[
                  Glyph(Glyphs.check, size: 12, color: palette.positive),
                  Text(
                    thread.resolved ? resolvedLabel : resolvedHereLabel,
                    style: TextStyle(fontSize: 12, color: palette.ink3),
                  ),
                ],
                ?tick,
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return line;
    return TouchTarget.heard(
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(onTap: onTap, child: line),
        ),
      ),
    );
  }
}

/// Your review at Conversation's foot (round 4's `.cnv-rv`; review.md,
/// *The list*: "Your review waits at its foot, its summary drafted by the
/// coordinator, until Post review"): Draft while a summary is drafted or a
/// review begun on GitHub stands, Your review, and whose words it holds;
/// its summary as drafted, else your words begun on GitHub; then how many
/// comments on lines and replies go with it, Draft comment while no summary is
/// drafted ([DraftSummaryButton]), and Post review. Drafted, its head's
/// pencil edits the draft in place, its words becoming the box that holds
/// it ([DraftInPlace]; round 4's `.th-dh`).
class YourReviewCard extends HookConsumerWidget {
  const YourReviewCard({super.key, required this.review});

  final Review review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final page = review.page;
    final view = ref.watch(pageViewProvider(page)).value;
    final thread = view?.thread ?? const <PageEntry>[];
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final toPost = ReviewToPost.of(review, thread);
    // Your review's summary's draft, from its thread's note (S258).
    final summaryNote = thread
        .where(
          (entry) =>
              entry.kind == PageEntryKind.note &&
              onReviewSummary(entry.path ?? ''),
        )
        .firstOrNull
        ?.id;
    final drafted = summaryNote == null
        ? null
        : reviewDraftsOf(thread)[summaryNote];
    // Its pencil turns its words into the box that edits them, in their
    // place (round 4's `.th-dh`; [PageDraftInPlace]).
    final note = view?.notes
        .where((note) => note.id == summaryNote)
        .firstOrNull;
    final editing =
        useNoteDraftEdit(
          ref,
          page,
          note,
          into: replyDraft(page, summaryNote ?? ''),
        ) !=
        null;

    final pending = review.github?.pending;
    final words = switch ((drafted?.words, pending?.body)) {
      (final drafted?, _) when drafted.trim().isNotEmpty => drafted.trim(),
      (_, final begun?) when begun.trim().isNotEmpty => begun.trim(),
      _ => null,
    };
    final Widget? whose = switch (drafted) {
      PageEntry(byYou: true) => const Text('as you edited it'),
      PageEntry() => DraftedBy(chat: chat, agent: agent),
      null when pending != null => const Text('begun on GitHub'),
      null => null,
    };
    final goes = [
      if (toPost.comments > 0) countLabel(toPost.comments, 'comment'),
      if (toPost.replies > 0) countLabel(toPost.replies, 'reply', 'replies'),
    ];
    final small = TextStyle(fontSize: 12.5, color: palette.ink3);
    return WaitsCard(
      title: 'Your review',
      drafted: drafted != null || pending != null,
      whose: whose,
      editing: editing,
      onEdit: switch ((note, drafted)) {
        (final note?, final drafted?) =>
          () => ref
              .read(draftEditsProvider.notifier)
              .edit(
                pageDraftBox(page, note),
                drafted.id ?? '',
                drafted.words ?? '',
              ),
        _ => null,
      },
      body: switch ((note, drafted)) {
        (final note?, final drafted?) when editing => PageDraftInPlace(
          page: page,
          note: note,
          draft: drafted,
        ),
        // Dimmed while it's on its way (A517).
        _ when words != null => PendingDim(
          on: drafted != null && noteOnItsWay(drafted),
          child: DecisionText(words),
        ),
        _ => null,
      },
      // While it's edited, its foot is the box's, Cancel and Save.
      foot: [
        if (!editing) ...[
          if (goes.isNotEmpty)
            Text('With ${namesLabel(goes)} on its lines', style: small),
          // Its buttons go to a line of their own together, where they don't
          // fit beside that, as on the phone.
          WaitsCard.footOf([
            // Its agent drafts it on your ask while nothing is drafted; the
            // head's pencil edits what is.
            if (drafted == null) DraftSummaryButton(page: page),
            PostReviewButton(page: page, small: true),
          ]),
        ],
      ],
    );
  }
}

/// What waits for Post at a Conversation's foot, where GitHub will show it
/// (round 4's `.cnv-rv`; design page 106's `.ry`): Draft while it's
/// [drafted], its [title], and whose words it holds, [whose]; [onEdit],
/// its head's pencil, which edits them; its words, [body], or, [editing], the
/// box that edits them in their place, its pencil and its trash gone from the
/// head meanwhile; then what stands at its [foot], Post among them. Your
/// review on a PR ([YourReviewCard]), and your reply to an issue (A432). In a
/// thread ([WaitsCard.inThread]; round 4's `.th-draft`), it's smaller, in the
/// thread's own width, with no title and no foot: the draft standing there,
/// and whose it is ([ThreadDraft]).
class WaitsCard extends StatelessWidget {
  const WaitsCard({
    super.key,
    required this.title,
    this.drafted = false,
    this.whose,
    this.onEdit,
    this.onDelete,
    this.deleteLabel = 'Delete',
    this.held = true,
    this.editing = false,
    this.body,
    this.foot = const [],
  });

  /// The draft in a thread, neither to edit nor to delete until it's [held],
  /// as while the server has no note it's in (A517).
  const WaitsCard.inThread({
    super.key,
    required Widget this.whose,
    required this.held,
    required this.onEdit,
    required this.onDelete,
    required this.editing,
    required this.body,
  }) : title = null,
       drafted = true,
       deleteLabel = 'Delete',
       foot = const [];

  /// None in a thread.
  final String? title;
  final bool drafted;
  final Widget? whose;
  final VoidCallback? onEdit;

  /// Whether its pencil and its trash take a press, faded while they don't, as
  /// while it's on its way to GitHub (A804).
  final bool held;

  /// Puts what waits away, its trash after the pencil; none for no trash.
  final VoidCallback? onDelete;
  final String deleteLabel;
  final bool editing;
  final Widget? body;
  final List<Widget> foot;

  /// What its pencil says.
  static const editLabel = 'Edit';

  /// [parts] at a foot's end, side by side, those that don't fit on its line
  /// under it.
  static Widget footOf(List<Widget> parts) => Wrap(
    spacing: 12,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    alignment: WrapAlignment.end,
    children: parts,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final title = this.title;
    final inThread = title == null;
    final small = TextStyle(
      fontSize: inThread ? 11 : 12.5,
      color: palette.ink3,
    );
    final whose = switch (this.whose) {
      final whose? => DefaultTextStyle.merge(
        style: small,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: whose,
      ),
      null => null,
    };
    final under = !inThread && TextSize.larger(context);
    final onEdit = this.onEdit;
    final onDelete = this.onDelete;
    final body = this.body;
    final head = Row(
      spacing: 8,
      children: [
        if (drafted) const DraftChip(),
        if (title != null)
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
        // Whose it is takes the room up to the pencil, at the end;
        // under the title where the phone's text is larger, which
        // leaves it none beside.
        if (whose != null && !under)
          Expanded(child: whose)
        else if (onEdit != null || onDelete != null)
          const Spacer(),
        // A click on either is its own, in a thread's card too.
        if (onEdit != null || onDelete != null)
          ShownFade(
            shown: !editing,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (onEdit != null)
                  OwnClick(
                    child: IconButtonGhost(
                      glyph: Glyphs.edit,
                      label: editLabel,
                      small: true,
                      onPressed: held ? onEdit : null,
                    ),
                  ),
                if (onDelete != null)
                  OwnClick(
                    child: IconButtonGhost(
                      glyph: Glyphs.trash,
                      label: deleteLabel,
                      firstClickOnly: true,
                      small: true,
                      onPressed: held ? onDelete : null,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    return Semantics(
      container: true,
      label: title ?? 'Draft',
      child: Container(
        margin: EdgeInsetsDirectional.only(start: phone || inThread ? 0 : 36),
        padding: inThread
            ? const EdgeInsets.fromLTRB(10, 8, 10, 10)
            : const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            palette.accent.withValues(alpha: .08),
            palette.page,
          ),
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: palette.accent.withValues(alpha: .40)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: inThread ? 6 : 8,
          children: [
            // A thread's words are selected without its head's.
            if (inThread) Unselected(child: head) else head,
            if (whose != null && under) whose,
            if (body != null)
              DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: FontSizes.m,
                  height: inThread ? 1.45 : 1.5,
                  color: palette.ink,
                ),
                child: body,
              ),
            if (foot.isNotEmpty) footOf(foot),
          ],
        ),
      ),
    );
  }
}

/// Who drafted what waits for Post, on its card (design page 106's
/// `.ry-w`; n33): drafted by, then the face of chat [chat]'s agent beside
/// its name, [agent], as a draft in a PR's thread has it ([PendingReply]):
/// your review's summary, and your reply to an issue (A432). Until the
/// window has the chat, its name alone.
class DraftedBy extends ConsumerWidget {
  const DraftedBy({super.key, required this.chat, required this.agent});

  final ChatId? chat;
  final String? agent;

  /// How big its face is (`.ry-w .av`).
  static const faceSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = this.chat;
    // Whether the window has it: its face reads the rest.
    final listed = ref.watch(drawnOf(chat, (_) => true)) ?? false;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        const Text('drafted by'),
        if (chat != null && listed) FaceOf(chat: chat, size: faceSize),
        Flexible(
          child: Text(
            agent ?? 'its agent',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Draft comment, on your review of [page], which asks the page's agent for its
/// summary ([Backend.askReviewSummary]): at your review's foot, and in the
/// summary's box on Post review's card (A784). Your ask past its wait is said
/// before it, and it stays where it was, taking no click meanwhile (A509).
class DraftSummaryButton extends ConsumerWidget {
  const DraftSummaryButton({super.key, required this.page});

  final PageId page;

  /// Its words, and those before it while your ask is on its way.
  static const label = 'Draft comment';
  static const lateLabel = 'On its way';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final late = ref.watch(actLateProvider(summaryAsk(page)));
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        if (late)
          Text(
            lateLabel,
            style: TextStyle(fontSize: 12.5, color: palette.ink3),
          ),
        Button(
          label: label,
          glyph: Glyphs.review,
          small: true,
          onPressed: late ? null : () => unawaited(_askSummary(ref, page)),
        ),
      ],
    );
  }
}

/// What Draft comment on your review of [page] is on its way as
/// ([Act.what]): one ask at a time.
Object summaryAsk(PageId page) => (#reviewSummary, page);

/// Draft comment on your review: asks the page's agent for its summary, once
/// however often it's pressed before the server answers, an answer lost on
/// the way asked again under its send's id (A509), over a restart too (A517),
/// its foot saying On its way past [Acts.wait]; a call the server doesn't
/// take is reported.
Future<void> _askSummary(WidgetRef ref, PageId page) async {
  final what = summaryAsk(page);
  if (ref.read(actsProvider).any((act) => act.what == what)) return;
  final keeps = ref.read(keptSendsProvider);
  try {
    await ref
        .read(actsProvider.notifier)
        .act(const [], () => keeps.send(ToReviewSummary(page)), what: what);
  } catch (error, stack) {
    reportError(error, stack, "while asking for a review's summary");
  }
}

/// Draft, on what waits for Post review (round 4's `.dchip`): in capitals,
/// on the accent's tint. [DraftChip.pending] is the same chip in
/// Pending's words.
class DraftChip extends StatelessWidget {
  const DraftChip({super.key}) : label = draftLabel, _capitals = true;

  /// Pending, on your reply in your review until Post review sends it
  /// (page 88's `.gpend`; gh-reply/p1 A): its word as written.
  const DraftChip.pending({super.key})
    : label = pendingLabel,
      _capitals = false;

  /// What each says.
  static const draftLabel = 'DRAFT';
  static const pendingLabel = 'Pending';

  final String label;
  final bool _capitals;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: ControlDecoration(
        color: palette.accent.withValues(alpha: .26),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: _capitals ? 10 : 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: _capitals ? .6 : null,
          height: 1.2,
          color: palette.ink,
        ),
      ),
    );
  }
}
