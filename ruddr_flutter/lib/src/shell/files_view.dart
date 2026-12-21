import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/code_grammar.dart';
import '../model/files.dart';
import '../model/highlight.dart';
import '../model/markdown_edits.dart' show MarkdownEdits;
import '../model/project.dart';
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/folding_row.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/popover.dart';
import '../widgets/side_roll.dart' show EdgeFades;
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/view_swap.dart';
import 'chat_area.dart' show viewRise;
import 'chat_avatar.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'chat_threads.dart';
import 'code_blame.dart';
import 'code_cursor.dart';
import 'code_layout.dart';
import 'code_path.dart';
import 'code_texts.dart';
import 'code_wrap.dart';
import 'code_peek.dart';
import 'box_lists.dart';
import 'composer.dart';
import 'files_state.dart';
import 'list_spots.dart';
import 'find_field.dart';
import 'list_groups.dart';
import 'on_its_way.dart';
import 'margin.dart';
import 'mentions.dart';
import 'vs_code.dart';
import 'composer_text.dart' show ComposerMarks;
import 'files_page.dart';
import 'page_edit.dart';
import 'page_life.dart' show AgentPageLife;
import 'page_pane.dart'
    show
        BarCount,
        BarLayout,
        BarPart,
        MarkdownEditor,
        MarkdownSend,
        PageEditsBar,
        PageMarginScroll,
        PageModeTabs,
        PageOrMarkdown,
        PageScroll,
        SavedToast,
        ThreadsToggle,
        marginHead,
        pageLayerColors;
import 'page_web.dart'
    show
        BlockLines,
        LayerNote,
        LoadFailed,
        PageBlockClick,
        PageBlockClosed,
        PageBlockTyped,
        PageEvent,
        PageKey,
        PageLayer,
        PageNoteClick,
        PagePlaces,
        PageSaveKey;
import 'window_keys.dart' show windowKey, windowKeysWork;
import 'path_tree.dart';
import 'project_work.dart';
import 'decisions_state.dart' show sidePanelProvider;
import 'rail_state.dart';
import 'read_selection.dart';
import 'review_code.dart';
import 'time.dart' show clockProvider;
import 'side_panel.dart' show sideWidthsProvider;
import 'side_widths.dart';

// Code's Files (A118; review.md, *Round 3*, Files; round 3 of design page
// 4, `#d-files`): the repository itself, the tree of the worktree you pick,
// Find first, a file read in the review's code view with its language's
// server, and notes on any lines, each a thread of the chat that answers
// it, in a margin beside the code as a review's are.

/// What project [project]'s Code shows: its Work or its Files, as its
/// switch says, the one it switches to fading in as another view does
/// (motion.md, *Another view fades in*): Files, forward, from below, and
/// Work, back, from above; the one it leaves only fades.
class ProjectCode extends ConsumerWidget {
  const ProjectCode({
    super.key,
    required this.project,
    this.switchOver = false,
  });

  final Project project;

  /// Whether Code's switch stands over what it shows, in a band of its own
  /// ([CodeSwitchBand]), as where its view's header can't hold it beside
  /// its heading (L482).
  final bool switchOver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = _codeView(project, ref.watch(codeShowsProvider(project.id)));
    if (!switchOver) return view;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CodeSwitchBand(child: CodeSwitch(project: project.id)),
        Expanded(child: view),
      ],
    );
  }
}

/// [project]'s Code as [shows] says, narrowed to [chat]'s work when
/// given: its Work, or its Files, fading in as another view does
/// (motion.md, *Another view fades in*): Files, forward, from below, and
/// Work, back, from above; the one it leaves only fades.
Widget _codeView(Project project, CodeShows shows, {ChatId? chat}) => ViewSwap(
  rise: shows == CodeShows.files ? viewRise : -viewRise,
  child: switch (shows) {
    CodeShows.work => ProjectWork(
      key: const ValueKey(CodeShows.work),
      project: project,
      chat: chat,
    ),
    CodeShows.files => ProjectFiles(
      key: const ValueKey(CodeShows.files),
      project: project,
      chat: chat,
    ),
  },
);

/// How far Code's switch in a chat's Code door stands under the door's
/// title, and over the column under it (review.md, *Round 5*, *Code's
/// switch*).
const codeSwitchBand = 12.0;

/// A chat's code in its Code door (A156; review.md, *Round 4*, Where a
/// review opens): Code's switch over what it shows, [shows], as the door
/// keeps it, the rail's tabs in a band of their own under the door's title,
/// from the edge both views stand their content on, Files' Find's and
/// Work's rows' ([codeColumnSide]; look.md, *Tabs*; buttons/p3 A): the
/// chat's work, as Code's Work lists it for the chat, a row opening its
/// review in the door; or its worktree's files, as
/// Code's Files reads them, its own ([FilesOf]): the worktree the chat
/// works in, its file and folders where the door left them, the
/// project's Files untouched.
class ChatCode extends ConsumerWidget {
  const ChatCode({super.key, required this.chat, required this.shows});

  final ChatId chat;
  final CodeShows shows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(
      chatsProvider.select(
        (chats) => chats.value
            ?.where((each) => each.id == chat)
            .firstOrNull
            ?.projectId,
      ),
    );
    final project = id == null
        ? null
        : ref.watch(
            projectsProvider.select(
              (projects) =>
                  projects.value?.where((each) => each.id == id).firstOrNull,
            ),
          );
    if (project == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CodeSwitchBand(
          child: Tabs<CodeShows>(
            values: CodeShows.values,
            chosen: shows,
            labelOf: (shows) => shows.label,
            onChosen: ref.read(sidePanelProvider.notifier).showCode,
            height: Tabs.heightOn(context),
          ),
        ),
        Expanded(child: _codeView(project, shows, chat: chat)),
      ],
    );
  }
}

/// Code's switch, [child], in a band of its own over what it shows, from
/// the edge both its views stand their content on, Files' Find's and
/// Work's rows' ([codeColumnSide]; look.md, *Tabs*), as far under the head
/// as over the column's edge, as the review's list holds its keys (A272;
/// review.md, *Round 5*, *Code's switch*): a chat's Code door's, and a
/// project's Code's where its header can't hold it (L482).
class CodeSwitchBand extends StatelessWidget {
  const CodeSwitchBand({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      codeColumnSide,
      codeSwitchBand,
      codeColumnSide,
      codeSwitchBand,
    ),
    child: Align(alignment: Alignment.centerLeft, child: child),
  );
}

/// What Code's head holds after its switch while Files shows (`.cvh .wt`,
/// `.ib2`): the worktree's picker, Wrap while a file shows
/// (review-speed/p4 n3) and Open in VS Code. Short of room, the picker's
/// words end in …, its chevron kept, and the two buttons stay whole
/// (L482).
class FilesHeadActions extends ConsumerWidget {
  const FilesHeadActions({super.key, required this.project});

  final ProjectId project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FilesOf files = (project: project, chat: null);
    // They fade with Files' view.
    return AnimatedSwitcher(
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      child: ref.watch(codeShowsProvider(project)) != CodeShows.files
          ? const SizedBox.shrink(key: ValueKey(CodeShows.work))
          : Row(
              key: const ValueKey(CodeShows.files),
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Flexible(child: WorktreePicker(files: files)),
                if (ref.watch(filesPlaceProvider(files)).file != null)
                  const CodeWrapButton(),
                OpenInVsCode(files: files),
              ],
            ),
    );
  }
}

/// What [worktree]'s row and chip say: its name and its branch, or that
/// its HEAD is detached.
String worktreeLabel(FilesWorktree worktree) =>
    '${worktree.name} · ${worktree.branch ?? 'detached'}';

/// The worktree picker (`.wt`; A118's answer 3): a chip saying the worktree
/// Files reads, whose menu lists every worktree of the repository, the main
/// one first, each with the faces of the chats working there; Ruddr's own
/// and the members' checks folded under the worktree they sit in, as N
/// more, until a click opens them. A pick reads that worktree, its tree
/// closed and no file open. A project's folder in no repository has none
/// (S212): Files reads the folder alone.
class WorktreePicker extends HookConsumerWidget {
  const WorktreePicker({super.key, required this.files});

  /// Whose Files it picks for.
  final FilesOf files;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worktrees =
        ref.watch(filesWorktreesProvider(files.project)).value ??
        const <FilesWorktree>[];
    final shown = ref.watch(filesWorktreeProvider(files));
    // A folder in no repository has no worktree to pick (S212).
    final repository = ref.watch(
      projectsProvider.select(
        (projects) =>
            projects.value
                ?.where((each) => each.id == files.project)
                .firstOrNull
                ?.repository ??
            true,
      ),
    );
    if (shown == null || !repository) return const SizedBox.shrink();
    final large = FormFactor.of(context) == FormFactor.phone;
    return Semantics(
      label: 'Worktree',
      child: Popover(
        anchor: (context, toggle) => HeaderChip(
          label: worktreeLabel(shown),
          onTap: toggle,
          large: large,
          // Short of room in a head, its words give way to … before
          // what stands beside them does (L482).
          givesWay: true,
        ),
        panel: (context, close) => _WorktreeMenu(
          project: files.project,
          worktrees: worktrees,
          shown: shown,
          onPick: (worktree) {
            close();
            ref.read(filesPlaceProvider(files).notifier).pick(worktree.path);
          },
        ),
      ),
    );
  }
}

/// The picker's rows (A118's answer 3): each worktree that stands on its
/// own, the main one first, then the others in their order, with the
/// folded ones under it, Ruddr's own and the checks: each under the one it
/// sits in, or, where that one is folded too, under the one that holds
/// it, so that every worktree is in reach. The main one stands on its own
/// whatever it is, as at a detached HEAD, which the server holds as a
/// check within itself, and so does a folded one whose holder isn't
/// listed.
List<({FilesWorktree worktree, List<FilesWorktree> folded})> worktreeRowsOf(
  List<FilesWorktree> worktrees,
) {
  final byPath = {for (final each in worktrees) each.path: each};
  final main = worktrees.where((each) => each.main).firstOrNull;
  bool stands(FilesWorktree worktree) => worktree.main || !worktree.folded;
  final under = <String, List<FilesWorktree>>{};
  final rows = <FilesWorktree>[];
  for (final worktree in worktrees) {
    if (stands(worktree)) {
      rows.add(worktree);
      continue;
    }
    final seen = {worktree.path};
    FilesWorktree? holder;
    for (var at = worktree; ;) {
      final next = byPath[at.within ?? main?.path];
      if (next == null || !seen.add(next.path)) break;
      if (stands(next)) {
        holder = next;
        break;
      }
      at = next;
    }
    if (holder == null) {
      rows.add(worktree);
    } else {
      (under[holder.path] ??= []).add(worktree);
    }
  }
  return [
    for (final worktree in [
      ...rows.where((each) => each.main),
      ...rows.where((each) => !each.main),
    ])
      (worktree: worktree, folded: under[worktree.path] ?? const []),
  ];
}

/// The picker's menu: [worktreeRowsOf]'s rows, each worktree folded under
/// another behind its N more, which opens them downward from its row and
/// folds them back into it (motion.md, *Lists*).
class _WorktreeMenu extends HookConsumerWidget {
  const _WorktreeMenu({
    required this.project,
    required this.worktrees,
    required this.shown,
    required this.onPick,
  });

  final ProjectId project;
  final List<FilesWorktree> worktrees;
  final FilesWorktree shown;
  final ValueChanged<FilesWorktree> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = worktreeRowsOf(worktrees);
    // The folded ones whose rows show, by the worktree they fold under;
    // the one shown's, from the start.
    final opened = useState<Set<String>>({
      for (final (:worktree, :folded) in rows)
        if (folded.any((each) => each.path == shown.path)) worktree.path,
    });
    MenuItem itemOf(FilesWorktree worktree) => MenuItem(
      key: ValueKey(worktree.path),
      label: worktree.name,
      detail: worktree.branch ?? 'detached',
      glyph: Glyphs.branch,
      chosen: worktree.path == shown.path,
      trailing: _Faces(chats: worktree.chats),
      onTap: () => onPick(worktree),
    );
    return MenuPanel(
      width: 300,
      sheetTitle: const SheetTitle(title: Text('Worktrees')),
      children: [
        for (final (:worktree, :folded) in rows) ...[
          itemOf(worktree),
          if (folded.isNotEmpty) ...[
            MenuItem(
              key: ValueKey('more:${worktree.path}'),
              label: '${folded.length} more',
              glyph: opened.value.contains(worktree.path)
                  ? Glyphs.chevronDown
                  : Glyphs.chevronRight,
              onTap: () => opened.value = opened.value.contains(worktree.path)
                  ? ({...opened.value}..remove(worktree.path))
                  : {...opened.value, worktree.path},
            ),
            Fold(
              key: ValueKey('folded:${worktree.path}'),
              child: opened.value.contains(worktree.path)
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [for (final each in folded) itemOf(each)],
                    )
                  : null,
            ),
          ],
        ],
      ],
    );
  }
}

/// The faces of [chats], the latest first, two at the most, as a row of
/// Work has them.
class _Faces extends ConsumerWidget {
  const _Faces({required this.chats});

  final List<ChatId> chats;

  /// How big each face is.
  static const _size = 18.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = [
      for (final id in chats.take(2))
        ?ref.watch(drawnChatOf(id)).chats.firstOrNull,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    // As wide as the faces stand, the second past the first.
    return SizedBox(
      width: _size + (shown.length - 1) * _size,
      child: WorkFaces(chats: shown, size: _size),
    );
  }
}

/// The link that opens [file] at [line] in VS Code ([vsCodeLink]).
Uri vsCodeLinkOf(FilesFile file, int line) =>
    vsCodeLink(file.full, line, distro: file.wslDistro);

/// Open in VS Code (`.ib2`), with its tip: the file open, at the line in
/// front of you, the first while none is; nothing while no file is open.
class OpenInVsCode extends ConsumerWidget {
  const OpenInVsCode({super.key, required this.files});

  /// Whose Files' file it opens.
  final FilesOf files;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worktree = ref.watch(filesWorktreeProvider(files));
    final place = ref.watch(filesPlaceProvider(files));
    final path = place.file;
    final file = worktree == null || path == null
        ? null
        : ref
              .watch(
                filesShownProvider((
                  project: files.project,
                  worktree: worktree.path,
                  path: path,
                )),
              )
              .value
              ?.file;
    if (file == null) return const SizedBox.shrink();
    final line = place.line ?? 1;
    return VsCodeButton(link: vsCodeLinkOf(file, line), line: line);
  }
}

/// Code's Files (`.rv3`): given the window, the tree's column with Find
/// first at the left, then the file open, its margin of threads beside it;
/// on the phone, Code's switch, the picker and Find over the tree, a file
/// opening on its own screen ([FilesFileScreen]). In [chat]'s Code door,
/// the chat's own Files ([FilesOf]), on the worktree it works in, with
/// neither the switch, the door's above it, nor the picker (A156).
class ProjectFiles extends ConsumerWidget {
  const ProjectFiles({super.key, required this.project, this.chat});

  final Project project;
  final ChatId? chat;

  /// Whose Files it shows.
  FilesOf get files => (project: project.id, chat: chat);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final worktrees = ref.watch(filesWorktreesProvider(project.id));
    final worktree = ref.watch(filesWorktreeProvider(files));
    // Until its worktrees are in, Ruddr's face in its middle once they've
    // been on their way a while, Code's switch over it on the phone; what
    // they open fades in as it goes (loading.md).
    final wait = worktree == null
        ? waitOf(
            worktrees,
            reading: "Reading ${project.name}'s files",
            failed: "Couldn't read ${project.name}'s files",
            again: () => ref.invalidate(filesWorktreesProvider(project.id)),
          )
        : null;
    final switchRow = chat != null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: Row(
              spacing: 10,
              children: [
                CodeSwitch(project: project.id),
                Flexible(child: WorktreePicker(files: files)),
              ],
            ),
          );
    return WaitsFor(
      wait: wait,
      frame: phone
          ? (face) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?switchRow,
                Expanded(child: face),
              ],
            )
          : null,
      builder: (context) => _view(context, ref, worktree, switchRow),
    );
  }

  Widget _view(
    BuildContext context,
    WidgetRef ref,
    FilesWorktree? worktree,
    Widget? switchRow,
  ) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final column = worktree == null
        ? const SizedBox.shrink()
        : _FilesColumn(files: files, worktree: worktree);
    if (phone) {
      return Semantics(
        container: true,
        label: "The project's files",
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?switchRow,
            Expanded(child: column),
          ],
        ),
      );
    }
    final path = ref.watch(
      filesPlaceProvider(files).select((place) => place.file),
    );
    return Semantics(
      container: true,
      label: "The project's files",
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: filesTreeWidth,
            child: DecoratedBox(
              // On the code's ground, as the review's list (round 4, n42).
              decoration: BoxDecoration(
                color: palette.page,
                border: PixelBorder.of(
                  context,
                  right: BorderSide(color: palette.line),
                ),
              ),
              child: column,
            ),
          ),
          Expanded(
            // Each file's own, its face kept as the next takes its place
            // (loading/p4 A).
            child: FacePlace(
              child: switch ((worktree, path)) {
                (final worktree?, final path?) => FilesCode(
                  key: ValueKey((worktree.path, path)),
                  files: files,
                  worktree: worktree,
                  path: path,
                ),
                _ => Center(
                  child: Text(
                    'Pick a file, or find one',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// [text] once it has stood still for [pause], so that Find asks the
/// server once you stop typing; the empty text at once.
String useSettled(String text, {Duration pause = filesFindPause}) {
  final settled = useState(text);
  useEffect(() {
    if (text.trim().isEmpty) {
      settled.value = text;
      return null;
    }
    final wait = Timer(pause, () => settled.value = text);
    return wait.cancel;
  }, [text]);
  return settled.value;
}

/// How wide Files' tree stands beside the code (round 4's `.fv-tree`),
/// narrower than a review's list (`.rv-list`).
const filesTreeWidth = 252.0;

/// How long Find waits after your last key before it looks (A118's answer
/// 4).
const filesFindPause = Duration(milliseconds: 250);

/// The tree's column (`.rv3 .ct`): Find, "Find a file, or words in all",
/// then the tree of [worktree], or what Find found while it looks.
class _FilesColumn extends HookConsumerWidget {
  const _FilesColumn({required this.files, required this.worktree});

  final FilesOf files;
  final FilesWorktree worktree;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(filesFindProvider(files));
    final words = useSettled(find).trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            codeColumnSide,
            10,
            codeColumnSide,
            6,
          ),
          child: FindField(
            hint: 'Find a file, or words in all',
            text: find,
            maxWidth: double.infinity,
            onChanged: ref.read(filesFindProvider(files).notifier).look,
          ),
        ),
        Expanded(
          child: words.isEmpty
              ? FilesTreeList(files: files, worktree: worktree)
              : _FoundList(files: files, worktree: worktree, words: words),
        ),
      ],
    );
  }
}

/// A row of Files' column (`.ct-r.tr`), as a tree's rows stand
/// ([PathTreeRow]): [glyph], or a [file]'s mark ([FileMark]), then
/// [label], [detail] muted after it, in from
/// the column's side by [depth] steps, its folders' [lines] through it, on
/// the hover's ground once [chosen], with a dot at its end when [dot].
class FilesRow extends StatelessWidget {
  const FilesRow({
    super.key,
    this.glyph,
    this.file,
    required this.label,
    required this.onTap,
    this.detail,
    this.depth = 0,
    this.lines = const [],
    this.chosen = false,
    this.dot = false,
    this.mono = true,
    this.lead,
  });

  final GlyphData? glyph;

  /// The file it names, whose mark it leads with, in [glyph]'s place.
  final String? file;
  final String label;
  final String? detail;
  final int depth;
  final List<TreeLine> lines;
  final bool chosen;
  final bool dot;
  final bool mono;
  final String? lead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final size = phone ? 13.5 : 12.0;
    final lead = this.lead;
    return PathTreeRow(
      lines: lines,
      depth: depth,
      // As tall as it stood before the tree took its lines (round 4's
      // `.fv-tree .tr`, 25 px a row and 1 between).
      height: phone ? 40 : 26,
      label: label,
      selected: chosen,
      ground: chosen ? palette.hover : null,
      onTap: onTap,
      lead: switch (file) {
        final file? => FileMark(path: file, size: phone ? 17 : 15),
        null => Glyph(glyph!, size: phone ? 15 : 13, color: palette.ink3),
      },
      builder: (context, _) => Row(
        spacing: 6,
        children: [
          if (lead != null)
            Text(
              lead,
              style: TextStyle(
                fontFamily: Fonts.code,
                fontSize: size - 1,
                color: palette.ink3,
              ),
            ),
          // Its name keeps what room there is, its folder after it.
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: label),
                  if (detail case final detail?)
                    TextSpan(
                      text: '  $detail',
                      style: TextStyle(fontSize: size - 1, color: palette.ink3),
                    ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: mono ? Fonts.code : null,
                fontSize: size,
                color: palette.ink,
              ),
            ),
          ),
          if (dot) const UnreadDot(),
        ],
      ),
    );
  }
}

/// The tree of [worktree] (`.rv3 .ct`), walked as every tree of paths is
/// ([walkTree]): each folder's folders, then its files, a folder's held
/// open by a click on it, its rows opening under it, one step in, from the
/// tree held whole, with no call (A129), an open one holding one folder
/// alone standing as one row with it, as `lib/src`; each folder's line
/// running while more of it follows and closing on its last row (n30,
/// n41); a click on a file opens it, its row chosen; a file with an open
/// thread on its lines has a dot.
class FilesTreeList extends ConsumerWidget {
  const FilesTreeList({super.key, required this.files, required this.worktree});

  /// Whose Files it lists.
  final FilesOf files;
  final FilesWorktree worktree;

  ProjectId get project => files.project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(filesPlaceProvider(files));
    final places = ref.read(filesPlaceProvider(files).notifier);
    final noted = {
      for (final thread
          in ref
                  .watch(
                    filesNotesProvider((
                      project: project,
                      worktree: worktree.path,
                    )),
                  )
                  .value ??
              const <ChatThread>[])
        if (thread.open) ?thread.lines?.path,
    };
    // The whole tree, which each folder opens from with no call (A129).
    final at = (project: project, worktree: worktree.path);
    final read = ref.watch(filesTreeProvider(at));
    final tree = read.value;
    // Until it's in, Ruddr's face once it has been on its way a while, the
    // rows fading in as it goes (loading.md).
    if (tree == null) {
      return WaitsFor(
        wait: waitOf(
          read,
          reading: 'Reading the files',
          failed: "Couldn't read the files",
          again: () => ref.invalidate(filesTreeProvider(at)),
        ),
        builder: (_) => const SizedBox(),
      );
    }
    // Its top's rows take their places at once as they first come, as what
    // a list's start brings does; a folder's open in under it.
    final rows = [
      for (final (:entry, :label, :lines) in walkTree(
        under: tree.under,
        open: place.open.contains,
      ))
        FilesRow(
          key: ValueKey(entry.path),
          glyph: entry.folder
              ? (place.open.contains(entry.path)
                    ? Glyphs.chevronDown
                    : Glyphs.chevronRight)
              : null,
          file: entry.folder ? null : entry.path,
          label: label,
          depth: lines.length,
          lines: lines,
          chosen: !entry.folder && entry.path == place.file,
          dot: !entry.folder && noted.contains(entry.path),
          onTap: entry.folder
              ? () => places.toggle(entry.path)
              : () => places.openFile(entry.path),
        ),
    ];
    return WaitsFor(
      wait: null,
      builder: (_) => Semantics(
        container: true,
        label: 'Its tree',
        // A folder's rows open in under it as it opens, and fold away into
        // it as it closes, the rows below gliding (motion.md, *Lists*). A
        // chat's own stands where you left it (A344).
        child: GlideScrollView(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          spot: switch (files.chat) {
            final chat? =>
              ref.read(listSpotsProvider).scrollOf(chat, CodeShows.files),
            null => null,
          },
          child: GlideColumn(children: rows),
        ),
      ),
    );
  }
}

/// What Find found in [worktree] for [words] (A118's answer 4): Files, by
/// name, the closest first, each in its folder; then In files, the lines
/// that hold the words under their files, each line's number and text;
/// More found under either when the server found more. A file opens; a
/// line opens its file there.
class _FoundList extends ConsumerWidget {
  const _FoundList({
    required this.files,
    required this.worktree,
    required this.words,
  });

  final FilesOf files;
  final FilesWorktree worktree;
  final String words;

  ProjectId get project => files.project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final at = (project: project, worktree: worktree.path, words: words);
    final read = ref.watch(filesFoundProvider(at));
    final found = read.value;
    // Until it's in, Ruddr's face once it has been on its way a while
    // (loading.md).
    if (found == null) {
      return WaitsFor(
        wait: waitOf(
          read,
          reading: 'Looking for “$words”',
          failed: "Couldn't look for “$words”",
          again: () => ref.invalidate(filesFoundProvider(at)),
        ),
        builder: (_) => const SizedBox(),
      );
    }
    final places = ref.read(filesPlaceProvider(files).notifier);
    final file = ref.watch(
      filesPlaceProvider(files).select((place) => place.file),
    );
    final more = Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Text(
        'More found',
        style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
      ),
    );
    String folderOf(String path) {
      final at = path.lastIndexOf('/');
      return at < 0 ? '' : path.substring(0, at + 1);
    }

    final byFile = <String, List<FilesMatch>>{};
    for (final match in found.lines) {
      (byFile[match.path] ??= []).add(match);
    }
    return WaitsFor(
      wait: null,
      builder: (_) => Semantics(
        container: true,
        label: 'What Find found',
        child: GlideScrollView(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (found.names.isEmpty && found.lines.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Text(
                    'Nothing found',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
              if (found.names.isNotEmpty) ...[
                ListSection('Files', found.names.length),
                for (final path in found.names)
                  FilesRow(
                    key: ValueKey('name:$path'),
                    file: path,
                    label: path.split('/').last,
                    detail: folderOf(path),
                    chosen: path == file,
                    onTap: () => places.openFile(path),
                  ),
                if (found.moreNames) more,
              ],
              if (found.lines.isNotEmpty) ...[
                ListSection('In files', found.lines.length),
                for (final MapEntry(key: path, value: lines)
                    in byFile.entries) ...[
                  FilesRow(
                    key: ValueKey('in:$path'),
                    file: path,
                    label: path.split('/').last,
                    detail: folderOf(path),
                    onTap: () => places.openFile(path),
                  ),
                  for (final line in lines)
                    FilesRow(
                      key: ValueKey('line:$path:${line.line}'),
                      glyph: Glyphs.search,
                      lead: '${line.line}',
                      label: line.text.trim(),
                      depth: 1,
                      onTap: () => places.openFile(path, line: line.line),
                    ),
                ],
                if (found.moreLines) more,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// While [read], a long file, waits for its colours (A134), those of the
/// lines in view of [scroll], a screen around them, read at once
/// ([FilesShowing.colourLines]) by [showing], as [layout] places them: as
/// it opens and as it scrolls, on the desktop and the phone alike.
void colourInView(
  CodeLayout layout,
  ScrollController scroll,
  FilesShown? read,
  FilesShowing showing,
) {
  if (read == null || read.coloured || !scroll.hasClients) return;
  final position = scroll.position;
  final room = position.viewportDimension;
  // The line [down] the view ([CodeLayout.rowInView]).
  int? lineAt(double down) => switch (layout.rowInView(down, position.pixels)) {
    final at? => switch (layout.rows[at]) {
      CodeLine(:final line) => line.newLine,
      _ => null,
    },
    null => null,
  };
  final first = lineAt(-room) ?? 1;
  final last = lineAt(2 * room) ?? read.file.lines.length;
  showing.colourLines(first, last);
}

/// [file]'s rows as the review's code draws them, a line each, its
/// numbers in the gutter, and no change's box: a file read whole; those
/// you changed, [edited], by their numbers, marked so ([CodeLine.edited]).
List<CodeRow> fileRowsOf(
  String path,
  List<String> lines, {
  Set<int> edited = const {},
}) {
  final file = ReviewFile(path: path, changes: const []);
  return [
    for (final (at, text) in lines.indexed)
      CodeLine(
        file,
        null,
        ReviewLine(
          kind: ReviewLineKind.context,
          text: text,
          oldLine: at + 1,
          newLine: at + 1,
        ),
        first: false,
        edited: edited.contains(at + 1),
      ),
  ];
}

/// What the code's language reads of the file at [path] as [read] shows
/// it: its tokens as its grammar reads them, refined by its language's
/// server's once they come (A129).
CodeLanguage filesLanguageOf(String path, FilesShown? read) => read == null
    ? CodeLanguage.none
    : CodeLanguage(
        code: {path: ReviewFileCode(head: read.tokens)},
        grammar: {path: ReviewFileCode(head: read.colours)},
      );

/// [thread]'s lines as the code rings them.
CodeLines? fileLinesOf(ChatThread thread) => switch (thread.lines) {
  final lines? => (
    file: lines.path,
    first: lines.first,
    last: lines.last,
    side: CodeSide.head,
  ),
  null => null,
};

/// What the code's head says of [file] (`.cd-h`): why it shows no lines,
/// Binary or Over 4 MB; nothing for a file whose lines show, the bar naming
/// its folders, the file and its symbols alone (A298; code-ground/p1 A).
String? fileHeadOf(FilesFile file) => switch (file.text) {
  null => file.size > 4 << 20 ? 'Over 4 MB' : 'Binary',
  _ => null,
};

/// A Markdown file's page as Files shows it, on the desktop and on the
/// phone (A269, A302; docs.md, *A Markdown file in Files*): its view as its
/// life has it, at 100% as a browser draws it, in the page view a page's
/// pane shows; until its page shows, Ruddr's face saying it reads [name],
/// or why it couldn't, with Try again where trying again can help.
class FilesPageView extends StatelessWidget {
  const FilesPageView({super.key, required this.page, required this.name});

  final FilesPage page;
  final String name;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([page, page.life]),
    builder: (context, _) {
      final palette = Palette.of(context);
      final life = page.life;
      // Its text not drawn, or its drawing not shown.
      final failure = page.failure ?? life.failure;
      final wait = switch (failure) {
        final failure? => ViewFailed(
          "Couldn't read $name",
          why:
              whyOf(failure) ?? (failure is LoadFailed ? failure.reason : null),
          again: failure is Refused && !failure.passes
              ? null
              : page.failure != null
              ? page.again
              : life.again,
        ),
        null =>
          life.opening || page.version == null
              ? ViewReading('Reading $name')
              : null,
      };
      return ColoredBox(
        color: palette.well,
        child: life.view(
          key: ObjectKey(life),
          over: [
            Positioned.fill(
              child: IgnorePointer(
                ignoring: wait == null,
                child: WaitsFor(
                  wait: wait,
                  frame: (face) => ColoredBox(color: palette.well, child: face),
                  builder: (_) => const SizedBox(),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// The file open, given the window (`.rv3 .cd`, `.mg`): its head, its
/// path and its symbols; its lines in the
/// review's code view, highlighted, a hover on a name showing its type and
/// doc, and Ctrl+click or F12 opening its definition in a peek under its
/// line ([CodePeeks]); its threads in a margin beside it, each card level
/// with its lines, the lines of the one focused or rested on ringed. A
/// note starts as a review's does: Ctrl+click on a line, or a drag down
/// the gutter, its card opening level with them, the box focused. The
/// margin stands while the file has a thread or a note is written, until
/// you put it away; Threads on the head brings it back. A Markdown file's
/// stands beside its page too, in Read and Edit, each card level with the
/// block that holds its lines, and a Ctrl+click on a block notes its lines
/// (A301).
class FilesCode extends ConsumerStatefulWidget {
  const FilesCode({
    super.key,
    required this.files,
    required this.worktree,
    required this.path,
  });

  /// Whose Files it reads the file of.
  final FilesOf files;
  final FilesWorktree worktree;
  final String path;

  ProjectId get project => files.project;

  @override
  ConsumerState<FilesCode> createState() => _FilesCodeState();
}

class _FilesCodeState extends ConsumerState<FilesCode>
    with
        TickerProviderStateMixin,
        CodePeeks<FilesCode, String>,
        MarkdownEditor<FilesCode> {
  final _scroll = WheelGlideController();
  final _cards = ValueNotifier<Map<String, Rect>>(const {});
  final _rested = ValueNotifier<String?>(null);
  late final _marginIn = AnimationController(vsync: this);
  late final _marginInCurved = Motion.curved(_marginIn);
  bool _marginInSet = false;
  final _codeFocus = FocusNode();
  final _noteFocus = FocusNode();

  /// The cursor that reads the file (A152), the places of the symbol at it,
  /// read as it comes onto a name, only the newest landing, and the file's
  /// brackets, read from its grammar's tokens of it whole, which its kept
  /// scopes read too.
  final _cursor = CodeCursor();
  CodePlaces? _places;
  Object? _placesFor;
  final _texts = CodeTexts();

  /// The places' read, landing only while the file's text is still the one
  /// it was asked in (SPEC §12.5).
  late final _placesRead = KeyedReads<Object>((_) => _readFor?.file.hash);

  /// The file's blame (A153) as its text stood when read, by its hash, and
  /// its read, landing only while the text is still the one it's for.
  ({String hash, CodeBlame blame})? _blame;
  late final _blameRead = KeyedReads<Object>((_) => _readFor?.file.hash);

  /// The lines a new note takes, and whether it's being written.
  CodeLines? _new;
  bool _composing = false;

  /// Whether you put the margin away.
  bool _putAway = false;

  /// The rows laid out, where each starts, and as they come to rest, in
  /// the code view the review's code shares (A133).
  final _layout = CodeLayout();
  List<CodeRow> get _rows => _layout.rows;

  /// The read of the file its rows were last made of, those rows, its
  /// language, and what its head says of it ([fileHeadOf]); then what the
  /// rows were last laid out with. A build makes them again only once these
  /// change, never for a frame of a motion.
  FilesShown? _readFor;
  List<CodeRow> _plain = const [];
  CodeLanguage _language = CodeLanguage.none;
  String? _head;
  Object? _laidFor;

  /// How a Markdown file's tools in its head last laid out, which its
  /// title reads to give its lines up before they fold.
  final _headFolds = RowFolds();

  /// Lays the rows out for [read], the file as it's shown, with [peek],
  /// growing as it moves: what changed alone, its rows again only for
  /// another text.
  void _layOut(FilesShown? read, CodePeekHeld<String>? peek) {
    if (!identical(read, _readFor) || _laidFor == null) {
      final text = read?.file.text;
      if (read == null || text != _readFor?.file.text || _plain.isEmpty) {
        _plain = fileRowsOf(widget.path, read?.file.lines ?? const []);
      }
      _readFor = read;
      // Another text, or its language's server's tokens, which name what
      // the cursor stands on: the places at the cursor are read again,
      // once its rows are laid out, and only once what they're for changed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cursorMoved();
      });
      _head = read == null ? null : fileHeadOf(read.file);
      _language = filesLanguageOf(widget.path, read);
    }
    final moves =
        peek != null &&
        (popups.growth.isAnimating || popups.settle.isAnimating);
    final laidFor = (
      _plain,
      peek,
      moves,
      popups.growth.status == AnimationStatus.reverse,
    );
    if (laidFor == _laidFor) return;
    _laidFor = laidFor;
    final settled = withPeek(_plain, peekSettled(peek));
    if (!moves) return _layout.lay(settled);
    _layout.lay(withPeek(_plain, peekGrowing(peek)), settled: settled);
  }

  /// The go to a line it went for last.
  int _wentFor = -1;

  late final VoidCallback _leaveEscapes = EscapeOrder.join(_escape);

  FilesAt get _at => (
    project: widget.project,
    worktree: widget.worktree.path,
    path: widget.path,
  );

  /// A Markdown file read as its page (A269; docs.md, *A Markdown file in
  /// Files*): its view's life and your edit of it, kept while your changes
  /// wait ([FilesPages]); none for code, which stays VS Code's to edit
  /// (BRIEF §3).
  FilesPage? _page;
  StreamSubscription<PageEvent>? _heard;

  /// Where its page comes from, kept or new, and goes.
  late final FilesPages _pages = ref.read(filesPagesProvider);

  /// Where its page tells the block of each note on its lines stands, in
  /// Read and Edit (A301), as it scrolls; and where the block a new note
  /// is on last showed, first where you clicked it.
  final _pagePlaces = ValueNotifier<PagePlaces?>(null);
  Rect? _clickedAt;

  /// How far down its page is, and how tall, as it last told, for the
  /// page's one scrollbar at its margin's end (L95), as a page's pane has
  /// it.
  final _pageScroll = ValueNotifier<PageScroll>(const PageScroll());

  /// Whether its margin stood beside its page as it last built, its page's
  /// own scrollbar hidden while it does.
  var _marginBeside = false;

  /// The block of the lines a thread's go takes its page to, once it's
  /// put ([_putLayerSoon]).
  BlockLines? _goingTo;

  @override
  void initState() {
    super.initState();
    _leaveEscapes;
    final place = ref.read(filesPlaceProvider(widget.files));
    _wentFor = place.goes - 1;
    _scroll.addListener(_colourInView);
    _cursor.addListener(_cursorMoved);
    if (filesReadsAsPage(widget.path)) {
      final page = _pages.take(_at);
      _page = page;
      final editing = page.life.editing;
      // It opens as it reads (#files-b), but in its lines when Files goes
      // to a line of it with no thread's card focused, as a found line's
      // (A269's answer 4); a thread's go stays in Read, at its block
      // (A301's answer); and as you left it, your changes waiting.
      if (!editing.holds && place.line != null && place.focused == null) {
        editing.mode = PageMode.markdown;
      }
      _rested.addListener(_putLayerSoon);
      HardwareKeyboard.instance.addHandler(_key);
      editing
        ..actions = this
        ..addListener(_editingMoved);
      page.life.addListener(_lifeMoved);
      page
        ..addListener(_editingMoved)
        // A text that moved as its page drew it is Files' to read again,
        // its Markdown showing the text its page draws.
        ..onMoved = () => ref.invalidate(filesShownProvider(_at));
      _heard = page.life.events.listen(_hearPage);
      ref.listenManual(filesShownProvider(_at), (_, shown) {
        if (shown.value case final shown?) unawaited(page.read(shown.file));
      }, fireImmediately: true);
    }
  }

  /// What the page's view tells: your edit of it, and the window's keys,
  /// pressed in it, which do what they do anywhere, as a page's pane has
  /// them (navigation.md, *Doors, menus and keys*, rule 5).
  void _hearPage(PageEvent event) {
    if (!mounted) return;
    switch (event) {
      case PageBlockClick() ||
          PageBlockTyped() ||
          PageBlockClosed() ||
          PageSaveKey():
        editHeard(event);
      case PageKey(:final key):
        if (windowKeysWork(context, ref)) windowKey(ref, key);
      // A Ctrl+click on a block, or the Note chip on words, notes the lines
      // of the blocks it's on, its card opening level with them (A301).
      // Its lines are the file's as Save last wrote it, your changes waiting
      // moving the page's.
      case PageNoteClick(:final lines?, :final rect):
        final (:first, :last) = _ofFile(lines);
        _clickedAt = rect;
        _startNote((
          file: widget.path,
          first: first,
          last: last,
          side: CodeSide.head,
        ));
      case PagePlaces(:final notes):
        // A new note's card follows its block as the page scrolls, and stays
        // where the block last showed as it scrolls out of sight, as a
        // page's does.
        if (notes[_newNoteKey] case final rect? when rect != _clickedAt) {
          setState(() => _clickedAt = rect);
        }
        _pagePlaces.value = event;
        _pageScroll.value = PageScroll(
          y: event.y,
          height: event.height,
          viewport: event.viewport,
        );
      default:
    }
  }

  /// Tells its page Ctrl is held alone, or not, while it shows in Read or
  /// Edit, as a page's pane tells its own ([AgentPageLife.heardKey]).
  bool _key(KeyEvent event) {
    final page = _page;
    if (!mounted || page == null) return false;
    final told = page.life.heardKey(event, shows: !_inCode && _shows());
    if (told != null) unawaited(quietly(told, 'while telling the page Ctrl'));
    return false;
  }

  /// The file's threads on its lines, as Files reads them now.
  List<ChatThread> get _notesNow => notesOnFile(
    ref
            .read(
              filesNotesProvider((
                project: widget.project,
                worktree: widget.worktree.path,
              )),
            )
            .value ??
        const [],
    widget.path,
  );

  /// The layer its page wants (A301): each of the file's threads on its
  /// lines, and a new note's while its card stands, the page telling where
  /// the block of each is; the ring on the block of the note being
  /// written, else of the card rested on, else of the one focused, as the
  /// code rings their lines.
  PageLayer _layerWanted() {
    final notes = _notesNow;
    BlockLines? linesOf(String? key) => switch (notes
        .where((each) => 'thread:${each.id.value}' == key)
        .firstOrNull
        ?.lines) {
      final lines? => (first: lines.first, last: lines.last),
      null => null,
    };
    final focused = switch (ref
        .read(filesPlaceProvider(widget.files))
        .focused) {
      final id? => 'thread:${id.value}',
      null => null,
    };
    final writing = _new;
    final ringed = _composing && writing != null
        ? (first: writing.first, last: writing.last)
        : linesOf(_rested.value) ?? linesOf(focused);
    return PageLayer(
      notes: [
        for (final thread in notes)
          if (thread.lines case final lines?)
            LayerNote.onLines(
              'thread:${thread.id.value}',
              _onPage((first: lines.first, last: lines.last)),
            ),
        if (writing != null)
          LayerNote.onLines(
            _newNoteKey,
            _onPage((first: writing.first, last: writing.last)),
          ),
      ],
      ring: ringed == null ? null : (path: '', text: ''),
      ringLines: ringed == null ? null : _onPage(ringed),
    );
  }

  /// Where the file's [lines], as Save last wrote it, which its notes are
  /// on, stand on the page you edit, your changes waiting for Save moving
  /// them (A301).
  BlockLines _onPage(BlockLines lines) => switch (_page?.life.editing.edits) {
    final edits? => edits.editedOf(lines.first, lines.last),
    null => lines,
  };

  /// The file's lines, as Save last wrote it, that the page's [lines]
  /// stand for, as [_onPage] reads them back.
  BlockLines _ofFile(BlockLines lines) => _page?.linesInFile(lines) ?? lines;

  /// Puts the layer its page wants on it once it shows, its own scrollbar
  /// hidden while its margin stands, and what came meanwhile after it;
  /// then takes it to the block of a thread's go ([FilesPage.put]).
  void _putLayerSoon() {
    final page = _page;
    if (!mounted || page == null) return;
    final going = _goingTo;
    _goingTo = null;
    page.put(
      _layerWanted(),
      // One scrollbar beside the margin, the app's at its end (L95).
      ownBar: !_marginBeside,
      goTo: going == null ? null : _onPage(going),
    );
  }

  /// As its view's life moves: a version shown, which the text you edit
  /// follows while none of your words holds it.
  void _lifeMoved() {
    if (!mounted) return;
    versionMoved();
    setState(() {});
    _putLayerSoon();
  }

  /// As your edit moves: how it reads, which the margin follows; and as
  /// its page draws a text, or can't.
  void _editingMoved() {
    if (mounted) setState(() {});
  }

  // Your edit of a Markdown file (A269): of the text Files read of it, the
  // one its view shows once it does, and Save writing the file in the
  // folder picked (S408's files.save).

  @override
  AgentPageLife get editedLife => _page!.life;

  @override
  int? get editedVersion => _page?.life.shown ?? _page?.version;

  @override
  Future<String?> textOf(int version) async => _page?.textOf(version);

  /// Its Markdown is the file as it stands, read-only while your changes
  /// wait (A269's answer 3).
  @override
  bool get editsMarkdown => false;

  @override
  MarkdownSend get sendOf {
    final page = _page!;
    final at = _at;
    final backend = ref.read(backendProvider);
    final windows = ProviderScope.containerOf(context, listen: false);
    return (sent) async {
      final opened =
          page.textOf(sent.version) ??
          (throw StateError('no text of v${sent.version} of ${at.path}'));
      final done = await backend.filesSave(
        at.project,
        at.worktree,
        at.path,
        opened: opened,
        changes: sent.pending,
      );
      // The chat told is the one working there as the save wrote it, which
      // the server reads from the worktrees as they stand then, as Files
      // reads them again now, before its toast names it (A269's answer 1).
      if (done.saved.isNotEmpty) {
        try {
          await windows.refresh(filesWorktreesProvider(at.project).future);
        } on Exception catch (error, stack) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'ruddr',
              context: ErrorDescription("while reading who's told of a save"),
            ),
          );
        }
      }
      // Files reads it again: saved, the page draws what was written
      // (#files-d); refused, Markdown shows the words its agent wrote there,
      // as the file stands (A269's answer 3). Gone, it reads it again as it
      // opens it.
      if (mounted) ref.invalidate(filesShownProvider(at));
      return done;
    };
  }

  @override
  Future<void> quietly(Future<void> future, String doing) async {
    try {
      await future;
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      );
    }
  }

  /// Whether it shows the file's lines in the code view: code, or a
  /// Markdown file in Markdown (#files-c).
  bool get _inCode =>
      _page == null || _page!.life.editing.mode == PageMode.markdown;

  /// The cursor moved: the places of the name it's on are read, as its
  /// language's server marks them, and those of a name it left go.
  void _cursorMoved() {
    final at = _cursor.at;
    final index = at == null ? null : _layout.indexOf(at.row);
    final row = index == null ? null : _layout.rows[index];
    final number = row is CodeLine ? row.line.newLine : null;
    if (number != null) _readBlame();
    final name = at == null || row is! CodeLine
        ? null
        : _layout.lines
              .tokensOf(_language, row)
              .where(
                (token) =>
                    token.kind.isName &&
                    token.start <= at.offset &&
                    at.offset <= token.end,
              )
              .firstOrNull;
    final lacks = _readFor?.lacks.contains(CodePart.places) ?? false;
    if (number == null || name == null || lacks) {
      _placesFor = null;
      _placesRead.drop(#places);
      if (_places != null && mounted) setState(() => _places = null);
      return;
    }
    // In its text as it stands: another asks again.
    final asked = (widget.path, number, name.start, _readFor?.file.hash);
    if (asked == _placesFor) return;
    _placesFor = asked;
    if (_places != null) setState(() => _places = null);
    final read = _placesRead.begin(#places);
    unawaited(
      ref
          .read(backendProvider)
          .filesPlaces(
            widget.project,
            widget.worktree.path,
            widget.path,
            number,
            name.start,
          )
          .then((places) {
            if (!mounted || !read.lands) return;
            read.end();
            setState(
              () => _places = (
                path: widget.path,
                side: CodeSide.head,
                places: places,
              ),
            );
          }, onError: (Object _) => read.end()),
    );
  }

  /// The file's blame as its text stands (S199), read once for each text as
  /// the cursor comes into it; none for a text no longer its own.
  void _readBlame() {
    final hash = _readFor?.file.hash;
    if (hash == null || _blame?.hash == hash || _blameRead.reading(#blame)) {
      return;
    }
    final read = _blameRead.begin(#blame);
    unawaited(
      ref
          .read(backendProvider)
          .filesBlame(widget.project, widget.worktree.path, widget.path, hash)
          .then((blame) {
            if (!mounted || !read.lands) return;
            read.end();
            if (blame == null) return;
            setState(() => _blame = (hash: hash, blame: blame));
          }, onError: (Object _) => read.end()),
    );
  }

  /// The blame [row], the cursor's line, ends with (round 4's *Blame on the
  /// cursor's line*), its card's button opening its commit in History in
  /// the review of the team that landed it, where that review holds it
  /// (L364): Files has no History of its own. None before the blame of its
  /// text is read. Its room is its words' at [scaler].
  CodeCursorEnd? _blameOf(CodeLine row, TextScaler scaler) {
    final number = row.line.newLine;
    final blame = _blame;
    if (number == null || blame == null || blame.hash != _readFor?.file.hash) {
      return null;
    }
    final commit = blame.blame.on(number);
    if (commit == null) return null;
    final (:room, :lead) = CodeBlameEnd.roomOf(
      commit,
      ref.read(clockProvider).now(),
      scaler,
    );
    final team = commit.landed.firstOrNull?.coordinator;
    return (
      end: CodeBlameEnd(
        commit: commit,
        onHistory: switch (team) {
          final team? when commit.held =>
            () => ref
                .read(chatActionsProvider)
                .reviewWork(
                  team,
                  expand: widget.files.chat == null,
                  commit: commit.sha,
                ),
          _ => null,
        },
      ),
      room: room,
      lead: lead,
    );
  }

  /// The file's whole text, its brackets read from its grammar's tokens
  /// once that has read it whole, as it colours it (A134); a file of no
  /// grammar's at once, plain, its kept scopes standing as its language's
  /// server declares them. Its lines are split once for each text.
  CodeText? _textOf() {
    final read = _readFor;
    final hash = read?.file.hash;
    final grammar = grammarOf(widget.path) != null;
    if (read == null ||
        hash == null ||
        read.file.text == null ||
        (grammar && !read.coloured)) {
      return null;
    }
    return _texts.ofRead(
      (widget.path, hash),
      () => read.file.lines,
      grammar ? read.colours : null,
    );
  }

  /// Goes to [where], a kept scope's line or a symbol's, the cursor on its
  /// name once the code shows it.
  void _goToWhere(CodeWhere where) {
    _codeFocus.requestFocus();
    ref
        .read(filesPlaceProvider(widget.files).notifier)
        .openFile(widget.path, line: where.line);
    final row = _layout.rows
        .whereType<CodeLine>()
        .where((row) => row.line.newLine == where.line)
        .firstOrNull;
    if (row != null) _cursor.put((row: row.id, offset: where.offset ?? 0));
  }

  /// How many lines the code's pane shows, less one: what the page keys
  /// move the cursor by.
  int get _pageLines => !_scroll.hasClients
      ? 1
      : math.max(
          1,
          (_scroll.position.viewportDimension / codeLineHeight).floor() - 1,
        );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    pacePeek();
    _marginIn.duration = Motion.of(context).medium;
    // A Markdown file's page takes the app's colours, as they change.
    if (_page case final page?) {
      unawaited(
        quietly(
          page.life.theme(pageLayerColors(Palette.of(context))),
          "while giving a page the app's colours",
        ),
      );
    }
  }

  /// While a long file's colours are on their way (A134), those of the
  /// lines in view, a screen around them, read at once, as it opens and as
  /// it scrolls.
  void _colourInView() {
    if (!mounted) return;
    colourInView(
      _layout,
      _scroll,
      _readFor,
      ref.read(filesShownProvider(_at).notifier),
    );
  }

  @override
  void dispose() {
    if (_page case final page?) {
      HardwareKeyboard.instance.removeHandler(_key);
      unawaited(_heard?.cancel());
      page.life.removeListener(_lifeMoved);
      page
        ..removeListener(_editingMoved)
        ..onMoved = null;
      final editing = page.life.editing..removeListener(_editingMoved);
      if (identical(editing.actions, this)) editing.actions = null;
      // Kept while your changes wait, or let go.
      _pages.release(page);
    }
    _leaveEscapes();
    _scroll.dispose();
    _layout.dispose();
    _cards.dispose();
    _rested
      ..removeListener(_putLayerSoon)
      ..dispose();
    _pagePlaces.dispose();
    _pageScroll.dispose();
    _marginInCurved.dispose();
    _marginIn.dispose();
    disposePeek();
    _codeFocus.dispose();
    _noteFocus.dispose();
    _cursor.removeListener(_cursorMoved);
    _cursor.dispose();
    _texts.dispose();
    super.dispose();
  }

  /// Whether the margin stands beside the code, or a Markdown file's page
  /// in Read and Edit (A301).
  bool _marginShowsWith(List<ChatThread> notes) =>
      _composing || (!_putAway && notes.isNotEmpty);

  void _moveMargin(bool shows) {
    if (!_marginInSet) {
      _marginInSet = true;
      _marginIn.value = shows ? 1 : 0;
      return;
    }
    if (shows) {
      if (_marginIn.status != AnimationStatus.forward &&
          !_marginIn.isCompleted) {
        unawaited(_marginIn.forward());
      }
    } else if (_marginIn.status != AnimationStatus.reverse &&
        !_marginIn.isDismissed) {
      unawaited(_marginIn.reverse());
    }
  }

  /// Escape, while Files shows: the peek closes, then the note being
  /// written, then the card focused lets go.
  bool _escape() {
    if (!mounted || !_shows()) return false;
    if (peekCloses(_rows)) {
      closePeek();
      return true;
    }
    if (_composing) {
      _closeComposer();
      return true;
    }
    final places = ref.read(filesPlaceProvider(widget.files).notifier);
    if (ref.read(filesPlaceProvider(widget.files)).focused != null) {
      places.focus(null);
      return true;
    }
    return false;
  }

  /// Whether the window shows these Files: the project's Code's, or the
  /// chat's Code door's.
  bool _shows() => switch (widget.files) {
    (:final project, chat: null) =>
      switch (ref.read(openPageProvider)) {
            (final open, ProjectPage.code) => open.id == project,
            _ => false,
          } &&
          ref.read(codeShowsProvider(project)) == CodeShows.files,
    (project: _, :final chat?) =>
      ref.read(sidePanelProvider).codeFilesShown == chat,
  };

  /// Opens the definition of [name], on [row]'s line, in a peek under it
  /// (A102): at once when Ctrl+hover read it ahead (A129).
  Future<void> _openPeek(CodeLine row, CodeToken name) => askPeek(
    row,
    spelledIn(row, name),
    widget.path,
    (ask) => _peekOf(row, name, ask),
    key: _peekKeyOf(row, name),
    onShown: () => revealPeek(_layout, _scroll),
  );

  /// Reads [name]'s peek ahead, as Ctrl+hover shows it as a link (A129):
  /// its definition, and the file it's in, which Files keeps.
  void _readPeekAhead(CodeLine row, CodeToken name) =>
      readPeekAhead(_peekKeyOf(row, name), (ask) => _peekOf(row, name, ask));

  /// What [name]'s peek on [row]'s line is read for: where the name stands
  /// on its line, whatever kind it reads as, in the file's text as it
  /// shows, so that one read ahead before the file changed is read again.
  Object _peekKeyOf(CodeLine row, CodeToken name) =>
      (row.id, name.start, name.length, _readFor?.file.hash);

  /// What the peek shows of [name], on [row]'s line, at the worktree's
  /// head ([peekReadAt]).
  Future<CodePeekRead?> _peekOf(CodeLine row, CodeToken name, PeekAsk ask) {
    final number = row.line.newLine;
    if (number == null) return Future.value();
    return peekReadAt(
      widget.path,
      CodeSide.head,
      number,
      name.start,
      spelledIn(row, name),
      ask,
    );
  }

  @override
  CodeLayout get peekLayout => _layout;

  @override
  ScrollController get peekScroll => _scroll;

  /// The definitions of the name there, in the worktree, which Files reads
  /// at its head alone.
  @override
  Future<List<ReviewDefinition>> peekDefinitionsAt(
    String path,
    CodeSide side,
    int line,
    int start,
  ) => ref
      .read(backendProvider)
      .filesDefinition(widget.project, widget.worktree.path, path, line, start);

  @override
  Future<List<CodeUse>> peekUsesOf(CodeUses kind, ReviewDefinition at) => ref
      .read(backendProvider)
      .filesUses(
        kind,
        widget.project,
        widget.worktree.path,
        at.path,
        at.line,
        at.start,
      );

  /// Lines [from] to [to] of the file of [place], a definition in the
  /// worktree, coloured, none past its end: from its file read as Files
  /// keeps it, as its peek opens and as its lines scroll (L382).
  Future<CodePeekLines> _peekLinesAt(
    ReviewDefinition place,
    int from,
    int to,
  ) async {
    final kept = ref.read(filesKeptProvider);
    final at = (
      project: widget.project,
      worktree: widget.worktree.path,
      path: place.path,
    );
    final read = kept.of(at) ?? await kept.read(ref.read(backendProvider), at);
    final all = read.file.lines;
    final first = math.max(1, from);
    final last = math.min(all.length, to);
    // A long file read before its colours has its peek's lines coloured
    // at once, as the lines in view are.
    final colours = last < first
        ? const <int, List<CodeToken>>{}
        : coloursOfLines(read, place.path, first, last);
    return (
      first: first,
      lines: last < first ? const <String>[] : all.sublist(first - 1, last),
      tokens: {
        for (var line = first; line <= last; line++)
          if (refinedBy(
                colours[line] ?? const [],
                read.tokens[line] ?? const [],
              )
              case final tokens when tokens.isNotEmpty)
            line: tokens,
      },
    );
  }

  /// What reads the lines of [read]'s file as its peek scrolls (L382): a
  /// definition's in the worktree; none for a list's, or one with no file
  /// behind it, as the SDK's.
  Future<CodePeekLines> Function(int from, int to)? _peekLinesOf(
    CodePeekRead? read,
  ) {
    if (read == null || read.uses != null) return null;
    final place = read.place;
    if (!placeInRepository(place)) return null;
    return (from, to) => _peekLinesAt(place, from, to);
  }

  /// The definition at [place] as its peek shows it: its lines around it,
  /// coloured, when it's in the worktree, its file read as Files keeps it;
  /// one of the SDK's its one line.
  @override
  Future<CodePeekRead?> peekDefinitionOf(
    ReviewDefinition place,
    PeekAsk ask,
  ) async {
    if (!ask.still) return null;
    final inWorktree = placeInRepository(place);
    final CodePeekLines shown = inWorktree
        ? await _peekLinesAt(
            place,
            place.line - peekAbove,
            place.line + peekBelow,
          )
        : (
            first: place.line,
            lines: [place.text],
            tokens: await linesRead(place.path, place.line, [place.text]),
          );
    return (
      place: place,
      first: shown.first,
      lines: shown.lines,
      tokens: shown.tokens,
      inReview: inWorktree,
      inDiff: false,
      uses: null,
    );
  }

  /// A place in the worktree opens its file in Files, at its line, as Open
  /// file does; one outside it opens in the peek.
  @override
  bool peekGoesTo(CodeUse use) {
    if (!placeInRepository(use.place)) return false;
    _openFileAt(use.place);
    return true;
  }

  /// Open in VS Code, for the definition the peek shows: in the worktree,
  /// or one of the SDK's at its full path (A136).
  VoidCallback? _vsCodeOf(CodePeekRead? read) {
    if (read == null || read.uses != null) return null;
    final place = read.place;
    final link = vsCodeLink(
      fullPathOf(widget.worktree.path, place.path),
      place.line,
      distro: _readFor?.file.wslDistro,
    );
    return () => openInVsCode(ref, link);
  }

  /// Opens the peek's file in Files, at its definition, closing the peek.
  void _openPeekFile() {
    if (peekHeld?.read?.place case final place?) _openFileAt(place);
  }

  /// Opens [place]'s file in Files, at its line, closing the peek.
  void _openFileAt(ReviewDefinition place) {
    closePeek();
    ref
        .read(filesPlaceProvider(widget.files).notifier)
        .openFile(place.path, line: place.line);
  }

  /// What the language's server says of [name], on [row]'s line.
  Future<String?> _hoverOf(CodeLine row, CodeToken name) {
    final number = row.line.newLine;
    if (number == null) return Future.value();
    return ref
        .read(backendProvider)
        .filesHover(
          widget.project,
          widget.worktree.path,
          widget.path,
          number,
          name.start,
        );
  }

  /// Starts a note on [lines], its card opening level with them, the box
  /// focused, the margin coming in for it.
  void _startNote(CodeLines lines) {
    setState(() {
      _new = lines;
      _composing = true;
    });
    ref.read(filesPlaceProvider(widget.files).notifier).at(lines.first);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _composing) _noteFocus.requestFocus();
    });
  }

  void _closeComposer() {
    if (!_composing) return;
    setState(() => _composing = false);
    _codeFocus.requestFocus();
  }

  /// The note sent, its thread's card focused where it stands; nothing
  /// once Files no longer shows the file.
  void _sent(ChatThread thread) {
    if (!mounted) return;
    setState(() => _composing = false);
    ref.read(filesPlaceProvider(widget.files).notifier).focus(thread.id);
  }

  /// Where lines [first] to [last] stand beside the code, from the code's
  /// top: their first's row, by its id, as Files' rows name it
  /// ([fileRowsOf]), as far as the code scrolled.
  Rect? _codePlaceOf(String key, int first, int last) {
    final at = _layout.indexOf(('line', widget.path, null, first, first));
    if (at == null) return null;
    final scrolled = _scroll.hasClients ? _scroll.offset : 0.0;
    return Rect.fromLTWH(
      0,
      _layout.inView(at, scrolled),
      0,
      (last - first + 1) * codeLineHeight,
    );
  }

  /// Where the block of the note [key] stands beside a Markdown file's
  /// page (A301), [width] wide, from the page's top, in the app's points,
  /// as the page tells it in its own; a new note's where it last showed,
  /// first where you clicked it.
  Rect? _pagePlaceOf(String key, {required double width}) {
    final placed = _pagePlaces.value;
    final rect = key == _newNoteKey ? _clickedAt : placed?.notes[key];
    if (rect == null) return null;
    final scale = _pageScale(width);
    return Rect.fromLTWH(0, rect.top * scale, 0, rect.height * scale);
  }

  /// How many of the app's points a pixel of a Markdown file's page takes,
  /// the page [width] wide in them: the page draws at 100%, outside the
  /// app's zoom (pages.md, *A page at 100%*), as its viewport tells it.
  double _pageScale(double width) {
    final viewport = _pagePlaces.value?.viewport.width ?? 0;
    return viewport > 0 ? width / viewport : 1.0;
  }

  /// Takes the code to [line], a third down, through the one path to a
  /// row ([goToCodeRow]; A164), by its row's id.
  void _goToLine(int line) {
    final row = _rows
        .where((row) => row is CodeLine && row.line.newLine == line)
        .firstOrNull;
    if (row == null) return;
    unawaited(
      goToCodeRow(_layout, _scroll, CodeRowOf(row.id), glide: Duration.zero),
    );
  }

  /// A Markdown file as it reads (#files-b): its page as the server draws
  /// it, in the page view a page's pane shows ([FilesPageView]), Edit
  /// opening a block where you click it (#files-d); in Markdown, its lines
  /// in [code] over it (#files-c); a save's toast at its foot, naming the
  /// chat told, the one working there; and what an open block's styling is
  /// read under.
  Widget _asPage(FilesPage page, Widget code, String name) {
    final palette = Palette.of(context);
    final life = page.life;
    final told = widget.worktree.answers ?? widget.worktree.chats.firstOrNull;
    final toldName = told == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == told)
                  .firstOrNull
                  ?.name,
            ),
          );
    final view = FilesPageView(page: page, name: name);
    return Stack(
      fit: StackFit.expand,
      children: [
        PageOrMarkdown(
          editing: life.editing,
          ofEdits: false,
          page: view,
          // On the code's ground, over the page's.
          markdown: (_) => ColoredBox(color: palette.page, child: code),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SavedToast(
            saved: life.editing.saved,
            words: (_) => (
              'Saved',
              switch (toldName) {
                final name? => "· $name's agent is told what changed",
                null => null,
              },
            ),
          ),
        ),
        // What an open block's styling is read under (A268).
        Positioned(
          left: 0,
          top: 0,
          width: 0,
          height: 0,
          child: ComposerMarks(child: SizedBox.shrink(key: marks)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final file = ref.watch(filesShownProvider(_at));
    final notesRead = ref.watch(
      filesNotesProvider((
        project: widget.project,
        worktree: widget.worktree.path,
      )),
    );
    final notes = notesOnFile(notesRead.value ?? const [], widget.path);
    // What of Files' place the code takes: the card focused and the goes
    // to a line, not a folder of the tree or the line in front of you.
    final (focused: placeFocused, goes: goes) = ref.watch(
      filesPlaceProvider(
        widget.files,
      ).select((place) => (focused: place.focused, goes: place.goes)),
    );
    final places = ref.read(filesPlaceProvider(widget.files).notifier);
    final read = file.value;
    // Files' go: a thread's, its card focused, takes a Markdown file's page
    // to the block that holds its lines, in Read, its margin standing, once
    // its threads are read (A301's answer); a found line's takes the code
    // there, once its lines are here, a Markdown file's first into its
    // lines, the code view (A269's answer 4). Before the margin is placed,
    // which a thread's go brings back.
    if (read != null &&
        goes != _wentFor &&
        (_page == null || placeFocused == null || notesRead.hasValue)) {
      _wentFor = goes;
      final thread = notes.where((each) => each.id == placeFocused).firstOrNull;
      if (thread?.lines case final lines? when _page != null) {
        _goingTo = (first: lines.first, last: lines.last);
        // Its card stands, the margin put away or not, and it reads, from
        // Edit too, your changes waiting as they were (A301's answer 2;
        // round 3).
        _putAway = false;
        if (_page?.life.editing.mode != PageMode.read) {
          unawaited(
            quietly(chooseNow(PageMode.read), 'while going to a thread'),
          );
        }
        WidgetsBinding.instance.addPostFrameCallback((_) => _putLayerSoon());
      } else if (ref.read(filesPlaceProvider(widget.files)).line
          case final line?) {
        void go() => WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _goToLine(line);
        });
        if (_inCode) {
          go();
        } else {
          unawaited(
            quietly(
              chooseNow(PageMode.markdown).then((_) {
                if (mounted) go();
              }),
              'while going to a line',
            ),
          );
        }
      }
    }
    final shows = _marginShowsWith(notes);
    _moveMargin(shows);
    _marginBeside = shows && !_inCode;
    // Its page's layer follows the threads, the card focused and a new
    // note's (A301).
    if (_page != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _putLayerSoon());
    }
    final peek = switch (peekHeld) {
      final peek? when peek.at == widget.path => peek,
      _ => null,
    };
    _layOut(read, peek);
    // A long file's text stands before its colours: those in view are
    // read once it's drawn.
    if (read != null && !read.coloured) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _colourInView());
    }
    final language = _language;
    CodeLines? linesOf(String? key) => switch (key) {
      final key? when key.startsWith('thread:') => switch (notes
          .where((each) => 'thread:${each.id.value}' == key)
          .firstOrNull) {
        final thread? => fileLinesOf(thread),
        null => null,
      },
      _ => null,
    };
    final focusedKey = switch (placeFocused) {
      final id? => 'thread:${id.value}',
      null => null,
    };
    final tree =
        ref
            .watch(
              filesTreeProvider((
                project: widget.project,
                worktree: widget.worktree.path,
              )),
            )
            .value ??
        FilesTree.ofPaths([widget.path]);
    final pathBar = ValueListenableBuilder(
      valueListenable: _cursor.where,
      builder: (context, where, _) => CodePathBar(
        path: widget.path,
        tree: tree,
        symbols: where == null
            ? const []
            : symbolsAround(
                read?.symbols ?? const [],
                where.line,
                column: where.offset,
              ),
        declared: read?.symbols ?? const [],
        onFile: places.openFile,
        onSymbol: (symbol) => _goToWhere((
          file: ReviewFile(path: widget.path, changes: const []),
          side: CodeSide.head,
          line: symbol.nameLine,
          offset: symbol.nameStart,
        )),
      ),
    );
    final lines = switch (_head) {
      final head? => Text(
        head,
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
      ),
      null => null,
    };
    // The path bar on the page's ground, the code on its own under it
    // (code-ground/p1 A).
    final head = Container(
      height: marginHead,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: palette.page,
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: switch (_page) {
        // A Markdown file's, over its page and its margin, as its page's bar
        // (#files-b, #files-d; A301's answer 3): its path, and why no lines
        // show where none can (A298), then Threads, and its changes and its
        // switch once its text is read, laid out as a page's bar is
        // (page-bar/p1 A). Short of room,
        // its path gives way first, then Threads' words, then Threads and
        // its switch, into its ⋯; its file's name, what names it, goes
        // last, cut at its end once only ⋯ stands beside it (A301's round
        // 2 answer).
        final page? => CustomMultiChildLayout(
          delegate: BarLayout(
            gap: 10,
            titleLeast: codePathFileWidthIn(context, widget.path),
            buttonsLeast: IconButtonGhost.sideOf(small: true),
          ),
          children: [
            LayoutId(
              id: BarPart.title,
              child: _MarkdownTitle(
                path: widget.path,
                tools: _headFolds,
                bar: pathBar,
                file: CodePathFile(
                  path: widget.path,
                  tree: tree,
                  onFile: places.openFile,
                ),
                facts: [
                  if (lines case final lines?)
                    (
                      fact: lines,
                      width: lineWidthOf(
                        context,
                        lines.data!,
                        style: lines.style,
                      ),
                    ),
                ],
              ),
            ),
            LayoutId(
              id: BarPart.buttons,
              child: _MarkdownTools(
                page: page,
                folds: _headFolds,
                threads: notes.isNotEmpty || _composing ? notes.length : null,
                marginShows: shows,
                read: read?.file.text != null,
                onThreads: () => setState(() {
                  _putAway = shows;
                  if (shows) _composing = false;
                }),
              ),
            ),
          ],
        ),
        null => Row(
          spacing: 10,
          children: [
            // Its path keeps what room there is, its lines after it.
            Expanded(
              child: Row(
                spacing: 10,
                children: [
                  Flexible(child: pathBar),
                  ?lines,
                ],
              ),
            ),
            if (!shows && notes.isNotEmpty)
              Button(
                label: 'Threads',
                glyph: Glyphs.thread,
                detail: '${notes.length}',
                look: ButtonLook.ghost,
                small: true,
                onPressed: () => setState(() => _putAway = false),
              ),
          ],
        ),
      },
    );
    // Until it's in, Ruddr's face once it has been on its way a while, and
    // it fades in as the face goes (loading.md).
    final name = widget.path.split('/').last;
    final Widget inner;
    if (read == null) {
      inner = const SizedBox();
    } else if (read.file.text == null) {
      inner = Center(
        child: Text(
          "It can't be read here: Open in VS Code reads it",
          style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
        ),
      );
    } else {
      final code = Focus(
        focusNode: _codeFocus,
        // F12 opens a name's definition, and Alt+Z wraps the long lines, or
        // no longer does.
        onKeyEvent: (_, event) =>
            _codeFocus.hasPrimaryFocus &&
                (_cursor.keyed(event, _layout, page: _pageLines) ||
                    peekKey(
                      event,
                      (row, name) => unawaited(_openPeek(row, name)),
                    ) ||
                    codeWrapKey(ref, event))
            ? KeyEventResult.handled
            : KeyEventResult.ignored,
        child: ValueListenableBuilder(
          valueListenable: _rested,
          builder: (context, rested, _) => ReviewCode(
            layout: _layout,
            // The code's own ground, one for every place it shows
            // (review-r6/p1 A).
            ground: palette.codeInks.ground,
            wraps: ref.watch(codeWrapsProvider),
            popups: popups,
            language: language,
            scroll: _scroll,
            marked: const {},
            ringed: [
              if (linesOf(rested) ?? linesOf(focusedKey) case final lines?)
                (lines: lines, kind: null),
            ],
            taken: _composing ? _new : null,
            composing: _composing,
            cursor: _cursor,
            cursorEndOf: _blameOf,
            focus: _codeFocus,
            places: _places,
            textOf: (_, _) => _textOf(),
            symbolsOf: (_, _) => read.symbols,
            onScope: _goToWhere,
            onCursor: _codeFocus.requestFocus,
            onMark: (_, _) {},
            onNote: (lines) {
              _codeFocus.requestFocus();
              _startNote(lines);
            },
            onStand: (_) {},
            onOpen: (_) {},
            onLine: (row) {
              _codeFocus.requestFocus();
              if (row.line.newLine case final line?) places.at(line);
            },
            onName: (row, name) {
              _codeFocus.requestFocus();
              unawaited(_openPeek(row, name));
            },
            onLink: _readPeekAhead,
            hoverOf: _hoverOf,
            peekOf: (peek) => ReviewPeek(
              peek.read,
              name: peek.name,
              settle: peek.settle,
              failed: peek.failed,
              none: peek.none,
              finding: peek.finding,
              onClose: closePeek,
              onOpenFile: peek.read?.inReview ?? false ? _openPeekFile : null,
              onVsCode: _vsCodeOf(peek.read),
              onImplementations: peekImplementations(peek.read),
              onBack: peekBack,
              onName: followPeekName,
              onUse: goToPeekUse,
              rows: _layout.peekRowsOf(peek),
              rowsOf: _layout.peekLineRowsOf,
              readLines: _peekLinesOf(peek.read),
              wraps: _layout.wrap.wraps,
            ),
            onRinged: (_) {
              final key = linesOf(rested) != null ? rested : focusedKey;
              if (key == null) return;
              places.focus(ChatThreadId(int.parse(key.substring(7))));
            },
          ),
        ),
      );
      inner = switch (_page) {
        final page? => _asPage(page, code, name),
        null => code,
      };
    }
    final body = WaitsFor(
      placed: true,
      wait: read == null
          ? waitOf(
              file,
              reading: 'Reading $name',
              failed: "Couldn't read $name",
              again: () => ref.invalidate(filesShownProvider(_at)),
            )
          : null,
      builder: (_) => inner,
    );
    final marginWidth = ref.watch(
      sideWidthsProvider.select((widths) => widths.margin),
    );
    // A Markdown file's head stands over its page and its margin, as a
    // page's bar does (#doc-a; A301's answer 3), the margin's own head
    // gone; a code file's over its code alone, the margin beside it with
    // its own.
    final spans = _page != null;
    // Beside a Markdown file's page, the page's one scrollbar at the
    // margin's end, and the wheel and a touchpad over the margin scroll the
    // page, as beside a page (threads.md, *The margin has no scroll of its
    // own*; L95, L371).
    Widget margin(
      Widget margin, {
      required double pageWidth,
      required double marginLeft,
    }) => switch (_page) {
      final page? when !_inCode => PageMarginScroll(
        scroll: _pageScroll,
        pageWidth: pageWidth,
        atPage: false,
        onScrollTo: (y) => unawaited(
          quietly(
            page.life.surface.scrollTo(y),
            'while scrolling a page from its scrollbar',
          ),
        ),
        onScrollDown: (by, {required glides}) => unawaited(
          quietly(
            page.life.surface.scrollDown(by, glides: glides),
            'while scrolling a page from its margin',
          ),
        ),
        onWheel: (by, {required y}) => unawaited(
          quietly(
            page.life.surface.wheel(
              Offset(0, by),
              at: Offset(math.max(0, math.min(marginLeft, pageWidth) - 1), y),
              ratio: View.of(context).devicePixelRatio,
            ),
            "while turning a page's wheel from its margin",
          ),
        ),
        child: margin,
      ),
      _ => margin,
    };
    return LayoutBuilder(
      builder: (context, room) => ListenableBuilder(
        listenable: _marginIn,
        builder: (context, _) {
          final width = room.maxWidth;
          final grown = _marginInCurved.value;
          final marginAtRest = SideWidths.marginWithin(
            marginWidth,
            room: width,
          );
          final beside = shows || grown > 0;
          final codeWidth = beside
              ? math.max(0.0, width - marginAtRest)
              : width;
          final besideCode = [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: codeWidth,
              child: spans
                  ? body
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        head,
                        Expanded(child: body),
                      ],
                    ),
            ),
            if (beside)
              Positioned(
                left: width - marginAtRest * grown,
                top: 0,
                bottom: 0,
                width: marginAtRest,
                child: margin(
                  _FilesMargin(
                    files: widget.files,
                    worktree: widget.worktree,
                    path: widget.path,
                    notes: notes,
                    focused: placeFocused,
                    rects: _cards,
                    rested: _rested,
                    headed: !spans,
                    // Beside its lines in the code, or beside a Markdown
                    // file's page, its blocks (A301).
                    inCode: _inCode,
                    relayout: _inCode
                        ? Listenable.merge([_scroll, _layout.moved])
                        : _pagePlaces,
                    placeOf: _inCode
                        ? _codePlaceOf
                        : (key, _, _) => _pagePlaceOf(key, width: codeWidth),
                    composer: switch (_new) {
                      final lines? => (
                        lines: lines,
                        open: _composing,
                        focus: _noteFocus,
                        onClose: _closeComposer,
                        onGone: () => setState(() => _new = null),
                        onSent: _sent,
                      ),
                      null => null,
                    },
                    onClose: () => setState(() {
                      _putAway = true;
                      _composing = false;
                    }),
                    // In the page's pixels, as a page's pane levels its page
                    // (page_margin.dart), gliding as the card does, at once
                    // under reduced motion (motion.md).
                    onLevel: switch (_page) {
                      final page? when !_inCode => (by) => unawaited(
                        quietly(
                          page.life.surface.scrollDown(
                            by / _pageScale(codeWidth),
                            glides: Motion.of(context).medium != Duration.zero,
                          ),
                          'while levelling a page with its thread',
                        ),
                      ),
                      _ => null,
                    },
                  ),
                  pageWidth: codeWidth,
                  marginLeft: width - marginAtRest * grown,
                ),
              ),
          ];
          if (!spans) {
            return Stack(fit: StackFit.expand, children: besideCode);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head,
              Expanded(
                child: Stack(fit: StackFit.expand, children: besideCode),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A Markdown file's title in Files' head, in the room its tools leave
/// it: its [path] as its [bar] draws it, then its [facts], as its count of
/// lines, [_spacing] apart, each as wide as it says. Short of room, its
/// folders give way first, its roll cutting them at their start while that
/// room holds its file whole and a fade's reach before it, then its [file]
/// alone ([CodePathFile]); then its facts, each whole or none, the last
/// first. What gave way stays away while its [tools] no longer stand
/// whole, as Threads' words fold, and its folders while a fact is gone:
/// the room that frees is left empty. Then its file's name, cut at its
/// end, never at its start (the coordinator, 2026-12-12; A301's round 2
/// answer). Its tools lay out before it, in the head's [BarLayout].
class _MarkdownTitle extends StatelessWidget {
  const _MarkdownTitle({
    required this.path,
    required this.tools,
    required this.bar,
    required this.file,
    required this.facts,
  });

  final String path;
  final RowFolds tools;
  final Widget bar;
  final Widget file;
  final List<({Widget fact, double width})> facts;

  static const _spacing = 10.0;

  @override
  Widget build(BuildContext context) {
    final fileWidth = codePathFileWidthIn(context, path);
    // The least that the roll takes: all of the path, or its file whole
    // with a fade's reach of its folders before it.
    final rolls = math.min(
      codePathWidthIn(context, path),
      fileWidth + EdgeFades.reach,
    );
    double factsWidth(int count) => facts
        .take(count)
        .fold(0.0, (width, each) => width + _spacing + each.width);
    return LayoutBuilder(
      builder: (context, box) {
        bool fits(double width) =>
            width <= box.maxWidth + precisionErrorTolerance;
        var kept = tools.whole ? facts.length : 0;
        while (kept > 0 && !fits(fileWidth + factsWidth(kept))) {
          kept--;
        }
        final room = box.maxWidth - factsWidth(kept);
        final rolled =
            tools.whole &&
            kept == facts.length &&
            room + precisionErrorTolerance >= rolls;
        return Row(
          spacing: _spacing,
          children: [
            Flexible(child: rolled ? bar : file),
            for (final each in facts.take(kept)) each.fact,
          ],
        );
      },
    );
  }
}

/// A Markdown file's tools in Files' head (A301's answer 3), as a page's
/// bar's are ([FoldingRow]): Threads, which counts the file's [threads]
/// and puts its margin away or brings it back, while it has any or a note
/// is being written; then, once its text is [read], its changes and its
/// switch, whole. Past their room, Threads' words fold to leave its icon;
/// then Threads folds into ⋯, its item there with its count; then the
/// switch, as Read, Edit and Markdown there, the one raised checked, as a
/// page's bar folds its notes' switch; then its changes, last, so that ⋯
/// alone stands beside the file's name: first in ⋯, over a divider, what
/// they are, Discard, and Save on the gold, *Saving…* while it writes, ⋯
/// carrying their accent dot while they wait in it (A301's round 2
/// answers).
class _MarkdownTools extends StatefulWidget {
  const _MarkdownTools({
    required this.page,
    required this.folds,
    required this.threads,
    required this.marginShows,
    required this.read,
    required this.onThreads,
  });

  final FilesPage page;
  final RowFolds folds;
  final int? threads;
  final bool marginShows;
  final bool read;
  final VoidCallback onThreads;

  @override
  State<_MarkdownTools> createState() => _MarkdownToolsState();
}

class _MarkdownToolsState extends State<_MarkdownTools> {
  /// Where Threads, the switch and the changes fold into ⋯, in that order.
  static const _threadsFolds = 1;
  static const _modesFolds = 2;
  static const _changesFolds = 3;

  /// What the changes' words say of those the last save left out.
  static String _refusedOf(MarkdownEdits _) => 'Changed since you opened it';

  /// What folded into ⋯, as the row last told it after its frame.
  Set<int> _folded = const {};

  @override
  Widget build(BuildContext context) {
    final threads = widget.threads;
    final editing = widget.page.life.editing;
    final folds = widget.folds;
    return FoldingRow(
      folds: folds,
      spacing: 10,
      onFolds: (folded) => setState(() => _folded = folded),
      children: [
        if (threads != null)
          Folds(
            at: _threadsFolds,
            child: ThreadsToggle(
              count: threads,
              on: widget.marginShows,
              onPressed: widget.onThreads,
            ),
          ),
        if (widget.read) ...[
          Folds(
            at: _changesFolds,
            child: IntrinsicWidth(
              child: PageEditsBar(
                editing: editing,
                save: 'Save',
                refusedOf: _refusedOf,
              ),
            ),
          ),
          Folds(
            at: _modesFolds,
            child: PageModeTabs(editing: editing),
          ),
        ],
        Folds.more(
          child: Popover(
            toEnd: true,
            anchor: (context, toggle) => ListenableBuilder(
              listenable: editing,
              builder: (context, _) => _MoreHolding(
                changes:
                    widget.read &&
                    _folded.contains(_changesFolds) &&
                    (editing.edits?.count ?? 0) > 0,
                onPressed: toggle,
              ),
            ),
            panel: (context, close) => ListenableBuilder(
              listenable: editing,
              builder: (context, _) {
                final folded = folds.folded;
                final edits = editing.edits;
                final threadsIn =
                    threads != null && folded.contains(_threadsFolds);
                final modesIn = widget.read && folded.contains(_modesFolds);
                return MenuPanel(
                  children: [
                    if (widget.read && folded.contains(_changesFolds))
                      if (edits case final edits? when edits.count > 0) ...[
                        MenuItem.line(
                          label: PageEditsBar.saysOf(
                            editing,
                            edits,
                            _refusedOf,
                          ),
                          lead: (size) => const _ChangesDot(),
                        ),
                        MenuItem(
                          label: 'Discard',
                          onTap: editing.saving
                              ? null
                              : () {
                                  close();
                                  editing.actions?.discard();
                                },
                        ),
                        MenuItem(
                          label: editing.saving ? 'Saving…' : 'Save',
                          gold: true,
                          onTap: editing.saving
                              ? null
                              : () {
                                  close();
                                  editing.actions?.save();
                                },
                        ),
                        if (threadsIn || modesIn) const MenuDivider(),
                      ],
                    if (threadsIn)
                      MenuItem(
                        glyph: Glyphs.thread,
                        label: 'Threads',
                        chosen: widget.marginShows,
                        trailing: threads == 0
                            ? null
                            : BarCount(threads, you: false, on: false),
                        onTap: () {
                          close();
                          widget.onThreads();
                        },
                      ),
                    if (modesIn) ...[
                      if (threadsIn) const MenuDivider(),
                      for (final mode in PageMode.values)
                        MenuItem(
                          label: mode.label,
                          chosen: editing.mode == mode,
                          onTap: () {
                            close();
                            editing.actions?.choose(mode);
                          },
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// A head's ⋯, carrying the accent dot of your [changes] while they wait
/// in it (A301's round 2 answer), at its corner, as what it holds.
class _MoreHolding extends StatelessWidget {
  const _MoreHolding({required this.changes, required this.onPressed});

  final bool changes;
  final VoidCallback onPressed;

  /// What a screen reader hears of the dot.
  static const waiting = 'Your changes wait in More';

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      IconButtonGhost(glyph: Glyphs.more, label: 'More', onPressed: onPressed),
      if (changes)
        Positioned(
          top: 1,
          right: 1,
          child: Semantics(
            container: true,
            label: waiting,
            child: const IgnorePointer(child: _ChangesDot()),
          ),
        ),
    ],
  );
}

/// The accent dot your changes carry while they wait, as the head's words
/// for them do ([BarNews]).
class _ChangesDot extends StatelessWidget {
  const _ChangesDot();

  @override
  Widget build(BuildContext context) => WholePixelBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Palette.of(context).accent,
    ),
    child: const SizedBox.square(dimension: 7),
  );
}

/// The key of a new note's card where Files' margin places it, and of its
/// block in a Markdown file's page's layer (A301).
const _newNoteKey = 'new';

/// A new note's card as Files' margin holds it: its lines, whether it's
/// still being written, its box's focus, and what it does as it closes,
/// folds away and is sent.
typedef FilesComposer = ({
  CodeLines lines,
  bool open,
  FocusNode focus,
  VoidCallback onClose,
  VoidCallback onGone,
  ValueChanged<ChatThread> onSent,
});

/// Files' margin (`.mg`): where it's [headed], Threads and how many on its
/// head, with ×, which puts it away, as beside a code file; beside a
/// Markdown file, none, Files' head standing over it with Threads in it
/// (A301's answer 3). Then the file's threads' cards ([ThreadCard]), each
/// level with its lines as the code scrolls, or with the block that holds
/// them as a Markdown file's page scrolls (A301), the one focused whole,
/// and a new note's card level with its lines while it's written
/// ([FileNoteCard]).
class _FilesMargin extends ConsumerWidget {
  const _FilesMargin({
    required this.files,
    required this.worktree,
    required this.path,
    required this.notes,
    required this.focused,
    required this.rects,
    required this.rested,
    required this.headed,
    required this.inCode,
    required this.relayout,
    required this.placeOf,
    required this.composer,
    required this.onClose,
    this.onLevel,
  });

  final FilesOf files;
  final FilesWorktree worktree;
  final String path;
  final List<ChatThread> notes;

  ProjectId get project => files.project;
  final ChatThreadId? focused;
  final ValueNotifier<Map<String, Rect>> rects;
  final ValueNotifier<String?> rested;

  /// Whether it has its own head, as beside a code file.
  final bool headed;

  /// Whether it stands beside the code, or beside a Markdown file's page.
  final bool inCode;

  /// Ticks as what its cards stand level with moves: as the code scrolls
  /// and its rows move, as a definition grows open, or as the page tells
  /// where its blocks are.
  final Listenable relayout;

  /// Where the card [key]'s lines, first to last, stand, from the top of
  /// the code or the page beside it; null for lines that don't show.
  final Rect? Function(String key, int first, int last) placeOf;
  final FilesComposer? composer;
  final VoidCallback onClose;

  /// Scrolls the page beside it [by] the margin's points, to bring the
  /// block of a card opening whole level with it, as a page's margin does
  /// (threads.md, *Opening a thread scrolls the page to its element*;
  /// patches/c6, rule 6); none beside the code.
  final ValueChanged<double>? onLevel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final places = ref.read(filesPlaceProvider(files).notifier);
    // Its head over the code's, beside a code file; else none.
    final lead = headed ? marginHead : 0.0;
    Rect? elementOf(String key) {
      final thread = notes
          .where((each) => 'thread:${each.id.value}' == key)
          .firstOrNull;
      final lines = thread?.lines;
      if (lines == null) return null;
      return placeOf(key, lines.first, lines.last)?.translate(0, lead);
    }

    final cards = [
      for (final thread in notes)
        MarginCard(
          'thread:${thread.id.value}',
          (resting) => MentionsFor(
            chat: thread.chat,
            note: true,
            child: ThreadCard(
              chat: thread.chat,
              thread: thread,
              // Open while the thread is, its words in sight beside
              // their lines, as a page's notes are; whole once focused
              // or rested on.
              look: thread.id == focused || resting
                  ? ThreadCardLook.whole
                  : thread.open
                  ? ThreadCardLook.open
                  : ThreadCardLook.line,
              focused: thread.id == focused,
              raised: resting && thread.id != focused,
              restsBoxed: thread.open,
              onFocus: () => places.focus(thread.id),
              onUnfocus: () => places.focus(null),
              under: FilesOnLines(path: path, lines: thread.lines),
              foot: AnswersLine(
                chat: thread.chat,
                own: thread.chat == worktree.answers,
              ),
            ),
          ),
        ),
    ];
    final composer = this.composer;
    final composerTop = switch (composer == null
        ? null
        : placeOf(_newNoteKey, composer.lines.first, composer.lines.last)) {
      final place? => lead + place.top,
      null => null,
    };
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: "The file's margin",
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: PixelBorder.of(
            context,
            left: BorderSide(color: palette.line),
          ),
        ),
        child: ColoredBox(
          color: palette.surface,
          child: ReadSelection(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MarginCards(
                  top: lead + marginGap,
                  headFoot: lead,
                  elementOf: elementOf,
                  levels: (path, notes, inCode),
                  relayout: relayout,
                  rects: rects,
                  resting: rested,
                  cards: cards,
                  whole: switch (focused) {
                    final id? => 'thread:${id.value}',
                    null => null,
                  },
                  onTapAround: focused == null
                      ? null
                      : () => places.focus(null),
                  onLevel: onLevel,
                  composer: composer == null || composerTop == null
                      ? null
                      : (
                          top: composerTop,
                          child: Grow(
                            open: composer.open,
                            onGone: composer.onGone,
                            child: FileNoteCard(
                              project: project,
                              worktree: worktree,
                              path: path,
                              lines: composer.lines,
                              focus: composer.focus,
                              onClose: composer.onClose,
                              onSent: composer.onSent,
                            ),
                          ),
                        ),
                ),
                if (headed)
                  Positioned(
                    left: 0,
                    top: 0,
                    right: 0,
                    height: marginHead,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        border: PixelBorder.of(
                          context,
                          bottom: BorderSide(color: palette.line),
                        ),
                      ),
                      child: Row(
                        spacing: 6,
                        children: [
                          Text(
                            'Threads',
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                            ),
                          ),
                          Text(
                            '${notes.length}',
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              color: palette.ink3,
                            ),
                          ),
                          const Spacer(),
                          IconButtonGhost(
                            glyph: Glyphs.x,
                            label: 'Put the threads away',
                            color: palette.ink3,
                            onPressed: onClose,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What a note's card says it's on (`.mc .on`): "Your note · socket_path.dart
/// 7–13".
class FilesOnLines extends StatelessWidget {
  const FilesOnLines({super.key, required this.path, required this.lines});

  final String path;
  final FilesLines? lines;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final lines = this.lines;
    if (lines == null) return const SizedBox.shrink();
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Your note · '),
          TextSpan(
            text: filesLinesLabel(path, lines.first, lines.last),
            style: TextStyle(fontFamily: Fonts.code, color: palette.ink2),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
    );
  }
}

/// Who answers a note (`.mc .ans`; A118's answers 1 and 2): the chat's
/// face and name, then "answers, as it works here" for the worktree's own
/// chat ([own]), or "answers" for one you named. With [onPick], before the
/// note is sent, a chevron opens a menu of [chats] to pick another; with
/// no chat yet, it asks you to pick one.
class AnswersLine extends ConsumerWidget {
  const AnswersLine({
    super.key,
    required this.chat,
    required this.own,
    this.chats = const [],
    this.onPick,
  });

  final ChatId? chat;
  final bool own;
  final List<Chat> chats;
  final ValueChanged<ChatId>? onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final id = chat;
    final row = id == null
        ? null
        : ref.watch(drawnChatOf(id)).chats.firstOrNull;
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final onPick = this.onPick;
    final words = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (row != null) ...[
          ChatAvatar(chat: row, size: 16, dot: false),
          Flexible(
            child: Text(
              row.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: FontSizes.xs,
                fontWeight: FontWeight.w600,
                color: palette.ink2,
              ),
            ),
          ),
          Text(own ? 'answers, as it works here' : 'answers', style: small),
        ] else
          Text('Pick the chat that answers', style: small),
        if (onPick != null)
          Glyph(Glyphs.chevronDown, size: 12, color: palette.ink3),
      ],
    );
    if (onPick == null) {
      return Semantics(
        label: row == null ? null : '${row.name} answers',
        child: words,
      );
    }
    return Semantics(
      button: true,
      label: row == null
          ? 'Pick the chat that answers'
          : '${row.name} answers: pick another',
      excludeSemantics: true,
      child: Popover(
        anchor: (context, toggle) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
          child: MouseRegion(cursor: SystemMouseCursors.click, child: words),
        ),
        panel: (context, close) => MenuPanel(
          sheetTitle: const SheetTitle(title: Text('Who answers')),
          children: [
            for (final each in chats)
              MenuItem(
                key: ValueKey(each.id),
                label: each.name,
                chosen: each.id == id,
                lead: (size) => ChatAvatar(chat: each, size: size, dot: false),
                onTap: () {
                  close();
                  onPick(each.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// The chats a note on [worktree] can go to, those working there first,
/// the latest first, then the project's others, by name.
List<Chat> answeringChats(
  List<Chat> chats,
  ProjectId project,
  FilesWorktree worktree,
) {
  final working = {for (final (at, id) in worktree.chats.indexed) id: at};
  final ofProject = [
    for (final chat in chats)
      if (chat.projectId == project) chat,
  ];
  return [
    for (final id in worktree.chats)
      ?ofProject.where((each) => each.id == id).firstOrNull,
    ...[
      for (final chat in ofProject)
        if (!working.containsKey(chat.id)) chat,
    ]..sort((a, b) => a.name.compareTo(b.name)),
  ];
}

/// A new note's card (`.mc`, A118's answers 1 and 2), as the threads' new
/// one is ([ReplyCard]): a title you can leave empty, the lines it's on,
/// the box, and who answers it, the worktree's own chat until you pick
/// another; with none, Send waits for your pick. Enter sends it to the
/// chat it names, a thread of that chat's, which then shows in its card;
/// Escape closes it. Its box's @ offers that chat's team first.
class FileNoteCard extends HookConsumerWidget {
  const FileNoteCard({
    super.key,
    required this.project,
    required this.worktree,
    required this.path,
    required this.lines,
    required this.focus,
    required this.onClose,
    required this.onSent,
  });

  final ProjectId project;
  final FilesWorktree worktree;
  final String path;
  final CodeLines lines;
  final FocusNode focus;
  final VoidCallback onClose;
  final ValueChanged<ChatThread> onSent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = useTextEditingController();
    final titleFocus = useFocusNode();
    final picked = useState<ChatId?>(null);
    final answers = picked.value ?? worktree.answers;
    final chats = answeringChats(
      ref.watch(drawnChats).chats,
      project,
      worktree,
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      // Its mentions name the chat that answers it, then its team, first,
      // as a page's note does (mentions.md, *A note names the page's own
      // chat too*; L372).
      child: MentionsFor(
        chat: answers,
        note: true,
        child: Semantics(
          container: true,
          label: 'A new note',
          child: CardGround(
            focused: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  NewThreadTitle(
                    controller: title,
                    focus: titleFocus,
                    onSubmitted: focus.requestFocus,
                  ),
                  FilesOnLines(
                    path: path,
                    lines: (
                      folder: worktree.path,
                      path: path,
                      first: lines.first,
                      last: lines.last,
                    ),
                  ),
                  MessageBox(
                    draft: ('files note', worktree.path, path),
                    look: BoxLook.card,
                    send: BoxSend.whileWritten,
                    growsUp: false,
                    focus: focus,
                    hint: 'Write a note…',
                    ready: () => answers != null,
                    // For the agent of the chat that answers, the worktree's
                    // files; `$` waits for that chat (shortcuts.md, *Whose
                    // lists*).
                    lists: listsForChat(
                      ref,
                      answers,
                      files: (
                        project: project,
                        chat: null,
                        folder: worktree.path,
                      ),
                    ),
                    onSend: (text, images, chips) async {
                      final topic = title.text.trim();
                      final thread = await ref
                          .read(backendProvider)
                          .filesNote(
                            project,
                            worktree.path,
                            path,
                            lines.first,
                            lines.last,
                            text,
                            topic: topic.isEmpty ? null : topic,
                            // The chat its card names, though another
                            // wrote there since it opened.
                            chat: answers,
                            images: images,
                            chips: chips,
                          );
                      // Once its card is gone, as Files is left, the note
                      // went all the same.
                      if (context.mounted) onSent(thread);
                    },
                  ),
                  AnswersLine(
                    chat: answers,
                    own: picked.value == null,
                    chats: chats,
                    onPick: (chat) => picked.value = chat,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
