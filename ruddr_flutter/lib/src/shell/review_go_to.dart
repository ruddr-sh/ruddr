import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderOrFamily;

import '../backend/backend.dart';
import '../model/file_names.dart';
import '../model/files.dart';
import '../model/page.dart';
import '../model/page_change.dart' show PageRow, foundIn;
import '../model/review.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart' show TextSize;
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/glyph.dart';
import '../widgets/key_cap.dart';
import '../widgets/middle_cut.dart'
    show StartCut, lineWidthOf, showingFound, spanWidthOf;
import '../widgets/popover.dart' show SheetPanel;
import '../widgets/primary_key.dart';
import '../widgets/section_label.dart';
import '../widgets/tip.dart' show keyName;
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart' show GlideScrollView, KeptInSight;
import 'code_path.dart' show FileMark, SymbolMark;
import 'files_state.dart'
    show ReviewWords, reviewLinesProvider, reviewNamesProvider;
import 'files_view.dart' show useSettled;
import 'find_field.dart' show FindField;
import 'list_groups.dart' show Standing;
import 'message_text.dart' show messageLineSpans;
import 'page_edit.dart' show PageMode;
import 'page_reads.dart' show PagesRead, reviewPagesProvider;
import 'on_its_way.dart' show OnItsWayLine, ViewFailed;
import 'pages_state.dart' show pageViewProvider;
import 'review_state.dart' show reviewScopedProvider;
import 'review_threads.dart';
import 'thread_says.dart' show resolvedLabel;
import 'window_keys.dart' show Keys, KeysPlace;

// Go to (A155; review.md, *Round 4*: Go to; round 4's `goto`, pin 11):
// Ctrl K finds a symbol of the review's repository, a file of the review
// or a thread on its lines by its name, the letters that match in the
// app's gold (n38); with # first, the lines of every file that hold your
// words, through Files' own find; with ? first, every key of the review's.

/// What Go to opens, as it was picked.
sealed class GoToPick {
  const GoToPick();
}

/// A symbol of the repository, which the code goes to where the review
/// holds its file, else the peek shows.
final class GoToSymbol extends GoToPick {
  const GoToSymbol(this.symbol);

  final CodeFound symbol;
}

/// A file of the review's folders, by its path as the review names it
/// (S209): the code shows one the review changes; the peek one it
/// doesn't, from its first line, as a definition there opens.
final class GoToFile extends GoToPick {
  const GoToFile(this.path);

  final String path;
}

/// A thread on the review's lines, your note's or GitHub's (A197), by its
/// key ([ReviewThread.key]), which opens inline at them.
final class GoToThread extends GoToPick {
  const GoToThread(this.thread);

  final String thread;
}

/// A line of a file holding your words, # first: where it is, as a
/// definition's place is ([ReviewDefinition]), the words its name.
final class GoToLine extends GoToPick {
  const GoToLine(this.place);

  final ReviewDefinition place;
}

/// Where the letters of [name] that match [words] stand, case aside: the
/// run of them where [name] holds [words] whole, else each of [words]'
/// letters in its order, as a fuzzy match takes them; null where [name]
/// holds them in neither way. None for no words.
List<int>? matchedIn(String name, String words) {
  final wanted = words.toLowerCase();
  if (wanted.isEmpty) return const [];
  final lower = name.toLowerCase();
  final whole = lower.indexOf(wanted);
  if (whole >= 0) {
    return [for (var at = 0; at < wanted.length; at++) whole + at];
  }
  final found = <int>[];
  var next = 0;
  for (var at = 0; at < lower.length && next < wanted.length; at++) {
    if (lower[at] == wanted[next]) {
      found.add(at);
      next++;
    }
  }
  return next == wanted.length ? found : null;
}

/// Go to's sheet (round 4's `.pk`): its box, the app's Find as a sheet's
/// ([FindField.sheet]), what you look for in the code's type, with Esc at
/// its end; what it finds under Symbols, Files and Threads, one row
/// chosen, ↑ and ↓ moving the choice, Enter or a click opening it
/// ([onPick]), one it couldn't look for saying why under its heading; with # first, In files, the lines of every file of the
/// review's folders that hold your words, through Files' own find, once
/// you've stopped typing a moment; with ? first, every key of the review's
/// and what it does; then its foot naming its keys. What it lists scrolls
/// where the window is too short for it, the chosen row kept in sight. It
/// opens with [typed] in its box.
///
/// Enter opens what you saw chosen (A155's ruling and answer, round 4).
/// What your words find comes as one set: their symbols, files and
/// threads once the symbols are found, or with # every folder's lines once
/// each folder's find is in. While yours is on its way, the set your words
/// before found stands, never chosen, ↑ and ↓ passing it by. The row
/// chosen is what it opens, never a place in the list: the one ↑ or ↓
/// moved to, else the first of your words' set as it shows, the first
/// symbol first. Enter on it opens it at once; Enter while your words' set
/// is on its way waits, and opens its first row once it comes. A wait is
/// your words' and this sheet's alone: typing drops it, the same words
/// typed again too, and so does a close; each opening of Go to is a sheet
/// of its own ([ReviewPane]).
class ReviewGoTo extends HookConsumerWidget {
  const ReviewGoTo({
    super.key,
    required this.review,
    required this.typed,
    required this.onPick,
  });

  /// The review it opened on, which it reads as it's shown from then on
  /// ([reviewScopedProvider]): a sheet over the window keeps the one its
  /// pane gave it as it opened, and a new head finds in its new code
  /// (S209); one closed, its threads alone, as it keeps no code to find in
  /// (S291; review/p7 A); a team's narrowed to a unit, that unit's own
  /// (A297).
  final Review review;
  final String typed;
  final ValueChanged<GoToPick> onPick;

  /// Its width (`.pk`).
  static const width = 640.0;

  /// How many of each it lists at the most.
  static const mostSymbols = 6, mostFiles = 4, mostThreads = 3, mostLines = 10;

  /// What screen readers name its box.
  static const boxLabel = 'Go to';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final review =
        ref.watch(reviewScopedProvider(this.review.page)).value ?? this.review;
    final typing = useState(typed);
    final focus = useFocusNode(debugLabel: 'Go to');
    final text = typing.value;
    // Each typing in the box makes its words another query, the same words
    // typed again too; this frame lists the latest's.
    final queries = useRef(0);
    final query = queries.value;
    // The row ↑ or ↓ chose, by what it opens, and the query it was chosen
    // in.
    final moved = useState<(int, String)?>(null);
    // The row chosen for the query as its first own row showed, by what it
    // opens, where neither key moved the choice.
    final first = useRef<(int, String)?>(null);
    // The query Enter was pressed in while none of its own rows showed.
    final waits = useRef<int?>(null);
    if (waits.value != query) waits.value = null;
    final mode = text.startsWith('#')
        ? _Mode.words
        : text.startsWith('?')
        ? _Mode.keys
        : _Mode.names;
    final words = (mode == _Mode.names ? text : text.substring(1)).trim();
    final listed = <GoToEntry>[];
    // Your words' symbols, files and threads, or with # the lines of every
    // file that hold them, each as one set; or every key of the review's.
    final named = useReviewNamed(
      ref,
      review,
      mode == _Mode.names ? words : null,
    );
    final lined = useReviewLines(
      ref,
      review,
      mode == _Mode.words ? words : null,
    );
    final groups = switch (mode) {
      _Mode.names => named,
      _Mode.words => [lined],
      _Mode.keys => [
        ReviewFound('Every key', [for (final key in _keys(palette)) key]),
      ],
    };
    // Whether what your words find is still on its way.
    final pending = groups.any((group) => !group.own);
    // The rows a choice can stand on: your words' own that open something.
    final own = <GoToEntry>[];
    for (final ReviewFound(:entries, own: ours) in groups) {
      final opening = entries.where((entry) => entry.pick != null);
      listed.addAll(opening);
      if (ours) own.addAll(opening);
    }
    GoToEntry? ownBy((int, String)? chosen) => switch (chosen) {
      (final at, final key) when at == query =>
        own.where((entry) => entry.key == key).firstOrNull,
      _ => null,
    };
    // The row chosen among this frame's: the one ↑ or ↓ moved to, else the
    // first own row as it first showed, kept as it then stood. Keys read it
    // as it stands when they come, after a ↑ or ↓ this frame hasn't drawn
    // too.
    GoToEntry? chosenNow() => ownBy(moved.value) ?? ownBy(first.value);
    var chosen = chosenNow();
    if (chosen == null && own.isNotEmpty) {
      chosen = own.first;
      first.value = (query, chosen.key);
    }

    // Enter, pressed while none of your words' own rows showed, opens the
    // first of them once they come; once your words are found with none,
    // it opens nothing.
    useEffect(() {
      if (waits.value != query) return null;
      final pick = chosen?.pick;
      if (pick == null && pending) return null;
      waits.value = null;
      if (pick != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) onPick(pick);
        });
      }
      return null;
    });

    // ↑ and ↓ move the choice among your words' own rows, Enter opens it;
    // Esc is the box's, then the sheet's. Keys that come before the next
    // frame find this frame's rows another query's, as the words typed
    // since are: ↑ and ↓ move nothing, and Enter waits.
    void step(int by) {
      final at = switch (chosenNow()) {
        final chosen? => own.indexOf(chosen),
        null => 0,
      };
      moved.value = (query, own[(at + by) % own.length].key);
    }

    focus.onKeyEvent = (node, event) {
      if (event is KeyUpEvent) return KeyEventResult.ignored;
      final shown = queries.value == query;
      switch (event.logicalKey) {
        case LogicalKeyboardKey.arrowDown when listed.isNotEmpty:
          if (shown && own.isNotEmpty) step(1);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.arrowUp when listed.isNotEmpty:
          if (shown && own.isNotEmpty) step(-1);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter
            when event is KeyDownEvent:
          final pick = shown ? chosenNow()?.pick : null;
          if (pick != null) {
            onPick(pick);
          } else if (!shown || pending) {
            waits.value = queries.value;
          }
          return KeyEventResult.handled;
        default:
          return KeyEventResult.ignored;
      }
    };

    final box = FindField(
      sheet: true,
      label: boxLabel,
      hint: 'A symbol, a file or a thread',
      text: text,
      onChanged: (words) {
        queries.value++;
        typing.value = words;
      },
      focusNode: focus,
    );
    final rows = [
      for (final group in groups)
        ...foundRowsOf(group, chosen: chosen, onPick: onPick),
    ];
    final foot = Container(
      height: 38,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: 11.5, color: palette.ink3),
        child: const Row(
          spacing: 16,
          children: [
            _Hint(keys: ['↑', '↓'], words: 'move'),
            _Hint(keys: ['Enter'], words: 'open'),
            _Hint(keys: ['#'], words: 'words in every file'),
            Spacer(),
            _Hint(keys: ['?'], words: 'every key'),
          ],
        ),
      ),
    );
    // On the page's ground, as round 4's `.pk` draws it.
    return SheetPanel(
      width: width,
      padding: EdgeInsets.zero,
      onPage: true,
      child: RouteTitle(
        says: 'Go to',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            box,
            Flexible(
              child: GlideScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows,
                ),
              ),
            ),
            foot,
          ],
        ),
      ),
    );
  }

  /// Every key of the review's, and what it does (answer 7): its lines of
  /// Keys' sheet, read from the one list ([Keys.lines]; A394), then the
  /// cursor's own.
  static List<GoToEntry> _keys(Palette palette) {
    // Each key of a chord in a cap of its own, as Ctrl and K.
    GoToEntry key(String keys, String words) => GoToEntry(
      lead: const SizedBox(),
      name: '',
      marks: const [],
      keys: keys.split(RegExp('[+ ]')),
      what: words,
      where: '',
    );
    return [
      for (final line in Keys.lines)
        if (line.place == KeysPlace.review) key(line.named, line.words),
      key('↑ ↓ ← →', 'Move the cursor, Shift selecting'),
      key(
        keyName(primaryKey(LogicalKeyboardKey.keyC)),
        'Copy what the cursor selects',
      ),
      key('Esc', 'Close what opened last'),
    ];
  }
}

/// What Find in a review found under one [heading], Symbols, Files, Threads or
/// In files: its rows, and why it couldn't be looked for, where it couldn't.
@immutable
class ReviewFound {
  const ReviewFound(
    this.heading,
    this.entries, {
    this.own = true,
    this.failure,
  });

  final String heading;
  final List<GoToEntry> entries;

  /// Whether they are what your words find, not what the words before did,
  /// which stands while yours is on its way.
  final bool own;

  /// What failed and why, under the heading, a click looking again
  /// (loading.md; L699).
  final ViewFailed? failure;
}

/// The symbols, files and threads of [review] that [words] name, under a
/// heading each, as you type: on the desktop in Go to, on the phone in the
/// review's list's Find (A658). They come as one set, once their symbols and
/// every folder's files by name are found (A155's answer, round 4); the last
/// whole set stands while the next is on its way. None, and that set kept,
/// while [words] is null, as while they're looked for in the files instead.
List<ReviewFound> useReviewNamed(WidgetRef ref, Review review, String? words) {
  final named =
      useRef<({String words, List<CodeFound> symbols, List<String> files})>((
        words: '',
        symbols: const [],
        files: const [],
      ));
  if (words == null) return const [];
  // The symbols as you type, none of a closed review's, a unit's scope's
  // alone while it's scoped (S459). A read that failed, or was refused,
  // finds none, and says why: your words' set is whole without them.
  final symbolsOf = _symbolsProvider((review.page, words, review.scope));
  final read = words.isEmpty || review.closed != null
      ? null
      : ref.watch(symbolsOf);
  final noSymbols = _failed(
    ref,
    "Couldn't look for symbols",
    read?.error,
    symbolsOf,
  );
  var whole = read == null || read.hasValue || read.hasError;
  // The files of the review's folders whose names hold your words, each
  // folder's at its head, as you type (S209); one whose find failed names
  // none, and says why.
  final found = <String>[];
  ViewFailed? noFiles;
  if (words.isNotEmpty) {
    for (final (:key, :head) in _foldersOf(review)) {
      final namesOf = reviewNamesProvider((
        page: review.page,
        folder: key,
        head: head,
        words: words,
      ));
      final byName = ref.watch(namesOf);
      noFiles ??= _failed(
        ref,
        "Couldn't look for files",
        byName.error,
        namesOf,
      );
      if (byName.isLoading) whole = false;
      for (final name in byName.value?.names ?? const <String>[]) {
        found.add(key.isEmpty ? name : '$key/$name');
      }
    }
  }
  if (whole) {
    named.value = (
      words: words,
      symbols: read == null || read.hasError
          ? const <CodeFound>[]
          : read.requireValue,
      files: found,
    );
  }
  final (words: by, :symbols, files: names) = named.value;
  // A unit's scope offers its own symbols alone, under its folder (A297):
  // none of another unit's is listed or peeked. The server searches its
  // folder alone (S459), so its cap counts its own; an older server's
  // answer, of every folder, is narrowed here.
  final symbolEntries = [
    for (final symbol
        in symbols
            .where((symbol) => review.holdsNoteOn(symbol.place.place.path))
            .take(ReviewGoTo.mostSymbols))
      GoToEntry(
        lead: SymbolMark(type: symbolKindIsType(symbol.kind)),
        name: symbol.name,
        marks: matchedIn(symbol.name, by) ?? const [],
        what: symbol.container ?? _kindWords(symbol.kind),
        where:
            '${symbol.place.place.path.split('/').last} · '
            '${symbol.place.place.line}',
        pick: GoToSymbol(symbol),
      ),
  ];
  // The review's files your words match, then those of its folders they
  // name that it doesn't change, each once.
  final files = [
    for (final file in review.files)
      if (matchedIn(file.name, by) case final marks? when by.isNotEmpty)
        (path: file.path, marks: marks),
  ];
  final listed = {for (final (:path, marks: _) in files) path};
  for (final path in names) {
    if (listed.add(path)) {
      files.add((
        path: path,
        marks: matchedIn(fileNameOf(path), by) ?? const <int>[],
      ));
    }
  }
  files.sort(
    (a, b) => _closer(a.marks, b.marks, fileNameOf(a.path), fileNameOf(b.path)),
  );
  final fileEntries = [
    for (final (:path, :marks) in files.take(ReviewGoTo.mostFiles))
      GoToEntry(
        lead: FileMark(path: path),
        name: fileNameOf(path),
        marks: marks,
        what: '',
        where: parentOf(path),
        pick: GoToFile(path),
      ),
  ];
  return [
    ReviewFound('Symbols', symbolEntries, own: whole, failure: noSymbols),
    ReviewFound('Files', fileEntries, own: whole, failure: noFiles),
    ReviewFound(
      'Threads',
      by.isEmpty
          ? const []
          : _threadsFound(ref, review, by, Palette.of(ref.context)),
      own: whole,
    ),
  ];
}

/// The lines that [review] adds to the file at [path], by their numbers at its
/// head.
Set<int> _cameIn(Review review, String path) => {
  for (final file in review.files)
    if (file.path == path)
      for (final change in file.changes)
        for (final line in change.lines)
          if (line.kind == ReviewLineKind.added) ?line.newLine,
};

/// The lines of every file of [review]'s folders that hold [words], In files,
/// through Files' own find, once you've stopped typing a moment, as Files'
/// Find does: whole once every folder's find is in, one that failed finding
/// none and saying why. What the words before found stands meanwhile. A Markdown
/// file of the review's that opens as its page is looked in as its page reads,
/// a row a block. None while [words] is null, as while they're looked for by name
/// alone.
ReviewFound useReviewLines(WidgetRef ref, Review review, String? words) {
  final asPages =
      ref.watch(reviewPagesProvider) == PageMode.read &&
      review.files.any(PagesRead.finds);
  final inFiles = useRef<({String words, List<_LineFound> lines})>((
    words: '',
    lines: const [],
  ));
  final settled = useSettled(words ?? '').trim();
  if (words == null) return const ReviewFound(_inFiles, []);
  var whole = settled == words;
  final found = <_LineFound>[];
  ViewFailed? failure;
  if (settled.isNotEmpty) {
    // Each folder by its key, at its head, a PR's clone's code at its head
    // too (S209).
    for (final (:key, :head) in _foldersOf(review)) {
      final at = (page: review.page, folder: key, head: head, words: settled);
      final linesOf = reviewLinesProvider(at);
      final read = ref.watch(linesOf);
      failure ??= _failed(
        ref,
        "Couldn't look in the files",
        read.error,
        linesOf,
      );
      if (read.isLoading) whole = false;
      final pagesOf = _pagesReadProvider((
        page: review.page,
        folder: key,
        head: head,
      ));
      final pages = asPages ? ref.watch(pagesOf) : null;
      if (pages?.isLoading ?? false) whole = false;
      failure ??= _failed(
        ref,
        "Couldn't look in the files",
        pages?.error,
        pagesOf,
      );
      final onPages = pages?.value ?? const <String, List<PageRow>>{};
      final wanted = settled.toLowerCase();
      final byFile = <String, List<_LineFound>>{
        for (final MapEntry(key: file, value: rows) in onPages.entries)
          file: [
            for (final (:row, :start) in foundIn(
              rows,
              settled,
              came: _cameIn(review, file),
            ))
              (
                file: file,
                line: row.line,
                reads: row.reads,
                start: start,
                code: row.code,
              ),
          ],
      };
      for (final (:path, :line, :text)
          in read.value?.lines ?? const <FilesMatch>[]) {
        final file = _pathIn(key, path);
        if (onPages.containsKey(file)) continue;
        (byFile[file] ??= []).add((
          file: file,
          line: line,
          reads: text,
          start: text.toLowerCase().indexOf(wanted),
          code: true,
        ));
      }
      // Each file in its place among them, as git lists them.
      for (final file in byFile.keys.toList()..sort()) {
        found.addAll(byFile[file]!);
      }
    }
  }
  if (whole) inFiles.value = (words: settled, lines: found);
  final (words: by, :lines) = inFiles.value;
  final entries = <GoToEntry>[];
  for (final (:file, :line, :reads, :start, :code) in lines.take(
    ReviewGoTo.mostLines,
  )) {
    final text = reads.trim();
    final cut = reads.length - reads.trimLeft().length;
    entries.add(
      GoToEntry(
        // Its file's mark (review.md, *File icons*).
        lead: FileMark(path: file),
        name: text,
        marks: start < cut
            ? const []
            : [for (var at = 0; at < by.length; at++) start - cut + at],
        what: '',
        where: '${file.split('/').last} · $line',
        nameMono: code,
        pick: GoToLine((
          path: file,
          side: CodeSide.head,
          line: line,
          start: start < 0 ? 0 : start,
          length: start < 0 ? 0 : by.length,
          text: reads,
        )),
      ),
    );
  }
  return ReviewFound(_inFiles, entries, own: whole, failure: failure);
}

const _inFiles = 'In files';

/// Why [read] couldn't be, by [words], a click reading it again; null with no
/// [error].
ViewFailed? _failed(
  WidgetRef ref,
  String words,
  Object? error,
  ProviderOrFamily read,
) => error == null
    ? null
    : ViewFailed.of(words, error, again: () => ref.invalidate(read));

/// [found]'s heading over its rows, [chosen]'s chosen among them, each
/// opening what it found by [onPick], and why they couldn't be looked for
/// under them; none with neither.
List<Widget> foundRowsOf(
  ReviewFound found, {
  GoToEntry? chosen,
  required ValueChanged<GoToPick> onPick,
}) {
  final ReviewFound(:heading, :entries, :failure) = found;
  if (entries.isEmpty && failure == null) return const [];
  return [
    SectionLabel(heading, padding: const EdgeInsets.fromLTRB(16, 10, 16, 4)),
    for (final entry in entries)
      GoToRow(
        entry: entry,
        chosen: identical(entry, chosen),
        onTap: switch (entry.pick) {
          final pick? => () => onPick(pick),
          null => null,
        },
      ),
    if (failure != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: OnItsWayLine.failed(failure),
      ),
  ];
}

/// The review's threads on lines whose file's name or words hold
/// [words], your notes' and a PR's of GitHub's (A197), open ones first,
/// then resolved ones, each as Threads' row names it: its lines and its
/// file, one outdated its lines as written, marked so (A196), GitHub's on
/// the whole file The file, over its words as its bubble reads them,
/// never their marks ([messageLineSpans]): GitHub's first comment's, its
/// author's before them, or your note's in it where they hold [words]
/// and GitHub's don't; else your note's.
List<GoToEntry> _threadsFound(
  WidgetRef ref,
  Review review,
  String words,
  Palette palette,
) {
  final notes =
      ref.watch(pageViewProvider(review.page)).value?.notes ??
      const <PageNote>[];
  final found =
      <(ReviewThread, _Named, List<TextSpan>, List<int>, List<int>)>[];
  for (final thread in reviewThreadsOf(review, notes)) {
    final outdated = reviewThreadOutdated(thread, review);
    final _Named? lines = switch (reviewThreadLinesOf(thread, review)) {
      (:final file, :final first, :final last, side: _) => (
        file: thread.github?.path ?? file,
        first: first,
        last: last,
        outdated: false,
      ),
      null when outdated || thread.github != null =>
        switch (reviewThreadWrittenOf(thread)) {
          (:final file, :final first, :final last, side: _) => (
            file: file,
            first: first,
            last: last,
            outdated: outdated,
          ),
          // GitHub's on the whole file.
          null => switch (thread.github) {
            final github? => (
              file: github.path,
              first: 0,
              last: 0,
              outdated: false,
            ),
            null => null,
          },
        },
      null => null,
    };
    if (lines == null) continue;
    final file = lines.file.split('/').last;
    // Its words: GitHub's first comment, its author's before it, then
    // your note's, each as its bubble reads it; the first that holds
    // what you typed shows, else the first.
    final saids = [
      for (final each in [
        if (thread.github?.comments.firstOrNull case final first?)
          '${first.who}: ${first.body}',
        ?thread.note?.lineText,
      ])
        messageLineSpans(each, palette: palette, fontSize: FontSizes.s),
    ];
    final inName = matchedIn(file, words);
    var said = saids.firstOrNull ?? const <TextSpan>[];
    List<int>? inWords;
    if (inName == null) {
      for (final each in saids) {
        inWords = _wordsIn(
          [for (final run in each) run.text ?? ''].join(),
          words,
        );
        if (inWords == null) continue;
        said = each;
        break;
      }
    }
    if (inName == null && inWords == null) continue;
    found.add((thread, lines, said, inName ?? const [], inWords ?? const []));
  }
  // Open ones first, in their own order.
  int settled(ReviewThread thread) =>
      reviewThreadStandingOf(thread, review.github) == Standing.settled ? 1 : 0;
  found.sort((a, b) => settled(a.$1).compareTo(settled(b.$1)));
  final entries = <GoToEntry>[];
  for (final (thread, lines, said, inName, inWords) in found.take(
    ReviewGoTo.mostThreads,
  )) {
    final at = switch (lines) {
      (first: 0, last: 0, file: _, outdated: _) => 'The file',
      (:final first, :final last, file: _, outdated: _) => linesNamed(
        first,
        last,
      ),
    };
    final file = lines.file.split('/').last;
    entries.add(
      GoToEntry(
        lead: Glyph(
          thread.github == null ? Glyphs.thread : Glyphs.pullRequest,
          size: 14,
          color: palette.ink3,
        ),
        name: [
          at,
          file,
          if (lines.outdated) threadChangedSince(thread),
        ].join(' · '),
        marks: [for (final each in inName) '$at · '.length + each],
        file: (at: '$at · '.length, path: lines.file),
        nameMono: false,
        what: '',
        said: said,
        whatMarks: inWords,
        where: reviewThreadOpen(thread) ? '' : resolvedLabel,
        pick: GoToThread(thread.key),
      ),
    );
  }
  return entries;
}

/// Where [words] stand whole in [text], case aside; null where they
/// don't.
List<int>? _wordsIn(String text, String words) {
  final at = text.toLowerCase().indexOf(words.toLowerCase());
  if (at < 0) return null;
  return [for (var each = 0; each < words.length; each++) at + each];
}

/// The review's folders Find looks in (S209), by their keys, each with its
/// head, or what isn't committed over it: a chat's work's and a team's
/// each; another's, its one, whose key is empty, at the review's head; a
/// closed one's none, as it keeps no code (S291; review/p7 A).
List<({String key, String head})> _foldersOf(Review review) =>
    review.closed != null
    ? const []
    : review.folders.isEmpty
    ? [(key: '', head: review.head)]
    : [
        for (final folder in review.folders)
          (key: folder.key, head: folder.uncommitted ?? folder.head),
      ];

/// Which of two matches stands first: the one found whole, then the
/// earlier, then the shorter name.
int _closer(List<int> a, List<int> b, String aName, String bName) {
  bool whole(List<int> marks) =>
      marks.isEmpty || marks.last - marks.first == marks.length - 1;
  if (whole(a) != whole(b)) return whole(a) ? -1 : 1;
  final first = (a.firstOrNull ?? 0).compareTo(b.firstOrNull ?? 0);
  return first != 0 ? first : aName.length.compareTo(bName.length);
}

/// What a symbol of [kind] is, as a row says it where nothing holds it.
String _kindWords(int kind) => switch (kind) {
  5 => 'class',
  6 => 'method',
  10 => 'enum',
  11 => 'interface',
  12 => 'function',
  13 => 'variable',
  14 => 'constant',
  23 => 'struct',
  _ => '',
};

enum _Mode { names, words, keys }

/// A row Go to lists: its [lead], its [name] with its [marks] in the app's
/// gold, the [file] it names there after its mark, what it is, or what a
/// thread [said] as its bubble reads it, and where; [pick] what it opens,
/// none for a key's, whose [keys] stand in caps in place of its lead and
/// name.
class GoToEntry {
  const GoToEntry({
    required this.lead,
    required this.name,
    required this.marks,
    required this.what,
    required this.where,
    this.file,
    this.said,
    this.whatMarks = const [],
    this.nameMono = true,
    this.pick,
    this.keys,
  });

  final Widget lead;
  final String name;
  final List<int> marks;

  /// The file at [path] its [name] names from [at], its mark before it
  /// (review.md, *File icons*): a thread's file, after its lines.
  final ({int at, String path})? file;
  final String what;
  final List<TextSpan>? said;
  final List<int> whatMarks;
  final String where;
  final bool nameMono;
  final GoToPick? pick;
  final List<String>? keys;

  /// What it opens, as the choice keeps it while what Go to lists changes
  /// around it.
  String get key => switch (pick) {
    GoToSymbol(:final symbol) =>
      'symbol ${symbol.place.place.path}:${symbol.place.place.line} '
          '${symbol.name}',
    GoToFile(:final path) => 'file $path',
    GoToThread(:final thread) => 'thread $thread',
    GoToLine(:final place) => 'line ${place.path}:${place.line}',
    null => 'key ${keys?.join(' ')} $what',
  };
}

/// A row of Go to (`.pk-r`): its mark, its name, what it is, muted and cut
/// short, then where it is; on the accent's soft ground while [chosen],
/// and kept in sight as it comes to be, where what Go to lists scrolls
/// ([KeptInSight]). On the phone, a row of its review's Find (A658), it's as
/// tall as a finger takes, and where it is gives way first, cut at its start,
/// so that a long folder leaves the name its room.
class GoToRow extends StatelessWidget {
  const GoToRow({
    super.key,
    required this.entry,
    required this.chosen,
    this.onTap,
  });

  final GoToEntry entry;
  final bool chosen;
  final VoidCallback? onTap;

  /// How tall it stands on the phone (design page 134's `.fr`).
  static const _phoneHeight = 40.0;

  /// The room between its parts.
  static const _gap = 10.0;

  /// The most room where it is takes on the phone, in a row whose name and it
  /// have [room]: four tenths of the screen, and never of what the words Find
  /// found in a line need, drawn in [style], which come first, as with large
  /// text.
  double _whereMost(
    BuildContext context, {
    required double room,
    required TextStyle style,
  }) {
    final most = MediaQuery.sizeOf(context).width * .4;
    if (entry.pick is! GoToLine || entry.marks.isEmpty) return most;
    final found = entry.name.substring(entry.marks.first, entry.marks.last + 1);
    final needs = lineWidthOf(
      context,
      found,
      style: style.copyWith(fontWeight: FontWeight.w600),
    );
    return (room - _gap - needs).floorToDouble().clamp(0.0, most);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final nameStyle = entry.nameMono
        ? TextStyle(fontFamily: Fonts.code, fontSize: 12.5, color: palette.ink)
        : TextStyle(fontSize: FontSizes.s, color: palette.ink);
    final height = phone ? TextSize.box(context, _phoneHeight) : 34.0;
    final whereStyle = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11,
      color: palette.ink4,
    );
    // Its name, then what it is, each cut short when the row is too narrow, the
    // name last; where it is at the row's end.
    final named = Row(
      spacing: 10,
      children: [
        Flexible(
          flex: 3,
          child: MatchedText(
            entry.name,
            marks: entry.marks,
            // A line found by its words shows them, however long.
            showsMarks: entry.pick is GoToLine,
            inset: switch (entry.file) {
              (:final at, :final path) => (
                at: at,
                child: Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: FileMark(path: path, size: 13),
                ),
              ),
              null => null,
            },
            style: nameStyle,
          ),
        ),
        // None takes no room of the name's.
        if (entry.said != null || entry.what.isNotEmpty)
          Flexible(
            flex: 2,
            child: MatchedText.runs(
              entry.said ?? [TextSpan(text: entry.what)],
              marks: entry.whatMarks,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
          ),
      ],
    );
    final row = Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: chosen ? palette.accentSoft : null,
        borderRadius: BorderRadius.circular(Radii.control(height)),
      ),
      child: Row(
        spacing: _gap,
        children: [
          if (entry.keys case final keys?)
            SizedBox(
              width: 96,
              child: Row(
                spacing: 3,
                children: [for (final key in keys) KeyCap(key)],
              ),
            )
          else
            SizedBox(width: 16, child: Center(child: entry.lead)),
          Expanded(
            child: phone && entry.where.isNotEmpty
                ? LayoutBuilder(
                    builder: (context, room) {
                      final most = _whereMost(
                        context,
                        room: room.maxWidth,
                        style: nameStyle,
                      );
                      return Row(
                        spacing: _gap,
                        children: [
                          Expanded(child: named),
                          if (most > 0)
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: most),
                              child: StartCut(entry.where, style: whereStyle),
                            ),
                        ],
                      );
                    },
                  )
                : named,
          ),
          if (!phone && entry.where.isNotEmpty)
            Text(entry.where, maxLines: 1, softWrap: false, style: whereStyle),
        ],
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) return row;
    return KeptInSight(
      kept: chosen,
      child: TouchTarget.heard(
        child: Semantics(
          button: true,
          selected: chosen,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(onTap: onTap, child: row),
          ),
        ),
      ),
    );
  }
}

/// [runs], or [text], on one line, cut short, the letters at [marks] of
/// what they read together in the app's gold and strong (round 4's n38:
/// `--hl`, the accent mixed with a third of the ink on light, the accent
/// on dark), over each run's own style; [inset]'s child among them before
/// its letter. A text that [showsMarks], one run of letters, is cut before them
/// too, where they'd stand past its room ([showingFound]).
class MatchedText extends StatelessWidget {
  const MatchedText(
    String this.text, {
    super.key,
    required this.marks,
    required this.style,
    this.inset,
    this.showsMarks = false,
  }) : runs = null;

  const MatchedText.runs(
    List<TextSpan> this.runs, {
    super.key,
    required this.marks,
    required this.style,
    this.inset,
  }) : text = null,
       showsMarks = false;

  final String? text;
  final List<TextSpan>? runs;
  final List<int> marks;
  final TextStyle style;
  final ({int at, Widget child})? inset;
  final bool showsMarks;

  /// The gold the matching letters take.
  static Color goldOf(BuildContext context) {
    final palette = Palette.of(context);
    return Theme.of(context).brightness == Brightness.dark
        ? palette.accent
        : Color.lerp(palette.ink, palette.accent, .66)!;
  }

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    if (text == null || !showsMarks || marks.isEmpty) {
      return _line(_spansOf(context, text, marks.toSet()));
    }
    return LayoutBuilder(
      builder: (context, room) {
        final shown = showingFound(
          text,
          marks.first,
          marks.last + 1,
          // As it's drawn, the … that ends it in the style it follows.
          (text, at) =>
              spanWidthOf(
                context,
                TextSpan(
                  children: _spansOf(context, text, {
                    for (var each = at; each < text.length; each++) each,
                  }),
                ),
                style: style,
              ) <=
              room.maxWidth,
        );
        return _line(
          _spansOf(context, shown.text, {
            for (final at in marks) at - marks.first + shown.at,
          }),
        );
      },
    );
  }

  Widget _line(List<InlineSpan> spans) => Text.rich(
    TextSpan(children: spans),
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );

  /// [text], or [runs] with none, the letters at [marked] in the app's gold.
  List<InlineSpan> _spansOf(
    BuildContext context,
    String? text,
    Set<int> marked,
  ) {
    final gold = TextStyle(fontWeight: FontWeight.w600, color: goldOf(context));
    final inset = this.inset;
    final spans = <InlineSpan>[];
    // Where each run starts in what they read together.
    var start = 0;
    for (final run in runs ?? [TextSpan(text: text)]) {
      final words = run.text ?? '';
      var from = 0;
      for (var at = 0; at <= words.length; at++) {
        final insetHere = inset != null && start + at == inset.at;
        final ends =
            at == words.length ||
            insetHere ||
            marked.contains(start + at) != marked.contains(start + from);
        if (!ends) continue;
        if (at > from) {
          spans.add(
            TextSpan(
              text: words.substring(from, at),
              style: marked.contains(start + from)
                  ? run.style?.merge(gold) ?? gold
                  : run.style,
            ),
          );
        }
        if (insetHere && at < words.length) {
          spans.add(
            AmongWords(
              alignment: PlaceholderAlignment.middle,
              child: inset.child,
            ),
          );
        }
        from = at;
      }
      start += words.length;
    }
    return spans;
  }
}

/// A key of the foot and what it does (`.pk-f span`).
class _Hint extends StatelessWidget {
  const _Hint({required this.keys, required this.words});

  final List<String> keys;
  final String words;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 5,
    children: [for (final key in keys) KeyCap(key), Text(words)],
  );
}

/// Go to's symbols for [key].$2 in review [key].$1 (S198), read as you
/// type: those of its unit [key].$3's folder alone, its scope, when given
/// (S459).
final _symbolsProvider = FutureProvider.autoDispose
    .family<List<CodeFound>, (PageId, String, String?)>(
      (ref, key) => ref
          .watch(backendProvider)
          .reviewSymbolsNamed(key.$1, key.$2, folder: key.$3),
      retry: (_, _) => null,
    );

/// Folder [folder] of review [page] at [head], as [ReviewWords] has them.
typedef _FolderAt = ({PageId page, String folder, String head});

/// What the pages of the Markdown files of a review's folder read as, by the
/// path the review names each by (A706; review.md, *A Markdown file reads as its
/// page*), read once for all that Find then looks for: no search of their files'
/// lines tells what a page shows, with no mark in a word nor a line's end
/// between two. A file whose text didn't come is left out, its lines standing as
/// [reviewLinesProvider] finds them.
final _pagesReadProvider = FutureProvider.autoDispose
    .family<Map<String, List<PageRow>>, _FolderAt>((ref, at) async {
      final backend = ref.watch(backendProvider);
      final review = ref.read(reviewScopedProvider(at.page)).value;
      if (review == null) return const {};
      final files = [
        for (final file in review.files)
          if (file.folderKey == at.folder && PagesRead.finds(file)) file,
      ];
      final texts = {
        for (final file in files)
          file.newBlob!: ?review.texts[file.newBlob]?.join('\n'),
      };
      final asks = {
        for (final file in files)
          if (!texts.containsKey(file.newBlob)) file.newBlob!,
      }.toList();
      for (var from = 0; from < asks.length; from += _textsAtOnce) {
        // Find closed meanwhile.
        if (!ref.mounted) return const {};
        texts.addAll(
          await backend.reviewCommitTexts(
            at.page,
            null,
            asks.sublist(from, math.min(from + _textsAtOnce, asks.length)),
          ),
        );
      }
      return PagesRead.rowsOf({
        for (final file in files) file.path: ?texts[file.newBlob],
      });
    }, retry: (_, _) => null);

/// How many files' texts one call asks for.
const _textsAtOnce = 50;

/// The path the review names the file at [path] of [folder] by.
String _pathIn(String folder, String path) =>
    folder.isEmpty ? path : '$folder/$path';

/// A line Find found, of the file at [file]: as it [reads], where the words start
/// in it, -1 for none, and whether it's in the code's type.
typedef _LineFound = ({
  String file,
  int line,
  String reads,
  int start,
  bool code,
});

/// A thread's lines as Go to names them: where they stand, or, [outdated],
/// as they were written.
typedef _Named = ({String file, int first, int last, bool outdated});
