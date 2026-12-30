import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/code_grammar.dart' show grammarOf;
import '../model/file_names.dart';
import '../model/files.dart';
import '../model/project.dart';
import '../model/review.dart' show CodeSide;
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/control.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/primary_key.dart';
import 'begun_notes.dart';
import 'chat_avatar.dart';
import 'chat_draws.dart' show drawnOf;
import 'chat_threads.dart';
import 'composer.dart' show boxHolds;
import 'decision_thread.dart' show CardOn;
import 'decisions_state.dart' show agentNameProvider;
import 'files_state.dart';
import 'kept_boxes.dart';
import 'mentions.dart';
import 'note_on.dart';
import 'on_its_way.dart' show ViewWait, readingOf, waitOf;
import 'page_pane.dart'
    show
        CopyLines,
        LinesAsTheyWere,
        NewNoteCard,
        noPageThreadsOnPhone,
        onLineOf,
        SheetThreadList,
        ThreadEnd,
        ThreadOnSheet,
        withBegun;
import 'review_code.dart' show CodeLines;
import 'thread_row.dart';
import 'thread_says.dart';
import 'thread_state.dart';

// The threads on a file's lines, your notes of Files' (S132; A118), as a
// page's stand (AGENTS.md, Code, one core): what they're on, their card in
// Files' margin and on the phone's sheet, their list there, and a new note.

/// The threads on the lines of [FilesNotesAt]'s files, as
/// [filesNotesProvider] tells them, each as its chat has it where the window
/// holds the chat ([chatThreadProvider]), and else as your acts on their way
/// make it (A425): one you resolve is resolved in the frame you ask, here as
/// in its chat's Threads.
final filesThreadsProvider = NotifierProvider.autoDispose
    .family<FilesThreads, AsyncValue<List<ChatThread>>, FilesNotesAt>(
      FilesThreads.new,
    );

class FilesThreads extends Notifier<AsyncValue<List<ChatThread>>> {
  FilesThreads(this.at);

  final FilesNotesAt at;

  @override
  AsyncValue<List<ChatThread>> build() {
    final held = ref.watch(filesNotesProvider(at));
    ref.watch(actsProvider);
    final notes = held.value;
    if (notes == null) return held;
    final threads = [
      for (final thread
          in ref
              .read(actsProvider.notifier)
              .over(
                chatThreadActs,
                notes,
                (thread) => thread.id,
                // One you start in a chat is on no file's lines, but a note
                // of yours here that a restart left on its way is (A517).
                holds: (thread) => thread.lines?.folder == at.worktree,
              ))
        ref.watch(chatThreadProvider((thread.chat, thread.id))) ?? thread,
    ];
    // As they stood while none of them changed, so that an act of yours on
    // something else builds none of those who read them.
    final stood = stateOrNull;
    return listEquals(stood?.value, threads) ? stood! : AsyncData(threads);
  }
}

/// What the files' threads wait for before a file's can say how many there
/// are, or that there are none (loading.md, *No empty state before the view
/// knows*): their reading, on its way or failed, as a page's
/// ([threadsWaitOf]).
ViewWait? filesThreadsWaitOf(WidgetRef ref, FilesNotesAt at) => waitOf(
  ref.watch(filesThreadsProvider(at).select(readingOf)),
  reading: 'Reading the threads',
  failed: "Couldn't read the threads",
  again: () => ref.invalidate(filesNotesProvider(at)),
);

/// How a file's lines take a note with none there yet, as its margin says
/// it on the desktop: the + beside a line first, which a hand finds before
/// the key does; [drawn], a Markdown file as its page reads, as a page's
/// margin does.
String noFileThreads({required bool drawn}) => drawn
    ? '${primaryClickName()} anything on the page to pin a note to it.'
    : 'Click the + beside a line to pin a note to it, or '
          '${primaryClickName()} it.';

/// The same on the phone's sheet.
String noFileThreadsOnPhone({required bool drawn}) =>
    drawn ? noPageThreadsOnPhone : 'Long-press a line to pin a note to it.';

/// A thread on a file's lines as Files shows it (A617): on [lines] of the
/// text it shows, wherever they stand in it by now; or, outdated, one of them
/// changed or gone since, at that text's last line, as a review's outdated
/// threads stand at their file's foot, with what its lines [were], the first
/// by its number then.
typedef FileNote = ({
  ChatThread thread,
  CodeLines lines,
  ({int first, String text})? were,
});

/// The [threads] on the file at [path], each where it stands in [shown], the
/// file as Files shows it, in its lines' order; one the server says nothing of
/// there, on the lines it was written on.
List<FileNote> notesOnFile(
  List<ChatThread> threads,
  String path,
  FilesShown? shown,
) {
  FileNote on(ChatThread thread, int first, int last, [List<String>? were]) => (
    thread: thread,
    lines: (file: path, first: first, last: last, side: CodeSide.head),
    were: were == null
        ? null
        : (first: thread.lines!.first, text: were.join('\n')),
  );
  return [
    for (final thread in threads)
      if (thread.lines case final lines? when lines.path == path)
        switch (shown?.notes?[thread.id]) {
          null => on(thread, lines.first, lines.last),
          FilesStanding(:final lines?) => on(thread, lines.first, lines.last),
          FilesStanding(:final were) => on(
            thread,
            shown!.file.lines.length,
            shown.file.lines.length,
            were,
          ),
        },
  ]..sort((a, b) => a.lines.first.compareTo(b.lines.first));
}

/// What [note] is on, on the file at [path], as its card says it:
/// `socket_path.dart 7–13`, by the numbers of now; once it's outdated, by
/// those it was written on, said so.
String fileElementOf(String path, FileNote note) => switch (note) {
  (:final were?, :final thread, lines: _) =>
    '${fileLinesLabel(path, were.first, thread.lines!.last)} · outdated',
  (were: null, :final lines, thread: _) => fileLinesLabel(
    path,
    lines.first,
    lines.last,
  ),
};

/// Where [thread] stands, as its row in a list says it after its title, by
/// its last word among [items], as a page's note's does ([standsOf]): your
/// words' place while they didn't go or its agent hasn't them yet, else its
/// replies ([threadStandsLabel]).
String threadStandsOf(ChatThread thread, Thread items) =>
    threadStandsLabel(switch (items.items.lastOrNull) {
      YourMessage(sending: Sending(notSent: true)) ||
      YourMessage(notSent: _?) => YourWords.notSent,
      YourMessage(queued: true) => YourWords.queued,
      _ => null,
    }, replies: thread.replies);

/// [note]'s card on the file at [path] of [worktree], in Files' margin,
/// or, not [boxed], whole on the phone's sheet: a chat's thread's
/// ([ThreadCard]), what it's on under its head, whole with its lines as they
/// were once it's outdated, and who answers it at its foot.
class FileThreadCard extends ConsumerWidget {
  const FileThreadCard({
    super.key,
    required this.project,
    required this.worktree,
    required this.path,
    required this.note,
    required this.look,
    required this.focused,
    this.raised = false,
    this.boxed = true,
    required this.onFocus,
    required this.onUnfocus,
    this.onResolve,
  });

  final ProjectId project;
  final FilesWorktree worktree;
  final String path;
  final FileNote note;
  final ThreadCardLook look;
  final bool focused;
  final bool raised;
  final bool boxed;
  final VoidCallback onFocus;
  final VoidCallback onUnfocus;
  final VoidCallback? onResolve;

  ChatThread get thread => note.thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MentionsFor(
    chat: thread.chat,
    note: true,
    child: ThreadCard(
      chat: thread.chat,
      thread: thread,
      look: look,
      focused: focused,
      raised: raised,
      restsBoxed: thread.open,
      boxed: boxed,
      onFocus: onFocus,
      onUnfocus: onUnfocus,
      onResolve: onResolve,
      under: switch ((CardOn(element: fileElementOf(path, note)), note.were)) {
        (final on, final were?) when look == ThreadCardLook.whole => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            on,
            LinesAsTheyWere(
              first: were.first,
              text: were.text,
              grammar: grammarOf(path),
            ),
          ],
        ),
        (final on, _) => on,
      },
      foot: AnswersLine(
        chat: thread.chat,
        own: ref.watch(
          filesWriterProvider((
            project: project,
            worktree: worktree.path,
            path: path,
          )).select((writer) => writer.value == thread.chat),
        ),
      ),
    ),
  );
}

/// The [notes] on the file at [path], in its lines' order, as the phone's
/// sheet lists them, a page's list ([SheetThreadList]; A498): each its
/// title, where it stands and what it's on, a pick showing it whole, or
/// with none open, how to start one, [none]; until they're read, [wait].
class FileThreadList extends StatelessWidget {
  const FileThreadList({
    super.key,
    required this.path,
    required this.notes,
    this.begun = const [],
    this.wait,
    required this.none,
    required this.onPick,
    required this.onBegun,
  });

  final String path;
  final List<FileNote> notes;

  /// Those you've begun on it, each among the threads still open by its lines
  /// (A704), whose click opens its box, [onBegun].
  final List<FileBegun> begun;
  final ViewWait? wait;
  final String none;
  final ValueChanged<ChatThread> onPick;
  final ValueChanged<FileBegun> onBegun;

  @override
  Widget build(BuildContext context) {
    return SheetThreadList(
      wait: wait,
      order: 'in line order',
      none: none,
      threads: withBegun(
        [
          for (final note in notes)
            (
              at: note.lines.first,
              row: (
                key: '${note.thread.id.value}',
                open: note.thread.open,
                begun: false,
                row: _FileThreadRow(
                  path: path,
                  note: note,
                  onTap: () => onPick(note.thread),
                ),
              ),
            ),
        ],
        [
          for (final each in begun)
            (
              at: each.lines.first,
              row: (
                key: each.note.key,
                open: true,
                begun: true,
                row: _FileBegunRow(
                  path: path,
                  begun: each,
                  onTap: () => onBegun(each),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The row of a note you've begun, [begun], in [FileThreadList]: as a
/// thread's, with the pen, its words and Begun.
class _FileBegunRow extends ConsumerWidget {
  const _FileBegunRow({
    required this.path,
    required this.begun,
    required this.onTap,
  });

  final String path;
  final FileBegun begun;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ThreadRow(
    order: ThreadOrder.wordsFirst,
    glyph: Glyphs.edit,
    text: begunLineOf(ref, begun.note.box),
    end: const BegunEnd(),
    on: onLineOf(
      fileLinesLabel(path, begun.lines.first, begun.lines.last),
      begun.outdated ? 'outdated' : '',
    ),
    onTap: onTap,
  );
}

/// A row of [FileThreadList]. It reads its thread's messages, for where its
/// last word stands, once the list builds it.
class _FileThreadRow extends ConsumerWidget {
  const _FileThreadRow({
    required this.path,
    required this.note,
    required this.onTap,
  });

  final String path;
  final FileNote note;
  final VoidCallback onTap;

  ChatThread get thread => note.thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ThreadRow(
    order: ThreadOrder.wordsFirst,
    glyph: Glyphs.thread,
    text: titleOf(ref, thread.chat, thread),
    end: ThreadEnd.of((
      stands: ref.watch(
        chatThreadItemsProvider((
          thread.chat,
          thread.id,
        )).select((items) => threadStandsOf(thread, items)),
      ),
      unread: thread.unread,
      late: ref.watch(threadLateProvider(thread.id)),
    )),
    on: onLineOf(fileElementOf(path, note), ''),
    faded: !thread.open,
    onTap: onTap,
  );
}

/// [note]'s thread whole on the phone's sheet ([ThreadOnSheet]), one of the
/// file's [notes], in its lines' order. [onShow] shows another, or the list
/// for none.
class FileThreadInSheet extends StatelessWidget {
  const FileThreadInSheet({
    super.key,
    required this.project,
    required this.worktree,
    required this.path,
    required this.notes,
    required this.note,
    required this.onShow,
  });

  final ProjectId project;
  final FilesWorktree worktree;
  final String path;
  final List<FileNote> notes;
  final FileNote note;
  final ValueChanged<ChatThread?> onShow;

  @override
  Widget build(BuildContext context) {
    final thread = note.thread;
    return ThreadOnSheet<ChatThreadId>(
      open: [
        for (final each in notes)
          if (each.thread.open) each.thread.id,
      ],
      thread: thread.id,
      resolved: thread.open
          ? null
          : ResolvedBy(
              chat: thread.chat,
              byAgent: thread.resolvedByAgent ?? false,
              at: thread.resolvedAt,
            ),
      onThread: (id) =>
          onShow(notes.firstWhere((each) => each.thread.id == id).thread),
      onBack: () => onShow(null),
      card: FileThreadCard(
        project: project,
        worktree: worktree,
        path: path,
        note: note,
        look: ThreadCardLook.whole,
        focused: true,
        boxed: false,
        onFocus: () {},
        onUnfocus: () {},
        onResolve: () => onShow(null),
      ),
    );
  }
}

/// A note you begin in Files ([NoteOn]), of the file as it was read.
extension FileNoteOn on NoteOn {
  /// One begun on [lines] of [file], the text you read them in.
  static NoteOn of(CodeLines lines, FilesFile? file) =>
      NoteOn.of(lines, text: file?.lines, marks: file?.marks);

  /// Where its lines stand in [file], as Files shows it now
  /// ([NoteOn.standsIn]).
  ({CodeLines lines, bool outdated}) standsInFile(FilesFile? file) =>
      standsIn(file?.lines, marks: file?.marks);

  /// Its lines' text, as you read them ([NoteOn.text]); as [file] has them,
  /// for one that noted none of it, and none where it hasn't got them.
  String? textIn(FilesFile? file) => switch ((text, file)) {
    (final text?, _) => text,
    (null, final file?) when lines.last <= file.lines.length =>
      file.lines.sublist(lines.first - 1, lines.last).join('\n'),
    _ => null,
  };
}

/// A note you've begun on a file (A704), [note], what it's [on], and its
/// [lines] as they stand in the file now, or in the place of what was there
/// where one of them changed since, [outdated].
typedef FileBegun = ({
  BegunNote note,
  NoteOn on,
  CodeLines lines,
  bool outdated,
});

/// Those begun on [path], a file in [worktree] that reads [file] now, in their
/// lines' order.
List<FileBegun> fileBegunOn(
  WidgetRef ref,
  FilesWorktree worktree,
  String path,
  FilesFile? file,
) => [
  for (final note in ref.watch(
    begunNotesProvider(NotesOn.file(worktree, path)),
  ))
    if (NoteOn.read(note.on, path: path) case final on?)
      if (on.standsInFile(file) case (:final lines, :final outdated))
        (note: note, on: on, lines: lines, outdated: outdated),
]..sort((a, b) => a.lines.first.compareTo(b.lines.first));

/// The box a new note on [lines] of the file is written in, and what it's on:
/// the one of [begun] on them, opened again; else [on] them, the last's that
/// they take in, or the [open] one's, or their own ([boxForNote]).
({NoteOn on, KeptBox box}) fileNoteBox(
  WidgetRef ref,
  FilesWorktree worktree,
  String path,
  NoteOn on, {
  required CodeLines lines,
  required List<FileBegun> begun,
  ({KeptBox box, CodeLines lines})? open,
}) =>
    begun
        .where((each) => !each.outdated && each.lines == lines)
        .map((each) => (on: each.on, box: each.note.box))
        .lastOrNull ??
    (
      on: on,
      box: boxForNote(
        ref.read,
        NotesOn.file(worktree, path),
        id: '${lines.first}-${lines.last}',
        takesIn: (note) => begun.any(
          (each) =>
              each.note == note &&
              !each.outdated &&
              linesTakeIn(lines, each.lines),
        ),
        open: open != null && linesTakeIn(lines, open.lines) ? open.box : null,
      ),
    );

/// The note you'd begun on [path], a file in [worktree], whose card stood open
/// (A533); null for none.
({NoteOn on, KeptBox box})? fileNoteOpen(
  WidgetRef ref,
  FilesWorktree worktree,
  String path,
) => switch (begunOpen(ref.read, NotesOn.file(worktree, path), taken: false)) {
  final note? => switch (NoteOn.read(note.on, path: path)) {
    final on? => (on: on, box: note.box),
    null => null,
  },
  null => null,
};

/// What a note begun [on] lines of the file at [path] is on, as the line over
/// another box there says it, the file reading [file] now.
String fileBegunWhere(Object on, String path, FilesFile? file) =>
    switch (NoteOn.read(on, path: path)?.standsInFile(file).lines) {
      (:final first, :final last, file: _, side: _) => linesNamed(
        first,
        last,
      ).toLowerCase(),
      null => 'the file',
    };

/// Who answers a file's new note, as you picked, by its box's name for it
/// ([BoxBeside]).
const _answersBeside = 'answers';

/// A new note [on] lines of the file at [path], [shown] as it is, a page's new
/// note ([NewNoteCard]; A498), in Files' margin or, not [boxed], on the phone's
/// sheet itself, with what a file's takes besides (A118's answers 1 and 2):
/// a title you can leave empty, and who answers it, the chat that last wrote
/// the file ([filesWriterProvider]) until you pick another; with none, Send
/// waits for your pick. It goes to the chat you picked, else to the one the
/// server says last wrote the file as it takes the note, which its card names
/// as far as it's known, a thread of that chat's, on its way in the box's
/// place until the server takes it (A499), which then shows in its card.
/// Its box's @ offers that chat's team first.
class NewFileNote extends HookConsumerWidget {
  const NewFileNote({
    super.key,
    required this.project,
    required this.worktree,
    required this.path,
    required this.on,
    required this.box,
    required this.shown,
    required this.focus,
    required this.onClose,
    required this.onSent,
    this.boxed = true,
  });

  final ProjectId project;
  final FilesWorktree worktree;
  final String path;
  final NoteOn on;

  /// The box it's written in, its lines' own (A704).
  final KeptBox box;
  final FilesFile? shown;
  final FocusNode focus;
  final VoidCallback onClose;
  final ValueChanged<ChatThread> onSent;
  final bool boxed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // What you write in it stays, with its title and who you picked to
    // answer it (A533).
    final title = useBoxTitle(ref, box);
    final titleFocus = useFocusNode();
    // What its note on its way is known by: its own card's, on its lines,
    // so that one opened since on others draws none of it (A338).
    final going = useMemoized(Object.new, [worktree.path, path, on]);
    final open = useRef(going);
    open.value = going;
    final picked = ref.watch(
      boxBesideProvider.select(
        (all) => switch (all[box]?[_answersBeside]) {
          final int chat => ChatId(chat),
          _ => null,
        },
      ),
    );
    final writer = ref.watch(
      filesWriterProvider((
        project: project,
        worktree: worktree.path,
        path: path,
      )),
    );
    final answers = picked ?? writer.value;
    final known = answers != null || writer.hasValue || !writer.isLoading;
    // What its note went with, its title and who answers it, which its card
    // shows until the server takes it: the box has none of it by then, for
    // the next note.
    final sentTitle = useTextEditingController();
    final sentBy = useState<({Object going, ChatId? answers, bool own})?>(null);
    final sent = identical(sentBy.value?.going, going) ? sentBy.value : null;
    final chats = answeringChats(
      ref.watch(drawnChats).chats,
      project,
      worktree,
    );
    // Its mentions name the chat that answers it, then its team, first,
    // as a page's note does (mentions.md, *A note names the page's own
    // chat too*; L372).
    return MentionsFor(
      chat: answers,
      note: true,
      child: NewNoteCard(
        page: null,
        draft: box,
        elsewhere: (
          notes: NotesOn.file(worktree, path),
          whereOf: (on) => fileBegunWhere(on, path, shown),
        ),
        chat: answers,
        // For the agent of the chat that answers, the worktree's files; `$`
        // waits for that chat (shortcuts.md, *Whose lists*).
        files: (project: project, chat: null, folder: worktree.path),
        going: going,
        agent: answers == null ? null : ref.watch(agentNameProvider(answers)),
        element: switch (on.standsInFile(shown)) {
          (:final lines, outdated: false) => fileLinesLabel(
            path,
            lines.first,
            lines.last,
          ),
          (lines: _, outdated: true) =>
            '${fileLinesLabel(path, on.lines.first, on.lines.last)} '
                '· outdated',
        },
        name: null,
        focus: focus,
        boxed: boxed,
        actions: [
          // The phone's alone, which has no keys to copy with (A657).
          if (!boxed)
            if (on.textIn(shown) case final text?)
              CopyLines(
                text: text,
                holds: () => title.text.trim().isNotEmpty || boxHolds(ref, box),
                onClose: onClose,
              ),
        ],
        title: NewThreadTitle(
          controller: sent == null ? title : sentTitle,
          focus: titleFocus,
          onSubmitted: focus.requestFocus,
        ),
        answers: AnswersLine(
          chat: sent == null ? answers : sent.answers,
          own: sent?.own ?? picked == null,
          known: sent == null ? known : sent.answers != null,
          chats: chats,
          onPick: sent != null
              ? null
              : (chat) => ref
                    .read(boxBesideProvider.notifier)
                    .put(box, _answersBeside, chat.value),
        ),
        ready: () => answers != null || !known,
        onSend: (text, images, chips) async {
          final topic = title.text.trim();
          // Who you picked goes with it, for its box to have again where it
          // comes back (A517).
          final beside = ref.read(boxBesideProvider.notifier).extraOf(box);
          sentTitle.text = title.text;
          sentBy.value = (going: going, answers: answers, own: picked == null);
          final ChatThread thread;
          try {
            thread = await sendsBeside(
              ref,
              box,
              picks: const [_answersBeside],
              () => noteOnFile(
                ref,
                (project: project, worktree: worktree.path),
                going: going,
                box: box,
                beside: beside,
                path: path,
                first: on.lines.first,
                last: on.lines.last,
                noted: on.noted,
                words: text,
                topic: topic.isEmpty ? null : topic,
                // The one its card names by itself is the server's to say:
                // it may have changed since, as by being archived.
                chat: picked,
                named: answers,
                images: images,
                chips: chips,
              ),
            );
          } catch (_) {
            if (context.mounted) sentBy.value = null;
            rethrow;
          }
          // Once its card is gone, as Files is left, or opened on other
          // lines, the note went all the same.
          if (context.mounted && identical(open.value, going)) onSent(thread);
        },
        onClose: onClose,
      ),
    );
  }
}

/// Who answers a note (`.mc .ans`; A118's answers 1 and 2): the chat's
/// face and name, then "answers, as it works here" for the file's own chat
/// ([own]), the one that last wrote it, or "answers" for one you named. With
/// [onPick], before the note is sent, a chevron opens a menu of [chats] to
/// pick another; with no chat, it asks you to pick one. Its place is held,
/// empty, until who answers is [known].
class AnswersLine extends ConsumerWidget {
  const AnswersLine({
    super.key,
    required this.chat,
    required this.own,
    this.known = true,
    this.chats = const [],
    this.onPick,
  });

  final ChatId? chat;
  final bool own;
  final bool known;
  final List<Chat> chats;
  final ValueChanged<ChatId>? onPick;

  static const _face = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final id = chat;
    final name = ref.watch(drawnOf(id, (chat) => chat.name));
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final onPick = this.onPick;
    // As tall as the line that names it.
    if (!known) {
      return Row(
        children: [
          const SizedBox(height: _face),
          Text('', style: small),
        ],
      );
    }
    final words = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (id != null && name != null) ...[
          FaceOf(chat: id, size: _face),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: FontSizes.xs,
                fontWeight: FontWeight.w600,
                color: palette.ink2,
              ),
            ),
          ),
          // Its words give way too where the phone's text is larger.
          Flexible(
            flex: TextSize.larger(context) ? 1 : 0,
            child: Text(
              own ? 'answers: it works in this folder' : 'answers',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ),
        ] else
          Text('Choose which chat answers', style: small),
        if (onPick != null)
          Glyph(Glyphs.chevronDown, size: 12, color: palette.ink3),
      ],
    );
    if (onPick == null) {
      return Semantics(
        label: name == null ? null : '$name answers',
        child: words,
      );
    }
    return Popover(
      anchor: (context, toggle) => Control(
        says: ControlSays.label,
        label: name == null
            ? 'Choose which chat answers'
            : '$name answers: choose another',
        onTap: toggle,
        opaque: true,
        least: 0,
        child: words,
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
