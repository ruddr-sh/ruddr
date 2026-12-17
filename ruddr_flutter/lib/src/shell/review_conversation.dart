import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart' show PageEntry, PageEntryKind, PageId;
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/github_face.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/wheel_glide.dart';
import 'decision_text.dart';
import 'decisions_state.dart' show agentNameProvider;
import 'page_pane.dart' show DraftInPlace, noteBoxOf, threadBoxesProvider;
import 'pages_state.dart' show agentPageProvider, pageViewProvider;
import 'review_history.dart' show HistoryMark, HistoryMarkKind;
import 'review_post.dart';
import 'review_state.dart';
import 'time.dart';

// A PR's Conversation (S258; review.md, *The list*: "Conversation is the
// PR's own, as GitHub keeps it: its description, its people's comments and
// reviews, and its pushes, each comment on lines linking to its thread.
// Your review waits at its foot, its summary drafted by the coordinator,
// until Post review"), in the code's place, as round 4's `.cnv` draws it.

/// How wide Conversation's items stand at the most (round 4's `.cnv-b`).
const conversationWidth = 760.0;

/// [review]'s Conversation, a PR's, in the code's place (round 4's `.cnv`):
/// what stands at its [top], the threads on the review itself and Note's
/// box (review.md, *Note*: "its thread stands at the top of Conversation");
/// then its items, oldest first, on one line ([ReviewTalkItem]); then your
/// review ([YourReviewCard]). A review's link to one of GitHub's threads
/// opens it, [onThread] (A197). It scrolls as every list does,
/// its wheel gliding, built only as far as it shows, what comes opening in
/// at its place and what goes folding away (motion.md, *Lists*). Each of
/// [top] needs a key of its own.
class ReviewConversation extends StatelessWidget {
  const ReviewConversation({
    super.key,
    required this.review,
    this.top = const [],
    this.onThread,
    this.controller,
  });

  final Review review;
  final List<Widget> top;
  final ValueChanged<ReviewGitHubThread>? onThread;
  final ScrollController? controller;

  /// The room between its parts (round 4's `.cnv-b`).
  static const gap = 14.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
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
    return Semantics(
      container: true,
      label: 'Conversation',
      child: ColoredBox(
        color: palette.page,
        child: GlideScrollView.slivers(
          controller: controller,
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
              children: [
                for (final each in top) part(each.key ?? ValueKey(each), each),
                for (final (at, item) in talk.indexed)
                  part(
                    ValueKey(keys[at]),
                    ReviewTalkItem(
                      item: item,
                      github: review.github!,
                      onThread: onThread,
                      // Its part of the one line its items stand on.
                      line: talk.length < 2
                          ? TalkLine.none
                          : at == 0
                          ? TalkLine.below
                          : at == talk.length - 1
                          ? TalkLine.above
                          : TalkLine.through,
                    ),
                  ),
                part(const ValueKey('yours'), YourReviewCard(review: review)),
              ],
            ),
          ],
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
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shown = _itemOf(context, ref);
    if (line == TalkLine.none) return shown;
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
        shown,
      ],
    );
  }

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
        String counted(int count) =>
            '$count ${count == 1 ? 'commit' : 'commits'}';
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
        final body = item.body?.trim() ?? '';
        final threads = [for (final id in item.threads) ?github.threadOf(id)];
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            GitHubFace(login: who ?? '', url: item.avatarUrl),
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
                                  text: who ?? '',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: palette.ink,
                                  ),
                                ),
                                TextSpan(text: '  $did · $day'),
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
                        if (item.state case final state?) _Tag(state.label),
                      ],
                    ),
                    if (body.isNotEmpty)
                      DefaultTextStyle.merge(
                        style: TextStyle(
                          fontSize: FontSizes.m,
                          height: 1.5,
                          color: palette.ink,
                        ),
                        child: DecisionText(body),
                      ),
                    // Each opens its thread, outdated ones in their
                    // file's pile (A197).
                    for (final thread in threads)
                      ThreadLink(
                        thread: thread,
                        onTap: switch (onThread) {
                          final onThread? => () => onThread(thread),
                          null => null,
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
    }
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
class YourReviewCard extends ConsumerWidget {
  const YourReviewCard({super.key, required this.review});

  final Review review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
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
    // Its pencil puts the draft's words in a box in their place, to edit
    // there (round 4's `.th-dh`; [DraftInPlace]).
    final note = view?.notes
        .where((note) => note.id == summaryNote)
        .firstOrNull;
    final editing = ref.watch(
      threadBoxesProvider.select(
        (all) =>
            note != null &&
            drafted != null &&
            all[noteBoxOf(page, note)]?.edits == drafted.id,
      ),
    );

    final pending = review.github?.pending;
    final words = switch ((drafted?.words, pending?.body)) {
      (final drafted?, _) when drafted.trim().isNotEmpty => drafted.trim(),
      (_, final begun?) when begun.trim().isNotEmpty => begun.trim(),
      _ => null,
    };
    final whose = switch (drafted) {
      PageEntry(byYou: true) => 'as you edited it',
      PageEntry() => 'drafted by ${agent ?? 'its agent'}',
      null when pending != null => 'begun on GitHub',
      null => null,
    };
    final goes = [
      if (toPost.comments > 0)
        '${toPost.comments} ${toPost.comments == 1 ? 'comment' : 'comments'}',
      if (toPost.replies > 0)
        '${toPost.replies} ${toPost.replies == 1 ? 'reply' : 'replies'}',
    ];
    final small = TextStyle(fontSize: 12.5, color: palette.ink3);
    return Semantics(
      container: true,
      label: 'Your review',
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
                if (drafted != null || pending != null) const DraftChip(),
                Text(
                  'Your review',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                // Whose it is takes the room up to the pencil, at the end.
                if (whose != null)
                  Expanded(
                    child: Text(
                      whose,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: small,
                    ),
                  ),
                if ((note, drafted) case (final note?, final drafted?)) ...[
                  if (whose == null) const Spacer(),
                  IconButtonGhost(
                    glyph: Glyphs.edit,
                    label: 'Edit',
                    small: true,
                    onPressed: () => ref
                        .read(threadBoxesProvider.notifier)
                        .edit(noteBoxOf(page, note), drafted),
                  ),
                ],
              ],
            ),
            if ((note, drafted) case (final note?, final drafted?) when editing)
              DraftInPlace(page: page, note: note, draft: drafted)
            else if (words != null)
              DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: FontSizes.m,
                  height: 1.5,
                  color: palette.ink,
                ),
                child: DecisionText(words),
              ),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.end,
              children: [
                if (goes.isNotEmpty)
                  Text('With ${namesLabel(goes)} on its lines', style: small),
                // Its agent drafts it on your ask while nothing is drafted;
                // the head's pencil edits what is.
                if (drafted == null)
                  Button(
                    label: 'Draft comment',
                    glyph: Glyphs.review,
                    small: true,
                    onPressed: () => unawaited(_askSummary(ref, page)),
                  ),
                PostReviewButton(page: page, small: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Draft comment on your review: asks the page's agent for its summary; a
/// call the server doesn't take is reported.
Future<void> _askSummary(WidgetRef ref, PageId page) async {
  try {
    await ref.read(backendProvider).askReviewSummary(page, '');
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
