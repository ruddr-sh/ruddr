import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart' show ChatId;
import '../model/page.dart' show PageEntry, PageEntryKind, PageId;
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/github_face.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/pending_dim.dart';
import '../widgets/shown_fade.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import 'card_in_code.dart' show BoxesCarried;
import 'chat_avatar.dart' show FaceOf;
import 'chat_draws.dart' show drawnOf;
import 'count_label.dart';
import 'decision_text.dart';
import 'decisions_state.dart' show agentNameProvider;
import 'on_its_way.dart' show ViewReading, WaitsFor;
import 'draft_in_place.dart' show draftEditsProvider;
import 'page_pane.dart'
    show PageDraftInPlace, pageDraftBox, replyDraft, useNoteDraftEdit;
import 'pages_state.dart'
    show agentPageProvider, noteOnItsWay, pageViewProvider;
import 'review_history.dart' show HistoryMark, HistoryMarkKind;
import 'review_post.dart';
import 'review_state.dart';
import 'kept_sends.dart' show keptSendsProvider;
import 'send_to.dart' show ToReviewSummary;
import 'time.dart';

// A PR's Conversation (S258; review.md, *The list*: "Conversation is the
// PR's own, as GitHub keeps it: its description, its people's comments and
// reviews, and its pushes, each comment on lines linking to its thread.
// Your review waits at its foot, its summary drafted by the coordinator,
// until Post review"), in the code's place, as round 4's `.cnv` draws it.

/// How wide Conversation's items stand at the most (round 4's `.cnv-b`).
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

  bool onItself(ReviewCard? card) => card is ReviewNoteBox && card.onItself;
  ref.listen(reviewCardProvider(page), (was, now) {
    if (!here || onItself(was) || !onItself(now) || !scroll.hasClients) return;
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
/// review ([YourReviewCard]). A review's link to one of GitHub's threads
/// opens it, [onThread] (A197). It scrolls as every list does,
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
    this.controller,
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
  final ScrollController? controller;

  /// The room between its parts (round 4's `.cnv-b`).
  static const gap = 14.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final own = useWheelGlideController();
    final scroll = controller ?? own;
    useNoteBoxAtTop(
      ref,
      review.page,
      scroll: scroll,
      here: true,
      open: noting,
      focus: newNoteFocus,
    );
    final talk = review.github?.talk ?? const <ReviewTalk>[];
    final keys = talkKeysOf(talk);
    // Each part at most as wide as round 4's `.cnv-b`, at its start.
    Widget part(Key key, Widget child) => KeyedSubtree(
      key: key,
      child: Align(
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
    final talked = [
      if (!comes) ...[
        for (final (at, item) in talk.indexed)
          fading(
            ValueKey(keys[at]),
            ReviewTalkItem(
              item: item,
              github: review.github!,
              onThread: onThread,
              // Its part of the one line its items stand on.
              line: OnTalkLine.lineAt(at, talk.length),
            ),
          ),
        fading(const ValueKey('yours'), YourReviewCard(review: review)),
      ],
    ];
    return Semantics(
      container: true,
      label: 'Conversation',
      child: ColoredBox(
        color: palette.page,
        child: WaitsFor(
          wait: comes && !stopped
              ? const ViewReading('Reading the conversation')
              : null,
          rises: true,
          builder: (_) => LayoutBuilder(
            builder: (_, room) => GlideScrollView.slivers(
              controller: scroll,
              scrollbar: true,
              padding: phone
                  ? const EdgeInsets.fromLTRB(14, 0, 14, 24)
                  : const EdgeInsets.fromLTRB(28, 2, 28, 28),
              slivers: [
                GlideList(
                  gap: gap,
                  // Note's box, a thread's and your review's stay built as they
                  // scroll away while they hold the focus.
                  keepsAlive: true,
                  holdsSight: over != null,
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
    );
  }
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
/// a thread's are, then a link to each of its threads on lines (`.cnv-ln`),
/// [onThread]; a push or a force push as a line (`.ev.sm`), its icon on the
/// line, who pushed which commits, or how many and which a force push
/// replaced, and when at its end.
class ReviewTalkItem extends HookConsumerWidget {
  const ReviewTalkItem({
    super.key,
    required this.item,
    required this.github,
    this.onThread,
    this.line = TalkLine.none,
  });

  final ReviewTalk item;
  final ReviewGitHub github;
  final ValueChanged<ReviewGitHubThread>? onThread;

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
    // A date takes its year on New Year's Day.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year + 1),
    );
    final day = dayLabel(item.at, now);
    final who = item.who;
    final mono = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      color: palette.ink2,
    );
    switch (item.kind) {
      case ReviewTalkKind.push || ReviewTalkKind.forcePush:
        final force = item.kind == ReviewTalkKind.forcePush;
        // A force push, the dashed hollow ring History draws where one
        // replaced commits (round 4's `.tdot.fp`; review.md, *Commits*),
        // names those it replaced (S374), once GitHub says them.
        final commits = force ? item.replaced : item.commits;
        String counted(int count) => countLabel(count, 'commit');
        final did = switch ((force, commits.length)) {
          (true, 0) => 'force-pushed',
          (true, final count) => 'force-pushed: ${counted(count)} replaced',
          (false, final count) => 'pushed ${counted(count)}',
        };
        return Row(
          spacing: 12,
          children: [
            SizedBox(
              width: 24,
              child: Center(
                child: force
                    ? const HistoryMark(kind: HistoryMarkKind.push)
                    : ColoredBox(
                        color: palette.page,
                        child: Glyph(
                          Glyphs.commit,
                          size: 14,
                          color: palette.ink3,
                        ),
                      ),
              ),
            ),
            Expanded(
              child: WholeLine(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: [?who, did].join(' ')),
                      for (final sha in commits) ...[
                        const TextSpan(text: ' '),
                        TextSpan(text: shortSha(sha), style: mono),
                      ],
                    ],
                  ),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: palette.ink3),
                ),
              ),
            ),
            Text(day, style: TextStyle(fontSize: 12.5, color: palette.ink3)),
          ],
        );
      case ReviewTalkKind.description ||
          ReviewTalkKind.comment ||
          ReviewTalkKind.review:
        final did = switch (item.kind) {
          ReviewTalkKind.description => 'opened it',
          ReviewTalkKind.review => 'reviewed',
          _ => 'commented',
        };
        final threads = [for (final id in item.threads) ?github.threadOf(id)];
        return TalkCard(
          face: GitHubFace(login: who ?? '', url: item.avatarUrl),
          who: who ?? '',
          did: '$did · $day',
          tag: item.state?.label,
          body: DecisionText(item.body?.trim() ?? ''),
          blank: (item.body?.trim() ?? '').isEmpty,
          // Each opens its thread, outdated ones in their file's pile
          // (A197).
          after: [
            for (final thread in threads)
              ThreadLink(
                thread: thread,
                onTap: switch (onThread) {
                  final onThread? => () => onThread(thread),
                  null => null,
                },
              ),
          ],
        );
    }
  }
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
/// its author's [face] beside it, who wrote it, [who], what they did and
/// when, [did], a [tag] after them, as a review's verdict or an issue's
/// author's standing in the repository, then its words, [body], unless
/// they're [blank], and what stands [after] them, as a review's links to
/// its threads. A PR's description, comments and reviews, and an issue's
/// post and comments (A432), are each one.
class TalkCard extends StatelessWidget {
  const TalkCard({
    super.key,
    required this.face,
    required this.who,
    required this.did,
    this.tag,
    required this.body,
    this.blank = false,
    this.after = const [],
  });

  final Widget face;
  final String who;
  final String did;
  final String? tag;
  final Widget body;
  final bool blank;
  final List<Widget> after;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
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
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: who,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                            TextSpan(text: '  $did'),
                          ],
                        ),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                    if (tag case final tag?) _Tag(tag),
                  ],
                ),
                if (!blank)
                  DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: FontSizes.m,
                      height: 1.5,
                      color: palette.ink,
                    ),
                    child: body,
                  ),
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
/// words, cut short, and Resolved at its end once GitHub resolved it
/// (S258's ruling). A click, [onTap], opens its thread (A197).
class ThreadLink extends StatelessWidget {
  const ThreadLink({super.key, required this.thread, this.onTap});

  final ReviewGitHubThread thread;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final at = switch ((thread.line, thread.startLine)) {
      _ when thread.outdated => 'Outdated',
      (null, _) => 'The file',
      (final line?, final start?) when start != line => 'Lines $start–$line',
      (final line?, _) => 'Line $line',
    };
    final file = thread.path.split('/').last;
    final first = thread.comments.firstOrNull?.body
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final onTap = this.onTap;
    final line = Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                  TextSpan(text: '  ${[file, ?first].join(' · ')}'),
                ],
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: palette.ink3),
            ),
          ),
          if (thread.resolved) ...[
            Glyph(Glyphs.check, size: 12, color: palette.positive),
            Text(
              'Resolved',
              style: TextStyle(fontSize: 12, color: palette.ink3),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return line;
    return Semantics(
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(onTap: onTap, child: line),
      ),
    );
  }
}

/// Your review at Conversation's foot (round 4's `.cnv-rv`; review.md,
/// *The list*: "Your review waits at its foot, its summary drafted by the
/// coordinator, until Post review"): Draft while a summary is drafted or a
/// review begun on GitHub stands, Your review, and whose words it holds;
/// its summary as drafted, else your words begun on GitHub; then how many
/// comments on lines and replies go with it, Draft comment while nothing is
/// drafted, which asks the page's agent for its summary
/// ([Backend.askReviewSummary]), and Post review. Drafted, its head's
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

    final asksLate = ref.watch(actLateProvider(summaryAsk(page)));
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
          // Your ask past its wait, before its button, which stays where it
          // was, taking no click meanwhile (A509).
          if (drafted == null && asksLate) Text('On its way', style: small),
          // Its agent drafts it on your ask while nothing is drafted; the
          // head's pencil edits what is.
          if (drafted == null)
            Button(
              label: 'Draft comment',
              glyph: Glyphs.review,
              small: true,
              onPressed: asksLate
                  ? null
                  : () => unawaited(_askSummary(ref, page)),
            ),
          PostReviewButton(page: page, small: true),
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
/// head meanwhile; then what stands at its [foot], Post among them. Your review on a PR ([YourReviewCard]), and your reply to
/// an issue (A432).
class WaitsCard extends StatelessWidget {
  const WaitsCard({
    super.key,
    required this.title,
    this.drafted = false,
    this.whose,
    this.onEdit,
    this.onDelete,
    this.deleteLabel = 'Delete',
    this.editing = false,
    this.body,
    this.foot = const [],
  });

  final String title;
  final bool drafted;
  final Widget? whose;
  final VoidCallback? onEdit;

  /// Puts what waits away, its trash after the pencil; none for no trash.
  final VoidCallback? onDelete;
  final String deleteLabel;
  final bool editing;
  final Widget? body;
  final List<Widget> foot;

  /// What its pencil says.
  static const editLabel = 'Edit';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final small = TextStyle(fontSize: 12.5, color: palette.ink3);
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
    final under = TextSize.larger(context);
    final onEdit = this.onEdit;
    final onDelete = this.onDelete;
    final body = this.body;
    return Semantics(
      container: true,
      label: title,
      child: Container(
        margin: EdgeInsetsDirectional.only(start: phone ? 0 : 36),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                if (drafted) const DraftChip(),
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
                if (onEdit != null || onDelete != null)
                  ShownFade(
                    shown: !editing,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        if (onEdit != null)
                          IconButtonGhost(
                            glyph: Glyphs.edit,
                            label: editLabel,
                            small: true,
                            onPressed: onEdit,
                          ),
                        if (onDelete != null)
                          IconButtonGhost(
                            glyph: Glyphs.trash,
                            label: deleteLabel,
                            firstClickOnly: true,
                            small: true,
                            onPressed: onDelete,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            if (whose != null && under) whose,
            if (body != null)
              DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: FontSizes.m,
                  height: 1.5,
                  color: palette.ink,
                ),
                child: body,
              ),
            if (foot.isNotEmpty)
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.end,
                children: foot,
              ),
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
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while asking for a review's summary"),
      ),
    );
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
