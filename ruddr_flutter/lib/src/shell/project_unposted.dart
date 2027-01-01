import 'dart:async';

import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart' show PageId;
import '../model/project.dart';
import '../model/unposted.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../widgets/buttons.dart';
import '../widgets/end_actions.dart';
import '../widgets/github_face.dart';
import '../widgets/glyph.dart';
import '../widgets/none_found.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import '../widgets/width_builder.dart';
import 'ask_agent.dart' show AskRowMenu;
import 'chat_avatar.dart' show ChatAvatar;
import 'chat_menu.dart' show chatActionsProvider;
import 'github_reach.dart';
import 'github_row.dart';
import 'issue_glance.dart' show PostReplySheet, issueGlanceProvider;
import 'issue_view.dart' show issueOpenedProvider;
import 'issues_state.dart' show projectIssuesProvider;
import 'list_groups.dart';
import 'menu_toast.dart';
import 'message_text.dart' show messageLineSpans;
import 'notes_state.dart' show noteToastProvider;
import 'phone_line.dart' show PanelHereOf, phoneLineProvider;
import 'project_prs.dart' show glancesPull, pullRequestsToldProvider;
import 'rail_state.dart' show ProjectPage;
import 'review_post.dart' show PostGoes, PostReviewSheet, postKeptProvider;
import 'review_state.dart' show reviewPlaceProvider;
import 'standing_card.dart';
import 'time.dart';
import 'unposted_state.dart';

// What you haven't posted on GitHub, listed under Unposted in a project's
// PRs, its reviews, and in its Issues, its replies (A398; github.md,
// *Drafts has a list*; design page 122): what waits on each pull request
// and each issue, which a click opens where you wrote it, with Post and
// Delete on its hover.

/// The columns of a row of what you haven't posted (page 122's `.np`): its
/// author's face, its pull request or its issue, the rest, what waits,
/// [waits] wide, and when it was written, [written] wide, [gap] apart. Short
/// of room, what waits narrows until its pull request or its issue is as
/// wide; narrower than [least], as the list gives way to a review taking the
/// window, the row is cut at its end rather than pressed.
abstract final class UnpostedColumns {
  static const waits = 268.0;
  static const written = 62.0;
  static const gap = GitHubRows.gap;

  /// How tall a row stands.
  static const height = 50.0;

  static const _fixed = GitHubRows.face + written + 3 * gap;
  static const least = _fixed + waits;

  /// [face], [on], [waits] and [written] in their columns.
  static Widget row({
    required Widget face,
    required Widget on,
    required Widget waits,
    required Widget written,
  }) => WidthBuilder(
    builder: (context, width) {
      final whole = width < least ? least : width;
      final half = (whole - _fixed) / 2;
      final row = Row(
        spacing: gap,
        children: [
          SizedBox(width: GitHubRows.face, child: face),
          Expanded(child: on),
          SizedBox(
            width: half < UnpostedColumns.waits ? half : UnpostedColumns.waits,
            child: waits,
          ),
          SizedBox(
            width: UnpostedColumns.written,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: written,
            ),
          ),
        ],
      );
      if (width >= least) return row;
      return UnconstrainedBox(
        alignment: Alignment.centerLeft,
        constrainedAxis: Axis.vertical,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(width: least, child: row),
      );
    },
  );
}

/// What you haven't posted in [project]'s PRs or its Issues, by [kind]
/// (design page 122): a row for each pull request, or each issue, with all
/// that waits there, in [unpostedProvider]'s order, those [find] holds
/// alone. One that comes opens in at its place, and one that goes, posted,
/// deleted or dropped, on any device, folds away (motion.md, *Lists*). With
/// GitHub out of reach, the line that says since when its view's lists stand
/// is over them too ([GitHubOutOfReach]): they're yours, and stay.
/// [onPost] opens Post's card for one, from the button given
/// ([UnpostedPost]).
class UnpostedList extends HookConsumerWidget {
  const UnpostedList({
    super.key,
    required this.project,
    required this.kind,
    required this.onPost,
    this.find = '',
  });

  final Project project;
  final UnpostedKind kind;

  final void Function(WidgetRef ref, Unposted row, BuildContext? from) onPost;

  /// What its view's Find holds.
  final String find;

  /// What screen readers call it, and what it says where Find holds none.
  static const label = "What you haven't posted";
  static const nothingFoundLabel = 'No results';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final waiting =
        ref.watch(unpostedProvider((project.id, kind))) ?? const <Unposted>[];
    final rows = [
      for (final row in waiting)
        if (unpostedHolds(row, find)) row,
    ];
    final since = ref.watch(switch (kind) {
      UnpostedKind.review => pullRequestsToldProvider(
        project.id,
      ).select((told) => told.value?.outOfReachSince),
      UnpostedKind.reply => projectIssuesProvider(
        project.id,
      ).select((told) => told.value?.outOfReachSince),
    });
    final now = useTime(
      ref.watch(clockProvider),
      (now) => ageLabelsChange([for (final row in rows) ?row.writtenAt], now),
    );
    final finding = find.trim().isNotEmpty;
    // The PR whose review stands beside the list, its row marked (A659).
    final shown = ref.pullBeside(project.id);
    return GitHubList(
      project: project,
      tab: kind,
      narrowed: finding,
      label: label,
      chosen: (row) => row is UnpostedTile && (row.selected ?? false),
      names: phone
          ? null
          : UnpostedColumns.row(
              face: const SizedBox.shrink(),
              on: ColumnName(switch (kind) {
                UnpostedKind.review => 'Pull request',
                UnpostedKind.reply => 'Issue',
              }),
              waits: const ColumnName('What waits'),
              written: const ColumnName('Written'),
            ),
      since: since,
      rows: [
        if (rows.isEmpty && waiting.isNotEmpty)
          const NoneFound(nothingFoundLabel, key: ValueKey(#nothingFound)),
        for (final row in rows)
          UnpostedTile(
            key: ValueKey(row.key),
            row: row,
            selected: phone
                ? null
                : row.kind == UnpostedKind.review && row.number == shown,
            now: now,
            onOpen: (at, {required atGlance}) =>
                _open(ref, row, at, atGlance: atGlance),
            onPost: row.posts ? (ref, from) => onPost(ref, row, from) : null,
            // A review begun on GitHub alone is dropped there.
            onDelete: row.kept > 0
                ? (ref) => unawaited(_delete(ref, row))
                : null,
          ),
      ],
    );
  }

  /// Opens [row] where you wrote it: its review beside the list, on its
  /// Conversation where your comment there waits alone (A784), or its issue in
  /// the list's place, as their lists' rows open theirs, at a glance too.
  void _open(
    WidgetRef ref,
    Unposted row,
    Offset at, {
    required bool atGlance,
  }) => switch (row.kind) {
    UnpostedKind.review when glancesPull(ref, project.gitHub, row.number) =>
      null,
    UnpostedKind.review => switch (row.page) {
      final page? => _openReview(ref, row, page),
      null => ref.read(chatActionsProvider).reviewPull(project.id, row.number),
    },
    UnpostedKind.reply when atGlance =>
      ref
          .read(issueGlanceProvider(project.id).notifier)
          .open(row.number, null, at: at, over: ProjectPage.issues),
    UnpostedKind.reply =>
      ref
          .read(issueOpenedProvider(project.id).notifier)
          .open(row.number, from: ProjectPage.issues),
  };

  static void _openReview(WidgetRef ref, Unposted row, PageId page) {
    if (row.state == UnpostedState.open && !row.postsReview) {
      ref.read(reviewPlaceProvider(page).notifier).showConversation();
    }
    ref.read(chatActionsProvider).reviewPage(page, row.number);
  }

  /// Deletes all that's kept here on [row] ([NoteToast.deleteUnposted]).
  Future<void> _delete(WidgetRef ref, Unposted row) => ref
      .read(noteToastProvider.notifier)
      .deleteUnposted(
        (backend) => backend.dropUnposted(row.key),
        said: row.deletedLabel,
        line: row.titleLabel,
      );
}

/// Says [error] in [toast], when the server refused, in its words, and
/// reports it, which came [doing].
void _refused(MenuToast toast, Object error, StackTrace stack, String doing) {
  if (error case Refused(:final reason)) toast.show(reason);
  reportError(error, stack, doing);
}

/// What you haven't posted on a pull request, or an issue (page 122's
/// `.ir`): its author's face; its title over its number and its author;
/// what waits ([unpostedLabel]), with its agent's face and name where one
/// agent drafted all of it, over its newest words' first line, or what
/// stands in its way ([unpostedStandsLabel]); and when it was written, none
/// for a review begun on GitHub alone. Its hover holds Post review… or Post
/// reply…, [onPost], and Delete, [onDelete], over its end, each only where
/// it can be; Post's card opens from its button, which it's given (A725). A
/// click elsewhere on it is [onOpen], from where it was clicked, at a glance
/// when Shift is held.
///
/// On the phone it says the same in lines: its title and when it was
/// written, its number and its author, what waits, and the line under it. A
/// long press opens what its hover holds, in a sheet ([AskRowMenu]), which can
/// outlast it, and its list, which goes with the last: so what it does, it
/// does by the [WidgetRef] it's given ([RightClickMenu]).
class UnpostedTile extends HookConsumerWidget {
  const UnpostedTile({
    super.key,
    required this.row,
    this.selected,
    required this.now,
    required this.onOpen,
    this.onPost,
    this.onDelete,
  });

  final Unposted row;

  /// Whether its review shows beside the list; null on the phone.
  final bool? selected;
  final DateTime now;
  final void Function(Offset at, {required bool atGlance}) onOpen;
  final void Function(WidgetRef ref, BuildContext? from)? onPost;
  final void Function(WidgetRef ref)? onDelete;

  /// What takes it away.
  static const deleteLabel = 'Delete';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hovered = useState(false);
    final tapped = useRef(Offset.zero);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final byline = GitHubRowByline(number: row.number, by: row.authorLabel);
    final time = switch (row.writtenAt) {
      final at? => GitHubRowTime(ageLabel(at, now)),
      null => const SizedBox.shrink(),
    };
    void opened() => onOpen(
      tapped.value,
      atGlance: !phone && HardwareKeyboard.instance.isShiftPressed,
    );
    final label = gitHubRowLabel(
      switch (row.kind) {
        UnpostedKind.review => 'Pull request',
        UnpostedKind.reply => 'Issue',
      },
      row.number,
      row.title,
    );
    if (phone) {
      return Semantics(
        label: label,
        child: GitHubPhoneRow(
          number: row.number,
          title: row.titleLabel,
          by: row.authorLabel,
          login: row.author,
          avatarUrl: row.avatarUrl,
          time: time,
          menu: (ref, asked) => AskRowMenu(
            openOn: asked.openOn,
            title: asked.title,
            under: asked.under,
            items: [
              if (onPost case final onPost?)
                (
                  // Its sheet's own.
                  glyph: switch (row.kind) {
                    UnpostedKind.review when row.postsReview => Glyphs.review,
                    UnpostedKind.review => Glyphs.pullRequest,
                    UnpostedKind.reply => Glyphs.issue,
                  },
                  label: row.postLabel,
                  onTap: () => onPost(ref, null),
                ),
              if (onDelete case final onDelete?)
                (
                  glyph: Glyphs.trash,
                  label: deleteLabel,
                  onTap: () => onDelete(ref),
                ),
            ],
          ),
          onOpen: opened,
          lines: [
            byline,
            _Waits(row: row),
            ?_Under.of(row),
          ],
        ),
      );
    }
    return Semantics(
      label: label,
      child: Listener(
        onPointerDown: (event) => tapped.value = event.position,
        child: ListRowGround(
          padding: const EdgeInsets.symmetric(horizontal: GitHubRows.side),
          minHeight: UnpostedColumns.height,
          selected: selected,
          onHover: (over) => hovered.value = over,
          onTap: opened,
          child: UnpostedColumns.row(
            face: Center(
              child: GitHubFace(
                login: row.author,
                url: row.avatarUrl,
                size: GitHubRows.face,
              ),
            ),
            // Its actions over its title's end, clear of what waits and of
            // when it was written.
            on: EndActions(
              shown: hovered.value,
              spacing: 6,
              actions: [
                if (onPost case final onPost?)
                  Builder(
                    builder: (button) => Button(
                      label: row.postLabel,
                      small: true,
                      onPressed: () => onPost(ref, button),
                    ),
                  ),
                if (onDelete case final onDelete?)
                  IconButtonGhost(
                    glyph: Glyphs.trash,
                    label: deleteLabel,
                    firstClickOnly: true,
                    onPressed: () => onDelete(ref),
                  ),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3.5,
                children: [GitHubRowTitle(row.titleLabel), byline],
              ),
            ),
            waits: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3.5,
              children: [
                _Waits(row: row),
                ?_Under.of(row),
              ],
            ),
            written: time,
          ),
        ),
      ),
    );
  }
}

/// What waits on [row], in the first ink ([unpostedLabel]), after its
/// agent's face, and drafted by it, where one agent drafted all of it.
class _Waits extends ConsumerWidget {
  const _Waits({required this.row});

  final Unposted row;

  /// How big its agent's face is (page 122's `.nw > b .av`, `.p3.w .av`).
  static double _faceOn(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? 16 : 15;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final by = row.byChat;
    final chat = by == null
        ? null
        : ref.watch(drawnChatOf(by)).chats.firstOrNull;
    final label = [
      unpostedLabel(row),
      if (by != null) 'drafted by ${chat?.name ?? row.by ?? 'its agent'}',
    ].join(', ');
    final words = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: phone ? GitHubRowByline.sizeOn(context) : 12.9,
        height: phone ? null : 17 / 12.9,
        fontWeight: phone ? null : FontWeight.w500,
        color: Palette.of(context).ink,
      ),
    );
    if (chat == null) return words;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        ChatAvatar(chat: chat, size: _faceOn(context), dot: false),
        Flexible(child: words),
      ],
    );
  }
}

/// The line under what waits: what stands in its way, in the second ink
/// where its pull request merged or it closed, or its newest words' first
/// line, quoted, muted.
class _Under extends StatelessWidget {
  const _Under._(this.row, this.stands);

  /// [row]'s; none for one that holds neither.
  static _Under? of(Unposted row) {
    final stands = unpostedStandsLabel(row);
    if (stands == null && row.words.trim().isEmpty) return null;
    return _Under._(row, stands);
  }

  final Unposted row;
  final String? stands;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final size = GitHubRowByline.sizeOn(context);
    return Text.rich(
      TextSpan(
        children: switch (stands) {
          final stands? => [TextSpan(text: stands)],
          null => [
            const TextSpan(text: '“'),
            ...messageLineSpans(
              row.words,
              palette: palette,
              fontSize: size,
              onGitHub: true,
            ),
            const TextSpan(text: '”'),
          ],
        },
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        height: GitHubRowByline.heightOn(context),
        color: row.state == UnpostedState.open ? palette.ink3 : palette.ink2,
      ),
    );
  }
}

/// What a project's Post card is on: a review's page, or your reply to an issue
/// or your comment on a pull request ([onPull]; A784), of its [repository], by
/// its number.
typedef _Posting = ({PageId? page, int number, String repository, bool onPull});

/// A project's PRs' or Issues' view, [builder], given what opens Post's own
/// card for a row of what you haven't posted: Post review's
/// ([PostReviewSheet]) or Post reply's ([PostReplySheet]), as the review's
/// and the issue's own buttons open them, from the row's button, or as the
/// phone's sheet. It holds the card itself, never inside the row, which goes as
/// Post sends it, nor the list, which goes with the last.
///
/// The card stands over the list until its button, its × or Escape closes it
/// ([StandingCard]; A725). A click on a comment in it opens the review at that
/// comment, beside the list or over it, the card staying as it is for when you
/// come back. The phone's sheet goes as its review opens there, and comes back
/// over the list as you go back from the code, or press its Post review.
///
/// A review begun on GitHub alone has its page made first, as a click on
/// its pull request makes it; a reply, or a comment on a pull request, still in
/// its box is kept first, as the box's own Post reply keeps it. Where a review
/// and a comment wait on one pull request, the review goes first, and the
/// comment's Post reply comes once it's gone ([Unposted.postsReview]). One the
/// server refuses says why in the menu's toast.
class UnpostedPost extends HookConsumerWidget {
  const UnpostedPost({super.key, required this.project, required this.builder});

  final ProjectId project;
  final Widget Function(
    BuildContext context,
    void Function(WidgetRef ref, Unposted row, BuildContext? from) post,
  )
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asks = useMemoized(PopoverAsks.new);
    useEffect(() => asks.dispose, [asks]);
    final stands = useMemoized(CardStands.new);
    useEffect(() => stands.dispose, [stands]);
    // What the card posts, and the row it opened from.
    final posts = useRef<_Posting?>(null);
    final opened = useRef<String?>(null);
    final going = useRef(false);
    // By a ref of the row's menu's, on the phone, which can outlast this view.
    Future<void> post(WidgetRef ref, Unposted row, BuildContext? from) async {
      if (going.value) return;
      if (stands.open && opened.value == row.key) return stands.close();
      // Where the row's button stands in this view, before it goes.
      final at = from == null ? null : _placeIn(context, from);
      going.value = true;
      final refused = ref.read(menuToastProvider.notifier);
      final backend = ref.read(backendProvider);
      try {
        final page = row.postsReview
            ? row.page ?? (await backend.openPull(project, row.number)).id
            : null;
        if (row.inBox && page == null) {
          await backend.keepIssueBox(
            project,
            row.number,
            repository: row.repository,
          );
        }
        if (!context.mounted) return;
        posts.value = (
          page: page,
          number: row.number,
          repository: row.repository,
          onPull: row.kind == UnpostedKind.review,
        );
        opened.value = row.key;
        at == null ? asks.ask() : stands.show(at: at);
      } on Object catch (error, stack) {
        _refused(refused, error, stack, "while opening Post's sheet");
      } finally {
        going.value = false;
      }
    }

    Widget card(VoidCallback close, {required bool sheet}) =>
        switch (posts.value) {
          (page: final page?, :final number, repository: _, onPull: _) =>
            PostReviewSheet(
              key: ValueKey(page),
              page: page,
              covers: () => sheet,
              onGo: (goes) => _open(
                ref,
                page,
                number,
                goes,
                back: sheet
                    ? () {
                        ref.read(phoneLineProvider.notifier).back();
                        // Over the list, once the review's screen leaves it.
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (context.mounted) asks.ask();
                        });
                      }
                    : null,
              ),
              close: close,
            ),
          (page: null, :final number, :final repository, :final onPull) =>
            PostReplySheet(
              key: ValueKey(number),
              project: project,
              number: number,
              repository: repository.isEmpty ? null : repository,
              onPull: onPull,
              close: close,
            ),
          null => const SizedBox.shrink(),
        };
    return StandingCard(
      stands: stands,
      card: (context, close) => card(close, sheet: false),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          builder(context, (ref, row, from) => unawaited(post(ref, row, from))),
          Positioned(
            top: 0,
            left: 0,
            child: Popover(
              asks: asks,
              anchor: (context, toggle) => const SizedBox.shrink(),
              panel: (context, close) => card(close, sheet: true),
            ),
          ),
        ],
      ),
    );
  }

  /// Opens review [page], of pull request [number], at what you clicked on its
  /// Post card, which [back] goes back to from there.
  static void _open(
    WidgetRef ref,
    PageId page,
    int number,
    PostGoes goes, {
    VoidCallback? back,
  }) {
    ref.read(postKeptProvider(page).notifier).opensAt(goes, back: back);
    ref.read(chatActionsProvider).reviewPage(page, number, note: goes.note);
  }

  /// Where [button] stands in [view].
  static Rect? _placeIn(BuildContext view, BuildContext button) => switch ((
    view.findRenderObject(),
    button.findRenderObject(),
  )) {
    (final RenderBox view, final RenderBox button) => MatrixUtils.transformRect(
      button.getTransformTo(view),
      Offset.zero & button.size,
    ),
    _ => null,
  };
}
