import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/code_grammar.dart' show CodeGrammar;
import '../model/markdown_edits.dart';
import '../model/page_change.dart';
import '../model/review.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart' show Tabs;
import '../widgets/glyph.dart';
import 'page_edit.dart' show PageMode;
import 'review_code.dart' show PageRead;
import 'window_place.dart' show KeptWhole, keptFileHere, writeWhole;

// A review's Markdown files as their pages (review.md, *A Markdown file reads as
// its page*): which way this device reads them, picked once for all, and each
// read into its page off the texts and the change the review holds.

/// The file this device keeps how its reviews read a Markdown file in, beside
/// the window's other files ([keptFileHere]).
class ReviewPagesFile with KeptWhole<PageMode> {
  ReviewPagesFile(this.file);

  final File file;

  /// `review_pages.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static ReviewPagesFile? here() => switch (keptFileHere('review_pages.json')) {
    final file? => ReviewPagesFile(file),
    null => null,
  };

  /// How they read, as kept; as their pages while nothing is, or what's kept
  /// can't be read as a pick.
  @override
  Future<PageMode> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return PageMode.read;
    }
  }

  /// Keeps [mode], whole or not at all ([writeWhole]).
  @override
  Future<void> write(PageMode mode) => writeWhole(file, encode(mode));

  static PageMode decode(String kept) {
    try {
      if (jsonDecode(kept) case {'mode': 'markdown'}) return PageMode.markdown;
    } on FormatException {
      // Not a pick.
    }
    return PageMode.read;
  }

  static String encode(PageMode mode) => jsonEncode({'mode': mode.name});
}

/// Where this device keeps how its reviews read a Markdown file, which `main`
/// sets; none in tests, unless one gives it.
final reviewPagesFileProvider = Provider<ReviewPagesFile?>((ref) => null);

/// How they read as the window starts, as kept ([ReviewPagesFile]), which `main`
/// sets.
final reviewPagesAtStartProvider = Provider<PageMode>((ref) => PageMode.read);

/// How every Markdown file of every review reads on this device: as its page, or
/// as its Markdown, kept for the next window.
final reviewPagesProvider = NotifierProvider<ReviewPages, PageMode>(
  ReviewPages.new,
);

class ReviewPages extends Notifier<PageMode> {
  @override
  PageMode build() => ref.read(reviewPagesAtStartProvider);

  void choose(PageMode mode) {
    if (mode == state) return;
    state = mode;
    ref.read(reviewPagesFileProvider)?.keep(mode);
  }
}

/// Read and Markdown in the head of a Markdown file in a review (design page
/// 143, rule 1): Files' own switch without Edit; one button where the head is
/// too narrow for its words.
class ReviewPageSwitch extends ConsumerWidget {
  const ReviewPageSwitch({super.key, this.worded = true});

  final bool worded;

  /// What the button alone says a click does.
  static const showsMarkdown = 'Show its Markdown';
  static const showsPage = 'Read it as its page';

  /// How wide its words stand in [context]'s type.
  static double widthIn(BuildContext context) =>
      _tabs(PageMode.read, onChosen: (_) {}).wholeWidthIn(context);

  static Tabs<PageMode> _tabs(
    PageMode chosen, {
    required ValueChanged<PageMode> onChosen,
  }) => Tabs<PageMode>(
    values: const [PageMode.read, PageMode.markdown],
    chosen: chosen,
    labelOf: (mode) => mode.label,
    onChosen: onChosen,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(reviewPagesProvider);
    final choose = ref.read(reviewPagesProvider.notifier).choose;
    if (worded) return _tabs(mode, onChosen: choose);
    final markdown = mode == PageMode.markdown;
    return IconButtonGhost(
      glyph: Glyphs.code,
      label: PageMode.markdown.label,
      tip: markdown ? showsPage : showsMarkdown,
      pressed: markdown,
      onPressed: () => choose(markdown ? PageMode.read : PageMode.markdown),
    );
  }
}

/// Whether the file at [path] is a Markdown one, which reads as its page.
bool readsAsPage(String path) => _markdown.hasMatch(path);
final _markdown = RegExp(r'\.(md|mdx|markdown)$', caseSensitive: false);

/// The pages a review's code read its Markdown files into, the latest [most] of
/// them, by their paths: a short one as it's asked, a longer one on another
/// thread, told as it comes.
class PagesRead extends ChangeNotifier {
  /// How many it keeps at the least.
  static const least = 24;

  /// How many files the code shows: it keeps a page for each, as the code asks
  /// for all of them each time it builds ([of]). With room for fewer, each would
  /// take another's place, and be read anew without end.
  int shows = 0;

  final _read =
      <
        String,
        ({(String?, String?) at, List<ReviewChange> of, PageRead? read})
      >{};
  var _disposed = false;

  /// How [file] reads, its lines read and its texts, [textOf] at each end, as
  /// far as they came, [failed] for one that couldn't be: as its page, or on its
  /// way to it; null for one that reads as its lines: no Markdown, one folded or
  /// binary, one whose text can't be read, or can't be read as a page.
  PageRead? of(
    ReviewFile file, {
    required List<String>? Function(CodeSide side) textOf,
    required bool Function(CodeSide side) failed,
  }) {
    if (file.folded || !_hasPage(file)) return null;
    final ends = _endsOf(file);
    // A server from before a file's text came by its blob, or one that can't
    // give it.
    if (ends.any((side) => file.blobAt(side) == null || failed(side))) {
      return null;
    }
    if (file.linesComing || file.changes.isEmpty) return null;
    final texts = {for (final side in ends) side: textOf(side)};
    if (texts.values.contains(null)) return (page: null);
    final at = (file.oldBlob, file.newBlob);
    if (_read.remove(file.path) case final kept?
        when kept.at == at &&
            (identical(kept.of, file.changes) ||
                listEquals(kept.of, file.changes))) {
      _read[file.path] = kept;
      return kept.read;
    }
    PageRead? keep(PageRead? read) {
      _read[file.path] = (at: at, of: file.changes, read: read);
      while (_read.length > math.max(least, shows)) {
        _read.remove(_read.keys.first);
      }
      return read;
    }

    final ask = _askOf(file, texts);
    if (_atOnce(ask)) return keep(_readNow(ask));
    unawaited(
      _readApart(ask).then((read) {
        if (_disposed) return;
        final kept = _read[file.path];
        if (kept == null ||
            kept.at != at ||
            !identical(kept.of, file.changes)) {
          return;
        }
        keep(read);
        notifyListeners();
      }),
    );
    return keep((page: null));
  }

  /// How [file] reads once, as a commit's file in History does, with its texts
  /// at both its ends, [base] and [head]: as its page, or null for one that
  /// reads as its lines, as [of] has it.
  static Future<PageRead?> once(
    ReviewFile file, {
    required List<String>? base,
    required List<String>? head,
  }) async {
    if (!_hasPage(file) || file.changes.isEmpty) return null;
    final texts = {
      for (final side in _endsOf(file))
        side: side == CodeSide.base ? base : head,
    };
    if (texts.values.contains(null)) return null;
    final ask = _askOf(file, texts);
    return _atOnce(ask) ? _readNow(ask) : _readApart(ask);
  }

  /// Whether [file] has a page at its head for Find to look in: one [of] reads
  /// as a page, once its text comes.
  static bool finds(ReviewFile file) =>
      _hasPage(file) &&
      !file.folded &&
      file.changes.isNotEmpty &&
      file.newBlob != null &&
      file.status != ReviewFileStatus.removed;

  /// What the pages of [texts], each file's by its path, read as ([pageRowsOf]),
  /// on another thread where they're long; none for one that can't be read as a
  /// page.
  static Future<Map<String, List<PageRow>>> rowsOf(
    Map<String, String> texts,
  ) async {
    Map<String, List<PageRow>> read() => {
      for (final MapEntry(key: path, value: text) in texts.entries)
        path: ?_rowsIn(path, text),
    };
    final long = texts.values.fold(0, (sum, text) => sum + text.length);
    if (CodeGrammar.shared.readsAtOnce(long)) return read();
    try {
      return await Isolate.run(read);
    } on Object {
      // No thread to read them on.
      return read();
    }
  }

  /// The line of [text], the file at [path]'s, whose heading a link names by
  /// [anchor] ([headingLineIn]), read on another thread for a long one; null for
  /// none, as in a file that's no Markdown. With [now], where it stands in what
  /// the file reads since.
  static Future<int?> headingLine(
    String path,
    String text,
    String anchor, {
    String? now,
  }) async {
    if (!readsAsPage(path)) return null;
    final mdx = _isMdx(path);
    int? read() => headingLineIn(text, anchor, mdx: mdx, now: now);
    final length = math.max(text.length, now?.length ?? 0);
    if (CodeGrammar.shared.readsAtOnce(length)) return read();
    try {
      return await Isolate.run(read);
    } on Object {
      // No thread to read it on.
      return read();
    }
  }

  static List<PageRow>? _rowsIn(String path, String text) {
    try {
      return pageRowsOf(text, mdx: _isMdx(path));
    } on Object catch (error, trace) {
      _told(error, trace);
      return null;
    }
  }

  /// The page [edits]' text is, your changes that wait for Save in it, as a
  /// review's file is read; null for one with nothing on its page.
  static FutureOr<PageRead?> ofEdits(MarkdownEdits edits, {bool mdx = false}) {
    final ask = (
      was: edits.written.join('\n'),
      now: edits.text,
      changes: pageLinesOfEdits(edits),
      mdx: mdx,
    );
    return _atOnce(ask) ? _readNow(ask) : _readApart(ask);
  }

  static bool _isMdx(String path) => path.toLowerCase().endsWith('.mdx');

  static bool _hasPage(ReviewFile file) =>
      readsAsPage(file.path) && !file.binary;

  /// The ends [file] is at.
  static List<CodeSide> _endsOf(ReviewFile file) => [
    if (file.status != ReviewFileStatus.added) CodeSide.base,
    if (file.status != ReviewFileStatus.removed) CodeSide.head,
  ];

  static _Ask _askOf(ReviewFile file, Map<CodeSide, List<String>?> texts) => (
    was: texts[CodeSide.base]?.join('\n'),
    now: texts[CodeSide.head]?.join('\n'),
    changes: pageLinesOf(file),
    mdx: _isMdx(file.path),
  );

  static bool _atOnce(_Ask ask) => CodeGrammar.shared.readsAtOnce(
    (ask.was?.length ?? 0) + (ask.now?.length ?? 0),
  );

  static PageRead? _readNow(_Ask ask) {
    try {
      final page = PageChange.read(
        was: ask.was,
        now: ask.now,
        changes: ask.changes,
        mdx: ask.mdx,
      );
      return page == null ? null : (page: page);
    } on Object catch (error, trace) {
      _told(error, trace);
      return null;
    }
  }

  /// A file reads as its lines, as one no page can be read from; what went wrong
  /// is said to the log, as any other of the app's.
  static void _told(Object error, StackTrace trace) => FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: trace,
      context: ErrorDescription('while reading a Markdown file as a page'),
    ),
  );

  static Future<PageRead?> _readApart(_Ask ask) async {
    try {
      return await Isolate.run(() => _readNow(ask));
    } on Object {
      // No thread to read it on.
      return _readNow(ask);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// What a page is read from ([PageChange.read]).
typedef _Ask = ({
  String? was,
  String? now,
  List<List<PageLine>> changes,
  bool mdx,
});
