import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:positioned_sliver_list/positioned_sliver_list.dart'
    show ListController;

import '../model/chat_thread.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../widgets/glide_column.dart';
import '../shell/chat_threads.dart';
import '../shell/code_layout.dart';
import '../shell/code_path.dart' show FileMark;
import '../shell/code_wrap.dart';
import '../shell/files_state.dart';
import '../shell/files_view.dart';
import '../shell/mentions.dart';
import '../shell/page_pane.dart' show PagePhoneBar, PageSheet, heldInSheet;
import '../shell/read_selection.dart';
import '../shell/review_code.dart';

/// A file of Code's Files on the phone (A118; round 3 of design page 4,
/// `#p-file`): its own screen over the tree, its name over its worktree,
/// branch and folder, and Threads with how many open threads are on its
/// lines; then the file read in full with the phone's review code, its
/// threads' lines ringed. A long press on a line starts a note on it in
/// the page's sheet, which holds its thread once it's sent; a tap on
/// ringed lines brings their thread up there, and Threads the file's
/// threads. A found line opens it there, a third down. Hover,
/// definitions and an edit stay on the desk. Back steps down the sheet
/// first, then leaves for the tree.
class FilesFileScreen extends HookConsumerWidget {
  const FilesFileScreen({super.key, required this.files});

  /// Whose Files' file it reads: the project's Code's, or a chat's Code
  /// door's (A156).
  final FilesOf files;

  ProjectId get project => files.project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final worktree = ref.watch(filesWorktreeProvider(files));
    final place = ref.watch(filesPlaceProvider(files));
    final places = ref.read(filesPlaceProvider(files).notifier);
    final scroll = useScrollController();
    // What scrolls its lines sideways while they don't wrap.
    final across = useScrollController();
    final list = useMemoized(ListController.new);
    useEffect(() => list.dispose, [list]);
    // Its rows laid out, where each stands and how tall as its lines wrap,
    // and their tokens and spans, kept with them, as the desktop's are
    // (review-speed/p4 B).
    final layout = useMemoized(CodeLayout.new);
    useEffect(() => layout.dispose, [layout]);
    final noteFocus = useFocusNode();
    // The lines a new note takes while it's written, and whether the sheet
    // holds the file's threads.
    final writing = useState<CodeLines?>(null);
    final listOpen = useState(false);
    final path = place.file;
    // The go to a line it went for last.
    final wentFor = useRef(place.goes - 1);
    final shown = worktree == null || path == null
        ? null
        : ref
              .watch(
                filesShownProvider((
                  project: project,
                  worktree: worktree.path,
                  path: path,
                )),
              )
              .value;
    final read = shown?.file;
    // Its rows, made once for each text of it, and its language, once for
    // each read.
    final rows = useMemoized(
      () => fileRowsOf(path ?? '', read?.lines ?? const []),
      [path, read?.text],
    );
    final language = useMemoized(() => filesLanguageOf(path ?? '', shown), [
      path,
      shown,
    ]);
    if (!identical(layout.settled, rows)) layout.lay(rows);
    // A long file's text stands before its colours: those in view are read
    // once it's drawn, and as it scrolls, as the desktop's are (A134).
    final reading = useRef<(FilesShown?, FilesShowing?)>((null, null));
    reading.value = (
      shown,
      worktree == null || path == null
          ? null
          : ref.read(
              filesShownProvider((
                project: project,
                worktree: worktree.path,
                path: path,
              )).notifier,
            ),
    );
    void colourInViewNow() {
      if (reading.value case (final read, final showing?)) {
        colourInView(layout, scroll, read, showing);
      }
    }

    useEffect(() {
      scroll.addListener(colourInViewNow);
      return () => scroll.removeListener(colourInViewNow);
    }, [scroll]);
    if (shown != null && !shown.coloured) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) colourInViewNow();
      });
    }
    if (worktree == null || path == null) return const SizedBox.shrink();
    // A found line's go takes the code there, a third down, once its lines
    // are here, as the desktop's does.
    if (read != null && place.goes != wentFor.value) {
      wentFor.value = place.goes;
      final at = switch (place.line) {
        final line? => rows.indexWhere(
          (row) => row is CodeLine && row.line.newLine == line,
        ),
        null => -1,
      };
      if (at >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (list.isAttached) {
            unawaited(list.jumpToIndex(at, alignment: 1 / 3));
          }
        });
      }
    }
    final notes = notesOnFile(
      ref
              .watch(
                filesNotesProvider((project: project, worktree: worktree.path)),
              )
              .value ??
          const <ChatThread>[],
      path,
    );
    final folder = path.contains('/')
        ? path.substring(0, path.lastIndexOf('/'))
        : null;
    final focused = notes.where((each) => each.id == place.focused).firstOrNull;
    void closeSheet() {
      writing.value = null;
      listOpen.value = false;
      places.focus(null);
    }

    // Keyed by its thread, as GlideColumn keys each of its children.
    Widget cardOf(ChatThread thread, {required bool whole}) => MentionsFor(
      key: ValueKey(thread.id),
      chat: thread.chat,
      note: true,
      child: ThreadCard(
        chat: thread.chat,
        thread: thread,
        look: whole ? ThreadCardLook.whole : ThreadCardLook.line,
        focused: whole,
        onFocus: () => places.focus(thread.id),
        onUnfocus: () => places.focus(null),
        under: FilesOnLines(path: path, lines: thread.lines),
        foot: AnswersLine(
          chat: thread.chat,
          own: thread.chat == worktree.answers,
        ),
      ),
    );
    final lines = writing.value;
    final Widget? sheet = switch ((lines, listOpen.value, focused)) {
      (final lines?, _, _) => FileNoteCard(
        key: const ValueKey('note'),
        project: project,
        worktree: worktree,
        path: path,
        lines: lines,
        focus: noteFocus,
        onClose: () => writing.value = null,
        onSent: (thread) {
          writing.value = null;
          listOpen.value = true;
          places.focus(thread.id);
        },
      ),
      (null, false, _) => null,
      (null, true, final thread?) => KeyedSubtree(
        key: ValueKey(thread.id),
        child: cardOf(thread, whole: true),
      ),
      (null, true, null) => GlideColumn(
        key: const ValueKey('threads'),
        gap: 8,
        children: [for (final thread in notes) cardOf(thread, whole: false)],
      ),
    };
    return PopScope(
      // Back steps down the sheet before it leaves: the note being
      // written, the thread back to the list, then the sheet away.
      canPop: lines == null && !listOpen.value,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (lines != null) {
          writing.value = null;
        } else if (focused != null) {
          places.focus(null);
        } else {
          listOpen.value = false;
        }
      },
      child: ColoredBox(
        color: palette.page,
        child: Semantics(
          container: true,
          label: 'The file',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PagePhoneBar(
                page: null,
                shown: null,
                threads: notes.where((each) => each.open).length,
                listOpen: listOpen.value,
                onList: () {
                  writing.value = null;
                  places.focus(null);
                  listOpen.value = !listOpen.value;
                },
                onTitle: null,
                title: path.split('/').last,
                // Its mark, Seti's, in the path bar's place (review.md,
                // *File icons*).
                titleLead: FileMark(path: path),
                detail: [worktreeLabel(worktree), ?folder].join(' · '),
                actions: const [CodeWrapButton(phone: true)],
              ),
              Container(height: 1, color: palette.line),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  // The sheet runs under the system's bar, as a page's.
                  clipBehavior: Clip.none,
                  children: [
                    ReviewPhoneCode(
                      layout: layout,
                      wraps: ref.watch(codeWrapsProvider),
                      across: across,
                      scroll: scroll,
                      list: list,
                      language: language,
                      marked: const {},
                      notes: [
                        for (final thread in notes)
                          if (fileLinesOf(thread) case final lines?)
                            (note: '${thread.id.value}', lines: lines),
                      ],
                      taken: lines,
                      onMark: (_, _) {},
                      onNote: (lines) {
                        places.at(lines.first);
                        listOpen.value = false;
                        writing.value = lines;
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (noteFocus.context != null) {
                            noteFocus.requestFocus();
                          }
                        });
                      },
                      onThread: (note) {
                        listOpen.value = true;
                        places.focus(ChatThreadId(int.parse(note)));
                      },
                      onOpen: (_) {},
                    ),
                    Positioned.fill(
                      child: PageSheet(
                        onClose: closeSheet,
                        line: (_, _) => const SizedBox.shrink(),
                        child: switch (heldInSheet(sheet)) {
                          final held? => ReadSelection(child: held),
                          null => null,
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
