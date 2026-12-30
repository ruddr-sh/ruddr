import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/counts.dart' show withThousands;
import 'package:ruddr_client/find_words.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../model/check_kinds.dart';
import '../model/check_log.dart';
import '../model/highlight.dart';
import '../model/review.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/found_words.dart';
import '../widgets/glyph.dart';
import '../widgets/in_column.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart' show GlideScrollView;
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'ask_agent.dart';
import 'check_log_rows.dart';
import 'check_log_state.dart';
import 'code_cursor.dart';
import 'code_layout.dart';
import 'code_peek.dart' show CodePopups;
import 'composer.dart' show composerDraftsProvider;
import 'find_field.dart';
import 'keys_place.dart' show KeysCode;
import 'last_acted.dart';
import 'list_groups.dart' show FoldChevron, ListButton;
import 'message_text.dart' show MessageText, launchLinkProvider;
import 'on_its_way.dart';
import 'on_show.dart' show OnShow;
import 'pages_state.dart' show agentPageProvider;
import 'review_checks.dart' show CheckLine, CheckMark, checkAskOf;
import 'review_code.dart';
import 'review_state.dart' show pullNumberOf;
import 'review_steps.dart' show TryAgainWords;
import 'review_tests.dart' show RowsGrowth;
import 'time.dart';
import 'window_keys.dart' show Keys;

/// How a log opens the files its lines name, which its pane shows (A750).
abstract interface class CheckLogFiles {
  /// Takes the pane to [line] of the file at [path] of the repository, as the
  /// check's [commit] has it: in the review, where that shows it there, and on
  /// the phone, else in the page's sheet. False for the log to show it itself.
  bool openLogFile(String path, {required int? line, required String? commit});

  /// [place]'s lines as [commit] has them, for the log's own peek.
  Future<CodePeekRead?> readLogFile(ReviewDefinition place, String? commit);

  /// What reads [read]'s file on, at [commit], as its peek scrolls.
  Future<CodePeekLines> Function(int from, int to)? logFileLines(
    CodePeekRead? read,
    String? commit,
  );
}

/// Where a log stands: how far down its view the row that says [line], by its
/// number in the log, which is its line's whatever its rows are by then.
typedef LogStood = ({int line, double at});

/// What you left of a log as another took its place, or the code, for it to stand
/// so again: what you opened and folded of it, the lines Find took you to, whose
/// groups stand open for them until you fold them, and where it stood.
class CheckLogLeft {
  final _folds = <LogFold, bool>{};
  final _found = <int>{};
  LogStood? _stood;

  /// Its check, as it stood while you read it: a new commit's checks have none of
  /// it.
  ReviewChecksRow? get row => _row;
  ReviewChecksRow? _row;
}

/// The words over a check's log (design page 149's `.lgh`): how it ended and how
/// long it took, and, once it's known, how the same check stands on [base], the
/// branch the PR goes into.
({String words, String? onBase}) checkEndedWords(
  ReviewChecksRow row,
  CheckRead? read, {
  required String base,
  required DateTime now,
}) {
  final state = switch (row.state) {
    ReviewChecksState.failed => 'Failed',
    ReviewChecksState.cancelled => 'Cancelled',
    ReviewChecksState.passed => 'Passed',
    ReviewChecksState.skipped => 'Skipped',
    ReviewChecksState.neutral => 'Ended',
    ReviewChecksState.running => null,
  };
  final time = CheckLine.timeOf(row, now);
  if (state == null) {
    final steps = read?.steps ?? const [];
    return (
      words: [
        time ?? 'Waits its turn',
        if (steps.isNotEmpty)
          '${stepsDone(steps)} of ${steps.length} steps done',
      ].join(' · '),
      onBase: null,
    );
  }
  final gone = read?.log.state == CheckLogState.gone;
  final day = switch (row.endedAt) {
    final ended? when gone => ' on ${wholeDateLabel(ended, now)}',
    _ => '',
  };
  return (
    words: time == null
        ? '$state$day'
        : '$state$day${gone ? ',' : ''} after $time',
    onBase: row.state != ReviewChecksState.failed
        ? null
        : switch (read?.onBase) {
            CheckOnBase.passed => 'passes on $base',
            CheckOnBase.failed => 'fails on $base too',
            CheckOnBase.notThere || null => null,
          },
  );
}

/// [text], lines of a log, as an ask to an agent quotes them: in a fence longer
/// than any in them.
String quotedLog(String text) {
  final longest = RegExp('`+')
      .allMatches(text)
      .fold(2, (most, ticks) => math.max(most, ticks.end - ticks.start));
  final fence = '`' * (longest + 1);
  return '$fence\n${text.trimRight()}\n$fence';
}

/// [row]'s log, a check of [review]'s, read as its code is (A750; design page
/// 149): each of its steps on a line, the one it ended at open at its end, its
/// head staying at the view's top while its lines are under it. While it runs its
/// steps stand there as they go, and its log takes their place as it comes. On
/// the desktop its head stands over it, with Find, Ask an agent and GitHub; the
/// phone's bar and its foot hold those.
class CheckLogView extends ConsumerStatefulWidget {
  CheckLogView({
    required this.review,
    required this.row,
    required this.files,
    required this.left,
    required this.shows,
    this.onBack,
    this.onAsking,
  }) : super(key: ValueKey(('log', row.id)));

  final Review review;
  final ReviewChecksRow row;
  final CheckLogFiles files;
  final CheckLogLeft left;

  /// Whether it's still the one its place shows, not one that goes.
  final bool Function() shows;

  /// Goes back to the list it covers, by a button at its head's start; null where
  /// that stands beside it, and on the phone, whose bar has its own.
  final VoidCallback? onBack;

  /// Told as its ask's sheet opens and closes.
  final ValueChanged<bool>? onAsking;

  /// How tall a step's row stands on the desktop, and on the phone at 100 %
  /// (design page 149's `.sp`).
  static const step = 30.0;
  static const phoneStep = 42.0;

  /// The room at a step's sides, and between what stands on it.
  static const _side = 14.0;
  static const _phoneSide = 16.0;
  static const _gap = 8.0;

  /// How far past its view, in rows, it asks for its lines.
  static const _ahead = 80;

  @override
  ConsumerState<CheckLogView> createState() => _CheckLogViewState();
}

class _CheckLogViewState extends ConsumerState<CheckLogView>
    with TickerProviderStateMixin {
  final _layout = CodeLayout();
  late final _scroll = CodeScrollController(_layout);
  late final _popups = CodePopups<Object?>(this)
    ..definitionMoved.addListener(_moved);
  final _cursor = CodeCursor();
  final _focus = FocusNode(debugLabel: "A check's log");
  late final VoidCallback _leaveEscapes = EscapeOrder.join(_escape);
  late final VoidCallback _leaveFinds = FindKeys.brings(_bringFind);

  /// What opens or folds now, each until it stands.
  final _growing = <LogFold, RowsGrowth>{};

  /// The one you opened whose first lines are still to come: it opens as they
  /// do.
  LogFold? _waits;

  /// Where you read as Find opened, which it goes back to as it closes.
  LogStood? _readFrom;

  /// Where it goes back to as it opens, while the line there is still to come: the
  /// row that says it is held there, and lets go once it [came].
  ({LogStood to, CodeRowHold hold, Completer<void> came})? _back;

  /// The lines that have been drawn, by their numbers, each with what it was
  /// drawn from.
  final _lines = <int, ({LogLine? from, CodeLine row})>{};

  /// The first line not read of each group in its rows whose end isn't known.
  var _awaited = const <int>[];

  /// What its rows were last laid out for.
  Object? _laidFor;

  /// How many times what it says stands open has moved.
  var _foldsMoved = 0;

  /// Whether it's still to stand where it opens: at the end of the step the check
  /// ended at, or where you left it.
  var _opensAt = true;

  /// The step the check ended at, once its lines stand open by themselves.
  int? _ended;

  /// The lines a finger holds or has taken on the phone.
  CodeLines? _held;

  CheckOf get _of => (page: widget.review.page, check: widget.row.id);
  late CheckLogBook _book;
  var _follows = false;

  /// Whether it's the log in front of you: not one that another takes the place
  /// of.
  bool get _onShow => widget.shows() && OnShow.now(context);

  CheckFind get _finds => ref.read(checkFindProvider(_of).notifier);
  Map<LogFold, bool> get _folds => widget.left._folds;
  Set<int> get _found => widget.left._found;
  bool get _phone => FormFactor.of(context) == FormFactor.phone;

  @override
  void initState() {
    super.initState();
    _leaveEscapes;
    _leaveFinds;
    _scroll.addListener(_asks);
    _cursor.addListener(_takes);
  }

  void _follow(CheckLogBook book) {
    if (_follows && identical(book, _book)) return;
    if (_follows) _book.removeListener(_moved);
    _follows = true;
    _book = book..addListener(_moved);
  }

  @override
  void deactivate() {
    // Before its rows go: where a log stood that had come, or was on its way
    // back to.
    if (_hasLines && (!_opensAt || _ended == null)) {
      widget.left._stood = switch (_back) {
        (:final to, :final hold, came: _) when hold.held => to,
        _ => _standsNow() ?? widget.left._stood,
      };
    }
    super.deactivate();
  }

  @override
  void dispose() {
    _leaveEscapes();
    _leaveFinds();
    if (_follows) _book.removeListener(_moved);
    for (final growth in _growing.values) {
      growth.dispose();
    }
    _popups.dispose();
    _cursor.dispose();
    _scroll.dispose();
    _layout.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _moved() {
    if (mounted) setState(() {});
  }

  /// Where it stands now, by the first line in sight; null before it has any.
  LogStood? _standsNow() {
    if (!_scroll.hasClients || _layout.rows.isEmpty) return null;
    final first = _layout.rowInView(0, _scroll.offset);
    if (first == null) return null;
    final rows = _layout.rows;
    for (final at in [
      for (var at = first; at < rows.length; at++) at,
      for (var at = first - 1; at >= 0; at--) at,
    ]) {
      if (_numberOf(rows[at]) case final line?) {
        return (line: line, at: _layout.inView(at, _scroll.offset));
      }
    }
    return null;
  }

  /// The number of the line that [row] says: its own, the one a group is named on,
  /// or the first of those folded under it. None for one whose lines stand under
  /// it, nor for one that has none.
  int? _numberOf(CodeRow row) => switch (row) {
    CodeLine(:final line) => line.newLine,
    CodeAside(key: LogGroup(:final line)) => line,
    CodeAside(key: final LogFold fold) when !_opens(fold) => switch (fold) {
      LogStep(:final number) => _stepOf(number)?.firstLine,
      LogBetween(:final first) => first,
      LogAfter() => stepsAfter(
        _book.read!,
      ).map((step) => step.firstLine).nonNulls.firstOrNull,
      LogGroup() => null,
    },
    _ => null,
  };

  /// The row that says line [number] now, as [_numberOf] reads it: its own, or the
  /// one it's folded under.
  CodeRowKey _rowOf(int number) => CodeRowGoing(() {
    final read = _book.read;
    final part = read == null ? null : partAt(read, number);
    final rows = [
      CodeRowOf(('aside', LogGroup(number))),
      CodeRowOf(_lineOf(number).id),
      if (part != null) CodeRowOf(('aside', foldOf(part))),
      const CodeRowOf(('aside', LogAfter())),
    ];
    return rows.firstWhere(
      (row) => row.indexIn(_layout) != null,
      orElse: () => rows[1],
    );
  });

  /// Holds the row that says [to]'s line where that has it, until the line has
  /// come: till then nobody knows whether it names a group, whose lines may be
  /// folded, nor what's folded over it.
  void _goBackTo(LogStood to) {
    final came = Completer<void>();
    _back = (
      to: to,
      came: came,
      hold: holdCodeRow(
        _layout,
        _scroll,
        _rowOf(to.line),
        at: to.at,
        until: came.future,
      ),
    );
    _backCame();
  }

  void _backCame() {
    if (_back case (
      :final to,
      :final came,
      hold: _,
    ) when _book.lineAt(to.line) != null) {
      _back = null;
      came.complete();
    }
  }

  // ---- What stands open.

  /// Whether [fold] stands open: as you left it, else a check's last step, with
  /// its groups, but for the command it ran, which one line names.
  bool _opens(LogFold fold) =>
      _folds[fold] ??
      switch (fold) {
        LogStep(:final number) => number == _ended,
        LogGroup(:final line) => switch (_book.read?.ended) {
          CheckStep(:final number, :final firstLine?, :final lastLine?)
              when number == _ended =>
            firstLine < line && line <= lastLine,
          _ => false,
        },
        LogAfter() => false,
        // A log that GitHub marks no steps in has nothing else to show.
        LogBetween() => _noSteps,
      };

  /// Whether [fold] stands open: by itself or by you, or for what Find took you to
  /// in it.
  bool _stands(LogFold fold) => _opens(fold) || _foundIn(fold).isNotEmpty;

  /// The lines Find took you to in [fold], a group that stands open for them, as
  /// its rows have it.
  List<int> _foundIn(LogFold fold) {
    if (fold is! LogGroup || _found.isEmpty) return const [];
    final index = _layout.indexOf(('aside', fold));
    return index == null
        ? const []
        : [
            for (final row
                in _layout.rows
                    .skip(index + 1)
                    .takeWhile((row) => row is! CodeAside))
              if (row case CodeLine(
                line: ReviewLine(:final newLine?),
              ) when _found.contains(newLine))
                newLine,
          ];
  }

  /// The first line of [step] that it has, for its rows to stand under it.
  bool _isRead(LogFold fold) => switch (fold) {
    LogStep(:final number) => switch (_stepOf(number)?.firstLine) {
      final first? => _book.lineAt(first) != null,
      null => true,
    },
    LogGroup(:final line) => _book.lineAt(line + 1) != null,
    LogBetween(:final first) => _book.lineAt(first) != null,
    LogAfter() => true,
  };

  /// Whether no step has lines of the log.
  bool get _noSteps =>
      _book.read?.steps.every((step) => step.firstLine == null) ?? true;

  CheckStep? _stepOf(int number) =>
      _book.read?.steps.where((step) => step.number == number).firstOrNull;

  /// Opens [fold] under its row, or folds it back into it (motion.md, *The
  /// review*): held where it stands, its lines read before they open.
  void _toggle(LogFold fold) {
    final opens = !_stands(fold);
    if (opens && !_isRead(fold)) {
      setState(() => _waits = _waits == fold ? null : fold);
      return _asks(anew: true);
    }
    _waits = null;
    _turn(fold, opens: opens);
  }

  void _turn(LogFold fold, {required bool opens}) {
    setState(() {
      if (!opens) _found.removeAll(_foundIn(fold));
      _folds[fold] = opens;
      _foldsMoved++;
    });
    _hold(fold, until: _grow(fold, opens: opens));
  }

  Future<void> _grow(LogFold fold, {required bool opens}) {
    final growth = _growing[fold] ??= RowsGrowth(
      this,
      Motion.of(context).medium,
      at: opens ? 0 : 1,
    );
    return (opens ? growth.clock.forward() : growth.clock.reverse()).then((_) {
      if (!mounted || !identical(_growing[fold], growth)) return;
      setState(() => _growing.remove(fold)?.dispose());
    });
  }

  /// Holds [fold]'s row where it stands until [until] ends, at the view's top for
  /// one kept there while its lines were under it ([holdCodeRow]).
  void _hold(LogFold fold, {required Future<void> until}) {
    final row = CodeRowOf(('aside', fold));
    final index = row.indexIn(_layout);
    if (index == null || !_scroll.hasClients) return;
    holdCodeRow(
      _layout,
      _scroll,
      row,
      at: math.max(0, _layout.inView(index, _scroll.offset)),
      until: until,
      past: true,
    );
  }

  // ---- Its rows.

  /// Lays out its rows as they stand, and as they'll stand once what moves has.
  void _layOut() {
    final read = _book.read;
    final sizes = (
      step: _phone
          ? TextSize.box(context, CheckLogView.phoneStep, fontSize: _phoneName)
          : CheckLogView.step,
      line: _phone
          ? ReviewPhoneCode.lineHeight * TextSize.times(context, _phoneCode)
          : codeLineHeight,
    );
    final held = _popups.held;
    final peekMoves =
        held != null &&
        (_popups.growth.isAnimating || _popups.settle.isAnimating);
    final moves = peekMoves || _growing.isNotEmpty;
    final laidFor = (
      read,
      _book.came,
      _foldsMoved,
      _ended,
      _found.length,
      sizes,
      held,
      moves,
      _popups.growth.status == AnimationStatus.reverse,
      Object.hashAllUnordered(_growing.keys),
    );
    if (laidFor == _laidFor) return;
    _laidFor = laidFor;
    LogRows rowsOf({required bool moving}) => logRowsOf(
      _book,
      opens: (fold) => _opens(fold) || moving && _growing.containsKey(fold),
      growth: (fold) => moving ? _growing[fold]?.growth : null,
      sizes: sizes,
      folds: !_book.ran,
      lineOf: _lineOf,
      found: _found,
    );
    final settled = rowsOf(moving: false);
    _awaited = settled.awaited;
    final rows = withPeek(settled.rows, _popups.settledOf(held));
    if (moves) {
      _layout.lay(
        withPeek(rowsOf(moving: true).rows, _popups.growingOf(held)),
        settled: rows,
      );
    } else {
      _layout.lay(rows);
    }
  }

  CodeLine _lineOf(int number) {
    final from = _book.lineAt(number);
    if (_lines[number] case (
      from: final was,
      :final row,
    ) when identical(was?.text, from?.text) && was?.mark == from?.mark) {
      return row;
    }
    final row = logLineOf(_book, number);
    _lines[number] = (from: from, row: row);
    return row;
  }

  /// Where it stands as it opens, its view [tall]: where you left it, or with the
  /// end of the step the check ended at at its foot, the row after that in sight.
  void _standsAsItOpens(double tall) {
    if (!_opensAt || _layout.rows.isEmpty) return;
    final left = widget.left._stood;
    if (left != null) {
      _opensAt = false;
      return _goBackTo(left);
    }
    final ended = _ended;
    if (ended == null) return;
    _opensAt = false;
    final foot = _layout.indexOf(('aside', (LogRow.foot, LogStep(ended))));
    if (foot == null) return;
    final next = foot + 1 < _layout.rows.length ? foot + 1 : null;
    final at = tall - CodeMetrics.log.foot - _layout.heightAt(next ?? foot);
    holdCodeRow(
      _layout,
      _scroll,
      CodeRowOf(_layout.rows[next ?? foot].id),
      at: at,
      until: Future<void>.value(),
    );
  }

  // ---- What it reads.

  /// What of its rows it last asked for the lines of.
  Object? _asked;

  /// Asks for the lines its view shows, those near them, and those what you
  /// opened waits for; [anew] though the view stands as it did.
  void _asks({bool anew = false}) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (!position.hasPixels || !position.hasViewportDimension) return;
    final first = _layout.rowInView(0, position.pixels);
    final last = _layout.rowInView(position.viewportDimension, position.pixels);
    if (first == null || last == null) return;
    final now = (first, last, _book.came, _laidFor);
    if (!anew && now == _asked) return;
    _asked = now;
    final rows = _layout.rows;
    int? numberAt(int at) => switch (rows[at]) {
      CodeLine(:final line) => line.newLine,
      _ => null,
    };
    _book.needs(
      {
        ?_back?.to.line,
        for (var at = first; at <= last; at++) ?numberAt(at),
        ?switch (_waits) {
          LogStep(:final number) => _stepOf(number)?.firstLine,
          LogGroup(:final line) => line + 1,
          LogBetween(:final first) => first,
          _ => null,
        },
        for (
          var at = math.max(0, first - CheckLogView._ahead);
          at < math.min(rows.length, last + CheckLogView._ahead);
          at++
        )
          ?numberAt(at),
        // The command it ran, which folds, for that to be done before you come
        // to it.
        if (_ended case final ended?) ?_stepOf(ended)?.firstLine,
        ..._awaited,
      }.toList(),
    );
  }

  /// What came opens what waited for it, and the step the check ended at.
  void _comes() {
    final read = _book.read;
    if (read == null) return;
    _backCame();
    final ended = read.log.state == CheckLogState.kept ? read.ended : null;
    if (ended?.firstLine != null && ended!.number != _ended) {
      final opensNow = _ended == null && !_book.ran;
      _ended = ended.number;
      final fold = LogStep(ended.number);
      if (!opensNow && _folds[fold] == null) {
        // It ended as you looked: its steps keep their places, and its log opens
        // under its own.
        _opensAt = false;
        _growing[fold] = RowsGrowth(this, Motion.of(context).medium, at: 0);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _hold(fold, until: _grow(fold, opens: true));
        });
      }
    }
    if (_waits case final waits? when _isRead(waits)) {
      _waits = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _turn(waits, opens: true);
      });
    }
  }

  // ---- What you select, and what goes with an ask.

  /// The lines the cursor selects, or a finger took, go along with an ask.
  void _takes() {
    if (!mounted) return;
    final range = _cursor.selects ? _cursor.rangeIn(_layout) : null;
    final text = range == null ? null : _cursor.copiedIn(_layout);
    _book.taken.value = text == null || text.trim().isEmpty
        ? null
        : (first: range!.first, last: range.last, text: text);
  }

  void _takeHeld(CodeLines? lines) {
    setState(() => _held = lines);
    _book.taken.value = lines == null
        ? null
        : (
            first: lines.first,
            last: lines.last,
            text: [
              for (var at = lines.first; at <= lines.last; at++)
                _book.lineAt(at)?.text ?? '',
            ].join('\n'),
          );
  }

  // ---- The files its lines name.

  void _openPlace(CodeLine row, CodeToken name) {
    final number = row.line.newLine;
    final line = number == null ? null : _book.lineAt(number);
    final place = line?.places
        .where((place) => place.start <= name.start && name.start < place.end)
        .firstOrNull;
    if (place == null) return;
    final path = _book.fileOf(place);
    if (path == null) return;
    final commit = _book.read?.commit;
    if (widget.files.openLogFile(path, line: place.line, commit: commit)) {
      return;
    }
    final ReviewDefinition at = (
      path: path,
      side: CodeSide.head,
      line: place.line ?? 1,
      start: 0,
      length: 0,
      text: '',
    );
    unawaited(
      _popups.ask(
        row,
        path.split('/').last,
        null,
        (ask) => widget.files.readLogFile(at, commit),
        onShown: () {
          if (!mounted) return;
          _popups.reveal(_layout, _scroll, Motion.of(context).medium);
        },
      ),
    );
  }

  Widget _peekOf(CodePeek peek) {
    final read = peek.read;
    return ReviewPeek(
      read,
      name: peek.name,
      settle: peek.settle,
      failed: switch (peek.failed) {
        final failed? => ViewFailed(
          "Couldn't read ${peek.name}",
          why: failed.why,
          again: failed.again,
        ),
        null => null,
      },
      onClose: _popups.close,
      rows: _layout.peekRowsOf(peek),
      rowsOf: _layout.peekLineRowsOf,
      readLines: widget.files.logFileLines(read, _book.read?.commit),
    );
  }

  // ---- Find in it.

  /// Ctrl+F while it shows: in it, but from Threads' lane beside the panel, which
  /// has a Find of its own.
  bool _bringFind() {
    if (!mounted || !_onShow || !_hasLines) return false;
    if (ref.read(actedInProvider) == ActedIn.lane &&
        FindKeys.showsIn(ActedIn.lane)) {
      return false;
    }
    if (ref.read(checkFindProvider(_of)).open) return false;
    _finds.ask();
    return true;
  }

  /// Find opened, from here or the phone's bar, or closed: you go back to where
  /// you read, unless you stayed at what it found.
  void _findTurned({required bool open}) {
    if (open) {
      _finds.readsFrom = () => _standsNow()?.line ?? 0;
      _readFrom = _standsNow();
      return;
    }
    final from = _readFrom;
    _readFrom = null;
    if (_finds.stayed) return _focus.requestFocus();
    if (from == null) return;
    unawaited(
      goToCodeRow(
        _layout,
        _scroll,
        _rowOf(from.line),
        alignment: 0,
        offset: from.at,
        glide: Motion.of(context).medium,
      ),
    );
  }

  /// Takes the log to line [number], which Find is on, the part of the log it's
  /// in and its group opening for it.
  void _goToFound(int number) {
    final read = _book.read;
    final part = read == null ? null : partAt(read, number);
    if (part == null) return;
    setState(() {
      _found.add(number);
      _foldsMoved++;
      if (standsAfter(read!, part)) _folds[const LogAfter()] = true;
      _folds[foldOf(part)] = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        goToCodeRow(
          _layout,
          _scroll,
          _rowOf(number),
          glide: Motion.of(context).medium,
        ),
      );
    });
  }

  /// What Escape does here, on the desktop: the phone's Back is its review's.
  bool _escape() {
    if (!mounted || _phone || !_onShow) return false;
    if (_popups.closes(_layout.rows)) {
      _popups.close();
      return true;
    }
    if (ref.read(checkFindProvider(_of)).open) {
      _finds.close();
      return true;
    }
    if (widget.onBack case final back?) {
      back();
      return true;
    }
    return false;
  }

  bool _keyed(KeyEvent event) {
    if (!_focus.hasPrimaryFocus) return false;
    final page = _scroll.hasClients
        ? math.max(
            1,
            (_scroll.position.viewportDimension / codeLineHeight).floor() - 1,
          )
        : 1;
    return _cursor.keyed(event, _layout, page: page);
  }

  // ---- What it draws.

  /// The type of a step's name on the phone, and of its code.
  static const _phoneName = 14.0;
  static const _phoneCode = 12.5;

  /// Whether it has lines to read, or will have.
  bool get _hasLines => _follows && _book.read?.log.state == CheckLogState.kept;

  @override
  Widget build(BuildContext context) {
    final phone = _phone;
    _popups.pace(Motion.of(context));
    widget.left._row = widget.row;
    _follow(ref.watch(checkLogProvider(_of)));
    final finding = ref.watch(checkFindProvider(_of));
    ref.listen(checkFindProvider(_of).select((finding) => finding.line), (
      _,
      line,
    ) {
      if (line != null) _goToFound(line);
    });
    ref.listen(
      checkFindProvider(_of).select((finding) => finding.open),
      (_, open) => _findTurned(open: open),
    );
    _comes();
    final body = _bodyOf(context, finding);
    final failed = _book.read == null ? null : _book.failed;
    return Semantics(
      container: true,
      label: 'The log',
      child: ColoredBox(
        color: Palette.of(context).page,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (phone) _why(context) else _head(context, finding),
            Expanded(child: body),
            if (failed != null) _failedLine(context, failed),
            if (phone) _foot(context),
          ],
        ),
      ),
    );
  }

  /// What stands in the log's place, or its rows.
  Widget _bodyOf(BuildContext context, CheckFinding finding) {
    final read = _book.read;
    final now = ref.read(clockProvider).now();
    final wait = switch (read) {
      null when _book.failed != null => ViewFailed.of(
        "Couldn't read its log",
        _book.failed!,
        again: _book.again,
      ),
      null => const ViewReading('Reading its log'),
      CheckRead(log: CheckLog(state: CheckLogState.gone, :final keptDays)) =>
        ViewNone(
          'GitHub no longer has this log',
          where: _goneWords(keptDays, now),
        ),
      CheckRead(log: CheckLog(state: CheckLogState.none), summary: null) =>
        const ViewNone('This check has no log'),
      _ => null,
    };
    return WaitsFor(
      wait: wait,
      builder: (context) => switch (_book.read) {
        CheckRead(log: CheckLog(state: CheckLogState.none), :final summary?) =>
          _summaryOf(context, summary),
        null => const SizedBox.shrink(),
        _ => _code(context, finding),
      },
    );
  }

  /// When a log GitHub deleted is from, and how long its repository keeps them.
  String? _goneWords(int? keptDays, DateTime now) {
    final from = switch (widget.row.endedAt) {
      final ended? => "It's from ${wholeDateLabel(ended, now)}",
      null => null,
    };
    final kept = keptDays == null
        ? null
        : '${_repository ?? 'its repository'} keeps logs for '
              '${keptDays == 1 ? '1 day' : '$keptDays days'}';
    return switch ((from, kept)) {
      (final from?, final kept?) => '$from, and $kept.',
      (final from?, null) => '$from.',
      (null, final kept?) => '${kept[0].toUpperCase()}${kept.substring(1)}.',
      (null, null) => null,
    };
  }

  /// The name of the repository the PR is of, as its address has it.
  String? get _repository => switch (Uri.tryParse(widget.review.url ?? '')) {
    Uri(:final pathSegments) when pathSegments.length > 1 => pathSegments[1],
    _ => null,
  };

  /// What another app wrote of its check.
  Widget _summaryOf(BuildContext context, String summary) => GlideScrollView(
    scrollbar: true,
    padding: _phone
        ? const EdgeInsets.fromLTRB(16, 12, 16, 24)
        : const EdgeInsets.fromLTRB(16, 12, 16, 28),
    child: InColumn(child: MessageText(summary, onPage: true)),
  );

  /// Its steps and their lines.
  Widget _code(BuildContext context, CheckFinding finding) {
    final phone = _phone;
    final palette = Palette.of(context);
    _layOut();
    WidgetsBinding.instance.addPostFrameCallback((_) => _asks());
    final code = phone
        ? ReviewPhoneCode(
            layout: _layout,
            ground: palette.page,
            scroll: _scroll,
            linesGutter: CodeGutter.phoneLog,
            metrics: CodeMetrics.phoneLog,
            language: _book.language,
            finds: true,
            foot: 0,
            marked: const {},
            notes: const [],
            taken: _held,
            asideOf: _asideOf,
            onMark: (_, _) {},
            onNote: _takeHeld,
            onThread: (_) {},
            onOpen: (_) {},
            onName: _openPlace,
          )
        : ReviewCode(
            layout: _layout,
            popups: _popups,
            scroll: _scroll,
            ground: palette.page,
            gutter: CodeGutter.log,
            metrics: CodeMetrics.log,
            language: _book.language,
            finds: true,
            cursor: _cursor,
            focus: _focus,
            marked: const {},
            asideOf: _asideOf,
            peekOf: _peekOf,
            onMark: (_, _) {},
            onStand: (_) {},
            onOpen: (_) {},
            onLine: (_) => _focus.requestFocus(),
            onName: _openPlace,
          );
    return KeysCode(
      focusNode: _focus,
      onKeyEvent: (_, event) =>
          _keyed(event) ? KeyEventResult.handled : KeyEventResult.ignored,
      child: FoundScope(
        words: finding.open && finding.typed.trim().isNotEmpty
            ? FindWords.of(finding.typed)
            : null,
        onId: finding.line?.toString(),
        child: LayoutBuilder(
          builder: (context, room) {
            _standsAsItOpens(room.maxHeight);
            return code;
          },
        ),
      ),
    );
  }

  /// Each of its own rows, as tall as the layout has it.
  Widget _asideOf(CodeAside aside) =>
      SizedBox(height: aside.height, child: _faceOf(aside));

  Widget _faceOf(CodeAside aside) => switch (aside.key) {
    LogStep(:final number) => switch (_stepOf(number)) {
      final step? => _LogStepRow(
        step: step,
        ended: number == _book.read?.ended?.number,
        open: _opens(LogStep(number)),
        onTap: _hasLines && step.firstLine != null
            ? () => _toggle(LogStep(number))
            : null,
      ),
      null => const SizedBox.shrink(),
    },
    LogAfter() => _LogLineRow(
      words: '${stepsAfter(_book.read!).length} steps after it',
      // Skipped where each of them was.
      state:
          stepsAfter(
            _book.read!,
          ).every((step) => step.state == ReviewChecksState.skipped)
          ? ReviewChecksState.skipped
          : ReviewChecksState.passed,
      time: _timeOf(stepsAfter(_book.read!)),
      open: _opens(const LogAfter()),
      onTap: () => _toggle(const LogAfter()),
    ),
    LogBetween(:final first) => _LogLineRow(
      words: _betweenWords(first),
      open: _opens(LogBetween(first)),
      onTap: () => _toggle(LogBetween(first)),
    ),
    LogGroup(:final line) => _LogGroupRow(
      line: line,
      words: _groupWords(line),
      open: _stands(LogGroup(line)),
      onTap: () => _toggle(LogGroup(line)),
    ),
    LogRow.missing => _LogWords(
      "Its first ${_megabytes(_book.read!.log.missingBytes)} MB aren't kept",
    ),
    LogRow.comes => _LogWords(
      widget.row.state == ReviewChecksState.running
          ? 'Its log comes once it ends.'
          : 'Reading its log',
    ),
    _ => const SizedBox.shrink(),
  };

  /// What the lines from [first] that are no step's are called: how many they are.
  String _betweenWords(int first) {
    final part = partAt(_book.read!, first);
    final lines = part == null ? 0 : part.last! - first + 1;
    return [
      withThousands(lines),
      if (!_noSteps) 'more',
      lines == 1 ? 'line' : 'lines',
    ].join(' ');
  }

  /// What the group on [line] is called: the command its step ran, where that's
  /// its first, else its own words.
  String _groupWords(int line) {
    final read = _book.read;
    final step = read == null ? null : partAt(read, line)?.step;
    return (step?.firstLine == line ? step?.runs : null) ??
        _book.lineAt(line)?.text ??
        '';
  }

  static int _megabytes(int bytes) => math.max(1, (bytes / (1 << 20)).round());

  /// How long [steps] took, all of them; null where GitHub doesn't say.
  static String? _timeOf(List<CheckStep> steps) {
    var all = Duration.zero;
    var told = false;
    for (final step in steps) {
      if (step case CheckStep(:final startedAt?, :final endedAt?)) {
        all += endedAt.difference(startedAt);
        told = true;
      }
    }
    return told ? tookLabel(all) : null;
  }

  /// How the check ended, its time and its base, in the small type.
  Widget _endedWords(BuildContext context, double size) {
    final palette = Palette.of(context);
    return Consumer(
      builder: (context, ref, _) => _Now(
        row: widget.row,
        builder: (context, now) {
          final (:words, :onBase) = checkEndedWords(
            widget.row,
            _book.read,
            base: widget.review.baseBranch,
            now: now,
          );
          return Text.rich(
            TextSpan(
              children: [
                TextSpan(text: words),
                if (onBase != null) ...[
                  const TextSpan(text: ' · '),
                  TextSpan(
                    text: onBase,
                    style: TextStyle(color: palette.ink2),
                  ),
                ],
              ],
            ),
            style: TextStyle(
              fontSize: size,
              height: 1.38,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: palette.ink3,
            ),
          );
        },
      ),
    );
  }

  // The head on the desktop (design page 149's `.lgh`).

  /// How tall a line of its name stands.
  static const _nameLine = 20.0;

  Widget _head(BuildContext context, CheckFinding finding) {
    final palette = Palette.of(context);
    final (:kind, :which) = checkNameOf(widget.row.name);
    final onGitHub = _onGitHub;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 8, 9),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.onBack case final back?)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButtonGhost(
                glyph: Glyphs.back,
                label: 'All checks',
                onPressed: back,
              ),
            ),
          // A ring and a ✕, however tall, on the middle of its name's line.
          Container(
            height: MediaQuery.textScalerOf(context).scale(_nameLine),
            padding: const EdgeInsets.only(right: 9),
            child: CheckMark(widget.row.state),
          ),
          Expanded(
            // Find takes the place of its words, whose room stays, so that the
            // log doesn't move as it opens and closes.
            child: Stack(
              children: [
                Visibility(
                  visible: !finding.open,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: kind,
                          children: [
                            if (which != null)
                              TextSpan(
                                text: ' ($which)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w400,
                                  color: palette.ink2,
                                ),
                              ),
                          ],
                        ),
                        style: TextStyle(
                          fontSize: FontSizes.m,
                          height: _nameLine / FontSizes.m,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                      _endedWords(context, FontSizes.s),
                    ],
                  ),
                ),
                if (finding.open)
                  Positioned.fill(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [CheckLogFind(of: _of)],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          if (_hasLines)
            IconButtonGhost(
              glyph: Glyphs.search,
              label: 'Find in this log',
              keys: Keys.find,
              on: finding.open,
              onPressed: finding.open ? _finds.close : _finds.ask,
            ),
          ?_ask(
            button: (toggle) => IconButtonGhost(
              glyph: Glyphs.agent,
              label: AskAgentSheet.title,
              onPressed: toggle,
            ),
          ),
          if (onGitHub != null)
            IconButtonGhost(
              glyph: Glyphs.external,
              label: 'Open on GitHub',
              onPressed: onGitHub,
            ),
        ],
      ),
    );
  }

  VoidCallback? get _onGitHub => switch (Uri.tryParse(widget.row.url ?? '')) {
    final url? when url.hasScheme => () => unawaited(
      ref.read(launchLinkProvider)(url, mode: LaunchMode.externalApplication),
    ),
    _ => null,
  };

  /// Ask an agent about the check, with the lines you took of its log quoted
  /// after its words; null where the review has no project to ask in.
  Widget? _ask({required Widget Function(VoidCallback toggle) button}) {
    final page = widget.review.page;
    final project = ref.watch(
      agentPageProvider(page).select((page) => page?.project),
    );
    if (project == null) return null;
    final number = pullNumberOf(widget.review.url);
    return ValueListenableBuilder(
      valueListenable: _book.taken,
      builder: (context, taken, _) {
        final quote = taken == null ? null : quotedLog(taken.text);
        final about = AskAbout(
          id: widget.row.id,
          words: [checkAskOf(widget.row, number), ?quote].join('\n\n'),
          check: widget.row.id,
        );
        return AskAgentButton(
          page: page,
          project: project,
          number: number,
          about: about,
          onOpen: widget.onAsking,
          button: (toggle) => button(() {
            _quoteIn(askDraftOf(page, about), quote);
            toggle();
          }),
        );
      },
    );
  }

  /// Puts [quote] after what you've written in the ask's [box] already, once.
  void _quoteIn(Object box, String? quote) {
    if (quote == null) return;
    final written = ref.read(composerDraftsProvider)[box];
    if (written == null || written.trim().isEmpty || written.contains(quote)) {
      return;
    }
    ref
        .read(composerDraftsProvider.notifier)
        .write(box, '${written.trimRight()}\n\n$quote');
  }

  // The phone's own (design page 149's `.why` and `.phf`).

  Widget _why(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: CheckLogView._phoneSide,
      vertical: 9,
    ),
    decoration: BoxDecoration(
      border: PixelBorder.of(
        context,
        bottom: BorderSide(color: Palette.of(context).line),
      ),
    ),
    child: _endedWords(context, 13),
  );

  Widget _foot(BuildContext context) {
    final ask = _ask(
      button: (toggle) => Button(
        label: AskAgentSheet.title,
        glyph: Glyphs.agent,
        wide: true,
        onPressed: toggle,
      ),
    );
    if (ask == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          top: BorderSide(color: Palette.of(context).line),
        ),
      ),
      child: Row(
        spacing: 8,
        children: [
          if (_held != null) ...[
            IconButtonGhost(
              glyph: Glyphs.copy,
              label: 'Copy',
              small: false,
              onPressed: () {
                if (_book.taken.value case final taken?) {
                  unawaited(Clipboard.setData(ClipboardData(text: taken.text)));
                }
                _takeHeld(null);
              },
            ),
            IconButtonGhost(
              glyph: Glyphs.close,
              label: 'Let the lines go',
              small: false,
              onPressed: () => _takeHeld(null),
            ),
          ],
          Expanded(child: ask),
        ],
      ),
    );
  }

  /// That lines of it couldn't be read, over its foot, with why.
  Widget _failedLine(BuildContext context, Object error) {
    final palette = Palette.of(context);
    final style = TextStyle(
      fontSize: _phone ? 13 : FontSizes.s,
      color: palette.ink3,
    );
    final why = whyOf(error);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: _phone ? CheckLogView._phoneSide : CheckLogView._side,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              ["Couldn't read its log", ?why].join(' · '),
              style: style,
            ),
          ),
          if (againAfter(error, _book.again) case final again?)
            TryAgainWords(onTap: again, style: style),
        ],
      ),
    );
  }
}

/// [builder] with the time now, again each time what [row]'s says of it changes,
/// as while it runs.
class _Now extends HookConsumerWidget {
  const _Now({required this.row, required this.builder});

  final ReviewChecksRow row;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => builder(
    context,
    useTime(
      ref.watch(clockProvider),
      (now) => switch (row) {
        ReviewChecksRow(state: ReviewChecksState.running, :final startedAt?) =>
          soFarLabelChanges(startedAt, now),
        _ => null,
      },
    ),
  );
}

/// The Find of a check's log ([CheckFind]): its field, which says which line
/// you're on, of how many. ↑ and ↓ in it go to the one before and the one after,
/// Enter leaves you there, the keys in the log, and Escape goes back to where you
/// were reading.
class CheckLogFind extends ConsumerWidget {
  const CheckLogFind({super.key, required this.of});

  final CheckOf of;

  static const hint = 'Find in this log';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finding = ref.watch(checkFindProvider(of));
    final finds = ref.read(checkFindProvider(of).notifier);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        switch (event.logicalKey) {
          case LogicalKeyboardKey.arrowDown:
            finds.step(1);
          case LogicalKeyboardKey.arrowUp:
            finds.step(-1);
          case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
            finds.close(stays: true);
          default:
            return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: FindField(
        hint: hint,
        text: finding.typed,
        onChanged: finds.look,
        says: finding.says,
        maxWidth: double.infinity,
        asks: finding.asks,
        onClose: finds.close,
        onEscape: finds.close,
      ),
    );
  }
}

/// A row of a log that opens what's under it, as its look over a step's name:
/// what [lead] stands before it, its [name] and its [time].
class _LogRowFace extends HookWidget {
  const _LogRowFace({
    required this.lead,
    required this.name,
    this.time,
    this.open,
    this.strong = false,
    this.line = false,
    this.onTap,
  });

  final Widget lead;
  final String name;
  final String? time;

  /// Whether what's under it stands open; null for one with nothing under it.
  final bool? open;

  /// Whether it's the step the check ended at.
  final bool strong;

  /// Whether a line stands under it, as while its lines do.
  final bool line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final open = this.open;
    final face = StateFade(
      on: hovered.value && onTap != null,
      builder: (context, t, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: Color.lerp(palette.page, palette.surface, t),
          border: line
              ? PixelBorder.of(context, bottom: BorderSide(color: palette.line))
              : null,
        ),
        child: child,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: phone ? CheckLogView._phoneSide : CheckLogView._side,
        ),
        child: Row(
          spacing: CheckLogView._gap,
          children: [
            SizedBox(
              width: 12,
              child: open == null
                  ? null
                  : FoldChevron(open: open, color: palette.ink3),
            ),
            lead,
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: phone ? _CheckLogViewState._phoneName : FontSizes.s,
                  fontWeight: strong ? FontWeight.w500 : FontWeight.w400,
                  color: strong ? palette.ink : palette.ink2,
                ),
              ),
            ),
            if (time case final time?)
              Text(
                time,
                maxLines: 1,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.ink3,
                ),
              ),
          ],
        ),
      ),
    );
    return onTap == null
        ? face
        : ListButton(
            hovered: hovered,
            label: [name, ?time].join(', '),
            expanded: open,
            onTap: onTap!,
            child: face,
          );
  }
}

/// A step of a check's (design page 149's `.sp`): how it stands, its name and how
/// long it took, or has run so far.
class _LogStepRow extends HookConsumerWidget {
  const _LogStepRow({
    required this.step,
    required this.ended,
    required this.open,
    required this.onTap,
  });

  final CheckStep step;

  /// Whether the check ended at it.
  final bool ended;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = step.state == ReviewChecksState.running && !step.waits;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => switch (step.startedAt) {
        final started? when running => elapsedLabelChanges(started, now),
        _ => null,
      },
    );
    final palette = Palette.of(context);
    return _LogRowFace(
      lead: SizedBox(
        width: 12,
        child: step.waits
            ? Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.line2, width: 1.5),
                  ),
                  child: const SizedBox.square(dimension: 11),
                ),
              )
            : CheckMark(step.state, room: 12),
      ),
      name: step.name,
      time: switch (step) {
        CheckStep(state: ReviewChecksState.skipped) => null,
        CheckStep(:final startedAt?) when running => stepSoFarLabel(
          startedAt,
          now,
        ),
        CheckStep(:final startedAt?, :final endedAt?)
            when !endedAt.isBefore(startedAt) =>
          tookLabel(endedAt.difference(startedAt)),
        _ => null,
      },
      open: onTap == null ? null : open,
      strong: ended || running,
      line: open,
      onTap: onTap,
    );
  }
}

/// A line of the log's own that opens what's under it: the steps after the one the
/// check ended at, with how they ended and how long they took, or lines that are
/// no step's.
class _LogLineRow extends StatelessWidget {
  const _LogLineRow({
    required this.words,
    this.state,
    this.time,
    required this.open,
    required this.onTap,
  });

  final String words;
  final ReviewChecksState? state;
  final String? time;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _LogRowFace(
    lead: SizedBox(
      width: 12,
      child: switch (state) {
        final state? => CheckMark(state, room: 12),
        null => null,
      },
    ),
    name: words,
    time: time,
    open: open,
    onTap: onTap,
  );
}

/// A group GitHub folds, on the line it's named on (design page 149's `.gp`): its
/// chevron where a line has its number.
class _LogGroupRow extends HookWidget {
  const _LogGroupRow({
    required this.line,
    required this.words,
    required this.open,
    required this.onTap,
  });

  /// The number of the line it's named on.
  final int line;
  final String words;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final gutter = phone ? CodeGutter.phoneLog : CodeGutter.log;
    final scale = phone ? 1.0 : codeScale;
    final style = phone
        ? ReviewPhoneCode.measureStyle
        : codeMeasureStyle.copyWith(fontSize: codeTypeSize * codeScale);
    return ListButton(
      hovered: hovered,
      label: words,
      expanded: open,
      onTap: onTap,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, child) => ColoredBox(
          color: Color.lerp(palette.page, palette.surface, t)!,
          child: child,
        ),
        child: Row(
          children: [
            SizedBox(
              width: gutter.number * scale,
              child: Align(
                alignment: Alignment.centerRight,
                child: FoldChevron(open: open, size: 11, color: palette.ink3),
              ),
            ),
            SizedBox(width: gutter.past * scale),
            Expanded(
              child: FoundWords(
                item: '$line',
                whole: words,
                child: Text(
                  words,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(color: palette.ink3),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A line of the view's own among a log's rows, where a step's name stands.
class _LogWords extends StatelessWidget {
  const _LogWords(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: EdgeInsets.only(
          left:
              (phone ? CheckLogView._phoneSide : CheckLogView._side) +
              2 * (12 + CheckLogView._gap),
        ),
        child: Text(
          words,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: phone ? 13 : FontSizes.s,
            color: Palette.of(context).ink3,
          ),
        ),
      ),
    );
  }
}
