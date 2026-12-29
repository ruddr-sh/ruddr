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
import '../widgets/github_face.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import '../widgets/wheel_glide.dart';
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
import 'message_text.dart' show gitHubTitleSpans, messageLineSpans;
import 'notes_state.dart' show noteToastProvider;
import 'project_decisions.dart' show NoneFound;
import 'project_prs.dart'
    show ColumnName, PullRequestTile, pullRequestsToldProvider;
import 'rail_state.dart' show ProjectPage;
import 'review_post.dart' show PostReviewSheet;
import 'time.dart';
import 'unposted_state.dart';

// What you haven't posted on GitHub, listed under Unposted in a project's
// PRs, its reviews, and in its Issues, its replies (A398; github.md,
// *Drafts has a list*; design page 122): what waits on each pull request
// and each issue, which a click opens where you wrote it, with Post and
// Delete on its hover.

/// The columns of a row of what you haven't posted (page 122's `.np`): its
/// author's face, [face] wide, its pull request or its issue, the rest,
/// what waits, [waits] wide, and when it was written, [written] wide,
/// [gap] apart, [side] in from the row's sides. Short of room, what waits
/// narrows until its pull request or its issue is as wide; narrower than
/// [least], as the list gives way to a review taking the window, the row is
/// cut at its end rather than pressed.
abstract final class UnpostedColumns {
  static const face = 24.0;
  static const waits = 268.0;
  static const written = 62.0;
  static const gap = 12.0;
  static const side = 8.0;

  /// How tall a row stands.
  static const height = 50.0;

  static const _fixed = face + written + 3 * gap;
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
          SizedBox(width: UnpostedColumns.face, child: face),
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
/// [onPost] opens Post's sheet for one ([UnpostedPost]).
class UnpostedList extends HookConsumerWidget {
  const UnpostedList({
    super.key,
    required this.project,
    required this.kind,
    required this.sides,
    required this.onPost,
    this.find = '',
  });

  final Project project;
  final UnpostedKind kind;

  /// The room at the list's sides, its view's lists' own.
  final double sides;
  final void Function(WidgetRef ref, Unposted row) onPost;

  /// What its view's Find holds.
  final String find;

  /// What screen readers call it, and what it says where Find holds none.
  static const label = "What you haven't posted";
  static const nothingFoundLabel = 'Nothing found';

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
    final now = useTime(ref.watch(clockProvider), nextMidnight);
    return Semantics(
      container: true,
      label: label,
      child: GlideScrollView.slivers(
        // Under the phone's tabs, which keep their own room.
        padding: EdgeInsets.fromLTRB(sides, phone ? 0 : 6, sides, 24),
        slivers: [
          // No column is named on the phone, whose rows stand in lines.
          if (!phone) SliverToBoxAdapter(child: _ColumnsHead(kind: kind)),
          GlideList(
            children: [
              if (since != null)
                GitHubOutOfReach(
                  key: const ValueKey(#outOfReach),
                  since: since,
                ),
              if (rows.isEmpty && waiting.isNotEmpty)
                const NoneFound(
                  nothingFoundLabel,
                  key: ValueKey(#nothingFound),
                ),
              for (final row in rows)
                UnpostedTile(
                  key: ValueKey(row.key),
                  row: row,
                  now: now,
                  onOpen: (at, {required atGlance}) =>
                      _open(ref, row, at, atGlance: atGlance),
                  onPost: row.posts ? (ref) => onPost(ref, row) : null,
                  // A review begun on GitHub alone is dropped there.
                  onDelete: row.kept > 0
                      ? (ref) => unawaited(_delete(ref, row))
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Opens [row] where you wrote it: its review, given the window where the
  /// list was, or its issue in the list's place, as their lists' rows open
  /// theirs.
  void _open(
    WidgetRef ref,
    Unposted row,
    Offset at, {
    required bool atGlance,
  }) => switch (row.kind) {
    UnpostedKind.review => switch (row.page) {
      final page? => ref.read(chatActionsProvider).reviewPage(page),
      null => ref.read(chatActionsProvider).reviewPull(project.id, row.number),
    },
    UnpostedKind.reply when atGlance =>
      ref
          .read(issueGlanceProvider(project.id).notifier)
          .open(row.number, null, at: at, fromIssues: true),
    UnpostedKind.reply =>
      ref
          .read(issueOpenedProvider(project.id).notifier)
          .open(row.number, from: ProjectPage.issues),
  };

  /// Deletes all that's kept here on [row], its toast bringing it back with
  /// Undo. One the server refuses says why in the menu's toast.
  Future<void> _delete(WidgetRef ref, Unposted row) async {
    // Read first: the last row takes this list with it as it goes.
    final toast = ref.read(noteToastProvider.notifier);
    final refused = ref.read(menuToastProvider.notifier);
    try {
      final dropped = await ref.read(backendProvider).dropUnposted(row.key);
      toast.unpostedDeleted(project.id, dropped, row);
    } on Object catch (error, stack) {
      _refused(refused, error, stack, "while deleting what isn't posted");
    }
  }
}

/// Says [error] in [toast], when the server refused, in its words, and
/// reports it, which came [doing].
void _refused(MenuToast toast, Object error, StackTrace stack, String doing) {
  if (error case Refused(:final reason)) toast.show(reason);
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'ruddr',
      context: ErrorDescription(doing),
    ),
  );
}

/// The names of the columns over the rows (page 122's `.col-h`), as a PRs'
/// lane names its own ([ColumnName]), the last at its column's end.
class _ColumnsHead extends StatelessWidget {
  const _ColumnsHead({required this.kind});

  final UnpostedKind kind;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      UnpostedColumns.side,
      10,
      UnpostedColumns.side,
      6,
    ),
    child: UnpostedColumns.row(
      face: const SizedBox.shrink(),
      on: ColumnName(switch (kind) {
        UnpostedKind.review => 'Pull request',
        UnpostedKind.reply => 'Issue',
      }),
      waits: const ColumnName('What waits'),
      written: const ColumnName('Written'),
    ),
  );
}

/// What you haven't posted on a pull request, or an issue (page 122's
/// `.ir`): its author's face; its title over its number and its author;
/// what waits ([unpostedLabel]), with its agent's face and name where one
/// agent drafted all of it, over its newest words' first line, or what
/// stands in its way ([unpostedStandsLabel]); and when it was written, none
/// for a review begun on GitHub alone. Its hover holds Post review… or Post
/// reply…, [onPost], and Delete, [onDelete], over its end, each only where
/// it can be. A click elsewhere on it is [onOpen], from where it was
/// clicked, at a glance when Shift is held.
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
    required this.now,
    required this.onOpen,
    this.onPost,
    this.onDelete,
  });

  final Unposted row;
  final DateTime now;
  final void Function(Offset at, {required bool atGlance}) onOpen;
  final void Function(WidgetRef ref)? onPost;
  final void Function(WidgetRef ref)? onDelete;

  /// What takes it away.
  static const deleteLabel = 'Delete';

  /// A row's label, as its semantics say it: what it's on, and its title.
  static String labelOf(Unposted row) => switch (row.kind) {
    UnpostedKind.review => 'Pull request #${row.number}, ${row.titleLabel}',
    UnpostedKind.reply => 'Issue #${row.number}, ${row.titleLabel}',
  };

  /// How far its hover's actions stand from its end, and the room their
  /// ground keeps before them (page 122's `.npa`).
  static const _actionsRoom = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final tapped = useRef(Offset.zero);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final title = GitHubRowTitle(row.titleLabel);
    final byline = GitHubRowByline(number: row.number, by: row.authorLabel);
    final time = switch (row.writtenAt) {
      final at? => GitHubRowTime(writtenLabel(at, now)),
      null => const SizedBox.shrink(),
    };
    void opened() => onOpen(
      tapped.value,
      atGlance: !phone && HardwareKeyboard.instance.isShiftPressed,
    );
    if (phone) {
      final under = _Under.of(row);
      return Semantics(
        label: labelOf(row),
        child: RightClickMenu(
          menu: (context, ref, asked) => AskRowMenu(
            openOn: asked,
            title: ['#${row.number}', ?row.authorLabel].join(' · '),
            under: TextSpan(
              children: gitHubTitleSpans(
                row.titleLabel,
                palette: palette,
                fontSize: SheetTitle.underSize,
              ),
            ),
            items: [
              if (onPost case final onPost?)
                (
                  // Its sheet's own.
                  glyph: switch (row.kind) {
                    UnpostedKind.review => Glyphs.review,
                    UnpostedKind.reply => Glyphs.issue,
                  },
                  label: row.kind.postLabel,
                  onTap: () => onPost(ref),
                ),
              if (onDelete case final onDelete?)
                (
                  glyph: Glyphs.trash,
                  label: deleteLabel,
                  onTap: () => onDelete(ref),
                ),
            ],
          ),
          child: ListRowGround(
            padding: const EdgeInsets.symmetric(
              horizontal: UnpostedColumns.side,
              vertical: 9,
            ),
            onTap: opened,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: UnpostedColumns.gap,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: GitHubFace(
                    login: row.author,
                    url: row.avatarUrl,
                    size: PullRequestTile.phoneFace,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 5,
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(child: title),
                          time,
                        ],
                      ),
                      byline,
                      _Waits(row: row),
                      ?under,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: labelOf(row),
      child: Listener(
        onPointerDown: (event) => tapped.value = event.position,
        child: ListRowGround(
          padding: const EdgeInsets.symmetric(horizontal: UnpostedColumns.side),
          minHeight: UnpostedColumns.height,
          onHover: (over) => hovered.value = over,
          onTap: opened,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              UnpostedColumns.row(
                face: Center(
                  child: GitHubFace(
                    login: row.author,
                    url: row.avatarUrl,
                    size: UnpostedColumns.face,
                  ),
                ),
                on: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3.5,
                  children: [title, byline],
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
              // Over its end, on its hover's ground, so that what it covers
              // doesn't show through.
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                child: ShownFade(
                  shown: hovered.value,
                  rest: const SizedBox.shrink(),
                  child: Container(
                    // Over the whole of its time, whatever it holds.
                    constraints: const BoxConstraints(
                      minWidth: UnpostedColumns.written + UnpostedColumns.gap,
                    ),
                    padding: const EdgeInsets.only(left: _actionsRoom),
                    alignment: Alignment.centerRight,
                    color: Color.alphaBlend(palette.hover, palette.page),
                    // Cut at the row's start while the list narrows under a
                    // review taking the window, never pressed.
                    child: UnconstrainedBox(
                      alignment: Alignment.centerRight,
                      constrainedAxis: Axis.vertical,
                      clipBehavior: Clip.hardEdge,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          if (onPost case final onPost?)
                            Button(
                              label: row.kind.postLabel,
                              small: true,
                              onPressed: () => onPost(ref),
                            ),
                          if (onDelete case final onDelete?)
                            IconButtonGhost(
                              glyph: Glyphs.trash,
                              label: deleteLabel,
                              firstClickOnly: true,
                              onPressed: () => onDelete(ref),
                            ),
                        ],
                      ),
                    ),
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
            ...messageLineSpans(row.words, palette: palette, fontSize: size),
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

/// A project's PRs' or Issues' view, [builder], given what opens Post's own
/// sheet for a row of what you haven't posted: Post review's
/// ([PostReviewSheet]) or Post reply's ([PostReplySheet]), as the review's
/// and the issue's own buttons open them. It holds the sheet itself, never
/// inside the row, which goes as Post sends it, nor the list, which goes
/// with the last.
///
/// A review begun on GitHub alone has its page made first, as a click on
/// its pull request makes it; a reply still in its issue's box is kept
/// first, as the box's own Post reply keeps it. One the server refuses says
/// why in the menu's toast.
class UnpostedPost extends HookConsumerWidget {
  const UnpostedPost({super.key, required this.project, required this.builder});

  final ProjectId project;
  final Widget Function(
    BuildContext context,
    void Function(WidgetRef ref, Unposted row) post,
  )
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asks = useMemoized(PopoverAsks.new);
    useEffect(() => asks.dispose, [asks]);
    // What the sheet posts, by its review's page or its issue's number.
    final posts = useRef<({PageId? page, int number})?>(null);
    final going = useRef(false);
    // By a ref of the row's menu's, on the phone, which can outlast this view.
    Future<void> post(WidgetRef ref, Unposted row) async {
      if (going.value) return;
      going.value = true;
      final refused = ref.read(menuToastProvider.notifier);
      final backend = ref.read(backendProvider);
      try {
        final page = switch (row.kind) {
          UnpostedKind.review =>
            row.page ?? (await backend.openPull(project, row.number)).id,
          UnpostedKind.reply => null,
        };
        if (row.inBox) await backend.keepIssueBox(project, row.number);
        if (!context.mounted) return;
        posts.value = (page: page, number: row.number);
        asks.ask();
      } on Object catch (error, stack) {
        _refused(refused, error, stack, "while opening Post's sheet");
      } finally {
        going.value = false;
      }
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        builder(context, (ref, row) => unawaited(post(ref, row))),
        Positioned(
          top: 0,
          left: 0,
          child: Popover(
            sheetWidth: PostReviewSheet.width,
            asks: asks,
            anchor: (context, toggle) => const SizedBox.shrink(),
            panel: (context, close) => switch (posts.value) {
              (page: final page?, number: _) => PostReviewSheet(
                page: page,
                close: close,
              ),
              (page: null, :final number) => PostReplySheet(
                project: project,
                number: number,
                close: close,
              ),
              null => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }
}
