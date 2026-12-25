import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show LineRun, titleRunsOf;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart' show AgentPage;
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/review.dart' show ReviewBox;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart' show Control, ControlSays;
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import 'ask_agent.dart' show FirstNoteOn, StartIssueButton, StartIssueSheet;
import 'chat_avatar.dart' show ChatAvatar;
import 'composer.dart' show composerDraftsProvider;
import 'decisions_state.dart' show agentNameProvider;
import 'issue_glance.dart';
import 'page_pane.dart' show PagePhoneBar;
import 'pages_state.dart' show pageStandingProvider;

// An issue opened on the phone (A473; github.md, *Issues on the phone*;
// design page 120, An issue, opened): what of it the phone lays out its own
// way, its app bar and its foot, round the pieces the desktop's is made of
// (`issue_view.dart`).

/// An issue's app bar on the phone: ←, Issues over its project and its
/// repository, or, once its head scrolled past, [titled], its title over its
/// project and its number; then +, which, [noting], notes the next paragraph
/// you tap, and Threads, which counts what waits on you and brings its
/// threads up in the pages' sheet ([PagePhoneBar]).
class IssuePhoneBar extends ConsumerWidget {
  const IssuePhoneBar({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    required this.titled,
    required this.page,
    required this.open,
    required this.onList,
    required this.noting,
    required this.onNoting,
  });

  final Project project;
  final int number;
  final IssueGlance? issue;
  final bool titled;

  /// The issue's page; null until it opens.
  final AgentPage? page;
  final bool open;
  final VoidCallback onList;
  final bool noting;
  final VoidCallback onNoting;

  /// What it names while its title shows in its head.
  static const issuesLabel = 'Issues';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = this.page;
    final standing = page == null
        ? null
        : ref.watch(pageStandingProvider(page.id));
    final (title, detail) = switch ((titled, issue)) {
      (true, final issue?) => (
        titleRunsOf(issue.title),
        '${project.name} · #$number',
      ),
      _ => (
        const [LineRun(issuesLabel)],
        [project.name, ?project.gitHub].join(' · '),
      ),
    };
    return PagePhoneBar(
      page: page,
      shown: null,
      title: title,
      detail: detail,
      onTitle: null,
      threads: (standing?.questions ?? 0) + (standing?.threads ?? 0),
      listOpen: open,
      onList: onList,
      noting: noting,
      onNoting: onNoting,
    );
  }
}

/// An issue's foot on the phone: Start, or, once a chat works on the issue,
/// its face in Start's place, which opens it; beside the issue's box, one
/// line at rest, in the side's words it writes, or yours kept there. A tap
/// opens the box in a sheet, the same box ([IssueBox]), which goes once its
/// words go or Cancel empties it, and stays kept as you put it away. Post
/// reply opens Post's sheet as the box's goes. Your first note asks who
/// answers in Start's sheet, [asksWho].
class IssueFoot extends HookConsumerWidget {
  const IssueFoot({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    required this.page,
    required this.edits,
    required this.asksWho,
    required this.first,
    required this.onAsked,
    required this.onFirstNote,
    required this.onNoted,
    required this.onChat,
  });

  final ProjectId project;
  final int number;
  final IssueGlance? issue;
  final AgentPage? page;

  /// The edits of your reply, whose pencil opens the box on its words.
  final IssueReplyEdits edits;

  /// The ask that opens Start's sheet for your [first] note, and what's
  /// told once that sheet has closed whole.
  final Object? asksWho;
  final FirstNoteOn? first;
  final VoidCallback onAsked;
  final ValueChanged<FirstNoteOn> onFirstNote;

  /// Its box's words went as a note, whose thread the sheet shows
  /// ([IssueBox.onNoted]).
  final ValueChanged<String> onNoted;

  /// Opens the chat that works on the issue.
  final ValueChanged<Chat> onChat;

  /// How tall its two stand (page 120's `.isf`), and the room between and
  /// around them.
  static const _height = 42.0;
  static const _gap = 8.0;
  static const _room = EdgeInsets.fromLTRB(12, 8, 12, 12);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final issue = this.issue;
    final box = issueReplyBoxOf(
      project,
      ref.watch(projectGitHubProvider(project)),
      number,
    );
    final words = ref.watch(
      composerDraftsProvider.select((all) => all[box] ?? ''),
    );
    final side = issueBoxSideOf(
      ref.watch(issueBoxSideProvider(box)),
      issue,
      written: words.trim().isNotEmpty,
    );
    // Another device's words show here, its box not open.
    useIssueDraft(ref, box, issue?.draft);
    final works = issue?.chat;
    final chat = works == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) =>
                  chats.value?.where((each) => each.id == works).firstOrNull,
            ),
          );
    // The box's sheet, asked for by a tap, or by the pencil of your reply.
    final typeIn = useState<Object>(0);
    final boxAsks = useMemoized(PopoverAsks.new);
    final postAsks = useMemoized(PopoverAsks.new);
    final gone = useRef(false);
    useEffect(
      () => () {
        gone.value = true;
        boxAsks.dispose();
        postAsks.dispose();
      },
      const [],
    );
    void openBox() {
      typeIn.value = Object();
      boxAsks.ask();
    }

    final pencil = useRef(edits.typeIn);
    useEffect(() {
      if (edits.typeIn != pencil.value) {
        pencil.value = edits.typeIn;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) openBox();
        });
      }
      return null;
    }, [edits.typeIn]);
    final hint = switch (side) {
      ReviewBox.comment => IssueBox.hint,
      ReviewBox.note => switch (works) {
        final works? =>
          'Write a note for ${ref.watch(agentNameProvider(works))}',
        null => 'Write a note',
      },
    };
    // Its room alone until the issue is read, so that what stands there
    // comes whole with it, nothing folding in.
    if (issue == null) return SizedBox(height: _height + _room.vertical);
    final written = words.trim();
    return Padding(
      padding: _room,
      child: Stack(
        children: [
          Row(
            children: [
              // As a chat takes the issue, Start folds away and its face opens
              // in its place, the box growing as they go. A chat not listed
              // here has neither, as nothing it could open.
              Fold(
                axis: Axis.horizontal,
                fades: true,
                child: works != null
                    ? null
                    : Padding(
                        padding: const EdgeInsetsDirectional.only(end: _gap),
                        child: IntrinsicWidth(
                          child: StartIssueButton(
                            project: project,
                            number: number,
                            title: issue.title,
                            openOn: asksWho,
                            first: first,
                            onGone: onAsked,
                            button: (toggle) => Button(
                              label: StartIssueSheet.head,
                              glyph: Glyphs.start,
                              wide: true,
                              onPressed: toggle,
                            ),
                          ),
                        ),
                      ),
              ),
              Fold(
                axis: Axis.horizontal,
                fades: true,
                child: chat == null
                    ? null
                    : Padding(
                        padding: const EdgeInsetsDirectional.only(end: _gap),
                        child: _Face(chat: chat, onTap: () => onChat(chat)),
                      ),
              ),
              Expanded(
                child: Control(
                  onTap: openBox,
                  opaque: true,
                  says: ControlSays.label,
                  label: hint,
                  value: written.isEmpty ? null : written,
                  child: Container(
                    height: _height,
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: ControlDecoration(color: palette.well),
                    child: Text(
                      written.isEmpty
                          ? hint
                          : written.replaceAll(RegExp(r'\s+'), ' '),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.m,
                        color: written.isEmpty ? palette.ink3 : palette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Popover(
            asks: boxAsks,
            // Your words and their button come first: over a keyboard that
            // leaves it little room, as on a phone on its side, it takes the
            // gap above it too (phone.md; A418).
            toTop: true,
            anchor: (context, toggle) => const SizedBox.shrink(),
            panel: (context, close) => _BoxSheet(
              project: project,
              number: number,
              page: page,
              edits: (edit: edits.edit, typeIn: typeIn.value),
              onFirstNote: onFirstNote,
              onNoted: onNoted,
              onDone: close,
              // Kept once you left the issue, your words open no Post.
              onPost: () {
                if (gone.value) return;
                postAsks.ask();
              },
            ),
          ),
          Popover(
            asks: postAsks,
            sheetWidth: PostReplySheet.width,
            anchor: (context, toggle) => const SizedBox.shrink(),
            panel: (context, close) =>
                PostReplySheet(project: project, number: number, close: close),
          ),
        ],
      ),
    );
  }
}

/// The face of the [chat] that works on an issue, in Start's place at its
/// foot (page 120's `.st1.fc`), which opens it.
class _Face extends StatelessWidget {
  const _Face({required this.chat, required this.onTap});

  final Chat chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Control(
      onTap: onTap,
      says: ControlSays.label,
      label: 'Open ${chat.name}',
      child: Container(
        width: IssueFoot._height,
        height: IssueFoot._height,
        alignment: Alignment.center,
        decoration: ControlDecoration(
          color: palette.page,
          border: Border.all(color: palette.line2),
        ),
        child: ChatAvatar(chat: chat, size: 24, dot: false, ring: palette.page),
      ),
    );
  }
}

/// An issue's box in the phone's sheet (page 120's `reply`): the same box,
/// as its read stands ([IssueBox]).
class _BoxSheet extends ConsumerWidget {
  const _BoxSheet({
    required this.project,
    required this.number,
    required this.page,
    required this.edits,
    required this.onFirstNote,
    required this.onNoted,
    required this.onDone,
    required this.onPost,
  });

  final ProjectId project;
  final int number;
  final AgentPage? page;
  final IssueReplyEdits edits;
  final ValueChanged<FirstNoteOn> onFirstNote;
  final ValueChanged<String> onNoted;
  final VoidCallback onDone;
  final VoidCallback onPost;

  /// The room at its sides (page 120's `.sh.bx`).
  static const _side = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SheetPanel(
    width: PostReplySheet.width,
    padding: const EdgeInsets.all(_side),
    phoneSides: _side,
    child: IssueBox(
      project: project,
      number: number,
      issue: ref.watch(issueReadProvider((project, number))).value,
      edits: edits,
      page: page,
      onFirstNote: onFirstNote,
      onNoted: onNoted,
      onDone: onDone,
      onPost: onPost,
    ),
  );
}
