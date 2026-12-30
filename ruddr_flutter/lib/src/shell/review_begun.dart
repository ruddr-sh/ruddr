import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/file_names.dart' show fileLinesLabel, linesNamed;
import '../model/page.dart' show PageId;
import '../model/review.dart';
import 'begun_notes.dart';
import 'note_on.dart';
import 'review_code.dart' show CodeLines, pathAt;
import 'review_state.dart'
    show ReviewNoteBox, reviewCardProvider, reviewScopedProvider;
import 'review_steps.dart' show reviewEarlyProvider;
import 'pages_state.dart' show agentPageProvider;
import 'review_threads.dart' show ReviewThreadPlace;

// The notes you've begun in a review (A704), where it holds them now.

/// A note you've begun in a review, [note], as the review holds it: what it's
/// [on], none for the review itself; its [lines] there, once their file's text
/// says where they stand; and the [place] its row stands at, as its thread
/// would once sent (S284): on its lines, in the pile of the file at [file] once
/// one of them changed, at Conversation's top, or in the list's Threads alone,
/// its file gone from the review.
typedef ReviewBegun = ({
  BegunNote note,
  NoteOn? on,
  CodeLines? lines,
  ReviewThreadPlace place,
  String? file,
});

/// The notes you've begun in review [PageId], narrowed to the unit you picked
/// while one is, in the order you left them ([begunNotesProvider]); none in one
/// that closed or was dropped, which takes no note.
final reviewBegunProvider = Provider.autoDispose
    .family<List<ReviewBegun>, PageId>((ref, page) {
      final begun = ref.watch(begunNotesProvider(NotesOn.page(page)));
      if (begun.isEmpty ||
          (ref.watch(agentPageProvider(page).select((row) => row?.dropped)) ??
              false)) {
        return const [];
      }
      final whole = ref.watch(reviewScopedProvider(page)).value;
      final review = whole ?? ref.watch(reviewEarlyProvider(page));
      if (review == null || review.closed != null) return const [];
      return [
        for (final note in begun)
          if (_onOf(note) case (:final on))
            if (on == null)
              (
                note: note,
                on: null,
                lines: null,
                place: review.ofPull
                    ? ReviewThreadPlace.conversation
                    : ReviewThreadPlace.alone,
                file: null,
              )
            // One on lines comes with the review's files.
            else if (whole != null && whole.holdsNoteOn(on.lines.file))
              _held(note, on, whole),
      ];
    });

/// Those of them whose box isn't open, which stand as rows in the review's
/// list, first in its Threads.
final reviewBegunRowsProvider = Provider.autoDispose
    .family<List<ReviewBegun>, PageId>((ref, page) {
      final open = ref.watch(
        reviewCardProvider(page).select(
          (card) => switch (card) {
            ReviewNoteBox(:final box) => box,
            _ => null,
          },
        ),
      );
      return [
        for (final each in ref.watch(reviewBegunProvider(page)))
          if (each.note.box != open) each,
      ];
    });

/// What [note] is on, read once from what its box keeps; no such note for one
/// this app can't read.
({NoteOn? on})? _onOf(BegunNote note) => switch (note.on) {
  {'itself': true} => (on: null),
  final on => switch (NoteOn.read(on)) {
    final read? => (on: read),
    null => null,
  },
};

ReviewBegun _held(BegunNote note, NoteOn on, Review review) {
  final file = fileHolding(on.lines, review);
  final stands = file == null ? null : noteStandsIn(on, file, review);
  // A file the head holds no text of has no foot to pile at.
  final piles =
      file != null && file.status != ReviewFileStatus.removed && !file.binary;
  final gone = file == null || (stands?.outdated ?? false) && !piles;
  return (
    note: note,
    on: on,
    lines: gone ? null : stands?.lines,
    place: gone
        ? ReviewThreadPlace.alone
        : (stands?.outdated ?? false)
        ? ReviewThreadPlace.pile
        : ReviewThreadPlace.lines,
    file: file?.path,
  );
}

/// The file [lines] are in, in [review]; null once it left it.
ReviewFile? fileHolding(CodeLines lines, Review review) => review.files
    .where((each) => pathAt(each, lines.side) == lines.file)
    .firstOrNull;

/// The head of [lines]' file in [review], or its base for lines as they were.
String endOfLines(CodeLines lines, Review review) => switch (lines.side) {
  CodeSide.base => review.endsOf(lines.file).base,
  CodeSide.head => review.endsOf(lines.file).head,
};

/// Where the lines a note is [on] stand in [file] of [review], by their words
/// (A639; [NoteOn.standsIn]); those it was begun on for one that noted none, at
/// the end shown, or of a file whose text there never comes; and null while
/// that text is on its way.
({CodeLines lines, bool outdated})? noteStandsIn(
  NoteOn on,
  ReviewFile file,
  Review review,
) {
  final side = on.lines.side;
  if (review.linesAt(file, side) case final now?) return on.standsIn(now);
  return on.noted == null ||
          on.at == endOfLines(on.lines, review) ||
          file.blobAt(side) == null
      ? (lines: on.lines, outdated: false)
      : null;
}

/// What the line over a new note's box says a note begun [on] is on, in a box
/// on the file at [file] of its own: its lines, their file's name with them
/// where it's another; or the review.
String begunOnLabel(NoteOn? on, {CodeLines? lines, String? file}) {
  if (on == null) return 'the review';
  final (file: path, :first, :last, side: _) = lines ?? on.lines;
  return path == file
      ? linesNamed(first, last).toLowerCase()
      : fileLinesLabel(path, first, last);
}
