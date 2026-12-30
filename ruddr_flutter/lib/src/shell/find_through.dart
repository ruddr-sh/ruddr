import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/counts.dart' show withThousands;
import 'package:ruddr_client/find_words.dart';

import '../backend/keyed_reads.dart';
import 'files_view.dart' show filesFindPause;
import 'find_field.dart' show FindField;

// A Find that goes through what it finds where you read it, one after another: a
// check's log's (A750), and a Markdown page's that the app draws (A756).

/// What one found: the numbers of the lines that hold your words, in order, each
/// as what it looks in counts them, and how many hold them in [all].
typedef FoundLines = ({List<int> lines, int all});

/// What such a Find holds (shell.md, *One Find*): your words, the lines that hold
/// them, and the one you're on.
@immutable
class Finding {
  const Finding({
    this.open = false,
    this.typed = '',
    this.found,
    this.on,
    this.failed,
    this.asks = 0,
    this.goes = 0,
  });

  /// Whether its field stands.
  final bool open;
  final String typed;

  /// What it found, none until it did; those before, while it looks for other
  /// words.
  final FoundLines? found;

  /// The one of [found]'s lines you're on; null for none.
  final int? on;

  /// Why it couldn't look; null while it could.
  final Object? failed;

  /// How many times you asked for it, each putting the cursor in it again.
  final int asks;

  /// How many times it took you to one of them, by your words or a step: not as
  /// what it looks in changed ([FindThrough.looksAgain]).
  final int goes;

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

  Finding _with({
    bool? open,
    String? typed,
    required FoundLines? found,
    required int? on,
    Object? failed,
    int? asks,
    int? goes,
  }) => Finding(
    open: open ?? this.open,
    typed: typed ?? this.typed,
    found: found,
    on: on,
    failed: failed,
    asks: asks ?? this.asks,
    goes: goes ?? this.goes,
  );
}

/// A Find that goes through what it finds, while something shows what it looks in:
/// where that is, each says ([finds]).
abstract class FindThrough extends Notifier<Finding> {
  /// The lines that hold [words].
  @protected
  Future<FoundLines> finds(String words);

  /// The line you read from: the first in sight, which what it finds first is
  /// at or after; told by the view.
  int Function()? readsFrom;

  late final _reads = KeyedReads<FindThrough>();
  Timer? _pause;

  @override
  Finding build() {
    ref.onDispose(() => _pause?.cancel());
    return const Finding();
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
    _reads.drop(this);
    state = Finding(typed: state.typed, asks: state.asks, goes: state.goes);
  }

  /// You typed [words]: it looks for them once you pause.
  void look(String words) {
    _pause?.cancel();
    _reads.drop(this);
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
    _pause = Timer(filesFindPause, () => unawaited(_looks(goes: true)));
  }

  /// What it looks in is another now, as a page's next version: it looks there for
  /// the same words, and takes you nowhere by it.
  void looksAgain() {
    // It's to look by itself, once you pause.
    if (_pause?.isActive ?? false) return;
    if (!state.open || FindWords.of(state.typed).isEmpty) return;
    unawaited(_looks(goes: false));
  }

  Future<void> _looks({required bool goes}) async {
    final read = _reads.begin(this);
    try {
      final found = await finds(state.typed);
      if (!ref.mounted || !read.lands) return;
      final on = _nearest(found.lines);
      state = state._with(
        found: found,
        on: on,
        goes: goes && on != null ? state.goes + 1 : null,
      );
    } on Object catch (error) {
      if (!ref.mounted || !read.lands) return;
      state = state._with(found: null, on: null, failed: error);
    }
  }

  /// It finds [found] now, as you typed in what it looks in: it takes you nowhere by
  /// it.
  @protected
  void findsNow(FoundLines found) {
    final on = _nearest(found.lines);
    if (on == state.on && listEquals(found.lines, state.found?.lines)) return;
    _reads.drop(this);
    state = state._with(found: found, on: on);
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
      goes: state.goes + 1,
    );
  }
}

/// The field of [finds], a Find that goes through what it finds, holding
/// [finding]: it says which line you're on, of how many. ↑ and ↓ in it go to the
/// one before and the one after, Enter leaves you there, the keys in what it looks
/// in, and Escape goes back to where you were reading.
class FindThroughField extends StatelessWidget {
  FindThroughField({
    super.key,
    required this.hint,
    required Finding finding,
    required FindThrough finds,
  }) : typed = finding.typed,
       says = finding.says,
       asks = finding.asks,
       look = finds.look,
       step = finds.step,
       close = finds.close,
       enter = (({required shift}) => finds.close(stays: true));

  /// That of another Find that goes through what it finds, as a subagent's run's
  /// (A766), given what its field holds and what its keys do: Enter goes to the
  /// one after, and Shift+Enter to the one before, the keys staying in it.
  const FindThroughField.of({
    super.key,
    required this.hint,
    required this.typed,
    required this.says,
    required this.asks,
    required this.look,
    required this.step,
    required this.close,
  }) : enter = null;

  final String hint;

  /// Your words, what it says at its end, and how many times you asked for it.
  final String typed;
  final String? says;
  final int asks;

  final ValueChanged<String> look;
  final void Function(int by) step;
  final VoidCallback close;

  /// What Enter does, with [shift] or not; steps, for null.
  final void Function({required bool shift})? enter;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (_, event) {
      if (event is KeyUpEvent) return KeyEventResult.ignored;
      switch (event.logicalKey) {
        case LogicalKeyboardKey.arrowDown:
          step(1);
        case LogicalKeyboardKey.arrowUp:
          step(-1);
        case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
          final shift = HardwareKeyboard.instance.isShiftPressed;
          enter == null ? step(shift ? -1 : 1) : enter!(shift: shift);
        default:
          return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    },
    child: FindField(
      hint: hint,
      text: typed,
      onChanged: look,
      says: says,
      maxWidth: double.infinity,
      asks: asks,
      onClose: close,
      onEscape: close,
    ),
  );
}
