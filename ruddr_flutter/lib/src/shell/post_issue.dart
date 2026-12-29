import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/note_parts.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/labeled_field.dart';
import '../widgets/own_menu.dart';
import '../widgets/sentence_input.dart';
import '../widgets/popover.dart';
import 'github_words.dart' show NamesYourFolder, gitHubReadsOtherwise;
import 'kept_sends.dart' show keptSendsProvider;
import 'notes_state.dart';
import 'send_to.dart' show KeptSend, ToNewIssue;
import 'sends_go_on.dart' show postUnconfirmed;
import 'sent_once.dart' show sendsAgainProvider, serverAsNewProvider;

// Post as an issue (github.md, *A note as an issue*; design page 25's
// post): any note as one new issue in its project's repository on GitHub,
// as you. Post's own sheet, with what waits for GitHub, comes with the GitHub
// round; this one holds the one issue.

/// What Post as an issue's Text starts as for [note]: its words, with nothing
/// where its pictures stood, as GitHub takes none (A618): not the space or
/// the line one had to itself, nor the space before the mark after it.
String issueBodyOf(Note note) {
  final NoteParts(:words, :pictures) = NoteParts.of(note);
  final places = {for (final picture in pictures) picture.at}.toList()..sort();
  var said = words;
  // From the last, so that those before it stay where they are.
  for (final at in places.reversed) {
    final before = at == 0 ? '\n' : said[at - 1];
    final after = at == said.length ? '\n' : said[at];
    if (before == ' ' && _closes.hasMatch(after)) {
      said = said.replaceRange(at - 1, at, '');
    } else if (at < said.length &&
        (before == '\n' && after == '\n' ||
            after == ' ' && (before == ' ' || before == '\n'))) {
      said = said.replaceRange(at, at + 1, '');
    }
  }
  return said.trim();
}

/// What no space stands before: the marks that close words, and a line's end.
final _closes = RegExp(r'[.,;:!?)\]}\n]');

/// What the sheet says of a note's [count] pictures, under its Text (A618).
String picturesStay(int count) => count == 1
    ? 'Its picture stays in the note: GitHub takes none.'
    : 'Its pictures stay in the note: GitHub takes none.';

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
/// ([Backend.gitHubWords]; L645), in each you haven't typed in by the time
/// the server says it (A618), which Post waits for before it sends a Text you
/// haven't touched; under its Text, that its pictures stay in the
/// note, with any ([picturesStay]); then, once either names a folder on your
/// computer, that it does ([NamesYourFolder]); then Cancel and Post. Post
/// sends it
/// ([NotesNotifier.post]), its Title and its Text holding still meanwhile, as
/// nothing keeps what you'd add there (A613), and closes it once GitHub has
/// it, the note gone, but for one with pictures, and its toast naming the
/// issue; one refused stays open,
/// its fields yours again, the line under
/// the Text saying why, until you post again, and so does one whose answer
/// is lost ([noAnswerToPost]): nothing that posts on GitHub goes again by
/// itself (A509). Opened again on a note whose Post nothing answered, over a
/// restart of the app too, it holds what you posted, while the note reads as
/// it did, and says so again ([postUnconfirmed]; A640). An empty title posts
/// nothing. It reads the project and
/// the chat itself.
class PostIssueSheet extends HookConsumerWidget {
  const PostIssueSheet({super.key, required this.note, required this.close});

  final Note note;
  final VoidCallback close;

  /// How wide it is over the window (`.postsh`).
  static const width = 540.0;

  /// Its head, and the tip and the label of what opens it.
  static const title = 'Post as an issue';

  /// What you posted of [note] last with no answer since, which the sheet
  /// holds while the note reads as it did then, and what it says of that: none
  /// while it's on its way still.
  ({({String title, String body})? words, String? says}) _postedOf(
    WidgetRef ref,
  ) {
    final keeps = ref.read(keptSendsProvider);
    if (keeps.issuesOf(note.id).lastOrNull case KeptSend(
      :final sendId,
      :final words,
      :final notSent,
      to: ToNewIssue(:final title, :final noted),
    )) {
      final reads =
          noted == ToNewIssue.notedOf(title: note.title, text: note.text);
      return (
        words: reads ? (title: title, body: words) : null,
        says: notSent
            ? postUnconfirmed
            : keeps.isGoing(sendId) || !reads
            ? null
            : _noAnswer(ref),
      );
    }
    return (words: null, says: null);
  }

  /// What it says of a Post whose answer was lost.
  static String _noAnswer(WidgetRef ref) =>
      ref.read(sendsAgainProvider) ? noAnswerToPost : noAnswerFromServer;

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
    // said what GitHub gets: an empty title posts nothing. What you type
    // meanwhile stays, and Post waits for a Text you haven't.
    final posted = useMemoized(() => _postedOf(ref));
    final (title: noteTitle, body: noteBody) =
        posted.words ?? (title: note.title.trim(), body: issueBodyOf(note));
    final asks =
        posted.words == null &&
        (gitHubReadsOtherwise(noteTitle) || gitHubReadsOtherwise(noteBody));
    final titleField = useTextEditingController(text: asks ? '' : noteTitle);
    final body = useTextEditingController(text: asks ? '' : noteBody);
    final typed = useRef(<TextEditingController>{});
    // Until its fields hold what the server said, or its own words.
    final filling = useRef<Future<void>?>(null);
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
      filling.value = () async {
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
        if (!typed.value.contains(titleField)) titleField.text = named;
        if (!typed.value.contains(body)) body.text = said;
      }();
      return null;
    }, const []);
    final stays = ref.watch(serverAsNewProvider);
    final refusal = useState<String?>(posted.says);
    final posting = useState(false);

    Future<void> post() async {
      final title = titleField.text.trim();
      if (posting.value || title.isEmpty) return;
      posting.value = true;
      refusal.value = null;
      // Its Text would go empty, and the note with it.
      if (filling.value case final filled? when !typed.value.contains(body)) {
        await filled;
        if (!context.mounted) return;
      }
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
        refusal.value = _noAnswer(ref);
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
              // The field says it, for a screen reader.
              ExcludeSemantics(child: Text('Title', style: label)),
              _IssueField(
                controller: titleField,
                focus: titleFocus,
                label: 'Title',
                still: posting.value,
                onTyped: () => typed.value.add(titleField),
                style: TextStyle(fontSize: FontSizes.m, color: palette.ink),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              ExcludeSemantics(child: Text('Text', style: label)),
              _IssueField(
                controller: body,
                label: 'Text',
                still: posting.value,
                onTyped: () => typed.value.add(body),
                lines: phone ? 6 : 10,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.55,
                  color: palette.ink2,
                ),
              ),
              // To a server from before A618 the note goes, its pictures too.
              if (note.images.length case final count when count > 0 && stays)
                Text(picturesStay(count), style: label),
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
    required this.onTyped,
    this.focus,
    this.lines = 1,
  });

  final TextEditingController controller;
  final FocusNode? focus;
  final String label;
  final TextStyle style;

  /// Whether it takes no words, as what it holds is on its way.
  final bool still;

  /// You typed in it.
  final VoidCallback onTyped;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return LabeledField(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: ControlDecoration(color: palette.well),
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            textCapitalization: sentenceCapitalization,
            controller: controller,
            readOnly: still,
            onChanged: (_) => onTyped(),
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
