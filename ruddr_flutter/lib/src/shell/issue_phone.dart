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
import '../widgets/keys_ask.dart';
import '../widgets/popover.dart';
import 'ask_agent.dart' show FirstNoteOn, StartIssueButton, StartIssueSheet;
import 'box_first.dart' show BoxSheet;
import 'chat_avatar.dart' show FaceOf;
import 'chat_draws.dart' show drawnOf, useDrawn;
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
/// line at rest ([BoxAtRest]). Your first note asks who answers in Start's
/// sheet, [asksWho].
class IssueFoot extends ConsumerWidget {
  const IssueFoot({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    required this.page,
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
  final ValueChanged<ChatId> onChat;

  /// How tall its two stand (page 120's `.isf`), and the room between and
  /// around them.
  static const _height = 42.0;
  static const _gap = 8.0;
  static const side = 12.0;
  static const _room = EdgeInsets.fromLTRB(side, 8, side, 12);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issue = this.issue;
    final works = issue?.chat;
    final listed = ref.watch(drawnOf(works, (_) => true)) ?? false;
    // Its room alone until the issue is read, so that what stands there
    // comes whole with it, nothing folding in.
    if (issue == null) return SizedBox(height: _height + _room.vertical);
    return Padding(
      padding: _room,
      child: Row(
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
            child: works == null || !listed
                ? null
                : Padding(
                    padding: const EdgeInsetsDirectional.only(end: _gap),
                    child: _Face(chat: works, onTap: () => onChat(works)),
                  ),
          ),
          Expanded(
            child: BoxAtRest(
              project: project,
              number: number,
              issue: issue,
              page: page,
              onFirstNote: onFirstNote,
              onNoted: onNoted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The foot of a pull request's Conversation on the phone (A784; design page
/// 153's `.phf`): an issue's box at rest, across it ([BoxAtRest]).
class PullFoot extends StatelessWidget {
  const PullFoot({
    super.key,
    required this.pull,
    required this.answers,
    required this.onNoted,
  });

  final PullTalk pull;
  final IssueGlance? answers;
  final ValueChanged<String> onNoted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: IssueFoot._room,
    child: BoxAtRest(
      project: pull.project,
      number: pull.number,
      issue: answers,
      pull: pull,
      onNoted: onNoted,
    ),
  );
}

/// An issue's box at rest on the phone, or a pull request's, [pull] (A784): one
/// line, in the side's words it writes, or yours kept there. A tap opens the
/// box in a sheet, the same box ([IssueBox]), which goes once its words go or
/// Cancel empties it, and stays kept as you put it away. Post reply opens
/// Post's sheet as the box's goes.
class BoxAtRest extends HookConsumerWidget {
  const BoxAtRest({
    super.key,
    required this.project,
    required this.number,
    required this.issue,
    this.page,
    this.pull,
    this.onFirstNote,
    required this.onNoted,
  });

  final ProjectId project;
  final int number;
  final IssueGlance? issue;
  final AgentPage? page;
  final PullTalk? pull;

  /// As its box asks ([IssueBox.onFirstNote], [IssueBox.onNoted]).
  final ValueChanged<FirstNoteOn>? onFirstNote;
  final ValueChanged<String> onNoted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final pull = this.pull;
    final reads = ref.watch(projectGitHubProvider(project));
    final box = pull?.box ?? issueReplyBoxOf(project, reads, number);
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
    final works = pull == null ? issue?.chat : pull.chat;
    // The box's sheet, asked for by a tap.
    final typeIn = useState(KeysAsk());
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
      typeIn.value = KeysAsk();
      boxAsks.ask();
    }

    final hint = switch (side) {
      ReviewBox.comment => IssueBox.hint,
      ReviewBox.note => switch (works) {
        final works? =>
          'Write a note for ${ref.watch(agentNameProvider(works))}',
        null => 'Write a note',
      },
    };
    final written = words.trim();
    return Stack(
      children: [
        Control(
          onTap: openBox,
          opaque: true,
          says: ControlSays.label,
          label: hint,
          value: written.isEmpty ? null : written,
          child: Container(
            height: IssueFoot._height,
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: ControlDecoration(color: palette.well),
            child: Text(
              written.isEmpty ? hint : written.replaceAll(RegExp(r'\s+'), ' '),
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
            pull: pull,
            typeIn: typeIn.value,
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
          panel: (context, close) => PostReplySheet(
            project: project,
            number: number,
            repository: pull?.repository,
            onPull: pull != null,
            close: close,
          ),
        ),
      ],
    );
  }
}

/// The face of the [chat] that works on an issue, in Start's place at its
/// foot (page 120's `.st1.fc`), which opens it.
class _Face extends HookConsumerWidget {
  const _Face({required this.chat, required this.onTap});

  final ChatId chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final name = useDrawn(ref, drawnOf(chat, (chat) => chat.name)) ?? '';
    return Control(
      onTap: onTap,
      says: ControlSays.label,
      label: 'Open $name',
      child: Container(
        width: IssueFoot._height,
        height: IssueFoot._height,
        alignment: Alignment.center,
        decoration: ControlDecoration(
          color: palette.page,
          border: Border.all(color: palette.line2),
        ),
        child: FaceOf(chat: chat, size: 24, ring: palette.page),
      ),
    );
  }
}

/// An issue's box in the phone's sheet (page 120's `reply`), or a pull
/// request's, [pull]: the same box, as its read stands ([IssueBox]).
class _BoxSheet extends ConsumerWidget {
  const _BoxSheet({
    required this.project,
    required this.number,
    required this.page,
    required this.pull,
    required this.typeIn,
    required this.onFirstNote,
    required this.onNoted,
    required this.onDone,
    required this.onPost,
  });

  final ProjectId project;
  final int number;
  final AgentPage? page;
  final PullTalk? pull;
  final KeysAsk typeIn;
  final ValueChanged<FirstNoteOn>? onFirstNote;
  final ValueChanged<String> onNoted;
  final VoidCallback onDone;
  final VoidCallback onPost;

  /// The room at its sides (page 120's `.sh.bx`).
  static const _side = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => BoxSheet(
    width: PostReplySheet.width,
    padding: const EdgeInsets.all(_side),
    phoneSides: _side,
    child: IssueBox(
      project: project,
      number: number,
      issue: switch (pull) {
        final pull? => ref.watch(pullAnswersProvider(pull.box)).value,
        null => ref.watch(issueReadProvider((project, number))).value,
      },
      typeIn: typeIn,
      page: page,
      pull: pull,
      onFirstNote: onFirstNote,
      onNoted: onNoted,
      onDone: onDone,
      onPost: onPost,
    ),
  );
}
