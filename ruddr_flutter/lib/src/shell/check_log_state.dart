import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/counts.dart' show withThousands;
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/check_log.dart';
import '../model/highlight.dart';
import '../model/log_text.dart';
import '../model/page.dart' show PageId;
import '../model/review.dart';
import 'files_view.dart' show filesFindPause;
import 'review_code.dart' show CodeLanguage;

// What a check's log holds of it as you read it (A750; design page 149): what
// the check did, as the server tells it, and the lines the view came to, read as
// it comes to them.

/// A check of a review, by its row's id.
typedef CheckOf = ({PageId page, String check});

/// Whether the server reads no check's log, as one from before S970: today's
/// list stands then, with GitHub's door. Told by its answer, and forgotten as
/// the server comes back, maybe a newer one.
final checkLogsLackProvider = NotifierProvider<CheckLogsLack, bool>(
  CheckLogsLack.new,
);

class CheckLogsLack extends Notifier<bool> {
  @override
  bool build() {
    final heardAgain = ref.watch(backendProvider).reach.heardAgain;
    void back() => state = false;
    heardAgain.addListener(back);
    ref.onDispose(() => heardAgain.removeListener(back));
    return false;
  }

  void lacks() => state = true;
}

/// Check [CheckOf]'s log, while something shows it.
final checkLogProvider = Provider.autoDispose.family<CheckLogBook, CheckOf>((
  ref,
  of,
) {
  final book = CheckLogBook(
    ref.watch(backendProvider),
    of,
    lacks: ref.read(checkLogsLackProvider.notifier).lacks,
  );
  ref.onDispose(book.dispose);
  return book;
});

/// A line of a log as the view draws it: its words, its colours, what GitHub
/// marks it as, and the files it names.
typedef LogLine = ({
  String text,
  List<CodeToken> tokens,
  CheckLineMark? mark,
  List<LogPlace> places,
});

/// The lines you selected of a log, from [first] to [last], and their words.
typedef LogTaken = ({int first, int last, String text});

/// What's held of check [of]'s log: what the check did ([read]), followed until
/// it's let go, and its lines, each read once, as the view comes to it
/// ([needs]). It tells its listeners each time either moves.
class CheckLogBook extends ChangeNotifier {
  CheckLogBook(this._backend, this.of, {required this._lacks}) {
    _follow();
    _backend.reach.heardAgain.addListener(_heardAgain);
  }

  final Backend _backend;
  final CheckOf of;
  final VoidCallback _lacks;

  /// How many lines it asks for at once: some ten views; and as many as came of
  /// those last asked for, where the server held to its bound of what it gives in
  /// one go, so that what the view wants is among the next.
  static const chunk = 500;
  var _chunk = chunk;

  /// How long it waits before it asks again where the files a log names are,
  /// once the server couldn't say.
  static const _filesAgain = Duration(seconds: 5);

  /// What the check did, as last told; null until then.
  CheckRead? get read => _read;
  CheckRead? _read;

  /// Whether it was told while the check still ran: its log then comes under
  /// the steps you were reading.
  bool get ran => _ran;
  var _ran = false;

  /// Why the check, or lines of its log, couldn't be read; null while neither
  /// failed.
  Object? get failed => _readFailed ?? _linesFailed;
  Object? _readFailed;
  Object? _linesFailed;

  final _lines = <int, LogLine>{};

  /// The words you selected of it, for Ask an agent to take along; null for
  /// none.
  final taken = ValueNotifier<LogTaken?>(null);

  StreamSubscription<CheckTold>? _told;

  /// The lines the view wants, in the order it wants them, and whether some are
  /// on their way.
  var _wanted = const <int>[];
  var _reading = false;

  /// Where each file its lines name is in the repository, null for one that
  /// isn't there; and those not known yet.
  final _files = <String, String?>{};
  final _filesAsked = <String>{};
  Timer? _filesWait;
  var _asksFiles = false;

  var _gone = false;

  /// Its lines' colours and the files they name, as the code takes them: anew
  /// each time some came.
  CodeLanguage get language => _language;
  CodeLanguage _language = CodeLanguage.none;
  final _tokens = <int, List<CodeToken>>{};

  /// The file a log's lines stand in, as the code's rows name it.
  static const file = ReviewFile(path: 'log', changes: []);

  /// Line [number]; null for one not read yet.
  LogLine? lineAt(int number) => _lines[number];

  /// How many times lines of it came, for what's worked out from them to be
  /// worked out again.
  int get came => _came;
  var _came = 0;

  /// The file [place] leads to in the repository; null for none, and until
  /// it's known.
  String? fileOf(LogPlace place) => _files[place.path];

  void _follow() {
    _told = _backend
        .watchReviewCheck(of.page, of.check)
        .listen(
          (told) {
            _readFailed = null;
            _read = told.check;
            _ran =
                _ran ||
                told.check.steps.any(
                  (step) => step.state == ReviewChecksState.running,
                );
            if (told.lines case final lines?) _hold(lines);
            notifyListeners();
          },
          onError: (Object error) {
            if (error is ServerLacks) return _lacks();
            _readFailed = error;
            notifyListeners();
          },
        );
  }

  /// The server is reached again: what couldn't be read is asked for once more.
  void _heardAgain() {
    if (failed != null) again();
  }

  /// Reads again what couldn't be.
  void again() {
    if (_readFailed != null) {
      _readFailed = null;
      unawaited(_told?.cancel());
      _follow();
    }
    _linesFailed = null;
    notifyListeners();
    unawaited(_readOn());
  }

  /// The view comes to [lines]: those not held are read, the first of them
  /// first, and the files they name looked for.
  void needs(List<int> lines) {
    _wanted = lines;
    unawaited(_readOn());
    unawaited(_lookForFiles());
  }

  /// The lines to read next, [_chunk] at the most: from the first one wanted that
  /// isn't held on, as far as none is, then back from it, for the view to scroll
  /// into. Null once it has all it wants.
  (int, int)? _missing() {
    final wanted = _wanted
        .where((line) => !_lines.containsKey(line))
        .firstOrNull;
    if (wanted == null) return null;
    final (low, high) = switch (_read?.log) {
      CheckLog(:final firstLine?, :final lastLine?) => (firstLine, lastLine),
      _ => (wanted, wanted),
    };
    var first = wanted, last = wanted;
    while (last - first < _chunk - 1 &&
        last < high &&
        !_lines.containsKey(last + 1)) {
      last++;
    }
    while (last - first < _chunk - 1 &&
        first > low &&
        !_lines.containsKey(first - 1)) {
      first--;
    }
    return (first, last);
  }

  Future<void> _readOn() async {
    if (_reading || _linesFailed != null) return;
    _reading = true;
    try {
      while (!_gone) {
        final missing = _missing();
        if (missing == null) return;
        final (first, last) = missing;
        final came = await _backend.reviewCheckLines(
          of.page,
          of.check,
          first,
          last,
        );
        if (_gone) return;
        // The rest of those asked for is asked for from where these end; none at
        // all are lines it has nothing of, with no words, never asked for again.
        if (came.lines.isEmpty) {
          for (var number = first; number <= last; number++) {
            _lines.putIfAbsent(number, () => _drawn(const CheckLogLine('')));
          }
        } else {
          final asked = last - first + 1;
          _chunk = came.lines.length < asked ? came.lines.length : chunk;
          _hold(came);
        }
        notifyListeners();
        unawaited(_lookForFiles());
      }
    } on Object catch (error) {
      if (_gone) return;
      _linesFailed = error;
      notifyListeners();
    } finally {
      _reading = false;
    }
  }

  void _hold(CheckLogLines lines) {
    _came++;
    for (final (at, line) in lines.lines.indexed) {
      final number = lines.first + at;
      _lines[number] = _drawn(line);
      _colour(number);
    }
    _coloursCame();
  }

  static LogLine _drawn(CheckLogLine line) {
    final (:text, :tokens) = logTextOf(line.text);
    return (
      text: text,
      tokens: switch (line.mark) {
        // What stands back: what an action is called, and what a run writes for
        // its author.
        CheckLineMark.action || CheckLineMark.debug when text.isNotEmpty => [
          CodeToken(0, text.length, CodeKind.faint),
        ],
        _ => tokens,
      },
      mark: line.mark,
      places: line.mark == CheckLineMark.group ? const [] : logPlacesIn(text),
    );
  }

  /// Line [number]'s colours, those of the files it names that are there in
  /// theirs.
  void _colour(int number) {
    final line = _lines[number]!;
    final tokens = withPlaces(line.tokens, [
      for (final place in line.places)
        if (fileOf(place) != null) place,
    ]);
    if (tokens.isEmpty) {
      _tokens.remove(number);
    } else {
      _tokens[number] = tokens;
    }
  }

  void _coloursCame() => _language = CodeLanguage(
    grammar: {file.path: ReviewFileCode(head: _tokens)},
  );

  /// Asks where the files that the lines in view name are, all at once, one call
  /// at a time, each once, until none in view is left to ask of: those you came
  /// to while a call was on its way too.
  Future<void> _lookForFiles() async {
    if (_asksFiles || _filesWait != null) return;
    _asksFiles = true;
    try {
      while (!_gone) {
        final paths = {
          for (final number in _wanted)
            for (final place in _lines[number]?.places ?? const <LogPlace>[])
              if (_filesAsked.add(place.path)) place.path,
        }.toList();
        if (paths.isEmpty) return;
        final List<String?> found;
        try {
          found = await _backend.reviewCheckFiles(of.page, of.check, paths);
        } on Object {
          if (_gone) return;
          // Its lines stay as they are; it asks again a little later, of those in
          // view then.
          _filesAsked.removeAll(paths);
          _filesWait = Timer(_filesAgain, () {
            _filesWait = null;
            unawaited(_lookForFiles());
          });
          return;
        }
        if (_gone) return;
        _filesCame(paths, found);
      }
    } finally {
      _asksFiles = false;
    }
  }

  /// [paths] lead to [found], in their order: those that are there take their
  /// colour in the lines that name them.
  void _filesCame(List<String> paths, List<String?> found) {
    for (final (at, path) in paths.indexed) {
      _files[path] = found.elementAtOrNull(at);
    }
    final there = {
      for (final path in paths)
        if (_files[path] != null) path,
    };
    if (there.isEmpty) return;
    for (final MapEntry(key: number, value: line) in _lines.entries) {
      if (line.places.any((place) => there.contains(place.path))) {
        _colour(number);
      }
    }
    _coloursCame();
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _backend.reach.heardAgain.removeListener(_heardAgain);
    _filesWait?.cancel();
    unawaited(_told?.cancel());
    taken.dispose();
    super.dispose();
  }
}

/// What a log's Find holds (A750; shell.md, *One Find*): your words, the lines
/// that hold them, and the one you're on.
@immutable
class CheckFinding {
  const CheckFinding({
    this.open = false,
    this.typed = '',
    this.found,
    this.on,
    this.failed,
    this.asks = 0,
  });

  /// Whether its field stands in the log's head.
  final bool open;
  final String typed;

  /// What it found, none until it did; those before, while it looks for other
  /// words.
  final CheckFound? found;

  /// The one of [found]'s lines you're on; null for none.
  final int? on;

  /// Why it couldn't look; null while it could.
  final Object? failed;

  /// How many times you asked for it, each putting the cursor in it again.
  final int asks;

  /// The number of the line you're on.
  int? get line => switch ((found, on)) {
    (final found?, final on?) => found.lines.elementAtOrNull(on),
    _ => null,
  };

  /// What its field says at its end: which you're on, of how many.
  String? get says => switch ((found, on)) {
    (null, _) => failed == null ? null : "Couldn't look",
    ((lines: [], all: _), _) => 'No results',
    // The server gives the first of very many.
    ((:final lines, :final all), final on?) when all > lines.length =>
      '${withThousands(on + 1)} of the first ${withThousands(lines.length)}',
    ((lines: _, :final all), final on?) =>
      '${withThousands(on + 1)} of ${withThousands(all)}',
    ((lines: _, :final all), null) => '${withThousands(all)} found',
  };

  CheckFinding _with({
    bool? open,
    String? typed,
    required CheckFound? found,
    required int? on,
    Object? failed,
    int? asks,
  }) => CheckFinding(
    open: open ?? this.open,
    typed: typed ?? this.typed,
    found: found,
    on: on,
    failed: failed,
    asks: asks ?? this.asks,
  );
}

/// The Find of a check's log, while something shows the log.
final checkFindProvider = NotifierProvider.autoDispose
    .family<CheckFind, CheckFinding, CheckOf>(CheckFind.new);

class CheckFind extends Notifier<CheckFinding> {
  CheckFind(this.of);

  final CheckOf of;

  /// The line you read from: the first in sight, which what it finds first is
  /// at or after; told by the view.
  int Function()? readsFrom;

  final _reads = KeyedReads<CheckOf>();
  Timer? _pause;

  @override
  CheckFinding build() {
    ref.onDispose(() => _pause?.cancel());
    return const CheckFinding();
  }

  /// Opens it, or puts the cursor in it again, your words selected.
  void ask() => state = state._with(
    open: true,
    found: state.found,
    on: state.on,
    failed: state.failed,
    asks: state.asks + 1,
  );

  /// Whether it closed for you to stay at what it found.
  bool get stayed => _stayed;
  var _stayed = false;

  /// It goes, and what it lit with it; its words stay for the next. You go back
  /// to where you read, unless it [stays] at what it found.
  void close({bool stays = false}) {
    _stayed = stays;
    _pause?.cancel();
    _reads.drop(of);
    state = CheckFinding(typed: state.typed, asks: state.asks);
  }

  /// You typed [words]: it looks for them once you pause.
  void look(String words) {
    _pause?.cancel();
    _reads.drop(of);
    if (FindWords.of(words).isEmpty) {
      state = state._with(typed: words, found: null, on: null);
      return;
    }
    state = state._with(
      typed: words,
      found: state.found,
      on: state.on,
      failed: state.failed,
    );
    _pause = Timer(filesFindPause, () => unawaited(_looks()));
  }

  Future<void> _looks() async {
    final read = _reads.begin(of);
    try {
      final found = await ref
          .read(backendProvider)
          .findInReviewCheck(of.page, of.check, state.typed);
      if (!ref.mounted || !read.lands) return;
      state = state._with(found: found, on: _nearest(found.lines));
    } on Object catch (error) {
      if (!ref.mounted || !read.lands) return;
      state = state._with(found: null, on: null, failed: error);
    }
  }

  /// The first of [lines] at the line you read from or after it, else the last
  /// before it.
  int? _nearest(List<int> lines) {
    if (lines.isEmpty) return null;
    final from = readsFrom?.call() ?? 0;
    final at = lines.indexWhere((line) => line >= from);
    return at < 0 ? lines.length - 1 : at;
  }

  /// Goes to the one [by] after the one you're on, as far as the last, or before
  /// it, as far as the first.
  void step(int by) {
    final found = state.found;
    final on = state.on;
    if (found == null || on == null) return;
    state = state._with(
      found: found,
      on: (on + by).clamp(0, found.lines.length - 1),
    );
  }
}
