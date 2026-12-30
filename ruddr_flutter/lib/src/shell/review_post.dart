import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/count_label.dart';
import '../model/file_names.dart';
import '../model/page.dart' show PageEntry, PageId;
import '../model/review.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/least_height.dart' show GiveWay;
import '../widgets/popover.dart';
import '../widgets/width_builder.dart';
import 'ask_agent.dart' show AskAgentButton, AskAgentSheet;
import 'box_first.dart';
import 'composer.dart';
import 'decision_text.dart';
import 'draft_sync.dart';
import 'github_words.dart' show NamesYourFolder, WordsForGitHub;
import 'info_run.dart' show FileName;
import 'kept_boxes.dart';
import 'on_its_way.dart';
import 'page_acts.dart' show postingDrafts;
import 'page_pane.dart' show ToSendRest;
import 'pages_state.dart'
    show agentPageProvider, pageNotesToSendProvider, pageViewProvider;
import 'pc_press.dart';
import 'review_state.dart';
import 'review_steps.dart' show reviewEarlyProvider;
import 'time.dart' show clockProvider;

// Post review (S258; review.md, *Its head* and *Round 2*: "Post review is
// the GitHub page's Post: the drafted comments on their lines, your pending
// review's words and your verdict"): its button, and its sheet, which reads
// what it sends again from GitHub as it opens and sends it on your click.

/// Post review, on a PR's review (review.md, *Its head*): in ink with round
/// ends, as Send (p4 A), counting the comments on lines and the replies it
/// sends ([ReviewToPost]), faded while nothing waits. It opens the review's
/// one Post sheet ([ReviewPostSheetHost]) over the window, the phone's sheet
/// on the phone; as [wide] as its place at a phone's list's foot (round 2's
/// `pfoot`), [small] at your review's foot in Conversation (round 4's
/// `.cnv-rf`), where it stands faded while the review's files are on their
/// way (design page 138). None for a review of no PR, nor for one closed
/// (S291; review/p7 A).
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
      count: toPost.count > 0 ? toPost.count : null,
      onPressed: toPost.waits ? () => _PostAsks.of(context)?.ask() : null,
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

/// Review [page]'s one Post sheet in its pane, which [child] is
/// ([PostReviewSheet]), whichever Post review in it asks for it, its
/// head's, its phone list's foot's or your review's in Conversation
/// ([PostReviewButton]): it stands while the pane does, never inside what
/// holds the button, so that a close of the review, which takes every Post
/// review away, Conversation's with it, leaves it open, where a Post shows
/// the server's refusal, in its words (S291; review/p7 A). Nothing shows of
/// it until it opens.
class ReviewPostSheetHost extends StatefulWidget {
  const ReviewPostSheetHost({
    super.key,
    required this.page,
    required this.child,
  });

  final PageId page;
  final Widget child;

  @override
  State<ReviewPostSheetHost> createState() => _ReviewPostSheetHostState();
}

class _ReviewPostSheetHostState extends State<ReviewPostSheetHost> {
  final _asks = PopoverAsks();

  @override
  void dispose() {
    _asks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PostAsks(
    asks: _asks,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned(
          top: 0,
          left: 0,
          child: Popover(
            sheetWidth: PostReviewSheet.width,
            asks: _asks,
            anchor: (context, toggle) => const SizedBox.shrink(),
            panel: (context, close) =>
                PostReviewSheet(page: widget.page, close: close),
          ),
        ),
      ],
    ),
  );
}

/// What asks the pane's one Post sheet to open ([ReviewPostSheetHost]).
class _PostAsks extends InheritedWidget {
  const _PostAsks({required this.asks, required super.child});

  final PopoverAsks asks;

  /// What asks the Post sheet of the pane [context] is in, none outside
  /// one.
  static PopoverAsks? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PostAsks>()?.asks;

  @override
  bool updateShouldNotify(_PostAsks oldWidget) => asks != oldWidget.asks;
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
/// place at a phone's list's foot. Nothing for an open review of no PR.
class ReviewPostPlace extends ConsumerWidget {
  const ReviewPostPlace({super.key, required this.page, this.wide = false});

  final PageId page;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(reviewClosedProvider(page)) != null
      ? ReopenReviewButton(page: page, wide: wide)
      : PostReviewButton(page: page, wide: wide);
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
    final sync = ref.read(draftSyncProvider);
    final verdict = useState(ReviewVerdict.comment);
    // Your summary, written in the one message box (A70), kept by its key as
    // every box's is once you change it; until then it's as drafted when the
    // sheet opened, by the first read that comes. No read after it, whatever
    // the Post before it met, touches your summary or your verdict.
    final summaryKey = postSummaryKey(page);
    final project = ref.watch(
      agentPageProvider(page).select((row) => row?.project),
    );
    final drafted = useState<String?>(null);
    final words = DraftWords(summaryKey, from: drafted.value ?? '');
    final summary = ref.watch(words.kept);
    final review = ref.watch(reviewProvider(page)).value;
    // A PR of yours posts as a comment: GitHub takes no other verdict of
    // its author.
    final author = review?.github?.talk
        .where((item) => item.kind == ReviewTalkKind.description)
        .firstOrNull
        ?.who;
    bool yoursIn(ReviewPostSheet sheet) =>
        author != null && author.toLowerCase() == sheet.login.toLowerCase();
    ReviewVerdict chosenIn(ReviewPostSheet sheet) =>
        yoursIn(sheet) ? ReviewVerdict.comment : verdict.value;
    final small = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return PostSheet<ReviewPostSheet>(
      width: width,
      glyph: Glyphs.review,
      titleOf: (sheet) => switch (sheet?.number ?? pullNumberOf(review?.url)) {
        null => 'Post your review',
        final number => 'Post your review of #$number',
      },
      postLabel: title,
      read: () => backend.reviewPostSheet(page),
      onRead: (sheet) {
        if (drafted.value != null) return;
        // One you emptied before is as drafted again.
        if (summary.trim().isEmpty) {
          ref.read(composerDraftsProvider.notifier).take(summaryKey, '');
        }
        drafted.value = sheet.review.summary ?? '';
      },
      // What it sends, as the server reads it: nothing while no draft, no
      // summary, no review begun on GitHub and no reply goes, and Comment
      // says nothing.
      sends: (sheet) =>
          !sheet.moved &&
          (sheet.review.pendingId != null ||
              sheet.review.comments.isNotEmpty ||
              sheet.replies.isNotEmpty ||
              words.read(ref).trim().isNotEmpty ||
              chosenIn(sheet) != ReviewVerdict.comment),
      countOf: (sheet) => sheet.count > 0 ? sheet.count : null,
      wordsOf: (sheet) => [
        for (final comment in sheet.review.comments) comment.body,
        for (final reply in sheet.replies) reply.body,
        summary,
      ].join('\n'),
      // Each comment it sends stands in its thread as posted from here on
      // (A724). The box takes your words while GitHub answers, and the answer
      // empties it of the summary that went alone (A613).
      post: (sheet) async {
        // As it stands, drawn yet or not.
        final summary = words.read(ref);
        final lost = await ref
            .read(actsProvider.notifier)
            .act(
              [postingDrafts(page, sheet, at: ref.read(clockProvider).now())],
              () => _answerOr(
                sync.sending(summaryKey)(
                  (box) => backend.postReview(
                    page,
                    verdict: chosenIn(sheet),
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
      },
      close: close,
      body: (sheet, room, post) {
        final yours = yoursIn(sheet);
        return [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              Text(
                postedAsLabel(sheet.login, sheet.repository, sheet.notifies),
                style: small,
              ),
              Text(landsLabel(sheet.review), style: small),
              if (sheet.waiting > 0)
                Text(
                  'The review you began on GitHub is posted first. '
                  '${countLabel(sheet.waiting, 'draft')} here '
                  '${sheet.waiting == 1 ? 'stays' : 'stay'} for the next one.',
                  style: small,
                ),
            ],
          ),
          if (sheet.review.comments.isNotEmpty || sheet.replies.isNotEmpty)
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
                    where: postLinesLabel(reply.path, reply.line, null),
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
              chosen: chosenIn(sheet),
              labelOf: (verdict) => verdict.label,
              height: phone ? 36 : 24,
              onChosen: (picked) => verdict.value = picked,
            ),
          ),
          if (yours)
            Text('GitHub takes only comments on your own PR', style: small),
          // The one message box (A70), with no Send of its own: Post review
          // sends it, and Ctrl+Enter presses it.
          Semantics(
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
                  ),
                ),
              ),
            ),
          ),
        ];
      },
    );
  }
}

/// Who Post sends as and where, and whom GitHub notifies (github.md, *Post
/// shows what leaves*), as each of Post's sheets says it first: "As
/// [login], on [repository]." and, when it notifies anyone, "GitHub
/// notifies" them.
String postedAsLabel(String login, String repository, List<String> notifies) =>
    [
      'As $login, on $repository.',
      if (notifies.isNotEmpty) 'GitHub notifies ${namesLabel(notifies)}.',
    ].join(' ');

/// Post's sheet over the window, as a review's Post review and an issue's
/// Post reply open it (github.md, *Post shows what leaves*; A397): read as
/// it opens, [read], its wait's face while that's on its way a while, or
/// why it couldn't be read, under its glyph and its title, [titleOf], the
/// sheet read or not yet; then what [body] lists of it, which scrolls
/// between its head and its buttons; then, once [wordsOf], the words it
/// sends, name a folder on your computer, that they do ([NamesYourFolder]);
/// then Cancel and [postLabel], with [countOf]'s count, taking a click while
/// the sheet read [sends].
///
/// Each read is told [onRead] as it comes. [postLabel] sends it once,
/// [post], and closes it once GitHub has it. One refused, or lost on its way,
/// stays open, the line under what it lists saying why, in GitHub's words or
/// the server's, and reads the sheet again, which renews what it lists; it
/// stands as it was until the new read comes.
class PostSheet<T extends Object> extends HookWidget {
  const PostSheet({
    super.key,
    required this.width,
    required this.glyph,
    required this.titleOf,
    required this.postLabel,
    required this.read,
    this.onRead,
    required this.sends,
    required this.countOf,
    required this.wordsOf,
    required this.post,
    required this.close,
    required this.body,
  });

  final double width;
  final GlyphData glyph;
  final String Function(T? sheet) titleOf;
  final String postLabel;
  final Future<T> Function() read;
  final void Function(T sheet)? onRead;
  final bool Function(T sheet) sends;
  final int? Function(T sheet) countOf;
  final String Function(T sheet) wordsOf;
  final Future<void> Function(T sheet) post;
  final VoidCallback close;

  /// What it lists of the sheet read, in a view [room] tall, no box in it
  /// taller, so that what you write there scrolls inside its box (L647), and
  /// what a box there does on Ctrl+Enter: [press], which presses [postLabel],
  /// and does nothing while that takes no click.
  final List<Widget> Function(T sheet, double room, VoidCallback press) body;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    // Each read of the sheet, the first as it opens, another after a Post
    // that failed or a click on its line's again.
    final reads = useState(0);
    final asked = useMemoized(
      () => read().then((sheet) {
        if (context.mounted) onRead?.call(sheet);
        return sheet;
      }),
      [reads.value],
    );
    // A sheet read again stands as it was until the new one comes.
    final snapshot = useFuture(asked);
    final sheet = snapshot.data;
    final reading = snapshot.connectionState != ConnectionState.done;
    final refusal = useState<String?>(null);
    final posting = useState(false);
    final sending = sheet != null && sends(sheet);

    Future<void> send() async {
      final read = sheet;
      if (read == null || posting.value || reading || !sends(read)) return;
      posting.value = true;
      refusal.value = null;
      try {
        await post(read);
      } on Object catch (error) {
        // Refused, or lost on its way: why, under what it lists, and the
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
      close();
    }

    // Until the sheet is read, the wait's face once it's been on its way a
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
    return PostFrame(
      width: width,
      glyph: glyph,
      title: titleOf(sheet),
      waits: sheet == null
          ? WaitsFor(
              wait: wait,
              expand: false,
              builder: (_) => const SizedBox(),
            )
          : null,
      body: (room) => [
        if (sheet != null) ...body(sheet, room, () => unawaited(send())),
        // Why it stays, under it, opening in and folding away.
        Fold(
          fades: true,
          child: switch (refusal.value) {
            final refused? => Text(
              refused,
              style: TextStyle(fontSize: FontSizes.s, color: palette.negative),
            ),
            null => null,
          },
        ),
      ],
      words: sheet == null ? '' : wordsOf(sheet),
      buttons: [
        Button(
          label: 'Cancel',
          look: ButtonLook.ghost,
          tall: phone,
          onPressed: close,
        ),
        Button(
          label: postLabel,
          firstClickOnly: true,
          look: ButtonLook.ink,
          tall: phone,
          count: sheet == null ? null : countOf(sheet),
          onPressed: sending && !posting.value && !reading
              ? () => unawaited(send())
              : null,
        ),
      ],
    );
  }
}

/// A sheet that posts on GitHub, Post's ([PostSheet]) and Post as an issue's:
/// its [glyph] and its [title], then its [body] in the room there is, which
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
                  decoration: ControlDecoration(color: palette.accentSoft),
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
  final folder = parentOf(path);
  return (
    name: line == null
        ? fileNameOf(path)
        : fileLinesLabel(path, startLine ?? line, line),
    folder: folder.isEmpty ? null : folder,
  );
}

/// Where a review Post sends lands, as its sheet says it: its commit, and
/// how many commits the PR's head is past it.
String landsLabel(ReviewPostReview review) =>
    '${['Lands on ${shortSha(review.commit)}', if (review.past > 0) '${countLabel(review.past, 'commit')} behind the head'].join(', ')}.';

/// The key Post's summary for PR review [page] is kept by, among the
/// message boxes' words.
KeptBox postSummaryKey(PageId page) =>
    PlaceBox(DraftPlace.page(page, 'summary'));
