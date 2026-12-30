import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/line_marks.dart' show LinesSince;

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
import '../widgets/out_of_sight.dart';
import '../widgets/popover.dart';
import '../widgets/side_roll.dart' show EdgeFades;
import '../widgets/switch_band.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import '../widgets/view_swap.dart';
import 'chat_area.dart' show viewRise;
import 'chat_menu.dart' show chatActionsProvider;
import 'code_blame.dart';
import 'code_cursor.dart';
import 'code_layout.dart';
import 'code_left.dart';
import 'code_path.dart';
import 'code_texts.dart';
import 'code_wrap.dart';
import 'code_peek.dart';
import 'file_held.dart';
import 'file_threads.dart';
import 'file_stands.dart';
import 'files_state.dart';
import 'linux_web_kit.dart' show pagesRefusedProvider;
import 'list_spots.dart';
import 'find_field.dart';
import 'keys_place.dart' show KeysCode;
import 'list_beside.dart';
import 'list_groups.dart';
import 'note_on.dart';
import 'on_its_way.dart';
import 'margin.dart';
import 'message_text.dart' show openPageLink;
import 'on_show.dart' show OnShow;
import 'vs_code.dart';
import 'composer_text.dart' show ComposerMarks;
import 'files_page.dart';
import 'decision_view.dart' show trailBackOf;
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
        PageLink,
        PageNoteClick,
        PagePlaces,
        PageSaveKey;
import 'window_keys.dart' show boxHasCursor, windowKey;
import 'pages_elsewhere.dart';
import 'path_tree.dart';
import 'project_work.dart';
import 'decisions_state.dart'
    show PageSpot, panelOwnerProvider, sidePanelProvider;
import 'kept_boxes.dart';
import 'rail_state.dart';
import 'read_selection.dart';
import 'review_code.dart';
import 'review_state.dart' show linesMoved;
import 'time.dart' show clockProvider;
import 'side_panel.dart' show PanelWidths, sideWidthsProvider;
import 'side_widths.dart';
import 'trail.dart';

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
  /// ([SwitchBand]), as where its view's header can't hold it beside its
  /// heading (L482).
  final bool switchOver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = _codeView(project, ref.watch(codeShowsProvider(project.id)));
    if (!switchOver) return view;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchBand(
          side: codeColumnSide,
          child: CodeSwitch(project: project.id),
        ),
        Expanded(child: view),
      ],
    );
  }
}

/// [project]'s Code as [shows] says, narrowed to [chat]'s work when
/// given: its Work, or its Files, fading in as another view does
/// (motion.md, *Another view fades in*): Files, forward, from below, and
/// Work, back, from above; the one it leaves only fades.
///
/// The files a name in [chat]'s words opened, [named] (A529), come as
/// another view from below too, and what they stood over from above; or
/// from below too where it moves [forward].
Widget _codeView(
  Project project,
  CodeShows shows, {
  ChatId? chat,
  FilesOf? named,
  bool? forward,
}) => ViewSwap(
  rise: forward ?? shows == CodeShows.files ? viewRise : -viewRise,
  child: switch (shows) {
    CodeShows.work => ProjectWork(
      key: const ValueKey(CodeShows.work),
      project: project,
      chat: chat,
    ),
    CodeShows.files => ProjectFiles(
      key: named == null ? const ValueKey(CodeShows.files) : ValueKey(named),
      project: project,
      chat: chat,
      named: named,
    ),
  },
);

/// A chat's code in its Code door (A156; review.md, *Round 4*, Where a
/// review opens): Code's switch over what it shows, [shows], as the door
/// keeps it, the rail's tabs in a band of their own under the door's title,
/// from the edge both views stand their content on, Files' Find's and
/// Work's rows' ([codeColumnSide]; look.md, *Tabs*; buttons/p3 A): the
/// chat's work, as Code's Work lists it for the chat, a row opening its
/// review in the door; or its worktree's files, as
/// Code's Files reads them, its own ([FilesOf]): the worktree the chat
/// works in, its file and folders where the door left them, the
/// project's Files untouched; or the file a name in the chat's words
/// opened, [named], over either, of whichever project holds it (A529).
class ChatCode extends HookConsumerWidget {
  const ChatCode({
    super.key,
    required this.chat,
    required this.shows,
    this.named,
  });

  final ChatId chat;
  final CodeShows shows;
  final FilesOf? named;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wasNamed = usePrevious(named != null) ?? false;
    final of = ref.watch(
      chatsProvider.select(
        (chats) => chats.value
            ?.where((each) => each.id == chat)
            .firstOrNull
            ?.projectId,
      ),
    );
    final id = named?.project ?? of;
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
        SwitchBand(
          side: codeColumnSide,
          child: Tabs<CodeShows>(
            values: CodeShows.values,
            chosen: shows,
            labelOf: (shows) => shows.label,
            onChosen: ref.read(sidePanelProvider.notifier).showCode,
            height: Tabs.heightOn(context),
          ),
        ),
        Expanded(
          child: _codeView(
            project,
            shows,
            chat: chat,
            named: named,
            forward: wasNamed && named == null ? false : null,
          ),
        ),
      ],
    );
  }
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
    final files = FilesOf(project);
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
    return Popover(
      anchor: (context, toggle) => HeaderChip(
        name: 'Worktree',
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
  const ProjectFiles({super.key, required this.project, this.chat, this.named});

  final Project project;
  final ChatId? chat;

  /// The file a name in [chat]'s words opened, whose Files it shows, in
  /// [project], rather than the door's own (A529); null for none.
  final FilesOf? named;

  /// Whose Files it shows.
  FilesOf get files => named ?? FilesOf(project.id, chat: chat);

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
    return Semantics(
      container: true,
      label: "The project's files",
      child: _FilesBeside(
        key: ValueKey(files),
        files: files,
        worktree: worktree,
        column: column,
      ),
    );
  }
}

/// Files' tree and the file open, on the desktop, as a review's list and its
/// code stand ([ListBeside]; review.md, *Its head*; L623): the tree's
/// [column] at the code's left where the room holds both, else folded into
/// its button at the left of the file's path, which shows it in the code's
/// place, under the path, or puts it away, as Escape does. A file opened
/// folds it there, from wherever it's opened. With no file open, the tree
/// always shows, alone where the room doesn't hold both.
///
/// Folded or not, the tree and the code are kept as they stood, each where
/// it was scrolled to, Find with what it found, and a note being written.
class _FilesBeside extends ConsumerStatefulWidget {
  const _FilesBeside({
    super.key,
    required this.files,
    required this.worktree,
    required this.column,
  });

  final FilesOf files;
  final FilesWorktree? worktree;
  final Widget column;

  @override
  ConsumerState<_FilesBeside> createState() => _FilesBesideState();
}

class _FilesBesideState extends ConsumerState<_FilesBeside>
    with SingleTickerProviderStateMixin {
  final _tree = ListBeside();

  /// How far the tree has come over the code's place, or gone from it, the
  /// one cross-fading into the other (motion.md, *Side panel*).
  late final AnimationController _over = AnimationController(vsync: this)
    ..addStatusListener((status) {
      // Gone at once, as under reduced motion, it goes in the build that
      // sends it.
      if (status.isDismissed && mounted && !_sending) setState(() {});
    });
  bool _sending = false;
  late final _overCurved = Motion.curved(_over);
  bool _overSet = false;

  /// Whether the tree stands built in the code's place, shown there or kept
  /// folded, and how far down it starts: under the path of the file open.
  bool _built = false;
  double _top = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _over.duration = Motion.of(context).medium;
  }

  @override
  void dispose() {
    _overCurved.dispose();
    _over.dispose();
    super.dispose();
  }

  void _moveOver(bool over) {
    _sending = true;
    if (!_overSet) {
      _overSet = true;
      _over.value = over ? 1 : 0;
    } else if (over) {
      if (!_over.isForwardOrCompleted) unawaited(_over.forward());
    } else if (_over.isForwardOrCompleted) {
      unawaited(_over.reverse());
    }
    _sending = false;
  }

  void _toggle({required bool shown}) => setState(() => _tree.chosen = !shown);

  /// A file opened folds the tree that stands in the code's place, and one
  /// in its column stays.
  void _opened() {
    if (_tree.beside ?? false) return;
    setState(() => _tree.chosen = null);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final files = widget.files;
    final worktree = widget.worktree;
    final path = worktree == null
        ? null
        : ref.watch(filesPlaceProvider(files).select((place) => place.file));
    ref
      ..listen(filesOpensProvider(files), (_, _) => _opened())
      // The next file opens with the tree as the room has it.
      ..listen(filesPlaceProvider(files).select((place) => place.file), (
        _,
        file,
      ) {
        if (file == null) setState(() => _tree.chosen = null);
      });
    // Laid out as its panel rests, which its motion uncovers, as a review
    // is ([PanelWidths.restOf]).
    return WidthBuilder(
      restsAt: files.chat == null
          ? null
          : (width) =>
                PanelWidths.restOf(this.context, expanded: false, width: width),
      builder: (context, width) {
        _tree.layIn(
          width,
          list: filesTreeWidth,
          scaler: MediaQuery.textScalerOf(context),
          expanded: files.chat == null,
        );
        final beside = _tree.beside!;
        final shown = path == null || (_tree.chosen ?? beside);
        final over = shown && !beside;
        _moveOver(over);
        if (over) _top = path == null ? 0 : marginHead;
        _built = over || (_built && !beside) || !_over.isDismissed;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: width,
            maxWidth: width,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListColumn(
                  width: const AlwaysStoppedAnimation(filesTreeWidth),
                  glides: _tree.glides,
                  keeps: beside,
                  list: beside && shown ? widget.column : null,
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Each file's own, its face kept as the next takes its
                      // place (loading/p4 A).
                      FacePlace(
                        child: switch ((worktree, path)) {
                          (final worktree?, final path?) => FilesCode(
                            key: ValueKey((worktree.path, path)),
                            files: files,
                            worktree: worktree,
                            path: path,
                            treeShown: shown,
                            onTree: () => _toggle(shown: shown),
                            under: over ? _over : null,
                          ),
                          _ when beside => Center(
                            child: Text(
                              'Pick a file, or find one',
                              style: TextStyle(
                                fontSize: FontSizes.s,
                                color: palette.ink3,
                              ),
                            ),
                          ),
                          _ => const SizedBox(),
                        },
                      ),
                      if (_built)
                        Positioned(
                          left: 0,
                          top: _top,
                          right: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            ignoring: !over,
                            child: FadeTransition(
                              opacity: _overCurved,
                              child: OutOfSight(
                                hidden: !over && _over.isDismissed,
                                child: ColoredBox(
                                  color: palette.page,
                                  child: widget.column,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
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

/// What the tree's button's tip says it holds (L623), as a review's list's
/// does.
const filesTreeTip = 'The tree: Find and the files';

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
                    filesThreadsProvider((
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
                    'No results',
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

/// What the code's head says of [file] (`.cd-h`): why it shows no lines,
/// Binary or Over 4 MB; nothing for a file whose lines show, the bar naming
/// its folders, the file and its symbols alone (A298; code-ground/p1 A).
String? fileHeadOf(FilesFile file) => switch (file.text) {
  null => file.size > 4 << 20 ? 'Over 4 MB' : binaryFile,
  _ => null,
};

/// A Markdown file's page as Files shows it, on the desktop and on the
/// phone (A269, A302; docs.md, *A Markdown file in Files*): its view as its
/// life has it, at 100% as a browser draws it, in the page view a page's
/// pane shows; until its page shows, Ruddr's face saying it reads [name],
/// or why it couldn't, with Try again where trying again can help. On a
/// Linux that has the app draw none, it says so, and opens in your browser
/// as you click it there, its Markdown a click away as ever (A485).
class FilesPageView extends ConsumerWidget {
  const FilesPageView({super.key, required this.page, required this.name});

  final FilesPage page;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(
    listenable: Listenable.merge([page, page.life]),
    builder: (context, _) {
      final palette = Palette.of(context);
      final life = page.life;
      // Its text not drawn, or its drawing not shown.
      final failure = page.failure ?? life.failure;
      final elsewhere = ref.watch(pagesRefusedProvider) != null;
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
          page.version == null || life.opening && !elsewhere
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
            if (wait == null)
              Positioned.fill(
                child: PagesElsewhere(
                  open: () => openElsewhere(ref.read, () => page.address),
                  words: PagesElsewhere.opens,
                  ground: palette.well,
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
/// (A301). Under Files' tree, shown in the code's place, it keeps its path
/// alone in sight, the rest as it stood ([OutOfSight]; L623). The lines a
/// name in a chat's words gives light up for a moment as the code goes to
/// them (A529); beside a chat, Open in VS Code stands at its path's end.
class FilesCode extends ConsumerStatefulWidget {
  const FilesCode({
    super.key,
    required this.files,
    required this.worktree,
    required this.path,
    required this.treeShown,
    required this.onTree,
    this.under,
  });

  /// Whose Files it reads the file of: one a name in a chat's words opened
  /// has its ‹ before its path (A529).
  final FilesOf files;
  final FilesWorktree worktree;
  final String path;

  /// Whether Files' tree shows, and what its button, at the left of the
  /// file's path, does: shows it, or folds it (L623).
  final bool treeShown;
  final VoidCallback onTree;

  /// How far the tree has come over what stands under the path, while it
  /// shows in the code's place; null while it doesn't.
  final Animation<double>? under;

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
  NoteOn? _new;
  bool _composing = false;

  /// Whether you put the margin away.
  bool _putAway = false;

  /// Whether a thread of the file has stood open or focused since the file
  /// opened, or you asked for its threads: with resolved ones alone, its
  /// margin waits for Threads.
  bool _stood = false;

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

  /// Another text of the file, [read], takes the place of the one shown, as
  /// its agent writes it (A625): the cursor, its selection and the peek stay
  /// on their lines, wherever that text has them.
  void _textComes(FilesShown? read) {
    final was = _readFor?.file, now = read?.file;
    if (was == null || now == null || was.hash == now.hash) return;
    late final since = LinesSince(
      was.marks,
      now: now.lines,
      nowMarks: now.marks,
    );
    ({Object row, bool same}) rowNow(Object row) {
      if (row case (
        'line',
        final String path,
        final Object? change,
        int(),
        final int line,
      ) when line <= was.lines.length) {
        final stands = since.standing([was.lines[line - 1]], first: line);
        final to =
            stands?.first ??
            linesMoved(
              (file: path, first: line, last: line, side: CodeSide.head),
              from: was.lines,
              to: now.lines,
            ).first;
        return (row: ('line', path, change, to, to), same: stands != null);
      }
      return (row: row, same: true);
    }

    _cursor.textComes(rowNow);
    popups.textComes(rowNow);
  }

  /// Lays the rows out for [read], the file as it's shown, with [peek],
  /// growing as it moves: what changed alone, its rows again only for
  /// another text.
  void _layOut(FilesShown? read, CodePeekHeld<String>? peek) {
    // Another text of the file, as the one kept from before gives way to it
    // as you come back, or as Save writes it: the line you read stands where
    // it stood (L630).
    final was = _readFor?.file.hash;
    if (was != null && read != null && read.file.hash != was && _inCode) {
      _stands.textComes();
    }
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
    if (moves) {
      _layout.lay(withPeek(_plain, peekGrowing(peek)), settled: settled);
    } else {
      _layout.lay(settled);
    }
    if (_scroll.hasClients) _stands.stands();
  }

  /// The go to a line it went for last.
  int _wentFor = -1;

  /// Where you left the file open in these Files (L630), and how many times
  /// one had been opened there as this one last was.
  late final FilesLeft _left = ref.read(filesLeftProvider(widget.files));
  late int _opens = ref.read(filesOpensProvider(widget.files));

  /// Keeps where the file stands, in its code or as its page, as the phone's
  /// and a review's do.
  late final _stands = FileStands<FilesSpot>(
    _layout,
    _scroll,
    left: _left,
    kept: () => switch (_left.at(widget.path, _opens)) {
      final spot? when spot.line != null => spot,
      _ => null,
    },
    spotAt: _spotAt,
    now: (spot) => fileSpotNow(spot, _readFor?.file),
    under: () => _under,
    drawn: _drawnHere,
  );

  /// Says that the code moved, for the window to keep where it stands.
  late final CodeMoves _moves = ref.read(codeMovesProvider);

  /// The file comes back where you left it, if nothing opened one in these
  /// Files since: in its code, at the line you read; a Markdown file's page
  /// as far down as it was, unless its view was kept, which stands there.
  void _comeBack(FilesPlace place) {
    final spot = _left.at(widget.path, _opens);
    if (spot == null) return;
    _wentFor = place.goes;
    final page = _page;
    if (page == null) return;
    final editing = page.life.editing;
    if (!editing.holds) {
      editing.mode = spot.line == null ? PageMode.read : PageMode.markdown;
    }
    if (spot.line == null && page.life.shown == null) {
      page.life.handOver(PageSpot(y: spot.y));
    }
  }

  /// Where the file stands as its page, once it shows; null in its code.
  ({FilesSpot? spot})? _drawnHere() {
    final page = _page;
    if (page == null || _inCode) return null;
    return (
      spot: page.life.shown == null
          ? null
          : FilesSpot(path: widget.path, opens: _opens, y: page.life.y),
    );
  }

  /// What covers the code's top, its first line in view under it.
  double get _under => _layout.metrics.top + _cursor.keptOver;

  /// The line [read] of the file as its rows are, and how far down the view it
  /// stands.
  FilesSpot _spotAt(({CodeLines line, double at}) read) => FilesSpot(
    path: widget.path,
    opens: _opens,
    line: read.line.first,
    y: read.at,
    hash: _readFor?.file.hash,
    text: _readFor?.file.lines,
  );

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
    _scroll
      ..addListener(_colourInView)
      ..addListener(_moves.moved);
    _layout.addListener(_moves.moved);
    _pageScroll.addListener(_moves.moved);
    // This one opened again; another's opening is that one's.
    ref.listenManual(filesOpensProvider(widget.files), (_, opens) {
      final open = ref.read(filesPlaceProvider(widget.files)).file;
      if (open == widget.path) _opens = opens;
    });
    _cursor.addListener(_cursorMoved);
    ref.listenManual(boxesToldProvider, (_, told) {
      if (told == 0) return;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _composeAgain())
        ..ensureVisualUpdate();
    }, fireImmediately: true);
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
      _comeBack(place);
      _modeWas = editing.mode;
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
    } else {
      _comeBack(place);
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
        windowKey(ref, key);
      // A link in it, beside it as a page's own opens; a Shift+click as a
      // click, since a Glance stands over the side panel's Pages alone.
      case PageLink(:final link):
        openPageLink(context, ref, link, glances: false);
      // A Ctrl+click on a block, or the Note chip on words, notes the lines
      // of the blocks it's on, its card opening level with them (A301).
      // Its lines are those of the text the page shows, your changes waiting
      // moving the page's (A617).
      case PageNoteClick(:final lines?, :final rect):
        final page = _page!;
        final (:first, :last) = page.linesInFile(lines);
        _clickedAt = rect;
        _startNote((
          file: widget.path,
          first: first,
          last: last,
          side: CodeSide.head,
        ), of: page.fileShown);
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
  List<FileNote> get _notesNow => notesOnFile(
    ref
            .read(
              filesThreadsProvider((
                project: widget.project,
                worktree: widget.worktree.path,
              )),
            )
            .value ??
        const [],
    widget.path,
    ref.read(filesShownProvider(_at)).value,
  );

  /// The file as Files reads it now.
  FilesFile? get _fileNow => ref.read(filesShownProvider(_at)).value?.file;

  /// The lines the note being written is on, as the file shows them (A617).
  CodeLines? get _newLines => _new?.standsInFile(_fileNow).lines;

  /// The layer its page wants (A301): each of the file's threads on its
  /// lines, and a new note's while its card stands, the page telling where
  /// the block of each is; the ring on the block of the note being
  /// written, else of the card rested on, else of the one focused, as the
  /// code rings their lines. Each on the text the page shows, which a later
  /// one may wait beside ([FilesPage.linesOnPage]; A617).
  PageLayer _layerWanted(FilesPage page) {
    final notes = _notesNow;
    final file = _fileNow;
    BlockLines onPage(CodeLines lines) =>
        page.linesOnPage((first: lines.first, last: lines.last), file);
    BlockLines? linesOf(String? key) => switch (notes
        .where((each) => 'thread:${each.thread.id.value}' == key)
        .firstOrNull) {
      (were: null, :final lines, thread: _) => onPage(lines),
      _ => null,
    };
    final focused = switch (ref
        .read(filesPlaceProvider(widget.files))
        .focused) {
      final id? => 'thread:${id.value}',
      null => null,
    };
    // Found in what the page shows, where it may read as you noted it still.
    final shown = page.fileShown;
    final writing = switch (_new?.standsInFile(shown).lines) {
      (:final first, :final last, file: _, side: _) => page.linesOnPage((
        first: first,
        last: last,
      ), shown),
      null => null,
    };
    final ringed = _composing && writing != null
        ? writing
        : linesOf(_rested.value) ?? linesOf(focused);
    return PageLayer(
      notes: [
        for (final (:thread, :lines, were: _) in notes)
          LayerNote.onLines('thread:${thread.id.value}', onPage(lines)),
        if (writing != null) LayerNote.onLines(_newNoteKey, writing),
      ],
      ring: ringed == null ? null : (path: '', text: ''),
      ringLines: ringed,
    );
  }

  /// Puts the layer its page wants on it once it shows, its own scrollbar
  /// hidden while its margin stands, and what came meanwhile after it;
  /// then takes it to the block of a thread's go ([FilesPage.put]).
  void _putLayerSoon() {
    final page = _page;
    if (!mounted || page == null) return;
    final going = _goingTo;
    _goingTo = null;
    page.put(
      _layerWanted(page),
      // One scrollbar beside the margin, the app's at its end (L95).
      ownBar: !_marginBeside,
      goTo: going,
      of: _fileNow,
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
    if (!mounted) return;
    final mode = _page?.life.editing.mode;
    if (mode != _modeWas && widget.under != null) widget.onTree();
    _modeWas = mode;
    setState(() {});
  }

  /// How a Markdown file last read, Read, Edit or Markdown: another, picked
  /// with the tree in the code's place, brings the code's place back.
  PageMode? _modeWas;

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
      // The chat told is the one that last wrote the file, else the one
      // working there, as the save wrote it, which the server reads from
      // their records as they stand then, as Files reads them again now,
      // before its toast names it (A269's answer 1).
      if (done.saved.isNotEmpty) {
        try {
          await windows.refresh(filesWorktreesProvider(at.project).future);
          await windows.refresh(filesWriterProvider(at).future);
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
                  from: PlaceHere.of(context, ref),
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
  /// name once the code shows it ([_goToLine]).
  void _goToWhere(CodeWhere where) {
    _codeFocus.requestFocus();
    ref
        .read(filesPlaceProvider(widget.files).notifier)
        .openFile(widget.path, line: where.line, offset: where.offset ?? 0);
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
    _stands.dispose();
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
  /// in Read and Edit (A301), with [notes], or while they [wait] to be read.
  bool _marginShowsWith(
    List<FileNote> notes, {
    required bool wait,
    ChatThreadId? focused,
  }) {
    _stood =
        _stood ||
        notes.any((each) => each.thread.open || each.thread.id == focused);
    return _composing || (!_putAway && _stood && (notes.isNotEmpty || wait));
  }

  /// Puts the margin away while it [shows], a note being written with it,
  /// or brings it back.
  void _toggleThreads({required bool shows}) => setState(() {
    _putAway = shows;
    if (shows) {
      _composing = false;
    } else {
      _stood = true;
    }
  });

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

  /// Escape, while Files shows: the tree in the code's place folds into its
  /// button, as a review's list does; then the peek closes, then the note
  /// being written, then the card focused lets go.
  bool _escape() {
    if (!mounted || !_shows()) return false;
    if (widget.under != null) {
      widget.onTree();
      return true;
    }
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
    FilesOf(:final project, chat: null) =>
      switch (ref.read(openPageProvider)) {
            (final open, ProjectPage.code) => open.id == project,
            _ => false,
          } &&
          ref.read(codeShowsProvider(project)) == CodeShows.files,
    final files => ref.read(sidePanelProvider).showsFiles(files),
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

  /// Opens [place]'s file in Files, the cursor on its name, closing the
  /// peek.
  void _openFileAt(ReviewDefinition place) {
    closePeek();
    ref
        .read(filesPlaceProvider(widget.files).notifier)
        .openFile(place.path, line: place.line, offset: place.start);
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

  /// Starts a note on [lines] of the file as it shows, its card opening level
  /// with them, the box focused, the margin coming in for it: of the text its
  /// code shows, or [of] the one its page does, a Markdown file's.
  void _startNote(CodeLines lines, {FilesFile? of}) {
    final now = _fileNow;
    final on = FileNoteOn.of(lines, of ?? now);
    keepFileNoteOn(ref, widget.worktree, widget.path, on);
    setState(() {
      _new = on;
      _composing = true;
    });
    ref
        .read(filesPlaceProvider(widget.files).notifier)
        .at(on.standsInFile(now).lines.first);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _composing) _noteFocus.requestFocus();
    });
  }

  /// Opens the note you'd begun on the file again, on its lines, as the file
  /// next shows (A533); you stay where you type.
  void _composeAgain() {
    if (!mounted || _composing) return;
    final on = fileNoteBegun(ref, widget.worktree, widget.path);
    if (on == null) return;
    setState(() {
      _new = on;
      _composing = true;
    });
  }

  void _closeComposer() {
    if (!_composing) return;
    keepFileNoteOn(ref, widget.worktree, widget.path, null);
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

  /// Takes the code to [line], one of the text it shows, else of the one that
  /// [again] may bring ([FileStands.goTo]), the cursor on it once it's there,
  /// where Files' place says on it, as a click there puts it: the code has the
  /// keys, with which the cursor shows, unless you're writing. A thread's
  /// lines have its card beside them, focused, and no cursor. It says that the
  /// file, [known] by its text, hasn't the line where it hasn't.
  void _goToLine(int line, {Future<FilesAgain?>? again, bool known = true}) {
    final place = ref.read(filesPlaceProvider(widget.files));
    final stands = place.focused == null;
    if (stands && !boxHasCursor()) _codeFocus.requestFocus();
    _stands.goTo(
      line,
      again: again,
      absent: () {
        if (known && mounted) sayNoLine(ref, widget.path, line);
      },
      there: (row) {
        if (stands && mounted) _cursor.put((row: row, offset: place.offset));
      },
    );
  }

  /// A Markdown file as it reads (#files-b): its page as the server draws
  /// it, in the page view a page's pane shows ([FilesPageView]), Edit
  /// opening a block where you click it (#files-d); in Markdown, its lines
  /// in [code] over it (#files-c); a save's toast at its foot, naming the
  /// chat told, the one a note on its lines goes to, else the one working
  /// there; and what an open block's styling is read under.
  Widget _asPage(FilesPage page, Widget code, String name) {
    final palette = Palette.of(context);
    final life = page.life;
    final told =
        ref.watch(filesWriterProvider(_at)).value ??
        widget.worktree.answers ??
        widget.worktree.chats.firstOrNull;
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
    final notesAt = (project: widget.project, worktree: widget.worktree.path);
    final notesRead = ref.watch(filesThreadsProvider(notesAt));
    final notesWait = filesThreadsWaitOf(ref, notesAt);
    final notes = notesOnFile(
      notesRead.value ?? const [],
      widget.path,
      file.value,
    );
    // Threads counts those that wait open, as a page's does.
    final open = notes.where((each) => each.thread.open).length;
    // What of Files' place the code takes: the card focused and the goes
    // to a line, not a folder of the tree or the line in front of you.
    final (focused: placeFocused, goes: goes) = ref.watch(
      filesPlaceProvider(
        widget.files,
      ).select((place) => (focused: place.focused, goes: place.goes)),
    );
    final places = ref.read(filesPlaceProvider(widget.files).notifier);
    final read = file.value;
    // Files' go: a thread's, its card focused, once its threads are read,
    // takes a Markdown file's page to the block that holds its lines, in
    // Read, its margin standing (A301's answer), and the code to where they
    // stand now (A617); a found line's takes the code there, once its lines
    // are here, a Markdown file's first into its lines, the code view (A269's
    // answer 4). Before the margin is placed, which a thread's go brings back.
    if (read != null &&
        goes != _wentFor &&
        (placeFocused == null || notesRead.hasValue || notesRead.hasError)) {
      _wentFor = goes;
      final note = notes
          .where((each) => each.thread.id == placeFocused)
          .firstOrNull;
      if (note != null && _page != null) {
        final (:first, :last, file: _, side: _) = note.lines;
        _goingTo = (first: first, last: last);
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
          case final asked?) {
        final line = note?.lines.first ?? asked;
        final again = ref
            .read(filesShownProvider(_at).notifier)
            .readFor(ref.read(filesPlaceProvider(widget.files)));
        final known = placeFocused == null && read.file.text != null;
        void go() => WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _goToLine(line, again: again, known: known);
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
    // Under the tree the margin goes, and comes back as it stood.
    final keepsMargin = _marginShowsWith(
      notes,
      wait: notesWait != null,
      focused: placeFocused,
    );
    final under = widget.under;
    final shows = keepsMargin && under == null;
    _moveMargin(shows);
    _marginBeside = keepsMargin && !_inCode;
    // Its page's layer follows the threads, the card focused and a new
    // note's (A301).
    if (_page != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _putLayerSoon());
    }
    _textComes(read);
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
          .where((each) => 'thread:${each.thread.id.value}' == key)
          .firstOrNull) {
        (were: null, :final lines, thread: _) => lines,
        _ => null,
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
    // Threads, with the tree in the code's place, brings the code back with
    // them.
    void onThreads() {
      if (under != null) widget.onTree();
      _toggleThreads(shows: shows);
    }

    // The path bar on the page's ground, the code on its own under it
    // (code-ground/p1 A), after the tree's button.
    final head = HookBuilder(
      builder: (context) {
        // Threads stands while they're on their way, once they've been a while,
        // and where they couldn't be read, as the phone's does: its margin says
        // which.
        final waits = useOnItsWay(notesWait) != null || notesWait is ViewFailed;
        return Container(
          height: marginHead,
          padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
          decoration: BoxDecoration(
            color: palette.page,
            border: PixelBorder.of(
              context,
              bottom: BorderSide(color: palette.line),
            ),
          ),
          child: Row(
            spacing: 6,
            children: [
              if (widget.files.named)
                trailBackOf(ref, ref.watch(panelOwnerProvider), (
                  PlaceKind.file,
                  widget.files,
                )),
              ListToggle(
                label: filesTreeTip,
                shown: widget.treeShown,
                onPressed: widget.onTree,
              ),
              Expanded(
                child: switch (_page) {
                  // A Markdown file's, over its page and its margin, as its page's
                  // bar (#files-b, #files-d; A301's answer 3): its path, and why no
                  // lines show where none can (A298), then Threads, and its changes
                  // and its switch once its text is read, laid out as a page's bar
                  // is (page-bar/p1 A). Short of room, its path gives way first,
                  // then Threads' words, then Threads and its switch, into its ⋯;
                  // its file's name, what names it, goes last, cut at its end once
                  // only ⋯ stands beside it (A301's round 2 answer).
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
                          threads: notes.isNotEmpty || _composing || waits
                              ? open
                              : null,
                          marginShows: shows,
                          read: read?.file.text != null,
                          onThreads: onThreads,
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
                      if (!shows && (notes.isNotEmpty || waits))
                        Button(
                          label: 'Threads',
                          glyph: Glyphs.thread,
                          detail: open == 0 ? null : '$open',
                          look: ButtonLook.ghost,
                          small: true,
                          onPressed: onThreads,
                        ),
                    ],
                  ),
                },
              ),
              // The project's Code has it in its own head.
              if (widget.files.chat != null) OpenInVsCode(files: widget.files),
            ],
          ),
        );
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
      final code = KeysCode(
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
            taken: _composing ? _newLines : null,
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
      final held = FileHeld(at: _at, child: code);
      inner = CodeStands(
        onComes: _stands.comes,
        onLeaves: _stands.leaves,
        child: switch (_page) {
          final page? => _asPage(page, held, name),
          null => held,
        },
      );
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
        onFlick: (by, {required speed}) => unawaited(
          quietly(
            page.life.surface.flyOn(by, speed: speed),
            'while flying a page on from its margin',
          ),
        ),
        onTouch: () => unawaited(
          quietly(
            page.life.surface.land(),
            'while standing a page from its margin',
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
        listenable: Listenable.merge([_marginIn, ?under]),
        builder: (context, _) {
          final width = room.maxWidth;
          // Under the tree, laid out as it last showed, so that it comes
          // back where it was scrolled to.
          Widget kept(Widget child) => OutOfSight(
            hidden: under?.isCompleted ?? false,
            leaving: under != null,
            child: child,
          );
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
                  ? kept(body)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        head,
                        Expanded(child: kept(body)),
                      ],
                    ),
            ),
            if (beside || keepsMargin)
              Positioned(
                left: width - marginAtRest * grown,
                top: 0,
                bottom: 0,
                width: marginAtRest,
                child: OutOfSight(
                  hidden: !beside,
                  child: margin(
                    _FilesMargin(
                      files: widget.files,
                      worktree: widget.worktree,
                      path: widget.path,
                      notes: notes,
                      shown: read?.file,
                      wait: notesWait,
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
                        final on? => (
                          on: on,
                          open: _composing,
                          focus: _noteFocus,
                          onClose: _closeComposer,
                          onGone: () => setState(() => _new = null),
                          onSent: _sent,
                        ),
                        null => null,
                      },
                      onClose: () => _toggleThreads(shows: true),
                      // In the page's pixels, as a page's pane levels its page
                      // (page_margin.dart), gliding as the card does, at once
                      // under reduced motion (motion.md).
                      onLevel: switch (_page) {
                        final page? when !_inCode => (by) => unawaited(
                          quietly(
                            page.life.surface.scrollDown(
                              by / _pageScale(codeWidth),
                              glides:
                                  Motion.of(context).medium != Duration.zero,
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

/// A new note's card as Files' margin holds it: what it's on, whether it's
/// still being written, its box's focus, and what it does as it closes,
/// folds away and is sent.
typedef FilesComposer = ({
  NoteOn on,
  bool open,
  FocusNode focus,
  VoidCallback onClose,
  VoidCallback onGone,
  ValueChanged<ChatThread> onSent,
});

/// Files' margin (`.mg`), as a page's margin stands: where it's [headed], its
/// head ([MarginHead]), Threads and how many wait open, with ×, which puts
/// it away, as beside a code file; beside a Markdown file, none, Files' head
/// standing over it with Threads in it (A301's answer 3). Then Open,
/// Resolved and All, Open each time it opens ([ThreadsFilterTabs];
/// patches/c6, rule 10), and the cards of the threads the one chosen shows
/// ([FileThreadCard]), each level with its lines as the code scrolls, or
/// with the block that holds them as a Markdown file's page scrolls (A301),
/// the one focused whole, and a new note's card level with its lines while
/// it's written ([NewFileNote]). With none, it says how to start one.
class _FilesMargin extends ConsumerStatefulWidget {
  const _FilesMargin({
    required this.files,
    required this.worktree,
    required this.path,
    required this.notes,
    required this.shown,
    required this.wait,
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
  final List<FileNote> notes;

  /// The file as it shows; none before it's read.
  final FilesFile? shown;

  /// What they wait for until they're read: until then it says neither how
  /// many there are nor that there are none, but that they're on their way or
  /// couldn't be read, as with a new note written before.
  final ViewWait? wait;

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
  ConsumerState<_FilesMargin> createState() => _FilesMarginState();
}

class _FilesMarginState extends ConsumerState<_FilesMargin>
    with SingleTickerProviderStateMixin {
  var _filter = ThreadsFilter.open;

  /// How far its cards rose in under the face that stood where they came
  /// (loading.md, *What it read rises in as the face goes*): whole, but as
  /// that face goes.
  late final AnimationController _rise;
  late final CurvedAnimation _rising;

  /// Whether the face stood since its threads last waited.
  var _faced = false;

  @override
  void initState() {
    super.initState();
    _rise = AnimationController(vsync: this, value: 1);
    _rising = Motion.curved(_rise);
  }

  @override
  void didUpdateWidget(_FilesMargin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wait == null || widget.wait != null) return;
    if (_faced) {
      _rise
        ..duration = Motion.of(context).long
        ..forward(from: 0);
    }
    _faced = false;
  }

  @override
  void dispose() {
    _rising.dispose();
    _rise.dispose();
    super.dispose();
  }

  /// The face of what its threads [wait] for, in the room the note you write
  /// leaves it under [foot] ([_BesideNote]).
  Widget _faceBesideNote(ViewWait wait, {required double foot}) {
    _faced = true;
    return Flow(
      delegate: _BesideNote(widget.rects, foot: foot),
      children: [OnItsWayFace(wait: wait, lifted: false)],
    );
  }

  /// Each thread that left its filter since its card showed, resolved under
  /// Open: its card as it stood, folding away where it was.
  final _leaving = LeavingCards<({FileNote note, ThreadCardLook look})>();

  /// Shows the cards [filter] shows: the thread open folds when it isn't
  /// one of them, as in a page's margin.
  void _choose(ThreadsFilter filter) {
    final focused = widget.notes
        .where((each) => each.thread.id == widget.focused)
        .firstOrNull
        ?.thread;
    if (focused != null && !filter.shows(open: focused.open)) {
      ref.read(filesPlaceProvider(widget.files).notifier).focus(null);
    }
    setState(() => _filter = filter);
  }

  @override
  Widget build(BuildContext context) {
    final _FilesMargin(
      :files,
      :worktree,
      :path,
      :notes,
      shown: file,
      :wait,
      :focused,
      :rects,
      :rested,
      :headed,
      :inCode,
      :relayout,
      :placeOf,
      :composer,
      :onClose,
      :onLevel,
      :project,
    ) = widget;
    final palette = Palette.of(context);
    final places = ref.read(filesPlaceProvider(files).notifier);
    // Its head over the code's, beside a code file; else none. Its filter's
    // row stands under it.
    final lead = headed ? marginHead : 0.0;
    final foot = lead + ThreadsFilterTabs.heightOn(context);
    Rect? elementOf(String key) {
      final lines = notes
          .where((each) => 'thread:${each.thread.id.value}' == key)
          .firstOrNull
          ?.lines;
      if (lines == null) return null;
      return placeOf(key, lines.first, lines.last)?.translate(0, lead);
    }

    String keyOf(ChatThread thread) => 'thread:${thread.id.value}';
    // Its filter's, and the one focused as it left them, resolved under
    // Open, until it folds.
    final shown = [
      for (final note in notes)
        if (note.thread.id == focused || _filter.shows(open: note.thread.open))
          note,
    ];
    // Open while the thread is, its words in sight beside their lines.
    ThreadCardLook lookOf(ChatThread thread) => thread.id == focused
        ? ThreadCardLook.whole
        : thread.open
        ? ThreadCardLook.open
        : ThreadCardLook.line;
    final leaving = _leaving.now(
      {
        for (final note in shown)
          keyOf(note.thread): (note: note, look: lookOf(note.thread)),
      },
      filter: _filter,
      at: rects.value,
    );
    final cards = [
      for (final (note, thread) in shown.map((note) => (note, note.thread)))
        MarginCard(
          keyOf(thread),
          // Wrapped as it folds away once it leaves, so that it folds from
          // there.
          (resting) => RisesIn(
            rise: _rising,
            child: Grow(
              open: true,
              // As a page's: one sent stands at once where its new note's
              // card folds away.
              grows: false,
              onGone: () {},
              child: FileThreadCard(
                project: project,
                worktree: worktree,
                path: path,
                note: note,
                // Whole once focused or rested on.
                look: resting ? ThreadCardLook.whole : lookOf(thread),
                focused: thread.id == focused,
                raised: resting && thread.id != focused,
                onFocus: () => places.focus(thread.id),
                onUnfocus: () => places.focus(null),
                onResolve: () => places.focus(null),
              ),
            ),
          ),
        ),
      for (final MapEntry(:key, value: left) in leaving.entries)
        MarginCard(
          key,
          (_) => RisesIn(
            rise: _rising,
            child: Grow(
              open: false,
              grows: false,
              onGone: () {
                if (mounted) setState(() => _leaving.gone(key));
              },
              // On its way out, none of its replies is read.
              child: OnShow(
                active: false,
                child: FileThreadCard(
                  project: project,
                  worktree: worktree,
                  path: path,
                  note: left.card.note,
                  look: left.card.look,
                  focused: false,
                  onFocus: () {},
                  onUnfocus: () {},
                ),
              ),
            ),
          ),
          rests: false,
        ),
    ];
    final composerTop = switch (composer?.on.standsInFile(file).lines) {
      final lines? => switch (placeOf(_newNoteKey, lines.first, lines.last)) {
        final place? => lead + place.top,
        null => null,
      },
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
                WaitsFor(
                  wait: wait,
                  rises: true,
                  // Threads opened it, which stands once they've been on
                  // their way a while; a note you write opens it sooner.
                  atOnce: composer == null,
                  frame: (_) => _faceBesideNote(wait!, foot: foot),
                  builder: (_) => MarginCards(
                    top: foot + marginSide,
                    headFoot: foot,
                    elementOf: elementOf,
                    levels: (path, notes, inCode),
                    relayout: relayout,
                    rects: rects,
                    resting: rested,
                    cards: cards,
                    held: {
                      for (final MapEntry(:key, :value) in leaving.entries)
                        key: value.top,
                    },
                    whole: switch (focused) {
                      final id? => 'thread:${id.value}',
                      null => null,
                    },
                    empty: wait != null
                        ? null
                        : MarginEmpty(
                            _filter == ThreadsFilter.resolved
                                ? noResolvedThreads
                                : noFileThreads(drawn: !inCode),
                            under: foot,
                          ),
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
                              child: NewFileNote(
                                project: project,
                                worktree: worktree,
                                path: path,
                                on: composer.on,
                                shown: file,
                                focus: composer.focus,
                                onClose: composer.onClose,
                                onSent: composer.onSent,
                              ),
                            ),
                          ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: lead,
                  right: 0,
                  child: ThreadsFilterTabs(chosen: _filter, onChosen: _choose),
                ),
                if (headed)
                  Positioned(
                    left: 0,
                    top: 0,
                    right: 0,
                    height: marginHead,
                    child: MarginHead(
                      count: wait != null
                          ? null
                          : notes.where((each) => each.thread.open).length,
                      closes: 'Back to the file',
                      onClose: onClose,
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

/// Places the face of what a margin's threads wait for, its one child, under
/// [foot], in the larger room beside the card you write in, as [rects] tells
/// it as the margin is laid out, so that neither covers the other: lifted
/// there as in an empty view, and not drawn where that's too short for it.
class _BesideNote extends FlowDelegate {
  _BesideNote(this.rects, {required this.foot}) : super(repaint: rects);

  final ValueNotifier<Map<String, Rect>> rects;
  final double foot;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    final face = context.getChildSize(0);
    if (face == null) return;
    final foots = context.size.height;
    final (from, to) = switch (MarginCards.composerIn(rects.value)) {
      final note? when note.top - foot > foots - note.bottom => (
        foot,
        note.top,
      ),
      final note? => (note.bottom, foots),
      null => (foot, foots),
    };
    if (to - from < face.height * 1.5) return;
    final room = to - from - face.height;
    final lift = math.min(OnItsWayFace.liftOn(phone: false), room);
    context.paintChild(
      0,
      transform: Matrix4.translationValues(
        (context.size.width - face.width) / 2,
        from + (room - lift) / 2,
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_BesideNote oldDelegate) =>
      oldDelegate.rects != rects || oldDelegate.foot != foot;
}
