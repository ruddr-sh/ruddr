import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/own_menu.dart';
import '../widgets/sentence_input.dart';
import '../widgets/popover.dart';
import 'github_words.dart' show NamesYourFolder, gitHubReadsOtherwise;
import 'notes_state.dart';
import 'sent_once.dart' show sendsAgainProvider;

// Post as an issue (github.md, *A note as an issue*; design page 25's
// post): any note as one new issue in its project's repository on GitHub,
// as you. Post's own sheet, with what waits for GitHub, comes with the GitHub
// round; this one holds the one issue.

/// What Post as an issue's Text starts as for [note]: its text.
String issueBodyOf(Note note) => note.text.trim();

/// What the sheet says once a Post's answer was lost on the way: GitHub may
/// have the issue, and Post again goes under the same id, which the server
/// takes once ([NotesNotifier.post]). An older server takes none, so there
/// it says no more than the first.
const noAnswerFromServer = 'No answer from the server.';
const noAnswerToPost =
    '$noAnswerFromServer Posting again never makes a second issue.';

/// Post as an issue's sheet over the window, the phone's sheet on the
/// phone (design page 25's `.postsh`): Post, then where it goes, "One new
/// issue, to ruddr, as you. GitHub tells the repository's watchers.", then
/// its Title and its Text, yours to change, starting as [note]'s
/// ([issueBodyOf]), a file or a chat picked in it as GitHub gets it
/// ([Backend.gitHubWords]; L645); then, once either names a folder on your
/// computer, that it does ([NamesYourFolder]); then Cancel and Post. Post
/// sends it
/// ([NotesNotifier.post]), its Title and its Text holding still meanwhile, as
/// nothing keeps what you'd add there (A613), and closes it once GitHub has
/// it, the note gone and its toast naming the issue; one refused stays open,
/// its fields yours again, the line under
/// the Text saying why, until you post again, and so does one whose answer
/// is lost ([noAnswerToPost]): nothing that posts on GitHub goes again by
/// itself (A509). An empty title posts nothing. It reads the project and
/// the chat itself.
class PostIssueSheet extends HookConsumerWidget {
  const PostIssueSheet({super.key, required this.note, required this.close});

  final Note note;
  final VoidCallback close;

  /// How wide it is over the window (`.postsh`).
  static const width = 540.0;

  /// Its head, and the tip and the label of what opens it.
  static const title = 'Post as an issue';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final repository = ref.watch(
      projectsProvider.select(
        (all) => all.value
            ?.where((project) => project.id == note.project)
            .firstOrNull
            ?.gitHubName,
      ),
    );
    // A note that names a file or a chat starts empty, until the server
    // said what GitHub gets: an empty title posts nothing.
    final (title: noteTitle, body: noteBody) = (
      title: note.title.trim(),
      body: issueBodyOf(note),
    );
    final asks =
        gitHubReadsOtherwise(noteTitle) || gitHubReadsOtherwise(noteBody);
    final titleField = useTextEditingController(text: asks ? '' : noteTitle);
    final body = useTextEditingController(text: asks ? '' : noteBody);
    final titleFocus = useFocusNode(debugLabel: 'Issue title');
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) titleFocus.requestFocus();
      });
      return null;
    }, const []);
    useEffect(() {
      if (!asks) return null;
      final backend = ref.read(backendProvider);
      unawaited(() async {
        var (named, said) = (noteTitle, noteBody);
        try {
          [named, said] = await Future.wait([
            backend.gitHubWords(note.project, noteTitle),
            backend.gitHubWords(note.project, noteBody),
          ]);
        } on Object catch (error, stack) {
          // Its own words then: Post sends what GitHub gets all the same.
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'ruddr',
              context: ErrorDescription('while reading what an issue says'),
            ),
          );
        }
        if (!context.mounted) return;
        titleField.text = named;
        body.text = said;
      }());
      return null;
    }, const []);
    final refusal = useState<String?>(null);
    final posting = useState(false);

    Future<void> post() async {
      final title = titleField.text.trim();
      if (posting.value || title.isEmpty) return;
      posting.value = true;
      refusal.value = null;
      try {
        await ref
            .read(notesProvider(note.project).notifier)
            .post(note.id, title: title, body: body.text.trim());
      } on Refused catch (refused) {
        if (!context.mounted) return;
        posting.value = false;
        refusal.value = refused.reason;
        return;
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription('while posting an issue'),
          ),
        );
        if (!context.mounted) return;
        posting.value = false;
        refusal.value = ref.read(sendsAgainProvider)
            ? noAnswerToPost
            : noAnswerFromServer;
        return;
      }
      if (!context.mounted) return;
      close();
    }

    final label = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const SheetHead(glyph: Glyphs.issue, title: 'Post'),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'One new issue, to '),
                TextSpan(
                  text: repository ?? '',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: palette.ink2,
                  ),
                ),
                const TextSpan(
                  text: ', as you. GitHub tells the repository\'s watchers.',
                ),
              ],
            ),
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text('Title', style: label),
              _IssueField(
                controller: titleField,
                focus: titleFocus,
                label: 'Title',
                still: posting.value,
                style: TextStyle(fontSize: FontSizes.m, color: palette.ink),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text('Text', style: label),
              _IssueField(
                controller: body,
                label: 'Text',
                still: posting.value,
                lines: phone ? 6 : 10,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.55,
                  color: palette.ink2,
                ),
              ),
              // Why it stays, under it, opening in and folding away.
              Fold(
                fades: true,
                child: switch (refusal.value) {
                  final refused? => Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      refused,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.negative,
                      ),
                    ),
                  ),
                  null => null,
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListenableBuilder(
                  listenable: Listenable.merge([titleField, body]),
                  builder: (context, _) => NamesYourFolder(
                    words: '${titleField.text}\n${body.text}',
                    gap: 12,
                  ),
                ),
                FootButtons(
                  children: [
                    Button(
                      label: 'Cancel',
                      look: ButtonLook.ghost,
                      tall: phone,
                      onPressed: close,
                    ),
                    Button(
                      label: 'Post',
                      firstClickOnly: true,
                      glyph: Glyphs.issue,
                      look: ButtonLook.ink,
                      tall: phone,
                      onPressed: () => unawaited(post()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One of Post's fields (`.postsh .in`), on the well: its words yours to
/// change, [lines] at the most before it scrolls, at least four for more
/// than one.
class _IssueField extends StatelessWidget {
  const _IssueField({
    required this.controller,
    required this.label,
    required this.style,
    required this.still,
    this.focus,
    this.lines = 1,
  });

  final TextEditingController controller;
  final FocusNode? focus;
  final String label;
  final TextStyle style;

  /// Whether it takes no words, as what it holds is on its way.
  final bool still;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      label: label,
      textField: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: ControlDecoration(color: palette.well),
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            textCapitalization: sentenceCapitalization,
            controller: controller,
            readOnly: still,
            focusNode: focus,
            selectionWidthStyle: BoxWidthStyle.tight,
            contextMenuBuilder: fieldMenu,
            minLines: lines > 1 ? 4 : 1,
            maxLines: lines,
            keyboardType: lines > 1
                ? TextInputType.multiline
                : TextInputType.text,
            cursorColor: palette.ink,
            style: style,
            decoration: const InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
            ),
          ),
        ),
      ),
    );
  }
}
