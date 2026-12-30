import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/keyed_reads.dart';
import '../model/code_blame.dart';
import '../model/code_symbols.dart' show CodePlace;
import '../model/highlight.dart';
import '../model/review.dart' show CodeSide;
import 'code_blame.dart' show CodeBlameEnd;
import 'code_cursor.dart';
import 'code_layout.dart';
import 'review_code.dart';
import 'time.dart' show clockProvider;

/// How a pane of code reads its files as you do: the cursor (A152), the places
/// of the name it's on, the blame its line ends with (A153), and what a name
/// the pointer rests on is. Files' code, the review's and a commit's file in
/// History are read by this alone (A672, A689), each saying how it reads a
/// file; [CodePeeks] adds a name's definition over it.
mixin CodeReads<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  // ---- How the pane reads its files, its own.

  /// What the file at [path] stands at as the pane holds it, as its text's
  /// hash, or the base and head it's read at: what's read of it lands, and
  /// shows, only while it still stands there (SPEC §12.5). Null while the pane
  /// holds none.
  Object? codeStandsAt(String path);

  /// The code's rows as laid out, and what scrolls it.
  CodeLayout get codeLayout;
  ScrollController get codeScroll;

  /// What the pane reads its code's names by, as its grammar and its
  /// language's server do; none for one that marks no places.
  CodeLanguage get codeLanguage => CodeLanguage.none;

  /// Whether the cursor reads anything: not on the phone, where its line's
  /// edges alone show.
  bool get cursorReads => true;

  /// Whether the places of a name on [row]'s line can be read: not where the
  /// language's server has none, nor in a pane that marks none, as a commit's
  /// file in History.
  bool placesReadOn(CodeLine row) => false;

  /// The places of the name at [start] of line [line] of the file at [path],
  /// at [side], as its language's server marks them.
  Future<List<CodePlace>> codePlacesAt(
    String path,
    CodeSide side,
    int line,
    int start,
  ) => Future.value(const []);

  /// The blame of the file at [path] where it stands now; none for one of
  /// another text or head, which is read again.
  Future<CodeBlame?> codeBlameOf(String path);

  /// Opens [commit], which wrote [row]'s line, in History; none where no
  /// History of the pane's lists it.
  VoidCallback? codeHistoryOf(CodeLine row, CodeBlameCommit commit);

  /// What the language's server says of the name at [start] of line [line] of
  /// the file at [path], at [side].
  Future<String?> codeHoverAt(String path, CodeSide side, int line, int start);

  // ---- The cursor, the places of its name and its line's blame.

  /// The cursor that reads the code (A152), and the places of the symbol at
  /// it, read as it comes onto a name, only the newest landing.
  late final cursor = CodeCursor()..addListener(cursorMoved);
  CodePlaces? cursorPlaces;
  Object? _placesFor;

  /// The places' read, one at a time, by its file's path.
  late final _placesRead = KeyedReads<String>(codeStandsAt);

  /// Each file's blame the cursor came onto (A153), by its path, where the file
  /// stood as it was read; and their reads.
  final _blames = <String, ({Object at, CodeBlame blame})>{};
  late final _blameReads = KeyedReads<String>(codeStandsAt);

  /// The cursor moved, or the text it's in: its file's blame is read, and the
  /// places of the name it's on, as its language's server marks them; those of
  /// a name it left go.
  void cursorMoved() {
    if (!cursorReads) return;
    final at = cursor.at;
    final index = at == null ? null : codeLayout.indexOf(at.row);
    final row = index == null ? null : codeLayout.rows[index];
    if (at == null || row is! CodeLine) return _placesGone();
    final stands = codeStandsAt(row.file.path);
    if (stands == null) return _placesGone();
    _readBlame(row.file.path, stands);
    if (!placesReadOn(row)) return _placesGone();
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    final name = codeLayout.lines
        .tokensOf(codeLanguage, row)
        .where(
          (token) =>
              token.kind.isName &&
              token.start <= at.offset &&
              at.offset <= token.end,
        )
        .firstOrNull;
    if (number == null || name == null) return _placesGone();
    final path = pathAt(row.file, side);
    // In its file as it stands: another text, or a new commit, asks again.
    final asked = (path, side, number, name.start, stands);
    if (asked == _placesFor) return;
    _placesFor = asked;
    if (cursorPlaces != null) setState(() => cursorPlaces = null);
    _placesRead.dropAll();
    final read = _placesRead.begin(row.file.path);
    unawaited(
      codePlacesAt(path, side, number, name.start).then((places) {
        if (!mounted || !read.lands) return;
        read.end();
        setState(() => cursorPlaces = (path: path, side: side, places: places));
      }, onError: (Object _) => read.end()),
    );
  }

  /// The cursor is on no name: no places show, and none read lands.
  void _placesGone() {
    _placesFor = null;
    _placesRead.dropAll();
    if (cursorPlaces != null && mounted) setState(() => cursorPlaces = null);
  }

  /// The blame of the file at [path], which [stands] there, read once for each
  /// text of it as the cursor comes onto it (S199).
  void _readBlame(String path, Object stands) {
    if (_blames[path]?.at == stands || _blameReads.reading(path)) return;
    final read = _blameReads.begin(path);
    unawaited(
      codeBlameOf(path).then((blame) {
        if (!mounted || !read.lands) return;
        read.end();
        if (blame == null) return;
        setState(() => _blames[path] = (at: stands, blame: blame));
      }, onError: (Object _) => read.end()),
    );
  }

  /// The blame [row], the cursor's line, ends with (round 4's *Blame on the
  /// cursor's line*): its commit's, as its file's blame at the head names it,
  /// its card's button opening it in History ([codeHistoryOf]). None for a
  /// removed line, which the head doesn't hold, nor before its blame is read.
  /// Its room is its words' at [scaler].
  CodeCursorEnd? cursorEndOf(CodeLine row, TextScaler scaler) {
    final number = row.line.newLine;
    final kept = _blames[row.file.path];
    if (number == null ||
        kept == null ||
        kept.at != codeStandsAt(row.file.path)) {
      return null;
    }
    final commit = kept.blame.on(number);
    if (commit == null) return null;
    final (:room, :lead) = CodeBlameEnd.roomOf(
      commit,
      ref.read(clockProvider).now(),
      scaler,
    );
    return (
      end: CodeBlameEnd(commit: commit, onHistory: codeHistoryOf(row, commit)),
      room: room,
      lead: lead,
    );
  }

  /// How many lines the code's pane shows, less one: what the page keys move
  /// the cursor by.
  int get cursorPage => !codeScroll.hasClients
      ? 1
      : math.max(
          1,
          (codeScroll.position.viewportDimension / codeLineHeight).floor() - 1,
        );

  /// Lets the cursor go, as the pane goes.
  void disposeReads() => cursor.dispose();

  /// What the language's server says of [name], on [row]'s line, as the
  /// pointer rests on it.
  Future<String?> hoverOf(CodeLine row, CodeToken name) {
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return Future.value();
    return codeHoverAt(pathAt(row.file, side), side, number, name.start);
  }
}
