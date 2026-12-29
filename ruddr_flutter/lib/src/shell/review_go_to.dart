import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderOrFamily;

import '../backend/backend.dart';
import '../model/files.dart';
import '../model/page.dart';
import '../model/review.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/glyph.dart';
import '../widgets/key_cap.dart';
import '../widgets/popover.dart' show SheetPanel;
import '../widgets/primary_key.dart';
import '../widgets/section_label.dart';
import '../widgets/tip.dart' show keyName;
import '../widgets/wheel_glide.dart' show GlideScrollView, KeptInSight;
import 'code_path.dart' show FileMark, SymbolMark;
import 'files_state.dart' show reviewLinesProvider, reviewNamesProvider;
import 'files_view.dart' show useSettled;
import 'find_field.dart' show FindField;
import 'list_groups.dart' show Standing;
import 'message_text.dart' show messageLineSpans;
import 'on_its_way.dart' show OnItsWayLine, ViewFailed;
import 'pages_state.dart' show pageViewProvider;
import 'review_state.dart' show reviewScopedProvider;
import 'review_threads.dart';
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
    // Each query's rows come as one set (A155's answer, round 4): the
    // words' symbols, files and threads once their symbols and every
    // folder's files by name are found; with #, every folder's lines once
    // each folder's find is in. The last whole set stands while the next
    // is on its way, never chosen.
    final named =
        useRef<({String words, List<CodeFound> symbols, List<String> files})>((
          words: '',
          symbols: const [],
          files: const [],
        ));
    final inFiles =
        useRef<({String words, List<({String file, FilesMatch match})> lines})>(
          (words: '', lines: const []),
        );
    // # asks Files' find once you've stopped typing a moment, as Files'
    // Find does.
    final settled = useSettled(mode == _Mode.words ? words : '').trim();

    final entries = <GoToEntry>[];
    // Each heading's rows, and whether they are your words' own set, not
    // the last whole one, standing while yours is on its way.
    final groups = <(String, List<GoToEntry>, bool)>[];
    // Why a heading's rows couldn't be looked for, by the heading, under
    // which it says so, a click looking again (loading.md; L699).
    final failures = <String, ViewFailed>{};
    void failed(
      String heading,
      String words,
      Object? error,
      ProviderOrFamily read,
    ) {
      if (error == null) return;
      failures[heading] ??= ViewFailed.of(
        words,
        error,
        again: () => ref.invalidate(read),
      );
    }

    // Whether what your words find is still on its way.
    var pending = false;
    switch (mode) {
      case _Mode.names:
        // The symbols as you type, none of a closed review's, a unit's
        // scope's alone while it's scoped (S459). A read that failed, or
        // was refused, finds none, and says why: your words' set is whole
        // without them.
        final symbolsOf = _symbolsProvider((review.page, words, review.scope));
        final read = words.isEmpty || review.closed != null
            ? null
            : ref.watch(symbolsOf);
        failed('Symbols', "Couldn't look for symbols", read?.error, symbolsOf);
        var whole = read == null || read.hasValue || read.hasError;
        // The files of the review's folders whose names hold your words,
        // each folder's at its head, as you type (S209); one whose find
        // failed names none, and says why.
        final found = <String>[];
        if (words.isNotEmpty) {
          for (final (:key, :head) in _foldersOf(review)) {
            final namesOf = reviewNamesProvider((
              page: review.page,
              folder: key,
              head: head,
              words: words,
            ));
            final byName = ref.watch(namesOf);
            failed('Files', "Couldn't look for files", byName.error, namesOf);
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
        pending = !whole;
        final (words: by, :symbols, files: names) = named.value;
        // A unit's scope offers its own symbols alone, under its folder
        // (A297): none of another unit's is listed or peeked. The server
        // searches its folder alone (S459), so its cap counts its own; an
        // older server's answer, of every folder, is narrowed here.
        final symbolEntries = [
          for (final symbol
              in symbols
                  .where(
                    (symbol) => review.holdsNoteOn(symbol.place.place.path),
                  )
                  .take(mostSymbols))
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
        // The review's files your words match, then those of its folders
        // they name that it doesn't change, each once.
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
              marks: matchedIn(_nameOf(path), by) ?? const <int>[],
            ));
          }
        }
        files.sort(
          (a, b) => _closer(a.marks, b.marks, _nameOf(a.path), _nameOf(b.path)),
        );
        final fileEntries = [
          for (final (:path, :marks) in files.take(mostFiles))
            GoToEntry(
              lead: FileMark(path: path),
              name: _nameOf(path),
              marks: marks,
              what: '',
              where: _folderOf(path),
              pick: GoToFile(path),
            ),
        ];
        final threadEntries = by.isEmpty
            ? const <GoToEntry>[]
            : _threadsFound(ref, review, by, palette);
        groups.addAll([
          ('Symbols', symbolEntries, whole),
          ('Files', fileEntries, whole),
          ('Threads', threadEntries, whole),
        ]);
      case _Mode.words:
        // Your words' set is whole once you've stopped typing and every
        // folder's find is in; one that failed finds none, and says why.
        var whole = settled == words;
        final found = <({String file, FilesMatch match})>[];
        if (settled.isNotEmpty) {
          // Each folder by its key, at its head, a PR's clone's code at its
          // head too (S209).
          for (final (:key, :head) in _foldersOf(review)) {
            final linesOf = reviewLinesProvider((
              page: review.page,
              folder: key,
              head: head,
              words: settled,
            ));
            final read = ref.watch(linesOf);
            failed(
              'In files',
              "Couldn't look in the files",
              read.error,
              linesOf,
            );
            if (read.isLoading) whole = false;
            for (final match in read.value?.lines ?? const <FilesMatch>[]) {
              found.add((
                file: key.isEmpty ? match.path : '$key/${match.path}',
                match: match,
              ));
            }
          }
        }
        if (whole) inFiles.value = (words: settled, lines: found);
        pending = !whole;
        final (words: by, :lines) = inFiles.value;
        final lineEntries = <GoToEntry>[];
        for (final (:file, :match) in lines.take(mostLines)) {
          final start = match.text.toLowerCase().indexOf(by.toLowerCase());
          final text = match.text.trim();
          final cut = match.text.length - match.text.trimLeft().length;
          lineEntries.add(
            GoToEntry(
              // Its file's mark (review.md, *File icons*).
              lead: FileMark(path: file),
              name: text,
              marks: start < cut
                  ? const []
                  : [for (var at = 0; at < by.length; at++) start - cut + at],
              what: '',
              where: '${file.split('/').last} · ${match.line}',
              pick: GoToLine((
                path: file,
                side: CodeSide.head,
                line: match.line,
                start: start < 0 ? 0 : start,
                length: start < 0 ? 0 : by.length,
                text: match.text,
              )),
            ),
          );
        }
        groups.add(('In files', lineEntries, whole));
      case _Mode.keys:
        groups.add((
          'Every key',
          [for (final key in _keys(palette)) key],
          true,
        ));
    }
    // The rows a choice can stand on: your words' own that open something.
    final own = <GoToEntry>[];
    for (final (_, group, ours) in groups) {
      final opening = group.where((entry) => entry.pick != null);
      entries.addAll(opening);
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
        case LogicalKeyboardKey.arrowDown when entries.isNotEmpty:
          if (shown && own.isNotEmpty) step(1);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.arrowUp when entries.isNotEmpty:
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
    final rows = <Widget>[];
    for (final (name, group, _) in groups) {
      final failure = failures[name];
      if (group.isEmpty && failure == null) continue;
      rows.add(
        SectionLabel(name, padding: const EdgeInsets.fromLTRB(16, 10, 16, 4)),
      );
      for (final entry in group) {
        rows.add(
          GoToRow(
            entry: entry,
            chosen: identical(entry, chosen),
            onTap: switch (entry.pick) {
              final pick? => () => onPick(pick),
              null => null,
            },
          ),
        );
      }
      if (failure != null) {
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: OnItsWayLine.failed(failure),
          ),
        );
      }
    }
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
          file: file,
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
        reviewThreadStandingOf(thread, review.github) == Standing.settled
        ? 1
        : 0;
    found.sort((a, b) => settled(a.$1).compareTo(settled(b.$1)));
    final entries = <GoToEntry>[];
    for (final (thread, lines, said, inName, inWords) in found.take(
      mostThreads,
    )) {
      final at = switch (lines) {
        (first: 0, last: 0, file: _, outdated: _) => 'The file',
        (:final first, :final last, file: _, outdated: _) when first == last =>
          'Line $first',
        (:final first, :final last, file: _, outdated: _) =>
          'Lines $first–$last',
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
          where: reviewThreadOpen(thread) ? '' : 'Resolved',
          pick: GoToThread(thread.key),
        ),
      );
    }
    return entries;
  }

  /// Where [words] stand whole in [text], case aside; null where they
  /// don't.
  static List<int>? _wordsIn(String text, String words) {
    final at = text.toLowerCase().indexOf(words.toLowerCase());
    if (at < 0) return null;
    return [for (var each = 0; each < words.length; each++) at + each];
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

/// [path]'s file's name, as a row leads with it.
String _nameOf(String path) => path.split('/').last;

/// [path]'s folder, as a row says where a file is.
String _folderOf(String path) {
  final at = path.lastIndexOf('/');
  return at < 0 ? '' : path.substring(0, at);
}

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
/// ([KeptInSight]).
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

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final row = Container(
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: chosen ? palette.accentSoft : null,
        borderRadius: BorderRadius.circular(Radii.control(34)),
      ),
      child: Row(
        spacing: 10,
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
          // Its name, then what it is, each cut short when the row is too
          // narrow, the name last; where it is at the row's end.
          Expanded(
            child: Row(
              spacing: 10,
              children: [
                Flexible(
                  flex: 3,
                  child: MatchedText(
                    entry.name,
                    marks: entry.marks,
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
                    style: entry.nameMono
                        ? TextStyle(
                            fontFamily: Fonts.code,
                            fontSize: 12.5,
                            color: palette.ink,
                          )
                        : TextStyle(fontSize: FontSizes.s, color: palette.ink),
                  ),
                ),
                Flexible(
                  flex: 2,
                  child: MatchedText.runs(
                    entry.said ?? [TextSpan(text: entry.what)],
                    marks: entry.whatMarks,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (entry.where.isNotEmpty)
            Text(
              entry.where,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11,
                color: palette.ink4,
              ),
            ),
        ],
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) return row;
    return KeptInSight(
      kept: chosen,
      child: Semantics(
        button: true,
        selected: chosen,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(onTap: onTap, child: row),
        ),
      ),
    );
  }
}

/// [runs], or [text], on one line, cut short, the letters at [marks] of
/// what they read together in the app's gold and strong (round 4's n38:
/// `--hl`, the accent mixed with a third of the ink on light, the accent
/// on dark), over each run's own style; [inset]'s child among them before
/// its letter.
class MatchedText extends StatelessWidget {
  const MatchedText(
    String this.text, {
    super.key,
    required this.marks,
    required this.style,
    this.inset,
  }) : runs = null;

  const MatchedText.runs(
    List<TextSpan> this.runs, {
    super.key,
    required this.marks,
    required this.style,
    this.inset,
  }) : text = null;

  final String? text;
  final List<TextSpan>? runs;
  final List<int> marks;
  final TextStyle style;
  final ({int at, Widget child})? inset;

  /// The gold the matching letters take.
  static Color goldOf(BuildContext context) {
    final palette = Palette.of(context);
    return Theme.of(context).brightness == Brightness.dark
        ? palette.accent
        : Color.lerp(palette.ink, palette.accent, .66)!;
  }

  @override
  Widget build(BuildContext context) {
    final marked = marks.toSet();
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
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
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

/// A thread's lines as Go to names them: where they stand, or, [outdated],
/// as they were written.
typedef _Named = ({String file, int first, int last, bool outdated});
