import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/files.dart';
import '../model/project.dart';
import '../model/review.dart' show CodeSide;
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/primary_key.dart';
import 'chat_avatar.dart';
import 'chat_draws.dart' show drawnOf;
import 'chat_threads.dart';
import 'decision_thread.dart' show CardOn;
import 'decisions_state.dart' show agentNameProvider;
import 'files_state.dart';
import 'kept_boxes.dart';
import 'mentions.dart';
import 'on_its_way.dart' show ViewWait, readingOf, waitOf;
import 'page_pane.dart'
    show
        NewNoteCard,
        noPageThreadsOnPhone,
        onLineOf,
        SheetThreadList,
        ThreadEnd,
        ThreadOnSheet;
import 'review_code.dart' show CodeLines;
import 'thread_row.dart';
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

/// What [thread] is on, on the file at [path], as its card says it:
/// `socket_path.dart 7–13`; none for one on no lines.
String? fileElementOf(String path, ChatThread thread) => switch (thread.lines) {
  final lines? => filesLinesLabel(path, lines.first, lines.last),
  null => null,
};

/// Where [thread] stands, as its row in a list says it after its title, by
/// its last word among [items], as a page's note's does ([standsOf]):
/// `Not sent` while it's words of yours that didn't go, `Queued` until its
/// agent takes them, else its replies, none for none.
String threadStandsOf(ChatThread thread, Thread items) =>
    switch (items.items.lastOrNull) {
      YourMessage(sending: Sending(notSent: true)) ||
      YourMessage(notSent: _?) => 'Not sent',
      YourMessage(queued: true) => 'Queued',
      _ when thread.replies == 0 => '',
      _ => repliesLabel(thread),
    };

/// [thread]'s card on the file at [path] of [worktree], in Files' margin,
/// or, not [boxed], whole on the phone's sheet: a chat's thread's
/// ([ThreadCard]), what it's on under its head and who answers it at its
/// foot.
class FileThreadCard extends ConsumerWidget {
  const FileThreadCard({
    super.key,
    required this.project,
    required this.worktree,
    required this.path,
    required this.thread,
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
  final ChatThread thread;
  final ThreadCardLook look;
  final bool focused;
  final bool raised;
  final bool boxed;
  final VoidCallback onFocus;
  final VoidCallback onUnfocus;
  final VoidCallback? onResolve;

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
      under: switch (fileElementOf(path, thread)) {
        final element? => CardOn(element: element),
        null => null,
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

/// The [threads] on the file at [path], in its lines' order, as the phone's
/// sheet lists them, a page's list ([SheetThreadList]; A498): each its
/// title, where it stands and what it's on, a pick showing it whole, or
/// with none open, how to start one, [none]; until they're read, [wait].
class FileThreadList extends StatelessWidget {
  const FileThreadList({
    super.key,
    required this.path,
    required this.threads,
    this.wait,
    required this.none,
    required this.onPick,
  });

  final String path;
  final List<ChatThread> threads;
  final ViewWait? wait;
  final String none;
  final ValueChanged<ChatThread> onPick;

  @override
  Widget build(BuildContext context) {
    return SheetThreadList(
      wait: wait,
      order: 'in line order',
      none: none,
      threads: [
        for (final thread in threads)
          (
            key: '${thread.id.value}',
            open: thread.open,
            row: _FileThreadRow(
              path: path,
              thread: thread,
              onTap: () => onPick(thread),
            ),
          ),
      ],
    );
  }
}

/// A row of [FileThreadList]. It reads its thread's messages, for where its
/// last word stands, once the list builds it.
class _FileThreadRow extends ConsumerWidget {
  const _FileThreadRow({
    required this.path,
    required this.thread,
    required this.onTap,
  });

  final String path;
  final ChatThread thread;
  final VoidCallback onTap;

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
    on: onLineOf(fileElementOf(path, thread), ''),
    faded: !thread.open,
    onTap: onTap,
  );
}

/// [thread] whole on the phone's sheet ([ThreadOnSheet]), one of the file's
/// [threads], in its lines' order. [onShow] shows another, or the list for
/// none.
class FileThreadInSheet extends StatelessWidget {
  const FileThreadInSheet({
    super.key,
    required this.project,
    required this.worktree,
    required this.path,
    required this.threads,
    required this.thread,
    required this.onShow,
  });

  final ProjectId project;
  final FilesWorktree worktree;
  final String path;
  final List<ChatThread> threads;
  final ChatThread thread;
  final ValueChanged<ChatThread?> onShow;

  @override
  Widget build(BuildContext context) {
    return ThreadOnSheet<ChatThreadId>(
      open: [
        for (final each in threads)
          if (each.open) each.id,
      ],
      thread: thread.id,
      resolved: thread.open ? null : 'Resolved',
      onThread: (id) => onShow(threads.firstWhere((each) => each.id == id)),
      onBack: () => onShow(null),
      card: FileThreadCard(
        project: project,
        worktree: worktree,
        path: path,
        thread: thread,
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

/// What the box of a new note on [path], a file in [worktree], is known by.
/// It has no id of the server's: its path names it, shortened where it's
/// longer than a place's key.
KeptBox fileNoteDraft(FilesWorktree worktree, String path) {
  final key = 'file:${worktree.path}:$path';
  return PlaceBox(
    DraftPlace.app(
      key.length <= DraftPlace.longestKey
          ? key
          : 'file:${sha256.convert(utf8.encode(key))}',
    ),
  );
}

/// A new note on [path], a file in [worktree], is on [lines] while its card
/// is open, for its box to keep beside its words; on none once it closed.
void keepFileNoteOn(
  WidgetRef ref,
  FilesWorktree worktree,
  String path,
  CodeLines? lines,
) => ref.read(boxBesideProvider.notifier).put(
  fileNoteDraft(worktree, path),
  noteOn,
  switch (lines) {
    final lines? => {'first': lines.first, 'last': lines.last},
    null => null,
  },
);

/// The lines of the note you'd begun on [path], a file in [worktree], whose
/// card stood open; null for none.
CodeLines? fileNoteBegun(WidgetRef ref, FilesWorktree worktree, String path) {
  final begun = begunOn(ref.read, fileNoteDraft(worktree, path), taken: false);
  return switch (begun) {
    {'first': final int first, 'last': final int last} => (
      file: path,
      first: first,
      last: last,
      side: CodeSide.head,
    ),
    _ => null,
  };
}

/// Who answers a file's new note, as you picked, by its box's name for it
/// ([BoxBeside]).
const _answersBeside = 'answers';

/// A new note on [lines] of the file at [path], a page's new note
/// ([NewNoteCard]; A498), in Files' margin or, not [boxed], on the phone's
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
    required this.lines,
    required this.focus,
    required this.onClose,
    required this.onSent,
    this.boxed = true,
  });

  final ProjectId project;
  final FilesWorktree worktree;
  final String path;
  final CodeLines lines;
  final FocusNode focus;
  final VoidCallback onClose;
  final ValueChanged<ChatThread> onSent;
  final bool boxed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // What you write in it stays, with its title and who you picked to
    // answer it (A533).
    final box = fileNoteDraft(worktree, path);
    final title = useBoxTitle(ref, box);
    final titleFocus = useFocusNode();
    // What its note on its way is known by: its own card's, on its lines,
    // so that one opened since on others draws none of it (A338).
    final going = useMemoized(Object.new, [worktree.path, path, lines]);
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
        chat: answers,
        // For the agent of the chat that answers, the worktree's files; `$`
        // waits for that chat (shortcuts.md, *Whose lists*).
        files: (project: project, chat: null, folder: worktree.path),
        going: going,
        agent: answers == null ? null : ref.watch(agentNameProvider(answers)),
        element: filesLinesLabel(path, lines.first, lines.last),
        name: null,
        focus: focus,
        boxed: boxed,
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
                first: lines.first,
                last: lines.last,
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
              own ? 'answers, as it works here' : 'answers',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ),
        ] else
          Text('Pick the chat that answers', style: small),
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
    return Semantics(
      button: true,
      label: name == null
          ? 'Pick the chat that answers'
          : '$name answers: pick another',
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
