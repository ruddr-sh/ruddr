import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/review_notes.dart'
    show reviewItselfPath, reviewSummaryPath;

import 'code_blame.dart' show CodeLanded;
import 'code_symbols.dart';
import 'file_names.dart';
import 'files.dart' show fileLinesOf;
import 'highlight.dart';
import 'page.dart';
import 'pull_request.dart' show PullRequestIssue;
import 'pull_standing.dart';
import 'review_checks.dart';
import 'review_github.dart';
import 'state.dart' show UnitStatus;

export 'code_blame.dart';
export 'code_symbols.dart';
export 'review_checks.dart';
export 'review_github.dart';

/// The line that follows a review's ask when your notes go with it
/// (github.md, *The box holds the ask*; n25), which the server writes after
/// them: Ask an agent's box shows it as a line of its own and never sends
/// it as part of the ask (S567).
const notesGoLine =
    'Where a note explicitly asks for a change, make it. Otherwise, discuss '
    'it with me before changing anything.';

// A review as the app draws it (S115; review.md, *Round 2: Ruddr's own* and
// *Built in Ruddr*): a page of its chat, of the review kind, its files and
// commits read from git between its base and its head, and where it stands,
// your marks and its list's groups, as they move.

/// What a review reads: a chat's work against its repository's default
/// branch, a pull request on GitHub, or a coordinator's team's work, its
/// units not landed and what landed on its branch (S131).
enum ReviewSource { branch, pr, team }

/// What happened to a review's file.
enum ReviewFileStatus {
  added('Added file'),
  changed('Changed'),
  removed('Removed file'),
  renamed('Renamed');

  const ReviewFileStatus(this.label);

  /// What the code's head says of it.
  final String label;
}

/// What a line of a change is.
enum ReviewLineKind { context, added, removed }

/// An end of a review: its base, or its head.
enum CodeSide { base, head }

/// Where a link on a review's Markdown page leads (S946): a file of the
/// repository, as the review names it, and the heading the link names, none for
/// the file as a whole, with the file's text there to find that heading in; no
/// text for one asked for no heading, nor for one that is no text.
typedef ReviewLinked = ({String path, String? heading, String? text});

/// A picture of a review's Markdown page, as the repository has it at one end
/// (S946): its file, as the review names it, its [blob], the same at both ends
/// for one that didn't change, its type by its name, as `image/png`, and how many
/// bytes it has; and them, but for more than 4 MB of them, or a blob the asker
/// has.
typedef ReviewPicture = ({
  String path,
  String blob,
  String type,
  int size,
  Uint8List? bytes,
});

/// A file's lines at an end of a review, as S117's `reviews.lines` reads
/// them: from line [first], read at the review's [head], and their tokens
/// by their numbers there, none for a file of no language (A102).
typedef ReviewLinesRead = ({
  int first,
  List<String> lines,
  String head,
  CodeTokens tokens,
});

/// A file's tokens at an end of a review, by their lines' numbers there.
typedef CodeTokens = Map<int, List<CodeToken>>;

/// A review's file's changes with their lines and the commits that wrote
/// them, read for that file alone as it shows, or as its fold opens (S224's
/// `reviews.changes`; review.md, *Code first*): at the base and head its
/// folder was read at, by which a read of other ends is stale.
typedef ReviewChangesRead = ({
  String base,
  String head,
  String path,
  List<ReviewChange> changes,
});

/// The commits that wrote the lines of a review's file's changes, read
/// once its lines came bare (S517's `reviews.changeCommits`; review.md,
/// *Code first*): at the base and head its folder was read at, each
/// change's by its id, in order, with each of its lines', in its lines'
/// order, none for a line around it.
typedef ReviewCommitsRead = ({
  String base,
  String head,
  String path,
  List<({String id, List<String?> lines})> changes,
});

/// The commits that wrote a file's lines, each line's by its numbers at
/// the base and the head ([ReviewLine.oldLine], [ReviewLine.newLine]),
/// which no two of its lines share: kept beside its lines, never in them,
/// so that what the window holds of the lines drawn, as how they wrap and
/// their colours, stands as their commits come (S517).
typedef ReviewWriters = Map<(int?, int?), String>;

/// Who wrote a review's lines that came bare (S517; review.md, *Code
/// first*), beside them: each file's lines' commits, by its path, as they
/// came after its lines ([lines]); and the files whose lines came bare and
/// whose commits haven't, or failed to ([coming]), which a lens can't tell
/// apart, and so fades none of.
@immutable
final class ReviewWritten {
  const ReviewWritten({this.lines = const {}, this.coming = const {}});

  final Map<String, ReviewWriters> lines;
  final Set<String> coming;

  /// None read, none coming.
  static const none = ReviewWritten();

  /// Whether who wrote [file]'s lines is known: they came with their
  /// commits, as a review read whole gives them, or their commits came
  /// after them.
  bool knows(ReviewFile file) => !coming.contains(file.path);

  /// The commit that wrote [line] of [file], or removed it: its own, as a
  /// review read whole gives it, else as its file's commits came after
  /// its lines; null for a line around a change, and while they haven't
  /// come.
  String? of(ReviewFile file, ReviewLine line) =>
      line.commit ?? lines[file.path]?[(line.oldLine, line.newLine)];

  /// It with [path]'s lines come bare, their commits coming.
  ReviewWritten comingTo(String path) => ReviewWritten(
    lines: lines.containsKey(path)
        ? Map.unmodifiable({...lines}..remove(path))
        : lines,
    coming: Set.unmodifiable({...coming, path}),
  );

  /// It with [path]'s lines' commits come, [writers].
  ReviewWritten cameTo(String path, ReviewWriters writers) => ReviewWritten(
    lines: Map.unmodifiable({...lines, path: writers}),
    coming: coming.contains(path)
        ? Set.unmodifiable({...coming}..remove(path))
        : coming,
  );

  @override
  bool operator ==(Object other) =>
      other is ReviewWritten &&
      setEquals(other.coming, coming) &&
      other.lines.length == lines.length &&
      lines.entries.every(
        (each) => mapEquals(other.lines[each.key], each.value),
      );

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(coming),
    Object.hashAllUnordered(lines.keys),
  );
}

/// A commit's lens in a review, read as it's asked (S224's
/// `reviews.commitChanges`): the ids of the changes it wrote lines in, by
/// its key ([ReviewCommit.key]), at the base and head its folder was read
/// at.
typedef ReviewLensRead = ({
  String commit,
  String base,
  String head,
  List<String> changes,
});

/// A worktree's file's code as its language's server read it in Files (S198):
/// its tokens, by their lines' numbers, the symbols it declares, as a tree,
/// and the parts its server lacks.
typedef FilesCodeRead = ({
  CodeTokens tokens,
  List<CodeSymbol> symbols,
  Set<CodePart> lacks,
});

/// None read.
const FilesCodeRead noFilesCode = (tokens: {}, symbols: [], lacks: {});

/// Where a name a review's code uses is defined, as S116's
/// `reviews.definition` says: its file, from the review's repository's top
/// when it's in it, else its full path, as one of the SDK's; the end its
/// text is at; its line, from 1; where its name starts in it and how long
/// it is; and its line's text.
typedef ReviewDefinition = ({
  String path,
  CodeSide side,
  int line,
  int start,
  int length,
  String text,
});

/// Where a name is used or implemented, as S162's `reviews.usages` and
/// `reviews.implementations` say, and Files' asks too: its place, whether
/// the review changes its line, and whether its file is generated code
/// (S160). Never changed in Files.
typedef CodeUse = ({ReviewDefinition place, bool changed, bool generated});

/// A symbol of a review's repository found by its name (S198's
/// `ReviewFoundSymbol`; Go to): its name, its kind as LSP numbers them
/// ([CodeSymbol.kind]), what holds it, as a method's class, none at its
/// file's top, and where it's declared, as a definition's place.
typedef CodeFound = ({String name, int kind, String? container, CodeUse place});

/// What a peek lists of a name: where it's used, or where it's implemented
/// (A136).
enum CodeUses { usages, implementations }

/// A position in a review's code, as a definition or a hover asks it: its
/// review, its file at an end, its line, from 1, and where its name starts
/// in it.
typedef ReviewPosition = ({
  PageId page,
  String path,
  CodeSide side,
  int line,
  int start,
});

/// Whether [place] is in the review's repository, rather than outside it,
/// as the SDK's files are.
bool placeInRepository(ReviewDefinition place) => !place.path.startsWith('/');

/// A file's code as its language's server read it at a review's base and
/// head (S116; A102): its tokens at both ends, by their lines' numbers
/// there, each change's enclosing symbol, by the change's id, as
/// `lockUserClock`, the symbols it declares at each end, as a tree, and the
/// parts its server lacks (S198; A152).
@immutable
class ReviewFileCode {
  const ReviewFileCode({
    this.base = const {},
    this.head = const {},
    this.symbols = const {},
    this.baseSymbols = const [],
    this.headSymbols = const [],
    this.lacks = const {},
  });

  final CodeTokens base;
  final CodeTokens head;
  final Map<String, String> symbols;
  final List<CodeSymbol> baseSymbols;
  final List<CodeSymbol> headSymbols;
  final Set<CodePart> lacks;

  /// The tokens of line [number] at [side]; none for one it hasn't read.
  List<CodeToken>? at(CodeSide side, int number) =>
      (side == CodeSide.base ? base : head)[number];

  /// The symbols it declares at [side].
  List<CodeSymbol> symbolsAt(CodeSide side) =>
      side == CodeSide.base ? baseSymbols : headSymbols;

  /// It with [tokens], those of lines read at [side] past what the review
  /// holds (S224's `reviews.lines`), under those it has: the colours of
  /// lines a fold or a test's row opens, as the language's server read
  /// them, from one place with its own (A364).
  ReviewFileCode withRead(CodeSide side, CodeTokens tokens) => tokens.isEmpty
      ? this
      : ReviewFileCode(
          base: side == CodeSide.base ? {...tokens, ...base} : base,
          head: side == CodeSide.head ? {...tokens, ...head} : head,
          symbols: symbols,
          baseSymbols: baseSymbols,
          headSymbols: headSymbols,
          lacks: lacks,
        );

  @override
  bool operator ==(Object other) =>
      other is ReviewFileCode &&
      tokensEqual(other.base, base) &&
      tokensEqual(other.head, head) &&
      mapEquals(other.symbols, symbols) &&
      listEquals(other.baseSymbols, baseSymbols) &&
      listEquals(other.headSymbols, headSymbols) &&
      setEquals(other.lacks, lacks);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(base.keys),
    Object.hashAllUnordered(head.keys),
    Object.hashAllUnordered(symbols.entries.map((e) => (e.key, e.value))),
  );
}

/// Whether [a] and [b] hold the same tokens on the same lines.
bool tokensEqual(CodeTokens a, CodeTokens b) =>
    a.length == b.length &&
    a.entries.every((entry) => listEquals(b[entry.key], entry.value));

/// Where a file or a commit of a review stands, its list's group (review.md,
/// *Its list, a column at the code's left*): a thread on its lines whose last
/// word is the agent's, unread; changes of it you haven't marked; none left;
/// generated code, apart and folded at the list's foot (S160): a generated
/// file whatever its marks, a commit or a unit of generated code alone until
/// each of its changes is marked.
enum ReviewGroup {
  waitingOnYou('Waiting on you'),
  toReview('To review'),
  reviewed('Reviewed'),
  generated('Generated');

  const ReviewGroup(this.label);

  /// Its heading's words.
  final String label;
}

/// How a review closed (S291; review.md, *A PR's review closes with its
/// PR*), its [name] the word Work's row of it and its line in the chat say:
/// its PR merged, or closed unmerged, or its agent closed it, a branch's
/// review that's done (`ruddr review close`).
enum ReviewClose { merged, closed }

/// Where the box of a PR's review's GitHub thread writes (S492;
/// gh-reply/p1 A; page 88): a note for its agent, here only, or your reply
/// on GitHub, into your review. The review keeps your last choice.
enum ReviewBox { note, comment }

/// How the review whose page's thread is [thread] stands closed (S291):
/// its last close, as its `close` entry's labelled field names it, while
/// no coming back followed it (S334), as the server's own `_droppedIn`
/// reads them; null while it's open. A close of a word the app doesn't
/// know yet stands closed.
ReviewClose? reviewCloseIn(List<PageEntry> thread) {
  final last = thread
      .where(
        (entry) =>
            entry.kind == PageEntryKind.close ||
            entry.kind == PageEntryKind.back,
      )
      .lastOrNull;
  if (last == null || last.kind != PageEntryKind.close) return null;
  return ReviewClose.values
          .where((how) => how.name == last.words)
          .firstOrNull ??
      ReviewClose.closed;
}

/// A line of a review's change: its numbers at the base and the head, as
/// the gutter shows them, its text, and the commit that wrote it, an added
/// line's, or removed it, a removed line's.
@immutable
class ReviewLine {
  const ReviewLine({
    required this.kind,
    required this.text,
    this.oldLine,
    this.newLine,
    this.commit,
  });

  final ReviewLineKind kind;

  /// Its number at the base: null for an added line.
  final int? oldLine;

  /// Its number at the head: null for a removed line.
  final int? newLine;

  final String text;

  /// The commit that wrote it or removed it, as a review read whole gives
  /// it; null for a line around the change, and for one read bare, whose
  /// commit comes after it, beside it ([Review.writerOf]; S517).
  final String? commit;

  /// The number its gutter shows: the head's, a removed line's the base's.
  int? get number => newLine ?? oldLine;

  @override
  bool operator ==(Object other) =>
      other is ReviewLine &&
      other.kind == kind &&
      other.oldLine == oldLine &&
      other.newLine == newLine &&
      other.text == text &&
      other.commit == commit;

  @override
  int get hashCode => Object.hash(kind, oldLine, newLine, text, commit);
}

/// One change of a review's file: a hunk of its diff, three lines around
/// it, by its id, which a mark names and a new head keeps while it doesn't
/// touch it.
@immutable
class ReviewChange {
  const ReviewChange({
    required this.id,
    required this.lines,
    this.oldStart = 0,
    this.oldCount = 0,
    this.newStart = 0,
    this.newCount = 0,
    this.commits = const [],
    this.same,
    this.added = 0,
    this.removed = 0,
  });

  final String id;
  final int oldStart;
  final int oldCount;
  final int newStart;
  final int newCount;
  final List<ReviewLine> lines;

  /// The commits that wrote its lines, oldest first: none until its lines
  /// are read, which they come with (S224).
  final List<String> commits;

  /// How many lines it adds and removes (S224): what the review's list
  /// counts of it before its lines are read, as its file's changes come
  /// with none of them until it's shown.
  final int added;
  final int removed;

  /// The same change it makes, which another change of the review makes
  /// too (S201; review.md, Round 4): the key they share. Marking one marks
  /// them all, and what's left counts them once. Null for a change made
  /// once.
  final String? same;

  /// Its first line at the head, and the line after its last: where the
  /// lines between it and the next start and end.
  int get newEnd => newStart + newCount;

  @override
  bool operator ==(Object other) =>
      other is ReviewChange &&
      other.id == id &&
      other.oldStart == oldStart &&
      other.oldCount == oldCount &&
      other.newStart == newStart &&
      other.newCount == newCount &&
      listEquals(other.lines, lines) &&
      listEquals(other.commits, commits) &&
      other.same == same &&
      other.added == added &&
      other.removed == removed;

  @override
  int get hashCode => Object.hash(
    id,
    oldStart,
    oldCount,
    newStart,
    newCount,
    Object.hashAll(lines),
    Object.hashAll(commits),
    same,
    added,
    removed,
  );
}

/// A changed file of a review, its changes in order.
@immutable
class ReviewFile {
  const ReviewFile({
    required this.path,
    required this.changes,
    this.status = ReviewFileStatus.changed,
    this.from,
    this.generated = false,
    bool? folded,
    this.binary = false,
    this.folderKey = '',
    this.folderPath,
    this.uncommitted = false,
    this.oldBlob,
    this.newBlob,
    this.linesIn = true,
  }) : folded = folded ?? generated;

  /// Its path at the head; a removed file's at the base. In a chat's work,
  /// from the folder the chat started in, carrying its own folder's, as
  /// `../kestrel-optimizer/lib/x.dart`.
  final String path;
  final ReviewFileStatus status;

  /// In a chat's work (S130), its folder's key ([ReviewFolder.key]), empty
  /// for the folder the chat started in, and its path in that folder.
  final String folderKey;
  final String? folderPath;

  /// Whether it holds changes not committed yet (S130).
  final bool uncommitted;

  /// A renamed file's path at the base.
  final String? from;

  /// Whether it's generated code, as `*.g.dart` or Serverpod's client
  /// (S160): it stands apart, [folded], and no count holds it.
  final bool generated;

  /// Whether it shows folded, whatever the reason (S202): generated code's,
  /// as it is unless told, or a change too long to show whole, which counts
  /// as any. Its one change, marked whole, stands folded into one divider,
  /// and its lines are read as it opens (`reviews.changes`, as any file's
  /// are as it shows; S224).
  final bool folded;
  final bool binary;
  final List<ReviewChange> changes;

  /// Its text's blob at the base and at the head, by which the review gives
  /// its text before its colours (S172; review-speed/p1): none for an end
  /// it has none at, a binary file, or a server that names none.
  final String? oldBlob;
  final String? newBlob;

  /// Its text's blob at [side].
  String? blobAt(CodeSide side) => switch (side) {
    CodeSide.base => oldBlob,
    CodeSide.head => newBlob,
  };

  /// Its name, as its row leads with it: `sync_streams.dart`.
  String get name => path.split('/').last;

  /// How many lines its changes add and remove, as its row counts them
  /// (round 3's `.ct-r .n`): their lines', or, for a change whose lines
  /// aren't read yet, as any is until its file shows (S224), or a folded
  /// file's until its fold opens (S160), what its counts say, as numstat
  /// does. Counted once for each file, the first time its row asks, as its
  /// changes never change ([_lines]).
  ({int added, int removed}) get lines => _lines[this] ??= linesOf(changes);

  /// Each file's lines once counted. A file is const, as its fixtures
  /// are, so it can't hold them in a late field of its own.
  static final _lines = Expando<({int added, int removed})>('lines');

  /// How many lines [changes] add and remove, as [lines] counts them.
  static ({int added, int removed}) linesOf(List<ReviewChange> changes) {
    var added = 0;
    var removed = 0;
    for (final change in changes) {
      if (change.lines.isEmpty) {
        added += change.added;
        removed += change.removed;
        continue;
      }
      for (final line in change.lines) {
        switch (line.kind) {
          case ReviewLineKind.added:
            added++;
          case ReviewLineKind.removed:
            removed++;
          case ReviewLineKind.context:
        }
      }
    }
    return (added: added, removed: removed);
  }

  /// Whether its changes came with their lines (S224): read as it showed,
  /// or with the review, as from a server before, even a change with none,
  /// as a file renamed and not changed. A binary file has none to read; a
  /// folded one's are read as its fold opens, in the code that opened it.
  final bool linesIn;

  /// Whether its changes' lines are on their way, as its code stands
  /// waiting for them (S224; review.md, *Round 6*'s *A file opening*): not
  /// in yet, and not folded, whose lines its fold reads.
  bool get linesComing => !folded && !linesIn;

  /// It with [changes] for its own, as its changes with their lines once
  /// they're read (S224), or a folded file's one change with its lines once
  /// its fold opens (S160, S202); [linesIn] none for changes whose lines
  /// aren't read yet, as the server sends them first.
  ReviewFile withChanges(List<ReviewChange> changes, {bool linesIn = true}) =>
      ReviewFile(
        path: path,
        changes: List.unmodifiable(changes),
        status: status,
        from: from,
        generated: generated,
        folded: folded,
        binary: binary,
        folderKey: folderKey,
        folderPath: folderPath,
        uncommitted: uncommitted,
        oldBlob: oldBlob,
        newBlob: newBlob,
        linesIn: linesIn,
      );

  /// Whether it was renamed with no line changed: it shows none.
  bool get renamedAlone =>
      status == ReviewFileStatus.renamed &&
      !binary &&
      lines == (added: 0, removed: 0);

  /// The key its folder gives commit [sha], as the review's state names
  /// its commits ([ReviewCommit.key]): the sha itself where the chat
  /// started, else `<folder's key>@<sha>`.
  String commitKey(String sha) => folderKey.isEmpty ? sha : '$folderKey@$sha';

  /// Its folder, as its row says it after its name, in grey: `lib/src/`;
  /// empty at the top of its folder of a chat's work, else of the
  /// repository.
  String get folder => folderOf(folderPath ?? path);

  @override
  bool operator ==(Object other) =>
      other is ReviewFile &&
      other.path == path &&
      other.status == status &&
      other.from == from &&
      other.generated == generated &&
      other.folded == folded &&
      other.binary == binary &&
      other.folderKey == folderKey &&
      other.folderPath == folderPath &&
      other.uncommitted == uncommitted &&
      other.oldBlob == oldBlob &&
      other.newBlob == newBlob &&
      other.linesIn == linesIn &&
      listEquals(other.changes, changes);

  @override
  int get hashCode => Object.hash(
    path,
    status,
    from,
    generated,
    folded,
    binary,
    folderKey,
    folderPath,
    uncommitted,
    oldBlob,
    newBlob,
    linesIn,
    Object.hashAll(changes),
  );
}

/// A commit of a review: its subject, author and time, the files of its
/// changes, and the changes it wrote lines in, its lens, once read. In a
/// chat's work
/// (S130), its folder's, the last of a folder's standing for what isn't
/// committed there yet.
@immutable
class ReviewCommit {
  const ReviewCommit({
    required this.sha,
    required this.subject,
    required this.author,
    required this.at,
    this.files = const [],
    this.changes = const [],
    String? key,
    this.folderKey = '',
    this.uncommitted = false,
    this.parents = const [],
    this.message,
    this.landed = const [],
  }) : key = key ?? sha;

  final String sha;
  final String subject;
  final String author;
  final DateTime at;
  final List<String> files;

  /// The ids of the changes it wrote lines in, its lens: null until it's
  /// read (S224; review.md, *Code first*), as its row shows, its History
  /// card opens, or a lens over it is asked for.
  final List<String>? changes;

  /// Its parents' shas, the first first (S199): none for a root commit;
  /// its head's for what isn't committed yet.
  final List<String> parents;

  /// Its whole message, its subject first (S199); none for what isn't
  /// committed yet.
  final String? message;

  /// The units of Ruddr's team that landed it, in its land's order (S199);
  /// none for a commit no land of the team made.
  final List<CodeLanded> landed;

  /// What its row in the review's list and state is keyed by: its sha,
  /// else, in a folder of a chat's work the chat didn't start in,
  /// `<folder's key>@<sha>`, as a commit two folders share is a row in
  /// each.
  final String key;

  /// Its folder's key ([ReviewFolder.key]).
  final String folderKey;

  /// Whether it stands for what isn't committed yet in its folder.
  final bool uncommitted;

  /// What the app names it by wherever it picks it, a lens, History's
  /// place, a row or an action (A154): its [key]; what isn't committed yet,
  /// by its folder alone, one identity through every edit the agent saves
  /// and every snapshot after, its sha only its content's version, which
  /// reads, marks and the server's rows take ([Review.commitOf] resolves
  /// it).
  String get id => uncommitted ? 'uncommitted@$folderKey' : key;

  /// Its first seven characters, as git shows it short.
  String get short => shortSha(sha);

  /// It with [changes] for its lens, once read (S224).
  ReviewCommit withLens(List<String> changes) => ReviewCommit(
    sha: sha,
    subject: subject,
    author: author,
    at: at,
    files: files,
    changes: List.unmodifiable(changes),
    key: key,
    folderKey: folderKey,
    uncommitted: uncommitted,
    parents: parents,
    message: message,
    landed: landed,
  );

  /// Its subject as its row reads it, and its type: a conventional commit's
  /// words after its `type(scope):`, their first letter capitalised, and that
  /// type alone, as page 4 writes them (`index.html:515`) and the review's
  /// first design reads them; else the subject whole, with no type.
  ({String words, String? type}) get kind {
    final match = _conventional.firstMatch(subject.trim());
    final words = match?.group(2) ?? '';
    if (match == null || words.isEmpty) {
      return (words: subject.trim(), type: null);
    }
    return (
      words: '${words[0].toUpperCase()}${words.substring(1)}',
      type: match.group(1),
    );
  }

  /// A conventional commit's subject: its type, its scope and its words.
  static final _conventional = RegExp(r'^(\w+)(?:\([^)]*\))?!?:\s*(.*)$');

  @override
  bool operator ==(Object other) =>
      other is ReviewCommit &&
      other.sha == sha &&
      other.subject == subject &&
      other.author == author &&
      other.at == at &&
      other.key == key &&
      other.folderKey == folderKey &&
      other.uncommitted == uncommitted &&
      listEquals(other.files, files) &&
      listEquals(other.changes, changes) &&
      listEquals(other.parents, parents) &&
      other.message == message &&
      listEquals(other.landed, landed);

  @override
  int get hashCode => Object.hash(
    sha,
    subject,
    author,
    at,
    key,
    folderKey,
    uncommitted,
    Object.hashAll(files),
    changes == null ? null : Object.hashAll(changes!),
    Object.hashAll(parents),
    message,
    Object.hashAll(landed),
  );
}

/// A force push a review's folder took (S200; review.md, *Round 4*,
/// Commits): its head moved, at [at], from [was] to [head], a commit that
/// doesn't hold the one before, as a rebase or an amend pushed. History
/// draws it as a dashed ring over [onto], where the two last met, the
/// commits it [replaced] under it; under every commit of its folder where
/// they don't hold [onto], or for none.
@immutable
class ReviewPush {
  const ReviewPush({
    this.folderKey = '',
    required this.at,
    required this.was,
    required this.head,
    this.onto,
    this.replaced = const [],
  });

  /// Its folder's key ([ReviewFolder.key]).
  final String folderKey;
  final DateTime at;
  final String was;
  final String head;
  final String? onto;

  /// The commits it replaced, oldest first, as the review read them then.
  final List<ReviewCommit> replaced;

  @override
  bool operator ==(Object other) =>
      other is ReviewPush &&
      other.folderKey == folderKey &&
      other.at == at &&
      other.was == was &&
      other.head == head &&
      other.onto == onto &&
      listEquals(other.replaced, replaced);

  @override
  int get hashCode =>
      Object.hash(folderKey, at, was, head, onto, Object.hashAll(replaced));
}

/// Where your last review stood on a folder's line (S200; review.md,
/// *Round 4*, Commits): History's flag, after the commit [after] names, by
/// its sha, of its folder's or of those a force push replaced; before
/// them all, at its folder's base, for none.
@immutable
class ReviewSeen {
  const ReviewSeen({
    this.folderKey = '',
    required this.head,
    this.after,
    this.at,
  });

  /// Its folder's key ([ReviewFolder.key]).
  final String folderKey;

  /// The head you last looked at there.
  final String head;
  final String? after;

  /// When you last looked there (S459; review.md, *A unit scopes the
  /// review*): a whole Seen's time, or a Seen of its unit's scope alone.
  /// Null where the review's own time stands for it
  /// ([ReviewState.seenAt]), as for a folder last seen before S459.
  final DateTime? at;

  @override
  bool operator ==(Object other) =>
      other is ReviewSeen &&
      other.folderKey == folderKey &&
      other.head == head &&
      other.after == after &&
      other.at == at;

  @override
  int get hashCode => Object.hash(folderKey, head, after, at);
}

/// What a commit of a review alone changed, from its first parent (S200;
/// review.md, *Round 4*, Commits), as History opens it: the commit by its
/// [key] and [sha], its folder's key, the [parent] its diff runs from,
/// none for a root commit, and its [files], each change's lines with their
/// numbers at both ends, those of a folded file none.
@immutable
class ReviewCommitDiff {
  const ReviewCommitDiff({
    required this.key,
    required this.sha,
    this.folderKey = '',
    this.parent,
    this.files = const [],
  });

  final String key;
  final String sha;
  final String folderKey;
  final String? parent;
  final List<ReviewFile> files;

  @override
  bool operator ==(Object other) =>
      other is ReviewCommitDiff &&
      other.key == key &&
      other.sha == sha &&
      other.folderKey == folderKey &&
      other.parent == parent &&
      listEquals(other.files, files);

  @override
  int get hashCode =>
      Object.hash(key, sha, folderKey, parent, Object.hashAll(files));
}

/// A folder a chat's agent wrote in, of its review (S130; review.md,
/// *Round 3*): where it started, or a worktree it made, each a group of
/// the review's list under its name and branch.
@immutable
class ReviewFolder {
  const ReviewFolder({
    required this.key,
    required this.name,
    required this.branch,
    required this.base,
    required this.head,
    this.uncommitted,
    this.started = false,
    this.path,
  });

  /// What its files' and commits' keys name it by: empty for the folder
  /// the chat started in, else its path from there, as
  /// `../kestrel-optimizer`; a team's unit's, its name (S131).
  final String key;

  /// Its full path on disk, which Open in VS Code opens its files in
  /// (A136): a team's unit's, its member's worktree, where its code is
  /// read (S131). Null where the server doesn't say.
  final String? path;

  /// Its own name, as `kestrel-optimizer`, and the branch it has checked out.
  final String name;
  final String branch;

  /// Where its changes start, and the commit its branch is at.
  final String base;
  final String head;

  /// The commit standing for what isn't committed yet in it, over [head];
  /// null for nothing.
  final String? uncommitted;

  /// Whether the chat started in it.
  final bool started;

  /// Where its changes run to: what isn't committed when there is that,
  /// else its head, as the server reads its files' lines and code there.
  String get at => uncommitted ?? head;

  @override
  bool operator ==(Object other) =>
      other is ReviewFolder &&
      other.key == key &&
      other.name == name &&
      other.branch == branch &&
      other.base == base &&
      other.head == head &&
      other.uncommitted == uncommitted &&
      other.started == started &&
      other.path == path;

  @override
  int get hashCode =>
      Object.hash(key, name, branch, base, head, uncommitted, started, path);
}

/// A unit of a team's review (S131; review.md, *Round 3*, a team's work):
/// its row on the Units key and its files' group, keyed by its name, as
/// its files' paths start with it, `S131/lib/x.dart`.
@immutable
class ReviewUnit {
  const ReviewUnit({
    required this.key,
    required this.name,
    required this.title,
    required this.member,
    required this.status,
    this.goesInWith,
    required this.round,
    this.reviewer,
  });

  /// What its files' and commits' folder is keyed by ([ReviewFolder.key]).
  final String key;

  /// Its name, as `S131`, and its title.
  final String name;
  final String title;

  /// Its member, and its reviewer; none for a light unit, which the
  /// coordinator's gate passes.
  final String member;
  final String? reviewer;

  /// Where it stands now.
  final UnitStatus status;

  /// What it goes in with, as `the seventh part` (S1031), while it's passed
  /// and waits to land with the others of a line of units; null for one that
  /// lands by itself, or from a server before it.
  final String? goesInWith;

  /// The round whose patch the review reads. Its files are read at its
  /// folder's commits ([Review.endsOf]).
  final int round;

  @override
  bool operator ==(Object other) =>
      other is ReviewUnit &&
      other.key == key &&
      other.name == name &&
      other.title == title &&
      other.member == member &&
      other.reviewer == reviewer &&
      other.status == status &&
      other.goesInWith == goesInWith &&
      other.round == round;

  @override
  int get hashCode => Object.hash(
    key,
    name,
    title,
    member,
    reviewer,
    status,
    goesInWith,
    round,
  );
}

/// [count] of lines as a row says it, in Code's Work and a review's list, a
/// thousand and more in thousands, as 3.1k.
String linesLabel(int count) {
  if (count < 1000) return '$count';
  final thousands = (count / 1000).toStringAsFixed(1);
  return '${thousands.endsWith('.0') ? thousands.substring(0, thousands.length - 2) : thousands}k';
}

/// [sha]'s first seven characters, as git shows a commit short.
String shortSha(String sha) => sha.length > 7 ? sha.substring(0, 7) : sha;

/// A file or a commit in a review's list: its group, and how many of its
/// changes you marked.
@immutable
class ReviewRow {
  const ReviewRow({
    required this.key,
    required this.group,
    this.changes = 0,
    this.marked = 0,
  });

  /// The file's path, or the commit's key ([ReviewCommit.key]).
  final String key;
  final ReviewGroup group;

  /// How many changes it counts, and of those how many you marked: null
  /// for a commit whose lens isn't read yet (S224), a file's always
  /// counted.
  final int? changes;
  final int? marked;

  /// How many of its changes are left to review; null while they aren't
  /// counted.
  int? get left => switch ((changes, marked)) {
    (final changes?, final marked) => changes - (marked ?? 0),
    (null, _) => null,
  };

  @override
  bool operator ==(Object other) =>
      other is ReviewRow &&
      other.key == key &&
      other.group == group &&
      other.changes == changes &&
      other.marked == marked;

  @override
  int get hashCode => Object.hash(key, group, changes, marked);
}

/// A review's row of a file or a commit, [key], of [changes], with [marked]
/// reviewed, as the server counts it (S115, S160): a [generatedFile] stands
/// Generated whatever its marks, counting each of its changes; another
/// counts its changes outside [generated], generated code's, and stands
/// Waiting on you while it [waits], else To review while a change it counts
/// is left, else Reviewed; but one of generated code alone stands Generated
/// until each of its changes is marked.
ReviewRow reviewRowOf(
  String key,
  List<String> changes, {
  required Set<String> marked,
  required Set<String> generated,
  bool waits = false,
  bool generatedFile = false,
}) {
  final counted = generatedFile
      ? changes
      : [
          for (final change in changes)
            if (!generated.contains(change)) change,
        ];
  return ReviewRow(
    key: key,
    group: generatedFile
        ? ReviewGroup.generated
        : waits
        ? ReviewGroup.waitingOnYou
        : counted.isEmpty && changes.isNotEmpty
        ? changes.every(marked.contains)
              ? ReviewGroup.reviewed
              : ReviewGroup.generated
        : counted.every(marked.contains)
        ? ReviewGroup.reviewed
        : ReviewGroup.toReview,
    changes: counted.length,
    marked: counted.where(marked.contains).length,
  );
}

/// The ids of [files]' changes of generated code (S160).
Set<String> generatedChangesOf(Iterable<ReviewFile> files) => {
  for (final file in files)
    if (file.generated)
      for (final change in file.changes) change.id,
};

/// A review's rows, by file or by commit, in the review's order, each found
/// by its key ([rowOf]): a row that moves is replaced in its place, the
/// others the rows they were ([withRows]; S626).
class ReviewRows extends UnmodifiableListView<ReviewRow> {
  /// [rows] as a review's: themselves when they are already.
  factory ReviewRows(Iterable<ReviewRow> rows) {
    if (rows is ReviewRows) return rows;
    final all = List<ReviewRow>.of(rows, growable: false);
    return ReviewRows._(all, {
      for (final (at, row) in all.indexed) row.key: at,
    });
  }

  ReviewRows._(this._rows, this._places) : super(_rows);

  final List<ReviewRow> _rows;

  /// Where each row stands, by its key: the same for every rows made of
  /// these by a move, which takes no row to another place.
  final Map<String, int> _places;

  /// The row keyed [key]; null for none.
  ReviewRow? rowOf(String key) => switch (_places[key]) {
    final at? => _rows[at],
    null => null,
  };

  /// These with each of [moved] in its key's place; one of a key they don't
  /// hold changes nothing.
  ReviewRows withRows(Iterable<ReviewRow> moved) {
    if (moved.isEmpty) return this;
    final rows = List<ReviewRow>.of(_rows, growable: false);
    for (final row in moved) {
      if (_places[row.key] case final at?) rows[at] = row;
    }
    return ReviewRows._(rows, _places);
  }

  /// Those of these that aren't what [was] has at their keys, each with its
  /// place.
  Iterable<(int, ReviewRow)> movedSince(ReviewRows was) sync* {
    for (final (at, row) in _rows.indexed) {
      // The row it was, in the place it was, as a move leaves the others.
      if (at < was._rows.length && identical(was._rows[at], row)) continue;
      if (was.rowOf(row.key) != row) yield (at, row);
    }
  }

  /// These over [keys], the files or the commits of a new head told by what
  /// moved (S665), in its order: each of [moved] in its key's place, every
  /// other the row it was, and the rows of what went gone with it.
  ReviewRows over(Iterable<String> keys, Iterable<ReviewRow> moved) {
    final byKey = {for (final row in moved) row.key: row};
    return ReviewRows([for (final key in keys) ?(byKey[key] ?? rowOf(key))]);
  }
}

/// Where a review stands: the head it stands at, the head you last looked
/// at, your marks, the commits since your review, its rows by file and by
/// commit, and your notes whose lines a later head changed.
@immutable
class ReviewState {
  ReviewState({
    required this.head,
    this.seenHead,
    this.seenAt,
    this.seen = const [],
    this.marked = const {},
    this.parts = const {},
    this.since = const [],
    this.notOnGitHub = const {},
    Iterable<ReviewRow> files = const [],
    Iterable<ReviewRow> commits = const [],
    this.changed = const {},
    this.places = const {},
    this.resolvedBases = const {},
    this.box = ReviewBox.note,
    this.ask,
    this.gitHubSeenAt,
  }) : files = ReviewRows(files),
       commits = ReviewRows(commits);

  final String head;

  /// The head you last looked at (Seen); null before your first.
  final String? seenHead;

  /// When you last looked (S200), as History's flag says it; null before
  /// your first Seen.
  final DateTime? seenAt;

  /// Where your last review stood on each folder's line (S200): History's
  /// flags, of the folders you looked at.
  final List<ReviewSeen> seen;

  /// The ids of the changes you marked reviewed.
  final Set<String> marked;

  /// The parts you marked reviewed of changes not marked whole, through a
  /// test's mark (S518), each as `<id>@<rows>`.
  final Set<String> parts;

  /// The commits since your review, by their keys, oldest first.
  final List<String> since;

  /// The commits no branch on GitHub holds, by their keys (S793; review.md,
  /// *Commits as they land*): none for a branch the server knows none of
  /// there, and for a PR's own review, which is read from GitHub.
  final Set<String> notOnGitHub;

  /// Its files' rows, and its commits'.
  final ReviewRows files;
  final ReviewRows commits;

  /// Your notes whose lines a later head changed, by id, as `n3`, as a
  /// server before S284 says them; [places] tells those it placed.
  final Set<String> changed;

  /// Where each of your notes on lines stands now (S284), by its id, as
  /// `n3`: on its lines at its folder's head or base, carried there from
  /// an older commit, or outdated. One not here, its read not landed yet
  /// or its server older, stands on its lines as written.
  final Map<String, ReviewNotePlace> places;

  /// The bases the server has exported now, by their folders' commit keys
  /// (S161, rule A): a file's code read with its base unresolved goes
  /// stale once its base is named here.
  final Set<String> resolvedBases;

  /// Where its GitHub threads' boxes write, your last choice (S492): Note
  /// for a new review, and from a server before S492.
  final ReviewBox box;

  /// What Ask an agent's box asks of an agent, as you last wrote it (S567;
  /// github.md, *The box holds the ask*); null for none yet, when the box
  /// starts from its PR's ask ([reviewAskOf]).
  final String? ask;

  /// When the newest of GitHub's comments on its PR's lines that you've had in
  /// front of you came, on any device (A763; [ReviewGitHub.cameAt]): one that
  /// came since is new to you. The epoch for none yet; null for a review of no
  /// PR, and from a server before A763, as none new.
  final DateTime? gitHubSeenAt;

  @override
  bool operator ==(Object other) =>
      other is ReviewState &&
      other.head == head &&
      other.seenHead == seenHead &&
      other.seenAt == seenAt &&
      listEquals(other.seen, seen) &&
      setEquals(other.marked, marked) &&
      setEquals(other.parts, parts) &&
      listEquals(other.since, since) &&
      setEquals(other.notOnGitHub, notOnGitHub) &&
      listEquals(other.files, files) &&
      listEquals(other.commits, commits) &&
      setEquals(other.changed, changed) &&
      mapEquals(other.places, places) &&
      setEquals(other.resolvedBases, resolvedBases) &&
      other.box == box &&
      other.ask == ask &&
      other.gitHubSeenAt == gitHubSeenAt;

  @override
  int get hashCode => Object.hash(
    head,
    seenHead,
    seenAt,
    Object.hashAll(seen),
    Object.hashAllUnordered(marked),
    Object.hashAllUnordered(parts),
    Object.hashAll(since),
    Object.hashAllUnordered(notOnGitHub),
    Object.hashAll(files),
    Object.hashAll(commits),
    Object.hashAllUnordered(changed),
    Object.hashAllUnordered(places.entries.map((at) => (at.key, at.value))),
    Object.hashAllUnordered(resolvedBases),
    box,
    ask,
    gitHubSeenAt,
  );

  /// It with the changes [marked] whole and the [parts] marked, and its
  /// [files]' and [commits]' rows as those marks leave them.
  ReviewState withMarks({
    required Set<String> marked,
    required Set<String> parts,
    required ReviewRows files,
    required ReviewRows commits,
  }) => ReviewState(
    head: head,
    seenHead: seenHead,
    seenAt: seenAt,
    seen: seen,
    marked: Set.unmodifiable(marked),
    parts: Set.unmodifiable(parts),
    since: since,
    notOnGitHub: notOnGitHub,
    files: files,
    commits: commits,
    changed: changed,
    places: places,
    resolvedBases: resolvedBases,
    box: box,
    ask: ask,
    gitHubSeenAt: gitHubSeenAt,
  );

  /// Whether [note]'s lines changed since its commit, as its card says:
  /// outdated where it's placed, else as the server said it changed.
  bool changedSince(String note) => switch (places[note]) {
    (path: null, side: _) => true,
    _? => false,
    null => changed.contains(note),
  };

  /// Whether [note] is outdated (S284): its lines changed since its
  /// commit, or its file left, so that it stands on no lines now.
  bool outdated(String note) => switch (places[note]) {
    (path: null, side: _) => true,
    _ => false,
  };
}

/// Where a review's note on lines stands now (S284): its file and lines at
/// [side]'s end, as a note's path names them, as `lib/picker.dart:42-43`;
/// none once it's outdated, its lines as they were staying its note's.
typedef ReviewNotePlace = ({String? path, CodeSide side});

/// What a review's head says of it, as its card in the chat and its bar
/// draw it: what it reads, its title and branch, its head, and how many
/// folders, files, units and commits it holds.
abstract interface class ReviewHead {
  ReviewSource get source;
  String? get title;
  String get branch;
  String get baseBranch;
  String get head;
  int get folderCount;

  /// Its files but generated code's (S160).
  int get fileCount;
  int get unitCount;
  int get commitCount;

  /// Whether it is a chat's work in its folders (S130).
  bool get ofWork;

  /// Whether it is a coordinator's team's work (S131).
  bool get ofTeam;
}

/// How many files a review changes, and the lines they add and remove.
typedef ReviewSize = ({int files, int added, int removed});

/// A review's head as a chat's model holds it for its card (S154), read
/// without opening the review.
@immutable
class ChatReview implements ReviewHead {
  const ChatReview({
    required this.source,
    this.title,
    required this.branch,
    required this.baseBranch,
    required this.head,
    this.folderCount = 0,
    this.fileCount = 0,
    this.unitCount = 0,
    this.commitCount = 0,
    this.size,
    this.group,
    this.pull,
  });

  /// What a card draws of [review], as the server's model of a chat holds it.
  ChatReview.of(ReviewHead review)
    : this(
        source: review.source,
        title: review.title,
        branch: review.branch,
        baseBranch: review.baseBranch,
        head: review.head,
        folderCount: review.folderCount,
        fileCount: review.fileCount,
        unitCount: review.unitCount,
        commitCount: review.commitCount,
      );

  @override
  final ReviewSource source;
  @override
  final String? title;
  @override
  final String branch;
  @override
  final String baseBranch;
  @override
  final String head;
  @override
  final int folderCount;
  @override
  final int fileCount;
  @override
  final int unitCount;
  @override
  final int commitCount;

  /// How much it changes, its generated files left out, as its row in Work says
  /// it (S1022), which stands as it was once it closed; null before its code is
  /// read, and from a server before S1022.
  final ReviewSize? size;

  /// The group its row stands in in Work (S1022), so that its card and its row
  /// never disagree on whether you've read its changes; null from a server that
  /// says none.
  final ReviewGroup? group;

  /// Its pull request; null for a review of none, before GitHub is read, and
  /// from a server before S1022.
  final ReviewPull? pull;

  @override
  bool get ofWork => source == ReviewSource.branch && folderCount > 0;

  @override
  bool get ofTeam => source == ReviewSource.team;
}

/// A review as its page draws it: what it reads, the commits its changes run
/// between, its files and commits, and where it stands.
@immutable
class Review implements ReviewHead {
  const Review({
    required this.page,
    required this.branch,
    required this.baseBranch,
    required this.base,
    required this.head,
    required this.state,
    this.source = ReviewSource.branch,
    this.url,
    this.title,
    this.files = const [],
    List<ReviewFile>? listed,
    this.commits = const [],
    this.code = const {},
    this.texts = const {},
    this.textsFailed = const {},
    this.folders = const [],
    this.units = const [],
    this.pushes = const [],
    this.path,
    this.wslDistro,
    this.linesFailed = const {},
    this.lensesFailed = const {},
    this.written = ReviewWritten.none,
    this.github,
    this.checks,
    this.pullStanding,
    this.closes,
    this.closed,
    this.scope,
  }) : listed = listed ?? files;

  final PageId page;

  /// Who wrote its files' lines that came bare, as their commits came after
  /// them (S517; [withChangesOf], [withCommitsOf]): what [writerOf] gives a
  /// line.
  final ReviewWritten written;

  /// The unit a team's review is narrowed to (A297; review.md, *A unit
  /// scopes the review*), by its key ([ReviewUnit.key]), as [scopedTo]
  /// narrows it; null for the whole review.
  final String? scope;

  /// How it closed (S291; review/p7 A), as its page's thread says
  /// ([reviewCloseIn]): it keeps its threads, not its code ([closedAs]);
  /// null while it's open.
  final ReviewClose? closed;

  /// A PR's own parts (S258): its Conversation, GitHub's threads on its
  /// lines and your review begun on GitHub, as gh last read them; none
  /// before a read, and for a review of no PR.
  final ReviewGitHub? github;

  /// A PR's checks (S698), as the server last read them; none before a read,
  /// for a review of no PR, and from a server that reads none.
  final ReviewChecks? checks;

  /// How its PR stands on GitHub (S1006): its state, who's in its review and
  /// what GitHub lets you do to it, a closed review's too; none before it's
  /// read, for a review of no PR, and from a server that doesn't say.
  final PullStanding? pullStanding;

  /// The issues a PR closes (A770), in the order its description names them,
  /// as its row in Pull requests has them; null for none, as before its
  /// description is read, for a review of no PR, and from a server that
  /// doesn't tell them.
  final List<PullRequestIssue>? closes;

  /// Why the lines of each of its files whose reading failed couldn't be
  /// read (S224), by its path; and each commit's lens's, by its key: each
  /// asked again as it next shows.
  final Map<String, Object> linesFailed;
  final Map<String, Object> lensesFailed;

  /// The force pushes its folders took (S200), oldest first, each with
  /// the commits it replaced, as History draws them.
  final List<ReviewPush> pushes;
  @override
  final ReviewSource source;

  /// Where its code lives on disk (S184), which Open in VS Code opens its
  /// files in: the full path its files' paths run from, a chat's or a
  /// team's folder, or a PR's worktree at its head; and WSL's distro the
  /// server runs in, which VS Code reaches that path through. None for a
  /// folder not on disk, or outside WSL.
  final String? path;
  final String? wslDistro;

  /// A chat's work's folders (S130), the one it started in first, each a
  /// group of its list; a team's (S131), what landed on its coordinator's
  /// branch, key empty, then each unit's, keyed by its name; none for a
  /// PR's.
  final List<ReviewFolder> folders;

  /// A team's units (S131), each with a patch and not landed, in the order
  /// they were added: the Units key's rows.
  final List<ReviewUnit> units;

  /// Whether it is a chat's work in its folders (S130; review.md, *Round
  /// 3*), as its list, its bar and its line in the chat say.
  @override
  bool get ofWork => source == ReviewSource.branch && folders.isNotEmpty;

  @override
  int get folderCount => folders.length;

  /// Its files but generated code's, which stand apart (S160).
  @override
  int get fileCount => files.where((file) => !file.generated).length;

  @override
  int get unitCount => units.length;

  @override
  int get commitCount => commits.length;

  /// Whether it is a coordinator's team's work (S131), by its units.
  @override
  bool get ofTeam => source == ReviewSource.team;

  /// Its unit keyed [key]; null for none.
  ReviewUnit? unitOf(String key) =>
      units.where((unit) => unit.key == key).firstOrNull;

  /// Unit [name]'s land, as a commit it landed records it (S199): a unit
  /// that landed leaves its team's Units ([units]), and its commits keep
  /// its name and round; none for a unit no commit of it landed.
  CodeLanded? landOf(String name) {
    for (final commit in commits) {
      for (final landed in commit.landed) {
        if (landed.unit == name) return landed;
      }
    }
    return null;
  }

  /// A team's commits that landed on its coordinator's branch beyond its
  /// default branch, Landed since main's (S131): its folder's keyed empty;
  /// none for another review.
  List<ReviewCommit> get landed => [
    if (ofTeam)
      for (final commit in commits)
        if (commit.folderKey.isEmpty && !commit.uncommitted) commit,
  ];

  /// A PR's URL and title; null for a chat's branch.
  final String? url;
  @override
  final String? title;

  /// The branch it follows, and the one it's against.
  @override
  final String branch;
  @override
  final String baseBranch;

  /// Where its changes start and the commit its branch is at.
  final String base;
  @override
  final String head;

  /// Where it stands as a whole (A196): its head, then where each of its
  /// folders runs to ([ReviewFolder.at]) by its key, a team's units'
  /// among them, so that a commit in any of them, or what isn't committed
  /// changing there, moves it.
  String get version => [
    head,
    for (final folder in folders) '${folder.key}@${folder.at}',
  ].join(' ');

  /// The head drawn of each of its folders and units, by its key, what isn't
  /// committed there with it: what a Seen of it says it saw (S830). Its own
  /// [head], keyed empty, for one that lists none: in one that does, [head] is
  /// its first folder's, which needn't be the one the chat started in.
  Map<String, String> get heads => folders.isEmpty
      ? {'': head}
      : {for (final folder in folders) folder.key: folder.at};

  final List<ReviewFile> files;

  /// Its [files] as they were listed, before the lines of any came: what a
  /// list of them reads, which a file's lines, read as it shows, never move
  /// (A462).
  final List<ReviewFile> listed;

  /// Its commits, oldest first.
  final List<ReviewCommit> commits;
  final ReviewState state;

  /// Its files' code as their languages' servers read it at its base and
  /// head, by their paths, as each comes (A102); a file of no language, or
  /// one not read yet, has none.
  final Map<String, ReviewFileCode> code;

  /// Its files' texts by their blobs ([ReviewFile.oldBlob],
  /// [ReviewFile.newBlob]), each as its lines, as each file's come once
  /// it's shown (S172): what its folds and definitions open from, before
  /// their colours.
  final Map<String, List<String>> texts;

  /// The blobs whose texts were asked and couldn't be read, or that the server
  /// has none for: each asked again as its file next shows.
  final Set<String> textsFailed;

  /// Whether the text of [file] at [side] couldn't be read ([textsFailed]).
  bool textFailed(ReviewFile file, CodeSide side) =>
      textsFailed.contains(file.blobAt(side));

  /// It with the texts of [blobs] said to have failed.
  Review withTextsFailed(Iterable<String> blobs) {
    final failed = {
      ...textsFailed,
      for (final blob in blobs)
        if (!texts.containsKey(blob)) blob,
    };
    return failed.length == textsFailed.length
        ? this
        : _with(textsFailed: Set.unmodifiable(failed));
  }

  /// The lines of [file] at [side], from its first, as its text came;
  /// none while it hasn't.
  List<String>? linesAt(ReviewFile file, CodeSide side) =>
      switch (file.blobAt(side)) {
        final blob? => texts[blob],
        null => null,
      };

  /// It with [read], texts by their blobs, those of its files' ends alone,
  /// each as a file's lines, its last line break adding none after it
  /// ([fileLinesOf]): a text's blob is its evidence, so a text for a blob
  /// none of its files names now is kept nowhere.
  Review withTexts(Map<String, String> read) {
    final named = {
      for (final file in files) ...[?file.oldBlob, ?file.newBlob],
    };
    final kept = {
      for (final MapEntry(key: blob, value: text) in read.entries)
        if (named.contains(blob) && !texts.containsKey(blob))
          blob: List<String>.unmodifiable(fileLinesOf(text)),
    };
    if (kept.isEmpty) return this;
    return _with(
      texts: Map.unmodifiable({...texts, ...kept}),
      textsFailed: textsFailed.any(kept.containsKey)
          ? Set.unmodifiable(textsFailed.difference(kept.keys.toSet()))
          : null,
    );
  }

  /// It with what's given in place of its own.
  Review _with({
    ReviewState? state,
    Map<String, ReviewFileCode>? code,
    Map<String, List<String>>? texts,
    Set<String>? textsFailed,
    List<ReviewFile>? files,
    List<ReviewFile>? listed,
    List<ReviewCommit>? commits,
    List<ReviewFolder>? folders,
    List<ReviewUnit>? units,
    Map<String, Object>? linesFailed,
    Map<String, Object>? lensesFailed,
    ReviewWritten? written,
    ReviewGitHub? github,
    ReviewChecks? checks,
    PullStanding? pullStanding,
    List<PullRequestIssue>? closes,
  }) => Review(
    page: page,
    source: source,
    url: url,
    title: title,
    branch: branch,
    baseBranch: baseBranch,
    base: base,
    head: head,
    files: files ?? this.files,
    listed: listed ?? this.listed,
    commits: commits ?? this.commits,
    state: state ?? this.state,
    code: code ?? this.code,
    texts: texts ?? this.texts,
    textsFailed: textsFailed ?? this.textsFailed,
    folders: folders ?? this.folders,
    units: units ?? this.units,
    pushes: pushes,
    path: path,
    wslDistro: wslDistro,
    linesFailed: linesFailed ?? this.linesFailed,
    lensesFailed: lensesFailed ?? this.lensesFailed,
    written: written ?? this.written,
    github: github ?? this.github,
    checks: checks ?? this.checks,
    pullStanding: pullStanding ?? this.pullStanding,
    closes: closes ?? this.closes,
    closed: closed,
    scope: scope,
  );

  /// It closed as [how] says (S291; review/p7 A: "A closed review keeps its
  /// threads, not its code"): its threads alone, as the server reads a
  /// closed one, each note outdated, its lines as its note keeps them
  /// (L294), whatever it read of its code before: no file, no commit, no
  /// code, no unit and nothing since your review, so nothing reads its
  /// code; nor its PR's own parts, which stay on GitHub, but how it stands
  /// there.
  Review closedAs(ReviewClose how) => Review(
    page: page,
    source: source,
    url: url,
    title: title,
    branch: branch,
    baseBranch: baseBranch,
    base: base,
    head: head,
    state: ReviewState(
      head: state.head,
      seenHead: state.seenHead,
      seenAt: state.seenAt,
      places: Map.unmodifiable({
        for (final MapEntry(key: note, value: place) in state.places.entries)
          note: (path: null, side: place.side),
      }),
      box: state.box,
      ask: state.ask,
      gitHubSeenAt: state.gitHubSeenAt,
    ),
    pullStanding: pullStanding,
    closed: how,
  );

  /// It narrowed to its unit keyed [unit] (A297; review.md, *A unit scopes
  /// the review*: "The code, the counts, Files, Threads and Commits then
  /// hold its own alone"): that unit's files, commits, folder and pushes,
  /// the rows and flags of its state that are theirs, and the commits since
  /// your review that are its own, its [scope] saying which. Itself for a
  /// review of no team, a closed one, which holds no code, or a unit it
  /// doesn't hold, as one that landed.
  Review scopedTo(String unit) {
    if (!ofTeam || closed != null || unitOf(unit) == null) return this;
    List<ReviewFile> filesOf(List<ReviewFile> files) => _scoped(
      files,
      unit,
      () => [
        for (final file in files)
          if (file.folderKey == unit) file,
      ],
    );
    final listed = filesOf(this.listed);
    final commits = _scoped(
      this.commits,
      unit,
      () => [
        for (final commit in this.commits)
          if (commit.folderKey == unit) commit,
      ],
    );
    return Review(
      page: page,
      source: source,
      url: url,
      title: title,
      branch: branch,
      baseBranch: baseBranch,
      base: base,
      head: head,
      files: filesOf(files),
      listed: listed,
      commits: commits,
      state: _scopedState(unit, listed, commits),
      code: code,
      texts: texts,
      textsFailed: textsFailed,
      folders: _scoped(
        folders,
        unit,
        () => [
          for (final folder in folders)
            if (folder.key == unit) folder,
        ],
      ),
      units: _scoped(
        units,
        unit,
        () => [
          for (final each in units)
            if (each.key == unit) each,
        ],
      ),
      pushes: _scoped(
        pushes,
        unit,
        () => [
          for (final push in pushes)
            if (push.folderKey == unit) push,
        ],
      ),
      path: path,
      wslDistro: wslDistro,
      linesFailed: linesFailed,
      lensesFailed: lensesFailed,
      written: written,
      github: github,
      checks: checks,
      scope: unit,
    );
  }

  /// Each list a scope narrowed, by the list it narrowed, with the unit it
  /// narrowed to: the same list narrowed to the same unit is the list it
  /// gave, so a review that changed only its colours, whose files,
  /// commits, state, folders, units and pushes are the lists they were,
  /// narrows to the lists it narrowed to, and what reads them by identity
  /// builds nothing again (A297). An entry goes with its list.
  static final _narrowed = Expando<(String, Object)>('narrowed');

  /// [all] narrowed to [unit], as [pick] narrows it: the list it gave
  /// before for the same [all] and [unit] ([_narrowed]).
  static List<T> _scoped<T>(List<T> all, String unit, List<T> Function() pick) {
    if (_narrowed[all] case (final was, final List<T> list) when was == unit) {
      return list;
    }
    final list = List<T>.unmodifiable(pick());
    _narrowed[all] = (unit, list);
    return list;
  }

  /// Its [state] narrowed to [unit], whose files, as [listed], and [commits]
  /// are those given: the rows and flags of its state that are theirs, and the
  /// commits since your review that are its own; the one it gave before
  /// for the same state, unit, files and commits ([_narrowed]).
  ReviewState _scopedState(
    String unit,
    List<ReviewFile> listed,
    List<ReviewCommit> commits,
  ) {
    if (_narrowed[state]
        case (
          final was,
          (
            final List<ReviewFile> listedWere,
            final List<ReviewCommit> commitsWere,
            final ReviewState narrowed,
          ),
        )
        when was == unit &&
            identical(listedWere, listed) &&
            identical(commitsWere, commits)) {
      return narrowed;
    }
    final paths = {for (final file in listed) file.path};
    final keys = {for (final commit in commits) commit.key};
    final narrowed = ReviewState(
      head: state.head,
      seenHead: state.seenHead,
      seenAt: state.seenAt,
      seen: List.unmodifiable([
        for (final seen in state.seen)
          if (seen.folderKey == unit) seen,
      ]),
      marked: state.marked,
      parts: state.parts,
      since: List.unmodifiable([
        for (final key in state.since)
          if (keys.contains(key)) key,
      ]),
      notOnGitHub: state.notOnGitHub,
      files: List.unmodifiable([
        for (final row in state.files)
          if (paths.contains(row.key)) row,
      ]),
      commits: List.unmodifiable([
        for (final row in state.commits)
          if (keys.contains(row.key)) row,
      ]),
      changed: state.changed,
      places: state.places,
      resolvedBases: state.resolvedBases,
      box: state.box,
      ask: state.ask,
      gitHubSeenAt: state.gitHubSeenAt,
    );
    _narrowed[state] = (unit, (listed, commits, narrowed));
    return narrowed;
  }

  /// Whether a note on [path] is on its [scope]'s lines (A297): under its
  /// unit's folder, as a unit's files' paths start with its key; every
  /// note is while it's whole.
  bool holdsNoteOn(String path) => scope == null || path.startsWith('$scope/');

  /// It where [state] stands, as a move of its state tells.
  Review standing(ReviewState state) => _with(state: state);

  /// It with your marks on [changes], by their ids, or with [marked] false
  /// taken back, as the server makes it (S115): with the changes that make
  /// the same change as one of them, wherever they stand (S201), and each
  /// row of a file or a commit that holds one counted again, one that waits
  /// on you staying so ([reviewRowOf]). Given [parts], the parts marked
  /// through tests' marks stand as it says ([ReviewTestFile.markedThrough]),
  /// but for those of a change marked whole; else those of a change taken
  /// back go with it (S518). What the server tells next says the same.
  Review marking(
    Iterable<String> changes, {
    required bool marked,
    Set<String>? parts,
  }) {
    final asked = changes.toSet();
    final all = [for (final file in files) ...file.changes];
    final same = {
      for (final change in all)
        if (asked.contains(change.id)) ?change.same,
    };
    final named = {
      ...asked,
      for (final change in all)
        if (same.contains(change.same)) change.id,
    };
    final marks = marked
        ? {...state.marked, ...named}
        : state.marked.difference(named);
    final generated = generatedChangesOf(files);
    ReviewRow counted(ReviewRow row, List<String> of, {bool file = false}) =>
        reviewRowOf(
          row.key,
          of,
          marked: marks,
          generated: generated,
          waits: row.group == ReviewGroup.waitingOnYou,
          generatedFile: file,
        );
    return standing(
      state.withMarks(
        marked: marks,
        parts: {
          for (final part in parts ?? state.parts)
            if (part.substring(0, part.indexOf('@')) case final change
                when !marks.contains(change) &&
                    (parts != null || !named.contains(change)))
              part,
        },
        files: state.files.withRows([
          for (final file in files)
            if (file.changes.any((change) => named.contains(change.id)))
              if (state.files.rowOf(file.path) case final row?)
                counted(row, [
                  for (final change in file.changes) change.id,
                ], file: file.generated),
        ]),
        commits: state.commits.withRows([
          for (final commit in commits)
            if (commit.changes case final lens? when lens.any(named.contains))
              if (state.commits.rowOf(commit.key) case final row?)
                counted(row, lens),
        ]),
      ),
    );
  }

  /// It with your mark on commit [key], or with [marked] false taken back,
  /// as [marking] makes it of the changes it wrote lines in; its row alone
  /// while its lens isn't read (S224), which the server reads as it takes
  /// the mark, and tells then.
  Review markingCommit(String key, {required bool marked}) {
    final commit = commitOf(key);
    if (commit?.changes case final changes?) {
      return marking(changes, marked: marked);
    }
    final row = commit == null ? null : state.commits.rowOf(commit.key);
    if (row == null || row.group == ReviewGroup.waitingOnYou) return this;
    return standing(
      state.withMarks(
        marked: state.marked,
        parts: state.parts,
        files: state.files,
        commits: state.commits.withRows([
          ReviewRow(
            key: row.key,
            group: marked ? ReviewGroup.reviewed : ReviewGroup.toReview,
            changes: row.changes,
            marked: row.marked,
          ),
        ]),
      ),
    );
  }

  /// Whether each of [changes] it still holds stands [marked] whole, or
  /// none of them does with [marked] false: a new head holds none of a
  /// change it moved, which nothing is left to mark in.
  bool marksStand(Iterable<String> changes, {required bool marked}) {
    final asked = changes.toSet();
    return files.every(
      (file) => file.changes.every(
        (change) =>
            !asked.contains(change.id) ||
            state.marked.contains(change.id) == marked,
      ),
    );
  }

  /// Whether commit [key] stands [marked], as [marksStand] says it of its
  /// changes, or by its row's group while its lens isn't read; one it no
  /// longer holds does.
  bool commitMarkStands(String key, {required bool marked}) {
    final commit = commitOf(key);
    if (commit == null) return true;
    if (commit.changes case final changes?) {
      return marksStand(changes, marked: marked);
    }
    final row = state.commits.rowOf(commit.key);
    return row == null || (row.group == ReviewGroup.reviewed) == marked;
  }

  /// It with its PR's own parts as gh read them again, [github], as a
  /// `github` event tells (S258); as it is for none, as a new head's event
  /// carries none.
  Review withGitHub(ReviewGitHub? github) =>
      github == null || github == this.github ? this : _with(github: github);

  /// It with its PR's [checks] whole, as a snapshot or a `checks` event
  /// tells them (S698); as it is for none, as a new head's event carries
  /// none.
  Review withChecks(ReviewChecks? checks) =>
      checks == null || checks == this.checks ? this : _with(checks: checks);

  /// It with how its PR stands on GitHub, [standing], as a snapshot or a
  /// `standing` event tells it whole (S1006); as it is for none, as a new
  /// head's event carries none.
  Review withPullStanding(PullStanding? standing) =>
      standing == null || standing == pullStanding
      ? this
      : _with(pullStanding: standing);

  /// It with what moved of its PR's checks, as a `checksMoved` event tells
  /// it (S698); as it is before they're told whole.
  Review withChecksMoved(ReviewChecksMove move) =>
      withChecks(checks?.moved(move));

  /// It with the issues its PR [closes] whole, as a snapshot or a `closes`
  /// event tells them (S980); as it is for null, as a new head's event
  /// carries none.
  Review withCloses(List<PullRequestIssue>? closes) =>
      closes == null || listEquals(closes, this.closes)
      ? this
      : _with(closes: closes);

  /// The repository on GitHub it's a pull request of, as `owner/name`, by its
  /// address; null for a review of none.
  String? get repository => switch (Uri.tryParse(url ?? '')?.pathSegments) {
    [final owner, final name, 'pull', _, ...] => '$owner/$name',
    _ => null,
  };

  /// Whether it is a PR's, whose own parts Conversation and Post review
  /// show (S258).
  bool get ofPull => source == ReviewSource.pr;

  /// The pull request it's of, as its page on GitHub names it, by its
  /// repository, `acme/rocket-sled`, and its number; null for a review of none.
  ({String repository, int number})? get pull {
    final at = RegExp(
      r'^https?://[^/]+/([^/]+/[^/]+)/pull/(\d+)',
    ).firstMatch(url ?? '');
    return at == null ? null : (repository: at[1]!, number: int.parse(at[2]!));
  }

  /// It with its file at [path]'s [read] code, as a `code` event tells.
  Review withCode(String path, ReviewFileCode read) =>
      _with(code: Map.unmodifiable({...code, path: read}));

  /// It with none of its files' code as their languages' servers read it,
  /// while its packages wait for your word (S961).
  Review get withoutCode => code.isEmpty ? this : _with(code: const {});

  /// It with [read], its file's changes with their lines and commits, as
  /// they're read once it shows (S224): kept only while they're read at
  /// its file's ends and are its changes, by their ids in order, and its
  /// lines aren't in already. A folded file's are its fold's, which the
  /// code that opens it holds. Read [bare] (S517), with none of their
  /// commits, which come after them ([withCommitsOf]): until then, who
  /// wrote them isn't known ([ReviewWritten.coming]).
  Review withChangesOf(ReviewChangesRead read, {bool bare = false}) {
    final at = files.indexWhere((file) => file.path == read.path);
    if (at < 0) return this;
    final file = files[at];
    if (file.folded ||
        file.linesIn ||
        endsOf(read.path) != (base: read.base, head: read.head) ||
        !_sameChanges(file.changes, read.changes)) {
      return this;
    }
    return _with(
      files: List.unmodifiable([
        ...files.take(at),
        file.withChanges(read.changes),
        ...files.skip(at + 1),
      ]),
      linesFailed: linesFailed.containsKey(read.path)
          ? Map.unmodifiable({...linesFailed}..remove(read.path))
          : null,
      written: bare ? written.comingTo(read.path) : null,
    );
  }

  /// It with [read], the commits that wrote its file's changes, as they're
  /// read once its lines came bare (S517; review.md, *Code first*): kept
  /// beside its file's lines, which stand as they are ([written]), only
  /// while its lines are in and are what they were read for: at its file's
  /// ends, its changes by their ids in order, each with as many lines.
  Review withCommitsOf(ReviewCommitsRead read) {
    final file = fileAt(read.path);
    if (file == null ||
        file.folded ||
        !file.linesIn ||
        endsOf(read.path) != (base: read.base, head: read.head)) {
      return this;
    }
    final lines = writersOf(file.changes, read);
    if (lines == null) return this;
    return _with(written: written.cameTo(read.path, lines));
  }

  /// The commits [read] says wrote [changes]' lines, by their numbers
  /// ([ReviewWriters]), a file's changes in the review or a folded file's
  /// opened (S517); null when they aren't [read]'s, by their ids in order,
  /// each with as many lines.
  static ReviewWriters? writersOf(
    List<ReviewChange> changes,
    ReviewCommitsRead read,
  ) {
    if (changes.length != read.changes.length) return null;
    final writers = <(int?, int?), String>{};
    for (final (at, change) in changes.indexed) {
      final written = read.changes[at];
      if (written.id != change.id ||
          written.lines.length != change.lines.length) {
        return null;
      }
      for (final (at, line) in change.lines.indexed) {
        if (written.lines[at] case final commit?) {
          writers[(line.oldLine, line.newLine)] = commit;
        }
      }
    }
    return Map.unmodifiable(writers);
  }

  /// The commit that wrote [line] of its [file], or removed it: its own, as
  /// a review read whole gives it, else as its file's commits came after
  /// its lines ([writers]; S517); null for a line around a change, and
  /// while they haven't come.
  String? writerOf(ReviewFile file, ReviewLine line) => written.of(file, line);

  /// It with why the lines of its file at [path] couldn't be read, [error],
  /// or, with none, as they're asked again (S224).
  Review withLinesFailed(String path, Object? error) {
    if (error == null && !linesFailed.containsKey(path)) return this;
    return _with(
      linesFailed: Map.unmodifiable(
        error == null
            ? ({...linesFailed}..remove(path))
            : {...linesFailed, path: error},
      ),
    );
  }

  /// It with why the lenses of its commits keyed [keys] couldn't be read,
  /// [error], or, with none, as they're asked again (S224).
  Review withLensesFailed(Iterable<String> keys, Object? error) {
    final failed = {...lensesFailed};
    for (final key in keys) {
      if (error == null) {
        failed.remove(key);
      } else {
        failed[key] = error;
      }
    }
    if (mapEquals(failed, lensesFailed)) return this;
    return _with(lensesFailed: Map.unmodifiable(failed));
  }

  /// It with [read], its commits' lenses as they're read (S224): each kept
  /// only while it's read at its commit's folder's ends and its commit's
  /// lens isn't in already.
  Review withLenses(Iterable<ReviewLensRead> read) {
    final byKey = {for (final lens in read) lens.commit: lens};
    var changed = false;
    final given = <ReviewCommit>[];
    for (final commit in commits) {
      final lens = byKey[commit.key];
      if (lens == null ||
          commit.changes != null ||
          _endsOfFolder(commit.folderKey) !=
              (base: lens.base, head: lens.head)) {
        given.add(commit);
        continue;
      }
      changed = true;
      given.add(commit.withLens(lens.changes));
    }
    if (!changed) return this;
    return _with(
      commits: List.unmodifiable(given),
      lensesFailed: Map.unmodifiable({
        for (final MapEntry(:key, :value) in lensesFailed.entries)
          if (!byKey.containsKey(key)) key: value,
      }),
    );
  }

  /// Whether [had] and [read] are the same changes, by their ids in order.
  static bool _sameChanges(List<ReviewChange> had, List<ReviewChange> read) =>
      had.length == read.length &&
      [
        for (final (at, change) in had.indexed) change.id == read[at].id,
      ].every((same) => same);

  /// The commits the changes of folder [key] run between, as [endsOf]
  /// gives a file's: its own in a chat's work, else the review's.
  ({String base, String head}) _endsOfFolder(String key) {
    final folder = folders.where((folder) => folder.key == key).firstOrNull;
    return folder == null
        ? (base: base, head: head)
        : (base: folder.base, head: folder.at);
  }

  /// It with each of [before]'s files it holds the same in its place, and
  /// [before]'s list of them while it holds them all: each snapshot and
  /// head the server sends brings its files anew, and what the window
  /// keeps by a file, as the colours its grammar read ([ChangesGrammar])
  /// and the rows drawn of its lines, stands for the same file in the next
  /// (A211). Its files as [listed], the same (A462), and its commits, its
  /// folders and its units, each [before]'s list while it holds the same: a
  /// review told whole again as it was shows nothing by itself, and its lists,
  /// come with the next file's lines, would make every row anew. Sent with
  /// [sent], the review [before] was made from, as a file's code comes with
  /// the lists the server kept, it takes [before]'s at once, compared already.
  Review keepingFilesOf(Review? before, {Review? sent}) {
    if (before == null || identical(before, this)) return this;
    return _with(
      files: _keeping(files, before.files, sent: sent?.files),
      listed: _keeping(listed, before.listed, sent: sent?.listed),
      commits: _sameAs(commits, before.commits, sent: sent?.commits),
      folders: _sameAs(folders, before.folders, sent: sent?.folders),
      units: _sameAs(units, before.units, sent: sent?.units),
    );
  }

  /// [before] while [list] holds the same, else [list] ([keepingFilesOf]).
  static List<T> _sameAs<T>(List<T> list, List<T> before, {List<T>? sent}) =>
      identical(list, sent) || listEquals(list, before) ? before : list;

  /// [files] with each of [before] they hold the same in its place, or
  /// [before] itself ([keepingFilesOf]).
  static List<ReviewFile> _keeping(
    List<ReviewFile> files,
    List<ReviewFile> before, {
    List<ReviewFile>? sent,
  }) {
    if (identical(files, sent)) return before;
    final had = {for (final file in before) file.path: file};
    var kept = false;
    final keeping = <ReviewFile>[];
    for (final file in files) {
      final was = had[file.path];
      if (was != null && !identical(was, file) && was == file) {
        kept = true;
        keeping.add(was);
      } else {
        keeping.add(file);
      }
    }
    if (!kept) return files;
    // All of them, in the same order, as the list before them.
    final all =
        keeping.length == before.length &&
        [
          for (final (at, file) in keeping.indexed) identical(file, before[at]),
        ].every((same) => same);
    return all ? before : List.unmodifiable(keeping);
  }

  /// It, read again, with the code [before] had while its base and head
  /// are the same, as a snapshot after a drop gives it, and the texts it
  /// had of the blobs its files still name; and the changes' lines and the
  /// commits' lenses [before] had read (S224), each while its ends are the
  /// same, a file's while its changes are.
  ///
  /// In a chat's work, a file's code is kept while its own folder's base
  /// and end are the same ([endsOf]).
  ///
  /// Moved from [told], the review as the server told it at the head
  /// before, by what moved since (S665), it keeps the lines of each file
  /// that didn't, and who wrote them, whatever its ends: the very file the
  /// one [before] held was read for, at the same blobs, of the same commits,
  /// it stays the one the window holds.
  Review keepingCodeOf(Review? before, {Review? told}) {
    if (before == null) return this;
    return _keepingReadsOf(before, told)._keepingCodeOf(before);
  }

  /// It with the changes' lines and the commits' lenses [before] had read
  /// (S224), as [keepingCodeOf] keeps them.
  Review _keepingReadsOf(Review before, Review? told) {
    final read = {
      for (final file in before.files)
        if (file.linesIn && !file.folded) file.path: file,
    };
    if (read.isEmpty) return _keepingLensesOf(before);
    // Those of them the server told once, at both heads.
    final once = {
      for (final file in told?.files ?? const <ReviewFile>[])
        if (read.containsKey(file.path)) file.path: file,
    };
    final files = [...this.files];
    var written = this.written;
    var kept = false;
    for (final (at, file) in files.indexed) {
      final had = read[file.path];
      if (had == null || file.folded || file.linesIn) continue;
      if (identical(once[file.path], file)) {
        files[at] = had;
      } else if (before._endsOfFolder(had.folderKey) ==
              _endsOfFolder(file.folderKey) &&
          _sameChanges(file.changes, had.changes)) {
        files[at] = file.withChanges(had.changes);
      } else {
        continue;
      }
      kept = true;
      // Who wrote them with them (S517), as their commits came after them,
      // or are coming.
      if (before.written.lines[file.path] case final writers?) {
        written = written.cameTo(file.path, writers);
      } else if (before.written.coming.contains(file.path)) {
        written = written.comingTo(file.path);
      }
    }
    return (kept
            ? _with(files: List.unmodifiable(files), written: written)
            : this)
        ._keepingLensesOf(before);
  }

  /// It with its commits' lenses [before] had read, each while its folder's
  /// ends are the same.
  Review _keepingLensesOf(Review before) => withLenses([
    for (final commit in before.commits)
      if (commit.changes case final changes?)
        (
          commit: commit.key,
          base: before._endsOfFolder(commit.folderKey).base,
          head: before._endsOfFolder(commit.folderKey).head,
          changes: changes,
        ),
  ]);

  /// It with the code and the texts [before] had, as [keepingCodeOf] keeps
  /// them.
  Review _keepingCodeOf(Review before) {
    if (before.code.isEmpty &&
        before.texts.isEmpty &&
        before.textsFailed.isEmpty) {
      return this;
    }
    final kept = {
      for (final MapEntry(key: path, value: read) in before.code.entries)
        if (before.endsOf(path) == endsOf(path)) path: read,
    };
    final named = {
      for (final file in files) ...[?file.oldBlob, ?file.newBlob],
    };
    final keptTexts = {
      for (final MapEntry(key: blob, value: lines) in before.texts.entries)
        if (named.contains(blob)) blob: lines,
    };
    final failed = before.textsFailed.intersection(named);
    if (kept.isEmpty && keptTexts.isEmpty && failed.isEmpty) return this;
    return _with(
      textsFailed: failed.isEmpty ? null : Set.unmodifiable(failed),
      code: kept.isEmpty ? null : Map.unmodifiable(kept),
      texts: keptTexts.isEmpty ? null : Map.unmodifiable(keptTexts),
    );
  }

  /// The commits the changes of its file at [path] run between, by its
  /// path at the head or, a renamed one's, at the base: its folder's base
  /// and where it runs to ([ReviewFolder.at]), in a chat's work (S130);
  /// else the review's own, as a PR's. What its lines, its code and your
  /// notes on it are read at.
  ({String base, String head}) endsOf(String path) {
    final key = files
        .where((file) => file.path == path || file.from == path)
        .firstOrNull
        ?.folderKey;
    final folder = key == null
        ? null
        : folders.where((folder) => folder.key == key).firstOrNull;
    return folder == null
        ? (base: base, head: head)
        : (base: folder.base, head: folder.at);
  }

  /// Its file at [path]; null for one it doesn't change.
  ReviewFile? fileAt(String path) =>
      files.where((file) => file.path == path).firstOrNull;

  /// Its file at [path], or the one a commit since renamed from it; null for
  /// neither.
  ReviewFile? fileNow(String path) =>
      fileAt(path) ?? files.where((file) => file.from == path).firstOrNull;

  /// The ids of its changes that make the same change as [change] (S201;
  /// [ReviewChange.same]), [change]'s among them, in its order; [change]'s
  /// alone for one made once.
  List<String> sameAs(ReviewChange change) => change.same == null
      ? [change.id]
      : [
          for (final file in files)
            for (final each in file.changes)
              if (each.same == change.same) each.id,
        ];

  /// Its commit named [key] ([ReviewCommit.id]), what isn't committed as it
  /// stands in this snapshot, else keyed so ([ReviewCommit.key]), else its
  /// first whose sha it is, as a commit's line in the chat names it; null
  /// for one it hasn't.
  ReviewCommit? commitOf(String key) =>
      commits.where((commit) => commit.id == key).firstOrNull ??
      commits.where((commit) => commit.key == key).firstOrNull ??
      commits.where((commit) => commit.sha == key).firstOrNull;

  @override
  bool operator ==(Object other) =>
      other is Review &&
      other.page == page &&
      other.source == source &&
      other.url == url &&
      other.title == title &&
      other.branch == branch &&
      other.baseBranch == baseBranch &&
      other.base == base &&
      other.head == head &&
      listEquals(other.files, files) &&
      listEquals(other.commits, commits) &&
      other.state == state &&
      mapEquals(other.code, code) &&
      setEquals(other.texts.keys.toSet(), texts.keys.toSet()) &&
      setEquals(other.textsFailed, textsFailed) &&
      listEquals(other.folders, folders) &&
      listEquals(other.units, units) &&
      other.path == path &&
      other.wslDistro == wslDistro &&
      setEquals(other.linesFailed.keys.toSet(), linesFailed.keys.toSet()) &&
      setEquals(other.lensesFailed.keys.toSet(), lensesFailed.keys.toSet()) &&
      other.written == written &&
      other.github == github &&
      other.checks == checks &&
      other.pullStanding == pullStanding &&
      listEquals(other.closes, closes) &&
      other.closed == closed &&
      other.scope == scope;

  @override
  int get hashCode => Object.hash(
    page,
    source,
    url,
    title,
    branch,
    baseBranch,
    base,
    head,
    Object.hashAll(files),
    Object.hashAll(commits),
    state,
    Object.hashAllUnordered(code.keys),
    Object.hash(
      Object.hashAllUnordered(texts.keys),
      Object.hashAllUnordered(textsFailed),
    ),
    Object.hashAll(folders),
    Object.hashAll(units),
    path,
    wslDistro,
    Object.hashAllUnordered(linesFailed.keys),
    Object.hashAllUnordered(lensesFailed.keys),
    Object.hash(
      written,
      github,
      checks,
      pullStanding,
      closes == null ? null : Object.hashAll(closes!),
      closed,
      scope,
    ),
  );
}

/// A review's note's path, `<file>:<first>` or `<file>:<first>-<last>`
/// ([reviewLinesOf]), read once.
final _linesPath = RegExp(r'^(.+):(\d+)(?:-(\d+))?$');

/// The file and the lines a review's note is on, by its [path], as
/// `lib/src/sync_streams.dart:58-60` or `lib/picker.dart:12` for one line;
/// null for a path that names none.
({String file, int first, int last})? reviewLinesOf(String path) {
  final match = _linesPath.firstMatch(path);
  if (match == null) return null;
  final first = int.parse(match[2]!);
  final last = int.tryParse(match[3] ?? '') ?? first;
  return (file: match[1]!, first: first, last: last < first ? first : last);
}

/// The path a review's note on [file]'s lines [first] to [last] goes as, as
/// the server keeps it.
String reviewPathOf(String file, int first, int last) =>
    first == last ? '$file:$first' : '$file:$first-$last';

/// Whether a review's note on [path] is on the review itself, for what
/// belongs to no line (review.md, round 4's *Note*; S206): on no lines,
/// no commit and no element.
bool onReviewItself(String path) => path == reviewItselfPath;

/// Whether a PR's review's note on [path] is your review's summary's
/// thread (S258), where Draft comment on your review asks for its summary:
/// on no lines, no commit and no element.
bool onReviewSummary(String path) => path == reviewSummaryPath;

/// What a draft for GitHub in a PR's review's note's thread is (S258), by
/// what its note is on: a reply in a thread of GitHub's, a comment on your
/// note's lines, or your review's summary.
enum ReviewDraftKind {
  reply('Reply deleted'),
  line('Comment deleted'),
  summary('Summary deleted');

  const ReviewDraftKind(this.deletedLabel);

  /// What the toast says once it's deleted (A670).
  final String deletedLabel;
}

/// What a draft in the thread of [note], a note of a review's [thread], is on
/// GitHub, as the server reads it; none for a note on the review itself,
/// where none stands.
ReviewDraftKind? reviewDraftKindOf(
  PageEntry note,
  Iterable<PageEntry> thread,
) => switch (note) {
  PageEntry(:final path?) when onReviewSummary(path) => ReviewDraftKind.summary,
  _ when gitHubThreadIn(note, thread) != null => ReviewDraftKind.reply,
  PageEntry(:final path?, :final address?)
      when address.isNotEmpty && reviewLinesOf(path) != null =>
    ReviewDraftKind.line,
  _ => null,
};

/// GitHub's thread that [note], a note of a review's [thread], is in, by its
/// first comment's id, as the server reads it: the one your first words there
/// began it in, else the one its own comment on lines made as it was posted
/// (S516; A724), which what's drafted there since answers. None for neither,
/// before GitHub's comment is known, and once it's deleted there.
int? gitHubThreadIn(PageEntry note, Iterable<PageEntry> thread) {
  if (note.github case final begunIn?) return begunIn;
  if (onReviewSummary(note.path ?? '')) return null;
  for (final entry in thread) {
    if (entry.kind == PageEntryKind.posted &&
        entry.note == note.id &&
        entry.goneAt == null) {
      if (entry.github case final made?) return made;
    }
  }
  return null;
}

/// Your note in each of GitHub's threads, by that thread, of [notes], as the
/// server finds it: the one whose own comment made it (A724), else the one
/// your first words there began. A thread has one, so that a comment stands
/// in one card.
Map<int, PageNote> notesInGitHub(Iterable<PageNote> notes) {
  final into = <int, PageNote>{};
  final begun = <int, PageNote>{};
  for (final note in notes) {
    final thread = gitHubThreadIn(note.first, note.thread);
    if (thread == null) continue;
    (note.first.github == null ? into : begun).putIfAbsent(thread, () => note);
  }
  for (final MapEntry(key: thread, value: note) in begun.entries) {
    into.putIfAbsent(thread, () => note);
  }
  return into;
}

/// Whether [entry], of a PR's review's thread, starts a thread whose
/// drafts for GitHub its note holds (S258): your note, or its agent's own
/// (S333), as the server holds them.
bool _startsADraftsThread(PageEntry entry) =>
    entry.kind == PageEntryKind.note || entry.kind == PageEntryKind.agentNote;

/// Each draft for GitHub of a PR's review's [thread] (S258), by its note's
/// id, as the server reads them: the latest draft in its note's thread
/// after its last discard, or after the post that sent it; none for a
/// note the thread no longer holds, as one you deleted.
Map<String, PageEntry> reviewDraftsOf(List<PageEntry> thread) {
  final notes = {
    for (final entry in thread)
      if (_startsADraftsThread(entry)) ?entry.id,
  };
  final drafts = <String, PageEntry>{};
  for (final entry in thread) {
    final note = entry.note;
    if (note == null) continue;
    switch (entry.kind) {
      case PageEntryKind.draft:
        drafts[note] = entry;
      case PageEntryKind.discard:
        drafts.remove(note);
      case PageEntryKind.posted:
        // Only the draft it sent: one written while it went stays.
        final sent = entry.sent;
        if (sent == null || drafts[note]?.id == sent) drafts.remove(note);
      default:
        break;
    }
  }
  drafts.removeWhere((note, _) => !notes.contains(note));
  return drafts;
}

/// What Post review sends of a PR's review as it stands (S258; review.md,
/// *Its head*), as its button counts it: the comments on lines of your
/// review begun on GitHub, else your drafts on lines here, which wait
/// behind such a review; your replies drafted in GitHub's threads; whether
/// your summary is drafted; and whether a review begun on GitHub stands.
@immutable
class ReviewToPost {
  const ReviewToPost({
    this.comments = 0,
    this.replies = 0,
    this.summary = false,
    this.pending = false,
  });

  /// What [review] sends with the drafts of its page's [thread]
  /// ([reviewDraftsOf]).
  factory ReviewToPost.of(Review review, List<PageEntry> thread) {
    final notes = {
      for (final entry in thread)
        if (_startsADraftsThread(entry)) ?entry.id: entry,
    };
    var lines = 0;
    var replies = 0;
    var summary = false;
    for (final note in reviewDraftsOf(thread).keys) {
      switch (notes[note]) {
        case final entry?:
          switch (reviewDraftKindOf(entry, thread)) {
            case ReviewDraftKind.line:
              lines++;
            case ReviewDraftKind.reply:
              replies++;
            case ReviewDraftKind.summary:
              summary = true;
            case null:
              break;
          }
        case null:
          break;
      }
    }
    final pending = review.github?.pending;
    return ReviewToPost(
      comments: pending?.comments.length ?? lines,
      replies: replies,
      summary: summary,
      pending: pending != null,
    );
  }

  final int comments;
  final int replies;
  final bool summary;
  final bool pending;

  /// How many comments on lines and replies it sends.
  int get count => comments + replies;

  /// Whether anything waits for Post review: with nothing, it's faded.
  bool get waits => count > 0 || summary || pending;

  @override
  bool operator ==(Object other) =>
      other is ReviewToPost &&
      other.comments == comments &&
      other.replies == replies &&
      other.summary == summary &&
      other.pending == pending;

  @override
  int get hashCode => Object.hash(comments, replies, summary, pending);
}

/// What a review's note is on, as its card and its line say it: its file's
/// name and its lines, as `sync_streams.dart 58–60`, the review, for one on
/// the review itself, or your review, for your review's summary's (S258).
String reviewLinesLabel(String path) => switch (reviewLinesOf(path)) {
  (:final file, :final first, :final last) => fileLinesLabel(file, first, last),
  null when onReviewItself(path) => 'the review',
  null when onReviewSummary(path) => 'your review',
  null => path,
};
