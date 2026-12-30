import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show LineRun;

import '../backend/keyed_reads.dart';
import '../model/chat_thread.dart';
import '../model/files.dart' show FilesFile, FilesWorktree;
import '../model/project.dart';
import '../model/review.dart' show CodeSide;
import '../theme/palette.dart';
import '../widgets/fold.dart';
import '../shell/begun_notes.dart';
import 'app_bar.dart' show ScreenHeadRule;
import '../shell/code_cursor.dart';
import '../shell/code_layout.dart';
import '../shell/code_left.dart';
import '../shell/code_path.dart' show FileMark;
import '../shell/code_wrap.dart';
import '../shell/decisions_state.dart' show PageSpot;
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
import '../shell/on_show.dart';
import '../shell/page_host.dart';
import '../shell/page_pane.dart'
    show
        MarkdownEditor,
        MarkdownSend,
        PagePhoneBar,
        PageSheet,
        SheetTop,
        heldInSheet,
        sheetShareIn;
import '../shell/page_edit.dart' show PageEditing;
import '../shell/page_life.dart' show AgentPageLife;
import '../shell/message_text.dart' show openPageLink;
import '../shell/page_links.dart' show openFileLink;
import '../shell/page_web.dart'
    show
        BlockLines,
        LayerNote,
        PageDoor,
        PageFileLink,
        PageLayer,
        PageLink,
        PageNoteClick;
import '../shell/phone_line.dart' show PanelHere;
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
/// A Markdown file reads as its page draws it (A302; docs.md, *A Markdown file in
/// Files*), and is typed in there as a phone's page is, from the pen in its head
/// (A769; docs.md, *You type into the page*). A found line's go shows its lines at that
/// line
/// instead, as for any file (A302's answer); a thread's go, from the chat's
/// Threads or a pick of its row in the sheet, takes the drawn page to the
/// block that holds its lines, ringed, as the desktop's Files does (A340); and
/// a link's to a heading takes it there too (A731). A link to another file of
/// its repository opens that one on a screen of its own over it.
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
    final writing = useState<({NoteOn on, KeptBox box})?>(null);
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
      worktree == null || path == null ? null : NotesOn.file(worktree, path),
      () => writing.value ??= fileNoteOpen(ref, worktree!, path!),
    );
    // Where you left the file (A641), as it shows: the desktop's of it too,
    // as its window narrows to the phone's frame.
    final left = ref.read(filesLeftProvider(files));
    final opens = ref.watch(filesOpensProvider(files));
    final cameTo = useMemoized(() => left.at(path, opens));
    // The go to a line it went for last, none where it comes back.
    final wentFor = useRef(cameTo == null ? place.goes - 1 : place.goes);
    // Until it shows another file: one it shows again is opened anew.
    final cameBack = useRef(cameTo);
    if (path != cameBack.value?.path) cameBack.value = null;
    // The Markdown file it shows the lines of, once Files went to a line of
    // it, as a found line does, or where you left it in them; any other
    // reads drawn.
    final inLines = useRef(cameTo?.line == null ? null : path);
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
        place.focused == null &&
        !place.asPage) {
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
    final laid = useRef<({String path, int opens, FilesFile? file})?>(null);
    // The page of a Markdown file that reads drawn, while it does.
    final asDrawn = useRef<FilesPage?>(null);
    // And your edit of it, which its head has, told once it's built.
    final edited = useState<PageEditing?>(null);
    final stands = useMemoized(
      () => FileStands<FilesSpot>(
        layout,
        scroll,
        left: left,
        kept: () => switch (laid.value) {
          final laid? => switch (left.at(laid.path, laid.opens)) {
            final spot? when spot.line != null => spot,
            _ => null,
          },
          null => null,
        },
        spotAt: (read) => switch (laid.value) {
          final laid? => FilesSpot(
            path: laid.path,
            opens: laid.opens,
            line: read.line.first,
            y: read.at,
            hash: laid.file?.hash,
            text: laid.file?.lines,
          ),
          null => null,
        },
        now: (spot) => fileSpotNow(spot, laid.value?.file),
        under: () => layout.metrics.top,
        drawn: () => switch ((laid.value, asDrawn.value)) {
          (final laid?, final page?) => (
            spot: page.life.shown == null
                ? null
                : FilesSpot(path: laid.path, opens: laid.opens, y: page.life.y),
          ),
          _ => null,
        },
      ),
      [layout],
    );
    useEffect(() => stands.dispose, [stands]);
    final was = laid.value;
    final same = was != null && was.path == path;
    final anew = !identical(layout.settled, rows);
    if (anew) same ? stands.textComes() : stands.letGo();
    laid.value = path == null ? null : (path: path, opens: opens, file: read);
    if (anew) {
      layout.lay(rows);
      if (same) stands.stands();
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
        final known =
            place.focused == null && !drawn && shown.file.text != null;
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
    // What you've begun on it stays on its lines (A704): on them, ringed, and
    // in the sheet's list.
    final begun = fileBegunOn(ref, worktree, path, read);
    void closeNote() {
      final open = writing.value;
      if (open == null) return;
      leaveNote(ref.read, open.box);
      writing.value = null;
    }

    void closeSheet() {
      closeNote();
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
    void openNote(({NoteOn on, KeptBox box}) note) {
      if (writing.value?.box != note.box) closeNote();
      ref
          .read(boxBesideProvider.notifier)
          .noteOpens(note.box, note.on.toKept());
      places.at(note.on.standsInFile(read).lines.first);
      listOpen.value = false;
      writing.value = note;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (noteFocus.context != null) noteFocus.requestFocus();
      });
    }

    void startNote(CodeLines lines, {FilesFile? of}) => openNote(
      fileNoteBox(
        ref,
        worktree,
        path,
        FileNoteOn.of(lines, of ?? read),
        lines: lines,
        begun: begun,
      ),
    );

    void openBegun(FileBegun each) =>
        openNote((on: each.on, box: each.note.box));

    void openThread(ChatThreadId thread) {
      listOpen.value = true;
      places.focus(thread);
    }

    final name = path.split('/').last;
    final open = writing.value;
    final lines = open?.on.standsInFile(read).lines;
    final Widget? sheet = switch ((open, listOpen.value, focused)) {
      ((:final on, :final box), _, _) => NewFileNote(
        key: const ValueKey('note'),
        box: box,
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
        begun: begun,
        wait: notesWait,
        none: noFileThreadsOnPhone(drawn: asPage),
        onPick: show,
        onBegun: openBegun,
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
              // leaves, or the page you type in does, kept as it was until it
              // comes back, as a page's.
              ListenableBuilder(
                listenable: Listenable.merge([
                  sheetTakesAll,
                  edited.value?.takesAll,
                ]),
                builder: (context, bar) => Fold(
                  keeps: true,
                  child:
                      sheetTakesAll.value ||
                          (edited.value?.takesAll.value ?? false)
                      ? null
                      : bar,
                ),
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
                        closeNote();
                        places.focus(null);
                        listOpen.value = !listOpen.value;
                      },
                      onTitle: null,
                      title: [LineRun(path.split('/').last)],
                      // Its mark, Seti's, in the path bar's place (review.md,
                      // *File icons*).
                      titleLead: FileMark(path: path),
                      detail: [worktreeLabel(worktree), ?folder].join(' · '),
                      editing: switch (edited.value) {
                        final editing? when drawn => (
                          editing: editing,
                          save: 'Save',
                          refusedOf: filesRefused,
                          without: (_) => 'the file reads as it stands',
                        ),
                        _ => null,
                      },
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
                      builder: (_) => CodeStands(
                        key: ValueKey(path),
                        onComes: stands.comes,
                        onLeaves: stands.leaves,
                        child: drawn
                            // On show while no screen stands over it, as a
                            // page's is.
                            ? OnShow(
                                active: PanelHere.showsIn(context),
                                child: LayoutBuilder(
                                  builder: (within, room) => _FileAsPage(
                                    key: ValueKey(path),
                                    files: files,
                                    at: (
                                      project: project,
                                      worktree: worktree.path,
                                      path: path,
                                    ),
                                    worktree: worktree,
                                    shown: shown,
                                    left: cameBack.value,
                                    onPage: (page, {required shows}) {
                                      if (shows) {
                                        asDrawn.value = page;
                                      } else if (asDrawn.value == page) {
                                        asDrawn.value = null;
                                      }
                                      // The screen's own context, which stays
                                      // as a page goes.
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                            if (!context.mounted) return;
                                            edited.value =
                                                asDrawn.value?.life.editing;
                                          });
                                    },
                                    onNote: startNote,
                                    threads: notes,
                                    onThread: openThread,
                                    goes: (place.goes, picks.value),
                                    focusing: place.focused != null,
                                    lines: switch ((focused?.lines, place)) {
                                      (final lines?, _) => (
                                        first: lines.first,
                                        last: lines.last,
                                      ),
                                      // A heading's, which a link names.
                                      (
                                        null,
                                        FilesPlace(
                                          asPage: true,
                                          focused: null,
                                          :final line?,
                                        ),
                                      ) =>
                                        (first: line, last: line),
                                      _ => null,
                                    },
                                    ringed:
                                        lines == null &&
                                        focused != null &&
                                        focused.were == null,
                                    under: sheet == null
                                        ? 0
                                        : sheetShareIn(within, room.maxHeight),
                                  ),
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
                                    for (final (:thread, :lines, :were)
                                        in notes)
                                      if (were == null)
                                        (
                                          note: '${thread.id.value}',
                                          lines: lines,
                                        ),
                                    for (final each in begun)
                                      if (each.note.box != open?.box &&
                                          !each.outdated)
                                        (
                                          note: each.note.key,
                                          lines: each.lines,
                                        ),
                                  ],
                                  taken: lines,
                                  cursor: cursor,
                                  sheetTop: sheetTop,
                                  replyOn:
                                      listOpen.value && focused?.were == null
                                      ? focused?.lines
                                      : null,
                                  onMark: (_, _) {},
                                  onNote: startNote,
                                  onThread: (note) {
                                    if (begun
                                            .where(
                                              (each) => each.note.key == note,
                                            )
                                            .firstOrNull
                                        case final each?) {
                                      return openBegun(each);
                                    }
                                    openThread(ChatThreadId(int.parse(note)));
                                  },
                                  onOpen: (_) {},
                                ),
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
/// ([FilesPageView]), and typed in there (A769), as a page's is; let go as it closes,
/// but while your changes wait.
class _FileAsPage extends StatefulHookConsumerWidget {
  const _FileAsPage({
    super.key,
    required this.at,
    required this.worktree,
    required this.shown,
    required this.files,
    required this.left,
    required this.onPage,
    required this.onNote,
    required this.threads,
    required this.onThread,
    required this.goes,
    required this.focusing,
    required this.lines,
    required this.ringed,
    required this.under,
  });

  final FilesAt at;
  final FilesWorktree worktree;

  /// Whose Files show it, where a link on it opens another file.
  final FilesOf files;

  /// The file as Files read it last; null while it reads it.
  final FilesShown? shown;

  /// Where you left the file, if you did (A641).
  final FilesSpot? left;

  /// Told the page as it's taken, and as it goes, once the next one's is
  /// where one drawn page gives way to another.
  final void Function(FilesPage page, {required bool shows}) onPage;

  /// What a long press on a block notes: its lines [of] the file as the page
  /// shows it, as a Ctrl-click on the desktop's notes them (A301; A302's
  /// round 1 answer).
  final void Function(CodeLines lines, {FilesFile? of}) onNote;

  /// The goes that take the page to the focused thread's block: Files' to
  /// a line, as the chat's Threads goes, and the sheet's picks of a card
  /// (A340); one before it showed counts. Or a link's, to a heading (A731).
  final (int, int) goes;

  /// Whether a thread's card is focused, and its lines once its threads are
  /// read; or, with none, the heading's.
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

  /// The file's threads, each of which a screen reader hears after its block, and
  /// opens from there (A761).
  final List<FileNote> threads;

  final ValueChanged<ChatThreadId> onThread;

  @override
  ConsumerState<_FileAsPage> createState() => _FileAsPageState();
}

class _FileAsPageState extends ConsumerState<_FileAsPage>
    with MarkdownEditor<_FileAsPage> {
  late FilesPage _page;

  @override
  AgentPageLife get editedLife => _page.life;

  @override
  bool get onPhone => true;

  /// Its Markdown is the file as it stands, which the phone shows as its lines.
  @override
  bool get editsMarkdown => false;

  @override
  MarkdownSend get sendOf => filesSendOf(
    ProviderScope.containerOf(context, listen: false),
    _page,
    shows: () => mounted,
  );

  @override
  Widget build(BuildContext context) {
    final _FileAsPage(
      :at,
      :files,
      :shown,
      :left,
      :onPage,
      :onNote,
      :threads,
      :onThread,
      :goes,
      :focusing,
      :lines,
      :ringed,
      :under,
    ) = widget;
    final pages = ref.watch(filesPagesProvider);
    final page = useMemoized(() {
      final page = pages.take(at);
      // As far down as it was, unless its view was kept, which stands there.
      if (left case FilesSpot(
        :final path,
        line: null,
        :final y,
      ) when path == at.path && page.life.shown == null) {
        page.life.handOver(PageSpot(y: y));
      }
      return page;
    }, [pages, at]);
    _page = page;
    useEffect(() {
      onPage(page, shows: true);
      final editing = page.life.editing..actions = this;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(editing.actions, this)) editing.opens = true;
      });
      // A text that moved as its page drew it is Files' to read again.
      page.onMoved = () => ref.invalidate(filesShownProvider(at));
      return () {
        onPage(page, shows: false);
        page.onMoved = null;
        if (identical(editing.actions, this)) {
          editing
            ..actions = null
            ..opens = false;
        }
        pages.release(page);
      };
    }, [page]);
    final file = shown?.file;
    useEffect(() {
      if (file != null) page.read(file);
      return null;
    }, [page, file]);
    final noting = useRef(onNote)..value = onNote;
    final opens = useRef(onThread)..value = onThread;
    final links = useMemoized(KeyedReads<Symbol>.new);
    // Its page's life, as the desktop's panes hold theirs, but for the margin:
    // the phone has a sheet. A keyboard's Ctrl notes with a pointer, as in a
    // page, beside a long press (A689).
    final host = useMemoized(
      () => PageHost(
        page.life,
        hears: (event) {
          if (event case PageNoteClick(:final lines?)) {
            final (:first, :last) = page.linesInFile(lines);
            noting.value((
              file: at.path,
              first: first,
              last: last,
              side: CodeSide.head,
            ), of: page.fileShown);
          } else if (event case PageDoor(:final id)) {
            opens.value(ChatThreadId(int.parse(id)));
          } else if (event case PageLink(:final link) when context.mounted) {
            openPageLink(context, ref, link, glances: false);
          } else if (event case PageFileLink(
            :final address,
          ) when context.mounted) {
            final read = links.begin(#link);
            unawaited(
              openFileLink(
                ref,
                files: files,
                from: at,
                address: address,
                lands: () =>
                    context.mounted && OnShow.now(context) && read.lands,
              ),
            );
          }
        },
        shows: () => context.mounted && OnShow.now(context),
      ),
      [page],
    );
    useEffect(() => host.dispose, [host]);
    // Heard by itself: under a screen that hides it, what a LayoutBuilder
    // holds may build nothing as it turns.
    final onShow = OnShow.shownIn(context);
    useEffect(() {
      void turned() {
        if (!onShow.value) host.hides();
      }

      onShow.addListener(turned);
      return () => onShow.removeListener(turned);
    }, [host, onShow]);
    final palette = Palette.of(context);
    useEffect(() {
      host.colour(palette);
      return null;
    }, [host, palette]);
    // The ring on the block of the thread focused, as the desktop's Files
    // puts it (A301), put once its page shows and as it moves, on the text
    // the page shows (A617).
    final ring = ringed ? lines : null;
    PageLayer layerNow() => PageLayer(
      notes: [
        for (final (:thread, :lines, were: _) in threads)
          if (thread.open)
            LayerNote.onLines(
              '${thread.id.value}',
              page.linesOnPage((first: lines.first, last: lines.last), file),
              called: thread.called,
            ),
      ],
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
    }, [page, file, ring, under, ...threads.map((each) => each.thread)]);
    // Each go takes it to the block that holds the thread's lines, in the
    // middle of the room the sheet leaves above it while it stands, as a
    // phone's page goes to a note's place (A340), once laid out and its
    // threads read; a card focused with no go, as a note sent, stays put.
    final wentFor = useRef(left?.path == at.path ? goes : null);
    useEffect(() {
      if (goes == wentFor.value || (focusing && lines == null)) return null;
      wentFor.value = goes;
      if (lines == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        page.put(layer.value(), goTo: lines, of: file, covered: under);
      });
      return null;
    }, [page, goes, lines]);
    return Stack(
      fit: StackFit.expand,
      children: [
        FilesPageView(page: page, name: at.path.split('/').last),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: FilesSavedToast(page: page, worktree: widget.worktree),
        ),
      ],
    );
  }
}
