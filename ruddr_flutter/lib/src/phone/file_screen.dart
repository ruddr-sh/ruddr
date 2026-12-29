import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show LineRun;

import '../model/chat_thread.dart';
import '../model/files.dart' show FilesFile;
import '../model/project.dart';
import '../model/review.dart' show CodeSide;
import '../theme/palette.dart';
import '../widgets/fold.dart';
import 'app_bar.dart' show ScreenHeadRule;
import '../shell/code_cursor.dart';
import '../shell/code_layout.dart';
import '../shell/code_path.dart' show FileMark;
import '../shell/code_wrap.dart';
import '../shell/file_held.dart';
import '../shell/file_stands.dart';
import '../shell/file_threads.dart';
import '../shell/files_page.dart';
import '../shell/files_state.dart';
import '../shell/files_view.dart';
import '../shell/kept_boxes.dart';
import '../shell/keys_place.dart' show keysPlaceProvider;
import '../shell/note_on.dart';
import '../shell/on_its_way.dart' show WaitsFor, waitOf;
import '../shell/page_pane.dart'
    show
        PagePhoneBar,
        PageSheet,
        SheetTop,
        heldInSheet,
        pageLayerColors,
        sheetShareIn;
import '../shell/page_web.dart' show BlockLines, PageLayer, PageNoteClick;
import '../shell/web_page_pane.dart' show quietly;
import '../shell/read_selection.dart';
import '../shell/review_code.dart';
import '../shell/thread_state.dart' show threadDraft;

/// A file of Code's Files on the phone (A118; round 3 of design page 4,
/// `#p-file`): its own screen over the tree, its name over its worktree,
/// branch and folder, and Threads with how many open threads are on its
/// lines; then the file read in full with the phone's review code, its
/// threads' lines ringed. A long press on a line starts a note on it in
/// the page's sheet, which holds its thread once it's sent; a tap on
/// ringed lines brings their thread up there, and Threads the file's
/// threads, as a page's stand there (A498). A found line opens it there, a
/// third down. Hover, definitions and an edit stay on the desk. Back steps
/// down the sheet first, then leaves for the tree.
///
/// A Markdown file reads as its page draws it, alone, as a phone's page
/// does: no switch and no Save (A302; docs.md, *A Markdown file in Files*,
/// *Read, Edit, Markdown*). A found line's go shows its lines at that line
/// instead, as for any file (A302's answer); a thread's go, from the chat's
/// Threads or a pick of its row in the sheet, takes the drawn page to the
/// block that holds its lines, ringed, as the desktop's Files does (A340).
/// A file read as code takes a go from the chat's Threads to its lines, as
/// before, and a pick in the sheet leaves the code where it is.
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
    // Where the sheet's top stands, for the code to keep the lines you
    // write on above it ([ReviewPhoneCode.sheetTop]).
    final sheetTop = useValueNotifier<double?>(null);
    // Whether its sheet takes all the room the keyboard leaves, its bar out
    // of sight meanwhile.
    final sheetTakesAll = useValueNotifier(false);
    // What scrolls its lines sideways while they don't wrap.
    final across = useScrollController();
    // Its rows laid out, where each stands and how tall as its lines wrap,
    // and their tokens and spans, kept with them, as the desktop's are
    // (review-speed/p4 B).
    final layout = useMemoized(CodeLayout.new);
    useEffect(() => layout.dispose, [layout]);
    final noteFocus = useFocusNode();
    // What marks the line it was opened at, as a found one's or one a chat
    // named ([ReviewPhoneCode.cursor]).
    final cursor = useMemoized(CodeCursor.new);
    useEffect(() => cursor.dispose, [cursor]);
    // The lines a new note takes while it's written, and whether the sheet
    // holds the file's threads: from the start with your reply begun in one
    // as the window narrowed (A543).
    final writing = useState<NoteOn?>(null);
    final listOpen = useState(
      useMemoized(
        () => switch (place.focused) {
          final thread? =>
            ref.read(keysPlaceProvider).waitsFor(threadDraft(thread)),
          null => false,
        },
      ),
    );
    final path = place.file;
    // The note you'd begun on it opens again as the file next shows (A533).
    useBegun(
      ref,
      worktree == null || path == null ? null : fileNoteDraft(worktree, path),
      () => writing.value ??= fileNoteBegun(ref, worktree!, path!),
    );
    // The go to a line it went for last.
    final wentFor = useRef(place.goes - 1);
    // The Markdown file it shows the lines of, once Files went to a line of
    // it, as a found line does; any other reads drawn.
    final inLines = useRef<String?>(null);
    // How many times a card was picked in the sheet's list: each takes a
    // drawn page to its block, as a thread's go does (A340).
    final picks = useState(0);
    final shownRead = worktree == null || path == null
        ? null
        : ref.watch(
            filesShownProvider((
              project: project,
              worktree: worktree.path,
              path: path,
            )),
          );
    final shown = shownRead?.value;
    final read = shown?.file;
    if (path != null &&
        place.goes != wentFor.value &&
        place.line != null &&
        place.focused == null) {
      inLines.value = path;
    }
    // A Markdown file reads drawn, but once a found line's go went to a
    // line of it;
    // drawn once its text is here, else its read's state, or its lines
    // where it has no text to draw (loading.md, *Out of reach*).
    final asPage =
        path != null && filesReadsAsPage(path) && inLines.value != path;
    final drawn = asPage && read?.text != null;
    // Its rows, made once for each text of it, none while it reads drawn,
    // and its language, once for each read.
    final rows = useMemoized(
      () => drawn
          ? const <CodeRow>[]
          : fileRowsOf(path ?? '', read?.lines ?? const []),
      [path, read?.text, drawn],
    );
    final language = useMemoized(() => filesLanguageOf(path ?? '', shown), [
      path,
      shown,
    ]);
    // The line you read keeps its place as another text of the file comes,
    // as the desktop's does (A575).
    final stands = useMemoized(() => FileStands(layout, scroll), [layout]);
    final laid = useRef<({String? path, List<String>? lines})>((
      path: null,
      lines: null,
    ));
    if (!identical(layout.settled, rows)) {
      final was = laid.value;
      laid.value = (path: path, lines: read?.lines);
      final stood = path != null && was.path == path
          ? stands.textComes(path, under: layout.metrics.top)
          : null;
      layout.lay(rows);
      if (stood case (:final line, :final at)) {
        stands.stand(line, at: at, from: was.lines, to: read?.lines);
      }
    }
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
    final notesAt = (project: project, worktree: worktree.path);
    final notesRead = ref.watch(filesThreadsProvider(notesAt));
    final notes = notesOnFile(
      notesRead.value ?? const <ChatThread>[],
      path,
      shown,
    );
    final focused = notes
        .where((each) => each.thread.id == place.focused)
        .firstOrNull;
    // A found line's go takes the code there, a third down, once its lines
    // are here, and a thread's to where its lines stand now, once its threads
    // are read (A617), as the desktop's does.
    if (shown != null &&
        place.goes != wentFor.value &&
        (place.focused == null || notesRead.hasValue || notesRead.hasError)) {
      wentFor.value = place.goes;
      if (place.line case final asked?) {
        final line = focused?.lines.first ?? asked;
        final again = reading.value.$2?.readFor(place);
        final known = place.focused == null && shown.file.text != null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          stands.goTo(
            line,
            again: again,
            absent: () {
              if (known && context.mounted) sayNoLine(ref, path, line);
            },
            there: (row) {
              if (!context.mounted) return;
              place.focused == null
                  ? cursor.put((row: row, offset: place.offset))
                  : cursor.clear();
            },
          );
        });
      }
    }
    final notesWait = filesThreadsWaitOf(ref, notesAt);
    final folder = path.contains('/')
        ? path.substring(0, path.lastIndexOf('/'))
        : null;
    void closeSheet() {
      if (writing.value != null) {
        keepFileNoteOn(ref, worktree, path, null);
        writing.value = null;
      }
      listOpen.value = false;
      places.focus(null);
    }

    // Shows [thread] in the sheet, or its list, a drawn page going to its
    // block.
    void show(ChatThread? thread) {
      if (thread != null) picks.value++;
      places.focus(thread?.id);
    }

    // A long press on lines, or on a drawn block, opens a note on them in
    // the sheet (A302's round 1 answer): of the text the code shows, or [of]
    // the one the page does (A617).
    void startNote(CodeLines lines, {FilesFile? of}) {
      final on = FileNoteOn.of(lines, of ?? read);
      keepFileNoteOn(ref, worktree, path, on);
      places.at(on.standsInFile(read).lines.first);
      listOpen.value = false;
      writing.value = on;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (noteFocus.context != null) noteFocus.requestFocus();
      });
    }

    void closeNote() {
      if (writing.value == null) return;
      keepFileNoteOn(ref, worktree, path, null);
      writing.value = null;
    }

    final name = path.split('/').last;
    final on = writing.value;
    final lines = on?.standsInFile(read).lines;
    final Widget? sheet = switch ((on, listOpen.value, focused)) {
      (final on?, _, _) => NewFileNote(
        key: const ValueKey('note'),
        project: project,
        worktree: worktree,
        path: path,
        on: on,
        shown: read,
        focus: noteFocus,
        boxed: false,
        onClose: closeNote,
        onSent: (thread) {
          writing.value = null;
          listOpen.value = true;
          places.focus(thread.id);
        },
      ),
      (null, false, _) => null,
      (null, true, final note?) => FileThreadInSheet(
        key: ValueKey(note.thread.id),
        project: project,
        worktree: worktree,
        path: path,
        notes: notes,
        note: note,
        onShow: show,
      ),
      (null, true, null) => FileThreadList(
        key: const ValueKey('threads'),
        path: path,
        notes: notes,
        wait: notesWait,
        none: noFileThreadsOnPhone(drawn: asPage),
        onPick: show,
      ),
    };
    return PopScope(
      // Back steps down the sheet before it leaves: the note being
      // written, the thread back to the list, then the sheet away.
      canPop: lines == null && !listOpen.value,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (lines != null) {
          closeNote();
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
              // Out of sight while its sheet takes all the room the keyboard
              // leaves, kept as it was until it comes back, as a page's.
              ValueListenableBuilder(
                valueListenable: sheetTakesAll,
                builder: (context, all, bar) =>
                    Fold(keeps: true, child: all ? null : bar),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PagePhoneBar(
                      page: null,
                      shown: null,
                      threads: notes.where((each) => each.thread.open).length,
                      listOpen: listOpen.value,
                      onList: () {
                        writing.value = null;
                        places.focus(null);
                        listOpen.value = !listOpen.value;
                      },
                      onTitle: null,
                      title: [LineRun(path.split('/').last)],
                      // Its mark, Seti's, in the path bar's place (review.md,
                      // *File icons*).
                      titleLead: FileMark(path: path),
                      detail: [worktreeLabel(worktree), ?folder].join(' · '),
                      // Its lines wrap; a drawn page has none to.
                      actions: [if (!asPage) const CodeWrapButton(phone: true)],
                    ),
                    const ScreenHeadRule(),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  // The sheet runs under the system's bar, as a page's.
                  clipBehavior: Clip.none,
                  children: [
                    // Until it's in, Ruddr's face once it has been on its
                    // way a while, or why it couldn't be read, with Try
                    // again, as the desktop's Files says it (loading.md).
                    WaitsFor(
                      wait: read == null
                          ? waitOf(
                              shownRead ?? const AsyncLoading(),
                              reading: 'Reading $name',
                              failed: "Couldn't read $name",
                              again: () => ref.invalidate(
                                filesShownProvider((
                                  project: project,
                                  worktree: worktree.path,
                                  path: path,
                                )),
                              ),
                            )
                          : null,
                      builder: (_) => drawn
                          ? LayoutBuilder(
                              builder: (context, room) => _FileAsPage(
                                key: ValueKey(path),
                                at: (
                                  project: project,
                                  worktree: worktree.path,
                                  path: path,
                                ),
                                shown: shown,
                                onNote: startNote,
                                goes: (place.goes, picks.value),
                                focusing: place.focused != null,
                                lines: switch (focused?.lines) {
                                  final lines? => (
                                    first: lines.first,
                                    last: lines.last,
                                  ),
                                  null => null,
                                },
                                ringed: lines == null && focused?.were == null,
                                under: sheet == null
                                    ? 0
                                    : sheetShareIn(context, room.maxHeight),
                              ),
                            )
                          : FileHeld(
                              at: (
                                project: project,
                                worktree: worktree.path,
                                path: path,
                              ),
                              child: ReviewPhoneCode(
                                layout: layout,
                                // The code's own ground, as Files' on the
                                // desktop (review-r6/p1 A).
                                ground: palette.codeInks.ground,
                                wraps: ref.watch(codeWrapsProvider),
                                across: across,
                                scroll: scroll,
                                language: language,
                                marked: const {},
                                notes: [
                                  for (final (:thread, :lines, :were) in notes)
                                    if (were == null)
                                      (
                                        note: '${thread.id.value}',
                                        lines: lines,
                                      ),
                                ],
                                taken: lines,
                                cursor: cursor,
                                sheetTop: sheetTop,
                                replyOn: listOpen.value && focused?.were == null
                                    ? focused?.lines
                                    : null,
                                onMark: (_, _) {},
                                onNote: startNote,
                                onThread: (note) {
                                  listOpen.value = true;
                                  places.focus(ChatThreadId(int.parse(note)));
                                },
                                onOpen: (_) {},
                              ),
                            ),
                    ),
                    Positioned.fill(
                      child: PageSheet(
                        onClose: closeSheet,
                        closesOnBack: lines == null
                            ? focused == null
                            : !listOpen.value,
                        takesAll: sheetTakesAll,
                        line: (sheet, moving) => SheetTop(
                          sheet: sheet,
                          moving: moving,
                          onTop: (top) {
                            if (context.mounted) sheetTop.value = top;
                          },
                        ),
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

/// A Markdown file on the phone as it reads (A302): the page Files draws of
/// it, the desktop's ([FilesPages]), read again as Files reads the file
/// ([FilesPage.read]), in the app's colours, shown as the desktop shows it
/// ([FilesPageView]), with nothing to switch or save; let go as it closes.
class _FileAsPage extends HookConsumerWidget {
  const _FileAsPage({
    super.key,
    required this.at,
    required this.shown,
    required this.onNote,
    required this.goes,
    required this.focusing,
    required this.lines,
    required this.ringed,
    required this.under,
  });

  final FilesAt at;

  /// The file as Files read it last; null while it reads it.
  final FilesShown? shown;

  /// What a long press on a block notes: its lines [of] the file as the page
  /// shows it, as a Ctrl-click on the desktop's notes them (A301; A302's
  /// round 1 answer).
  final void Function(CodeLines lines, {FilesFile? of}) onNote;

  /// The goes that take the page to the focused thread's block: Files' to
  /// a line, as the chat's Threads goes, and the sheet's picks of a card
  /// (A340); one before it showed counts.
  final (int, int) goes;

  /// Whether a thread's card is focused, and its lines once its threads are
  /// read.
  final bool focusing;
  final BlockLines? lines;

  /// Whether the focused thread's block takes the ring: not while a new
  /// note is written, as the desktop's Files rings its lines then.
  final bool ringed;

  /// The share of the page the sheet stands over at its foot, 0 while
  /// none does: the page keeps room as tall under its end, so its end can
  /// come above the sheet, and a go takes its block to the middle of the
  /// room above it (A340).
  final double under;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = ref.watch(filesPagesProvider);
    final page = useMemoized(() => pages.take(at), [pages, at]);
    useEffect(() {
      // A text that moved as its page drew it is Files' to read again.
      page.onMoved = () => ref.invalidate(filesShownProvider(at));
      return () {
        page.onMoved = null;
        pages.release(page);
      };
    }, [page]);
    final file = shown?.file;
    useEffect(() {
      if (file != null) unawaited(page.read(file));
      return null;
    }, [page, file]);
    final noting = useRef(onNote)..value = onNote;
    useEffect(() {
      final heard = page.life.events.listen((event) {
        if (event case PageNoteClick(:final lines?)) {
          final (:first, :last) = page.linesInFile(lines);
          noting.value((
            file: at.path,
            first: first,
            last: last,
            side: CodeSide.head,
          ), of: page.fileShown);
        }
      });
      return () => unawaited(heard.cancel());
    }, [page]);
    final palette = Palette.of(context);
    useEffect(() {
      quietly(
        page.life.theme(pageLayerColors(palette)),
        "while giving a page the app's colours",
      );
      return null;
    }, [page, palette]);
    // The ring on the block of the thread focused, as the desktop's Files
    // puts it (A301), put once its page shows and as it moves, on the text
    // the page shows (A617).
    final ring = ringed ? lines : null;
    PageLayer layerNow() => PageLayer(
      ring: ring == null ? null : (path: '', text: ''),
      ringLines: ring == null ? null : page.linesOnPage(ring, file),
      under: under,
    );
    final layer = useRef(layerNow)..value = layerNow;
    useEffect(() {
      void put() => page.put(layer.value());
      put();
      page.life.addListener(put);
      return () => page.life.removeListener(put);
    }, [page, file, ring, under]);
    // Each go takes it to the block that holds the thread's lines, in the
    // middle of the room the sheet leaves above it while it stands, as a
    // phone's page goes to a note's place (A340), once laid out and its
    // threads read; a card focused with no go, as a note sent, stays put.
    final wentFor = useRef<(int, int)?>(null);
    useEffect(() {
      final lines = this.lines;
      if (goes == wentFor.value || (focusing && lines == null)) return null;
      wentFor.value = goes;
      if (lines == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        page.put(layer.value(), goTo: lines, of: file, covered: under);
      });
      return null;
    }, [page, goes, lines]);
    return FilesPageView(page: page, name: at.path.split('/').last);
  }
}
