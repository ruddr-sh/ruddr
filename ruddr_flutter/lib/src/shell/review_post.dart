import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart' show PageEntry, PageId;
import '../model/review.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import 'composer.dart';
import 'decision_text.dart';
import 'info_run.dart' show FileName;
import 'on_its_way.dart';
import 'pages_state.dart' show pageViewProvider;
import 'review_state.dart';

// Post review (S258; review.md, *Its head* and *Round 2*: "Post review is
// the GitHub page's Post: the drafted comments on their lines, your pending
// review's words and your verdict"): its button, and its sheet, which reads
// what it sends again from GitHub as it opens and sends it on your click.

/// Post review, on a PR's review (review.md, *Its head*): in ink with round
/// ends, as Send (p4 A), counting the comments on lines and the replies it
/// sends ([ReviewToPost]), faded while nothing waits. It opens Post's
/// sheet ([PostReviewSheet]) over the window, the phone's sheet on the
/// phone; as [wide] as its place at a phone's list's foot (round 2's
/// `pfoot`), [small] at your review's foot in Conversation (round 4's
/// `.cnv-rf`). None for a review of no PR.
class PostReviewButton extends ConsumerWidget {
  const PostReviewButton({
    super.key,
    required this.page,
    this.small = false,
    this.wide = false,
  });

  final PageId page;
  final bool small;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final review = ref.watch(reviewProvider(page)).value;
    if (review == null || !review.ofPull) return const SizedBox.shrink();
    final toPost = ReviewToPost.of(
      review,
      ref.watch(pageViewProvider(page)).value?.thread ?? const <PageEntry>[],
    );
    return Popover(
      sheetWidth: PostReviewSheet.width,
      anchor: (context, toggle) => Button(
        label: PostReviewSheet.title,
        look: ButtonLook.ink,
        small: small,
        wide: wide,
        count: toPost.count > 0 ? toPost.count : null,
        onPressed: toPost.waits ? toggle : null,
      ),
      panel: (context, close) => PostReviewSheet(page: page, close: close),
    );
  }
}

/// Post's sheet for PR review [page] (github.md, *Post shows what leaves*:
/// "Its sheet lists what it sends, in order, who it's sent as and who
/// GitHub notifies. A review takes its verdict and a summary there"; round
/// 2's `.psheet`), read again from GitHub as it opens, its agent's face
/// while that's on its way a while, or why it couldn't be:
///
/// - who it's sent as, to which repository, and who GitHub notifies;
/// - where its review lands, and how many commits the PR's head is past it
///   (S258's ruling);
/// - with your review begun on GitHub, that it goes first, and how many of
///   your drafts on lines here wait for your next Post review;
/// - its review's comments, each its file and lines, then its words, one
///   whose file a later commit changes saying so, and one whose lines
///   changed since it was written saying to draft it again, which stops
///   Post; then the replies it sends after them;
/// - your verdict, Comment alone on a PR of yours (round 4's "A PR of yours
///   posts as a comment"); and your summary, starting as drafted.
///
/// Post review sends it once ([Backend.postReview]) and closes it once
/// GitHub has it. One refused, or lost on its way, stays open, the line
/// under the summary saying why, and reads the sheet again, which renews
/// what it lists. Your summary and verdict are yours until GitHub confirms
/// a Post: the summary is seeded as drafted as it opens, and no read,
/// refusal or failure after touches either (the owner's ruling on A190).
class PostReviewSheet extends HookConsumerWidget {
  const PostReviewSheet({super.key, required this.page, required this.close});

  final PageId page;
  final VoidCallback close;

  /// How wide it is over the window (round 2's `.psheet`).
  static const width = 560.0;

  /// The words of what opens it, and of what sends it.
  static const title = 'Post review';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final backend = ref.read(backendProvider);
    final verdict = useState(ReviewVerdict.comment);
    // Your summary, written in the one message box (A70), kept by its key
    // while the sheet is open.
    final summaryKey = postSummaryKey(page);
    final summary = ref.watch(
      composerDraftsProvider.select((all) => all[summaryKey] ?? ''),
    );
    // Each read of the sheet, the first as it opens, another after a Post
    // that failed or a click on its line's again, renews what it lists:
    // what leaves, where it lands and what waits behind it. The first that
    // comes seeds your summary as drafted; no read after it, whatever the
    // Post before it met, touches your summary or your verdict.
    final reads = useState(0);
    final seeded = useRef(false);
    final read = useMemoized(
      () => backend.reviewPostSheet(page).then((sheet) {
        if (context.mounted && !seeded.value) {
          seeded.value = true;
          ref
              .read(composerDraftsProvider.notifier)
              .write(summaryKey, sheet.review.summary ?? '');
        }
        return sheet;
      }),
      [reads.value],
    );
    // A sheet read again stands as it was until the new one comes.
    final snapshot = useFuture(read);
    final sheet = snapshot.data;
    final reading = snapshot.connectionState != ConnectionState.done;
    final review = ref.watch(reviewProvider(page)).value;
    final refusal = useState<String?>(null);
    final posting = useState(false);
    // A PR of yours posts as a comment: GitHub takes no other verdict of
    // its author.
    final author = review?.github?.talk
        .where((item) => item.kind == ReviewTalkKind.description)
        .firstOrNull
        ?.who;
    final yours =
        sheet != null &&
        author != null &&
        author.toLowerCase() == sheet.login.toLowerCase();
    final chosen = yours ? ReviewVerdict.comment : verdict.value;
    // What it sends, as the server reads it: nothing while no draft, no
    // summary, no review begun on GitHub and no reply goes, and Comment says
    // nothing.
    final sends =
        sheet != null &&
        !sheet.moved &&
        (sheet.review.pendingId != null ||
            sheet.review.comments.isNotEmpty ||
            sheet.replies.isNotEmpty ||
            summary.trim().isNotEmpty ||
            chosen != ReviewVerdict.comment);

    Future<void> post() async {
      final read = sheet;
      if (read == null || posting.value || reading || !sends) return;
      posting.value = true;
      refusal.value = null;
      try {
        await backend.postReview(
          page,
          verdict: chosen,
          summary: summary.trim(),
          stamp: read.stamp,
        );
      } on Object catch (error) {
        // Refused, or lost on its way: why, under the summary, and the
        // sheet read again, what went no longer in it.
        if (!context.mounted) return;
        posting.value = false;
        refusal.value = switch (error) {
          Refused(:final reason) => reason,
          _ => whyOf(error) ?? "The server didn't answer",
        };
        reads.value++;
        return;
      }
      if (!context.mounted) return;
      ref.read(composerDraftsProvider.notifier).write(summaryKey, '');
      close();
    }

    final number = sheet?.number ?? pullNumberOf(review?.url);
    final small = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    // Until the sheet is read, the agent's face once it's been on its way a
    // while, or why it couldn't be read; kept while it's read again.
    final wait = sheet == null
        ? waitOf(
            switch (snapshot) {
              AsyncSnapshot(:final error?, :final stackTrace) =>
                AsyncError<void>(error, stackTrace ?? StackTrace.empty),
              _ => const AsyncLoading<void>(),
            },
            reading: 'Reading what Post sends',
            failed: "Couldn't read what Post sends",
            again: () => reads.value++,
          )
        : null;
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SheetHead(
            glyph: Glyphs.review,
            title: number == null
                ? 'Post your review'
                : 'Post your review of #$number',
          ),
          if (sheet == null)
            WaitsFor(
              wait: wait,
              expand: false,
              builder: (_) => const SizedBox(),
            )
          else
            // What it holds scrolls between its head and its buttons, as
            // the phone's keyboard takes the room under it.
            Flexible(
              child: SingleChildScrollView(
                controller: Popover.scrollOf(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 4,
                      children: [
                        Text(
                          [
                            'As ${sheet.login}, on ${sheet.repository}.',
                            if (sheet.notifies.isNotEmpty)
                              'GitHub notifies ${namesLabel(sheet.notifies)}.',
                          ].join(' '),
                          style: small,
                        ),
                        Text(landsLabel(sheet.review), style: small),
                        if (sheet.waiting > 0)
                          Text(
                            'Your review begun on GitHub goes first; '
                            '${countLabel(sheet.waiting, 'draft')} here '
                            '${sheet.waiting == 1 ? 'waits' : 'wait'} for '
                            'your next Post review.',
                            style: small,
                          ),
                      ],
                    ),
                    if (sheet.review.comments.isNotEmpty ||
                        sheet.replies.isNotEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final comment in sheet.review.comments)
                            _PostLine(
                              where: postLinesLabel(
                                comment.path,
                                comment.line,
                                comment.startLine,
                              ),
                              body: comment.body,
                              touched: comment.touched,
                              moved: comment.moved,
                            ),
                          for (final reply in sheet.replies)
                            _PostLine(
                              lead: 'Reply',
                              where: postLinesLabel(
                                reply.path,
                                reply.line,
                                null,
                              ),
                              body: reply.body,
                            ),
                        ],
                      ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Tabs<ReviewVerdict>(
                        values: yours
                            ? const [ReviewVerdict.comment]
                            : ReviewVerdict.values,
                        chosen: chosen,
                        labelOf: (verdict) => verdict.label,
                        height: phone ? 36 : 24,
                        onChosen: (picked) => verdict.value = picked,
                      ),
                    ),
                    if (yours)
                      Text('A PR of yours posts as a comment', style: small),
                    // The one message box (A70), with no Send of its own:
                    // Post review sends it.
                    Semantics(
                      label: 'Your summary',
                      child: MessageBox(
                        draft: summaryKey,
                        hint: 'A word for the whole review…',
                        look: BoxLook.quickNote.upTo(phone ? 4 : 6),
                        takesImages: false,
                        clip: false,
                        chips: false,
                        send: BoxSend.none,
                        enterSends: false,
                        ground: palette.page,
                      ),
                    ),
                    // Why it stays, under it, opening in and folding away.
                    Fold(
                      fades: true,
                      child: switch (refusal.value) {
                        final refused? => Text(
                          refused,
                          style: TextStyle(
                            fontSize: FontSizes.s,
                            color: palette.negative,
                          ),
                        ),
                        null => null,
                      },
                    ),
                  ],
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              Button(
                label: 'Cancel',
                look: ButtonLook.ghost,
                tall: phone,
                onPressed: close,
              ),
              Button(
                label: title,
                look: ButtonLook.ink,
                tall: phone,
                count: switch (sheet?.count) {
                  final count? when count > 0 => count,
                  _ => null,
                },
                onPressed: sends && !posting.value && !reading
                    ? () => unawaited(post())
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A comment or a reply on Post's sheet (round 2's `.pc`): what it's on,
/// after [lead] when given, as `Reply`, its file's name and its lines, the
/// folders after them giving way first; whether a later commit changes its
/// file, [touched], or its lines changed since it was written, [moved],
/// which stops Post; then its words, [body], as its thread draws them.
class _PostLine extends StatelessWidget {
  const _PostLine({
    required this.where,
    required this.body,
    this.lead,
    this.touched = false,
    this.moved = false,
  });

  final ({String name, String? folder}) where;
  final String body;
  final String? lead;
  final bool touched;
  final bool moved;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Row(
            spacing: 6,
            children: [
              if (lead case final lead?) Text('$lead ·', style: small),
              Flexible(
                child: FileName(name: where.name, folder: where.folder),
              ),
              if (touched && !moved)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Its file changed since',
                    style: small.copyWith(color: palette.ink),
                  ),
                ),
            ],
          ),
          if (moved)
            Text(
              'Its lines changed: draft it again',
              style: small.copyWith(color: palette.negative),
            ),
          DefaultTextStyle.merge(
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.45,
              color: palette.ink,
            ),
            child: DecisionText(body),
          ),
        ],
      ),
    );
  }
}

/// Where a comment Post sends stands, as its sheet says it: its file's
/// name and its lines, as `picker.dart 58–60`, and its folders, which give
/// way first; the name alone for one on the whole file.
({String name, String? folder}) postLinesLabel(
  String path,
  int? line,
  int? startLine,
) {
  final cut = path.lastIndexOf('/');
  final name = cut < 0 ? path : path.substring(cut + 1);
  final lines = switch ((line, startLine)) {
    (null, _) => null,
    (final line?, final start?) when start != line => '$start–$line',
    (final line?, _) => '$line',
  };
  return (
    name: lines == null ? name : '$name $lines',
    folder: cut < 0 ? null : path.substring(0, cut),
  );
}

/// Where a review Post sends lands, as its sheet says it: its commit, and
/// how many commits the PR's head is past it.
String landsLabel(ReviewPostReview review) =>
    '${['Lands on ${shortSha(review.commit)}', if (review.past > 0) '${countLabel(review.past, 'commit')} behind the head'].join(', ')}.';

/// The key Post's summary for PR review [page] is kept by, among the
/// message boxes' words.
Object postSummaryKey(PageId page) => ('post summary', page);

/// [count] of [thing], as `1 draft` or `2 drafts`.
String countLabel(int count, String thing) =>
    '$count ${count == 1 ? thing : '${thing}s'}';
