import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;

import '../backend/backend.dart';
import '../model/note_parts.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/field_drag.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/labeled_field.dart';
import '../widgets/own_menu.dart';
import '../widgets/primary_enter.dart';
import '../widgets/reported.dart';
import '../widgets/sentence_input.dart';
import '../widgets/popover.dart';
import 'box_lists.dart' show BoxLists;
import 'composer.dart';
import 'github_words.dart'
    show WordsForGitHub, gitHubReadsOtherwise, gitHubWordsProvider;
import 'kept_sends.dart' show keptSendsProvider;
import 'note_boxes.dart'
    show IssueEdit, issueBoxOf, issueEditProvider, issueEditsProvider;
import 'notes_state.dart';
import 'review_post.dart' show PostFrame;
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
    ? 'Its image stays in the note: GitHub takes none.'
    : 'Its images stay in the note: GitHub takes none.';

/// What the sheet says once a Post's answer was lost on the way: GitHub may
/// have the issue, and Post again goes under the same id, which the server
/// takes once ([NotesNotifier.post]). An older server takes none, so there
/// it says no more than the first.
const noAnswerFromServer = 'No answer from the server.';
const noAnswerToPost =
    '$noAnswerFromServer Posting again never makes a second issue.';

/// What a field of the sheet starts as: [words], a note's or what you posted,
/// or, where it [asks], what GitHub gets for them in [project].
typedef _Start = ({ProjectId project, String words, bool asks});

/// [_Start] as it reads: null until the server said what GitHub gets, and its
/// own words where the server can't, as Post sends what GitHub gets all the
/// same.
final _startsAs = Provider.autoDispose.family<String?, _Start>((ref, of) {
  if (!of.asks) return of.words;
  final said = ref.watch(gitHubWordsProvider((of.project, of.words)));
  if (said case AsyncError(:final error, :final stackTrace)) {
    reportError(error, stackTrace, 'while reading what an issue says');
    return of.words;
  }
  return said.value;
});

/// The sheet's two fields.
enum _Field {
  title,
  text;

  /// It in [edit]; null while you changed nothing of it.
  String? of(IssueEdit edit) => switch (this) {
    title => edit.title,
    text => edit.text,
  };
}

/// A field of the sheet on a note, by its id, and what it starts as.
typedef _FieldOf = ({String note, _Field field, _Start starts});

/// What a field of the sheet holds: what you wrote in it, emptied too, or,
/// until you do, what it starts as.
final _fieldOf = Provider.autoDispose.family<String, _FieldOf>((ref, at) {
  final starts = ref.watch(_startsAs(at.starts));
  return at.field.of(ref.watch(issueEditProvider(at.note))) ?? starts ?? '';
});

/// Where a field of the sheet keeps what you write ([_fieldOf]). Posted, it
/// reads as it [went], whatever its note keeps by then, and keeps nothing more.
@immutable
class _FieldWords implements BoxWords {
  const _FieldWords(this.at, {this.went});

  final _FieldOf at;
  final String? went;

  @override
  String read(WidgetRef ref) => went ?? ref.read(_fieldOf(at));

  @override
  void write(WidgetRef ref, String text) {
    if (went != null || text == read(ref)) return;
    // As it starts, it's the note's again; until that's known, it's yours.
    final yours = text == ref.read(_startsAs(at.starts)) ? null : text;
    final had = ref.read(issueEditProvider(at.note));
    ref.read(issueEditsProvider).write(at.note, switch (at.field) {
      _Field.title => (title: yours, text: had.text),
      _Field.text => (title: had.title, text: yours),
    });
  }

  @override
  ProviderListenable<String> get kept => switch (went) {
    final went? => composerDraftsProvider.select((_) => went),
    null => _fieldOf(at),
  };
}

/// The field of the Title, which [words] keeps: what it starts as comes into it
/// once the server said it, and what another device made of it. What you type in
/// it is kept as you type ([_TitleField.onTyped]), never as its caret moves, as
/// the sheet's opening moves it, maybe as its words come.
TextEditingController _useField(WidgetRef ref, _FieldWords words) {
  final field = useTextEditingController(text: words.read(ref));
  ref.listen(words.kept, (_, text) {
    if (text != field.text) field.text = text;
  });
  return field;
}

/// Post as an issue's sheet over the window, the phone's sheet on the
/// phone (design page 25's `.postsh`): Post, then where it goes, "One new
/// issue, to ruddr, as you. GitHub tells the repository's watchers.", then
/// its Title and its Text, yours to change, starting as [note]'s
/// ([issueBodyOf]), a file or a chat picked in it as GitHub gets it
/// ([Backend.gitHubWords]; L645), in each you haven't typed in by the time
/// the server says it (A618), which Post waits for before it sends a Text you
/// haven't touched; under its Text, that its pictures stay in the
/// note, with any ([picturesStay]); then, once either names a folder on your
/// computer, that it does ([PostFrame]); then Cancel and Post.
///
/// Its Text is the one message box, but for the lists its keys open and
/// pictures, as GitHub takes none of them from here (A702). What you change of
/// either, emptied too, is kept by the note ([IssueEdits]), on the server as
/// every box's draft: closed any way, over a restart or on another device, the
/// sheet opens on it again, until the issue is posted.
///
/// Post, which Ctrl+Enter presses in either, sends it
/// ([NotesNotifier.post]), its Title and its Text holding still meanwhile, as
/// they go with it (A613), and closes it once GitHub has
/// it, the note gone, but for one with pictures, and its toast naming the
/// issue; one refused stays open,
/// its fields yours again, the line under
/// the Text saying why, until you post again, and so does one whose answer
/// is lost ([noAnswerToPost]): nothing that posts on GitHub goes again by
/// itself (A509). Opened again on a note whose Post nothing answered, over a
/// restart of the app too, it holds what you posted, while the note reads as
/// it did, and says so again ([postUnconfirmed]; A640). Opened again while its
/// Post is on its way, it's as if you'd never closed it: it shows what went,
/// holding still, until the answer closes it or gives its fields back (A702).
/// An empty title posts nothing. It reads the project and the chat itself.
class PostIssueSheet extends HookConsumerWidget {
  const PostIssueSheet({super.key, required this.note, required this.close});

  final Note note;
  final VoidCallback close;

  /// How wide it is over the window (`.postsh`).
  static const width = 540.0;

  /// Its head, and the tip and the label of what opens it.
  static const title = 'Post as an issue';

  /// Readies it to open on [note]: what you posted of it that nothing answered
  /// is no change of yours once the note reads otherwise, and so it starts as
  /// the note reads now (A640), but for what you changed there since.
  static void opens(WidgetRef ref, Note note) {
    if (ref.read(keptSendsProvider).issueGoing(note.id) != null) return;
    final posted = _postedOf(ref, note);
    if (posted == null || posted.reads) return;
    final (:title, :text) = ref.read(issueEditProvider(note.id));
    if ((title == null || title.trim() == posted.title) &&
        (text == null || text.trim() == posted.send.words)) {
      ref.read(issueEditsProvider).went(note.id);
    }
  }

  /// What you posted of [note] last with no answer since, its Title, and
  /// whether the note [reads] as it did then; null for none.
  static ({KeptSend send, String title, bool reads})? _postedOf(
    WidgetRef ref,
    Note note,
  ) => switch (ref.read(keptSendsProvider).issuesOf(note.id).lastOrNull) {
    final send? => switch (send.to) {
      ToNewIssue(:final title, :final noted) => (
        send: send,
        title: title,
        reads: noted == ToNewIssue.notedOf(title: note.title, text: note.text),
      ),
      _ => null,
    },
    null => null,
  };

  /// What it says of that as it opens: none while it's on its way still.
  String? _saysOf(
    WidgetRef ref,
    ({KeptSend send, String title, bool reads})? posted,
  ) {
    if (posted == null) return null;
    final (:send, title: _, :reads) = posted;
    if (send.notSent) return postUnconfirmed;
    return ref.read(keptSendsProvider).isGoing(send.sendId) || !reads
        ? null
        : _noAnswer(ref);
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
    final edit = issueEditProvider(note.id);
    final posted = useMemoized(() => _postedOf(ref, note));
    // Its Post, still on its way from before you closed it.
    final going = useMemoized(
      () => ref.read(keptSendsProvider).issueGoing(note.id),
    );
    // As the note reads while it opens. One that names a file or a chat starts
    // empty, until the server said what GitHub gets: an empty title posts
    // nothing. What you type meanwhile stays, and Post waits for a Text you
    // haven't.
    final (title: titleStarts, text: textStarts) = useMemoized(() {
      final went = switch (posted) {
        // What you changed is kept, what you posted among it.
        (:final send, :final title, reads: true)
            when ref.read(edit) == (title: null, text: null) =>
          (title: title, text: send.words),
        _ => null,
      };
      final (:title, :text) =
          went ?? (title: note.title.trim(), text: issueBodyOf(note));
      final asks =
          went == null &&
          (gitHubReadsOtherwise(title) || gitHubReadsOtherwise(text));
      return (
        title: (project: note.project, words: title, asks: asks),
        text: (project: note.project, words: text, asks: asks),
      );
    });
    // What's on its way, which both read until its answer, as nothing of it is
    // kept by then once it's posted.
    final went = useState<({String title, String text})?>(
      going == null ? null : (title: going.title, text: going.text),
    );
    final titleWords = _FieldWords((
      note: note.id,
      field: _Field.title,
      starts: titleStarts,
    ), went: went.value?.title);
    final words = _FieldWords((
      note: note.id,
      field: _Field.text,
      starts: textStarts,
    ), went: went.value?.text);
    final titleField = _useField(ref, titleWords);
    final titleFocus = useFocusNode(debugLabel: 'Issue title');
    final titled = ref.watch(titleWords.kept);
    final said = ref.watch(words.kept);
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) titleFocus.requestFocus();
      });
      return null;
    }, const []);
    final stays = ref.watch(serverAsNewProvider);
    final refusal = useState<String?>(_saysOf(ref, posted));
    final posting = useState(going != null);

    // Its fields are yours again, saying [why].
    void comesBack(String why) {
      if (!context.mounted) return;
      posting.value = false;
      went.value = null;
      // As it's kept by now, should another device have changed it meanwhile.
      titleField.text = _FieldWords(titleWords.at).read(ref);
      refusal.value = why;
    }

    // Closes it once GitHub has what went, [sent]; else its fields come back,
    // saying why.
    Future<void> untilAnswered(Future<void> sent) async {
      try {
        await sent;
      } on Refused catch (refused) {
        return comesBack(refused.reason);
      } catch (_) {
        if (context.mounted) comesBack(_noAnswer(ref));
        return;
      }
      if (context.mounted) close();
    }

    useEffect(() {
      if (going != null) unawaited(untilAnswered(going.ends));
      return null;
    }, const []);

    Future<void> post() async {
      final title = titleField.text.trim();
      if (posting.value || title.isEmpty) return;
      posting.value = true;
      refusal.value = null;
      // Its Text would go empty, and the note with it.
      if (textStarts.asks && ref.read(edit).text == null) {
        try {
          await ref.read(
            gitHubWordsProvider((note.project, textStarts.words)).future,
          );
        } on Object {
          // Its own words then ([_startsAs]).
        }
        if (!context.mounted) return;
      }
      final text = words.read(ref);
      went.value = (title: titleField.text, text: text);
      final sent = ref
          .read(notesProvider(note.project).notifier)
          .post(note.id, title: title, body: text.trim());
      // Reported once, whether the sheet stays open or not.
      sent.onError<Object>((error, stack) {
        if (error is! Refused) {
          reportError(error, stack, 'while posting an issue');
        }
      }).ignore();
      await untilAnswered(sent);
    }

    final label = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return PostFrame(
      width: width,
      glyph: Glyphs.issue,
      title: 'Post',
      body: (room) => [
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
            PrimaryEnter(
              controller: titleField,
              onPress: () => unawaited(post()),
              child: _TitleField(
                controller: titleField,
                focus: titleFocus,
                still: posting.value,
                onTyped: (text) => titleWords.write(ref, text),
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 5,
          children: [
            ExcludeSemantics(child: Text('Text', style: label)),
            // The one message box (A70), with no Send of its own: Post sends
            // it.
            WordsForGitHub(
              project: note.project,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: room),
                child: BoxInRoom(
                  child: MessageBox(
                    draft: issueBoxOf(note.id),
                    words: words,
                    hint: '',
                    label: 'Text',
                    look: BoxLook.issueText.upTo(phone ? 6 : 10),
                    takesImages: false,
                    clip: false,
                    chips: false,
                    send: BoxSend.none,
                    enterSends: false,
                    onEnter: () => unawaited(post()),
                    growsUp: false,
                    still: posting.value,
                    lists: BoxLists.none,
                  ),
                ),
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
      ],
      words: '$titled\n$said',
      gap: 14,
      buttons: [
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
    );
  }
}

/// The issue's Title (`.postsh .in`), on the well, one line of yours to
/// change.
class _TitleField extends StatelessWidget {
  const _TitleField({
    required this.controller,
    required this.focus,
    required this.still,
    required this.onTyped,
  });

  final TextEditingController controller;
  final FocusNode focus;

  /// Whether it takes no words, as what it holds is on its way.
  final bool still;

  /// You changed its words to these.
  final ValueChanged<String> onTyped;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return LabeledField(
      label: 'Title',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: ControlDecoration(color: palette.well),
        child: Material(
          type: MaterialType.transparency,
          child: FieldDrag(
            child: TextField(
              textCapitalization: sentenceCapitalization,
              controller: controller,
              readOnly: still,
              onChanged: onTyped,
              focusNode: focus,
              selectionWidthStyle: BoxWidthStyle.tight,
              contextMenuBuilder: fieldMenu,
              maxLines: 1,
              keyboardType: TextInputType.text,
              cursorColor: palette.ink,
              style: TextStyle(fontSize: FontSizes.m, color: palette.ink),
              decoration: const InputDecoration(
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
