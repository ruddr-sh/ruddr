import 'dart:math';

import '../generated/protocol.dart';
import 'page_lead.dart';

/// The view a chat's fill fills (A170): the largest of the devices' chat
/// panels, as [ChatView]s tell them, in what the server estimates a
/// piece's height with. The server can't lay the thread out: a bubble is
/// its lines at [charsPerLine], each [lineHeight], and [bubbleExtra]; a
/// run, folded, and a line standing alone, [rowHeight]; a card,
/// [cardHeight].
final class FillView {
  const FillView({
    required this.height,
    required this.charsPerLine,
    required this.lineHeight,
    required this.bubbleExtra,
    required this.rowHeight,
    required this.cardHeight,
  });

  /// [view]'s, its text's characters a line as many as its glyphs fit.
  factory FillView.of(ChatView view) => FillView(
    height: view.height,
    charsPerLine: max(1, view.textWidth ~/ max(1.0, view.glyphWidth)),
    lineHeight: view.lineHeight,
    bubbleExtra: view.bubbleExtra,
    rowHeight: view.rowHeight,
    cardHeight: view.cardHeight,
  );

  /// The view that fills each of [views]: the tallest, its bubbles' lines
  /// the longest, its pieces the shortest, as any of them has it; null for
  /// none.
  static FillView? largest(Iterable<ChatView> views) {
    FillView? largest;
    for (final view in views.map(FillView.of)) {
      largest = largest == null
          ? view
          : FillView(
              height: max(largest.height, view.height),
              charsPerLine: max(largest.charsPerLine, view.charsPerLine),
              lineHeight: min(largest.lineHeight, view.lineHeight),
              bubbleExtra: min(largest.bubbleExtra, view.bubbleExtra),
              rowHeight: min(largest.rowHeight, view.rowHeight),
              cardHeight: min(largest.cardHeight, view.cardHeight),
            );
    }
    return largest;
  }

  final double height;
  final int charsPerLine;
  final double lineHeight;
  final double bubbleExtra;
  final double rowHeight;
  final double cardHeight;

  /// Whether this view needs no more than [other] fills: none taller, no
  /// longer lines, no shorter pieces.
  bool within(FillView other) =>
      height <= other.height &&
      charsPerLine <= other.charsPerLine &&
      lineHeight >= other.lineHeight &&
      bubbleExtra >= other.bubbleExtra &&
      rowHeight >= other.rowHeight &&
      cardHeight >= other.cardHeight;

  /// What it is, as a fill's key names it ([fillKeyOf]).
  String get digest =>
      '${height}x$charsPerLine/$lineHeight/$bubbleExtra/$rowHeight/$cardHeight';

  /// How tall [piece] of [items] draws, as estimated.
  double _heightOf(_Piece piece, List<ChatItem> items) => switch (piece.kind) {
    _PieceKind.bubble =>
      bubbleExtra +
          lineHeight *
              [
                for (var at = piece.start; at < piece.end; at++)
                  if (items[at].kind == ChatItemKind.userText ||
                      items[at].kind == ChatItemKind.assistantText)
                    _linesOf(items[at].text ?? ''),
              ].fold(0, (sum, lines) => sum + lines),
    _PieceKind.run => rowHeight,
    _PieceKind.alone => switch (items[piece.first].kind) {
      ChatItemKind.decisionCard ||
      ChatItemKind.pageCard ||
      ChatItemKind.issueCard => cardHeight,
      _ => rowHeight,
    },
  };

  /// How many lines [text] wraps to.
  int _linesOf(String text) => text
      .split('\n')
      .fold(
        0,
        (sum, line) => sum + max(1, (line.length / charsPerLine).ceil()),
      );
}

/// An item of a chat held above its turn (A170), and the cursor of the
/// page it was read with, whose pages, read back from there, reach it.
typedef Held = ({ChatItem item, String? from});

/// What fills a chat's view above its turn (A170): its items as the
/// thread draws them, each run held as it shows open, its last four
/// lines, the lines before them a rest ([ChatItemKind.runRest]); where
/// the turns stand as they begin; and the cursor a scroll up reads on
/// from. [filled] when they fill the view and a piece more, or reach the
/// chat's start; else a page more above is read for them.
typedef Filled = ({
  List<Held> held,
  ChatPageLead? lead,
  String? before,
  bool filled,
});

/// The key a fill is issued with (A170; ChatTurn.fillKey): the boundary of
/// the turn it fills above, [turnBefore], the cursor of the page above it,
/// and the view it fills. A turn that starts anew, or a view that moves,
/// keys another.
String fillKeyOf(String turnBefore, FillView view) =>
    '$turnBefore@${view.digest}';

/// How many lines a run shows open, which a fill holds of it (info_run.dart,
/// openLines).
const runOpenLines = 4;

/// What fills [view] above [turn], a chat's turn as its model holds it, of
/// [above], the items read above it, oldest first, the turns standing as
/// [lead] says as they begin, [before] the cursor of the page above them,
/// null where they begin the chat (A170).
///
/// The thread's pieces are folded as [ThreadFold] folds them, from the
/// turn's foot up, and counted against the view's height: the turn's,
/// then those above it, until they pass it, and one piece more, as a
/// bubble whose lines the estimate made too few still fills the view. What
/// is above that piece goes. The pieces between it and the turn are held
/// as the thread draws them: a bubble or a line whole; a run as it shows
/// open, its last four lines, those of them in the turn among them, the
/// lines before them a rest that stands for them, with how many they are,
/// the cursor that reads back to them and where the turns stand after
/// them; one across a compaction, a row like any other (S1032), its lines on
/// each side of it so, as a rest is a slice of one run's places. The piece at
/// the top, a run, is held from its fourth line from the end, as a scroll up
/// reads the lines above it. A scroll up reads on from the page that holds the
/// item above the first held, which reaches what the fill left out above it.
/// With none held, the turn's lead is where the turns stand as it begins,
/// [turnBefore] the cursor above it.
///
/// Each item it holds carries its run's stamp (S238; [RunStamper]), from
/// where [lead] says the run is open, Ruddr's own lines, as each is marked
/// ([isRuddrs]), none; and a rest, a slice of a run's places, the stamp of the
/// first line it stands for. Ruddr's own lines among a run's lines before
/// those it shows open are no places: each is held on its own, between the
/// rests of the lines around it.
///
/// With [wholeTop], [above] holds each piece whole from its start, as a
/// chat's map reads them (S598): the piece at the top, a run, is held
/// whole too, its lines before its last four a rest, and a scroll up reads
/// on from above it.
Filled fillAbove({
  required List<Held> above,
  required ChatPageLead? lead,
  required String? before,
  required List<ChatItem> turn,
  required String? turnBefore,
  required FillView view,
  DateTime? createdAt,
  bool wholeTop = false,
}) {
  // Each with its stamp, and the run open as it comes (S238).
  final stamper = RunStamper(before == null ? noRun : runOfLead(lead));
  final runs = <OpenRun?>[];
  final items = <ChatItem>[];
  for (final item in [for (final held in above) held.item, ...turn]) {
    runs.add(stamper.run);
    items.add(stamper.stamp(item));
  }
  final fold = ThreadFold.at(
    lead,
    fromStart: before == null,
    createdAt: createdAt,
  );
  // Where the turns stand as each item comes: whose turn, and whether it
  // ended; and the calls made in turns of yours, each with the place of
  // what told it, a lead's before them all.
  final yours = <bool>[];
  final ended = <bool>[];
  final calls = <(int, String)>[
    for (final call in lead?.yourCalls ?? const <String>[]) (-1, call),
  ];
  final pieces = <_Piece>[];
  for (final (index, item) in items.indexed) {
    yours.add(fold.yours);
    ended.add(fold.turnEnded);
    if (item.kind == ChatItemKind.toolCall && fold.yours) {
      if (item.toolCallId case final call?) calls.add((index, call));
    }
    if (item.kind == ChatItemKind.runRest) {
      for (final call in item.lead?.yourCalls ?? const <String>[]) {
        calls.add((index, call));
      }
    }
    final drawn = fold.take(item);
    final step = pieceStepOf(
      drawn,
      item,
      afterAlone: pieces.lastOrNull?.kind == _PieceKind.alone,
    );
    final goesOn = drawn == FoldStep.joinsRun;
    switch (step) {
      case FoldStep.bubble:
        pieces.add(_Piece(_PieceKind.bubble, index));
      case FoldStep.run:
        pieces.add(
          _Piece(_PieceKind.run, index, goesOn: goesOn)..lines.add(index),
        );
      case FoldStep.alone:
        pieces.add(_Piece(_PieceKind.alone, index, goesOn: goesOn));
      case FoldStep.joinsRun:
        pieces.lastOrNull
          ?..lines.add(index)
          ..end = index + 1;
      case FoldStep.joinsBubble || FoldStep.none:
        pieces.lastOrNull?.end = index + 1;
    }
  }
  final first = above.length;
  // From the foot up, until the pieces pass the view's height.
  var height = 0.0;
  var passed = -1;
  for (var at = pieces.length - 1; at >= 0; at--) {
    if (pieces[at].goesOn) continue;
    height += view._heightOf(pieces[at], items);
    if (height >= view.height) {
      passed = at;
      break;
    }
  }
  // A piece more than those that pass it, a run across a compaction from its
  // first line.
  var top = passed - 1;
  while (top > 0 && pieces[top].goesOn) {
    top--;
  }
  final mayGoOn = !wholeTop && top == 0 && _mayGoOnAbove(items, pieces, runs);
  if ((top < 0 || mayGoOn) && before != null) {
    return (held: above, lead: lead, before: before, filled: false);
  }
  ChatPageLead leadAt(int index) {
    // The calls of yours made before it that a notice from it on names,
    // where nothing from it on made them.
    final made = {
      for (final item in items.skip(index))
        if (item.kind == ChatItemKind.toolCall) ?item.toolCallId,
    };
    final named = {
      for (final item in items.skip(index))
        if (item.kind == ChatItemKind.notice)
          if (item.toolCallId case final call? when !made.contains(call)) call,
    };
    final known = {
      for (final (told, call) in calls)
        if (told < index) call,
    };
    return ChatPageLead(
      yours: yours[index],
      turnEnded: ended[index],
      yourCalls: [
        for (final call in named)
          if (known.contains(call)) call,
      ],
      runId: runs[index]?.id,
      runAt: runs[index]?.at,
    );
  }

  String? fromOf(int index) => index < first ? above[index].from : turnBefore;

  // None held: the turn's foot alone, where the turns stand as it begins.
  final none = (
    held: const <Held>[],
    lead: first == 0 || first >= items.length ? lead : leadAt(first),
    before: turnBefore,
    filled: true,
  );
  final from = max(0, top);
  if (pieces.isEmpty || pieces[from].first >= first) return none;

  final held = <Held>[];
  var start = -1;
  for (var at = from; at < pieces.length; at++) {
    final piece = pieces[at];
    if (piece.first >= first) break;
    // Its items above the turn, and where it shows open from, above it.
    final end = min(piece.end, first);
    final shows = piece.kind == _PieceKind.run
        ? min(_openFrom(piece, items), end)
        : piece.start;
    if (at == from && piece.kind == _PieceKind.run && !wholeTop) {
      // The top piece, a run, from its open lines: a scroll up reads the
      // lines before them.
      start = shows;
    } else {
      if (start < 0) start = piece.start;
      // The lines before those it shows open, in rests, each a slice of
      // the run's places; Ruddr's own lines among them held on their own
      // (S238).
      var slice = <int>[];
      void restUntil(int end) {
        if (slice.isEmpty) return;
        held.add((
          item: _restOf(
            items,
            slice,
            cursor: fromOf(end),
            after: leadAt(end),
          ),
          from: fromOf(end),
        ));
        slice = <int>[];
      }

      for (final line in piece.lines.where((line) => line < shows)) {
        if (isRuddrs(items[line]) && items[line].runAt == null) {
          restUntil(line);
          held.add((item: items[line], from: fromOf(line)));
        } else {
          slice.add(line);
        }
      }
      restUntil(shows);
    }
    for (var index = shows; index < end; index++) {
      held.add((item: items[index], from: fromOf(index)));
    }
  }
  if (held.isEmpty || start < 0) return none;
  return (
    held: held,
    lead: leadAt(start),
    before: start == 0 ? before : fromOf(start - 1),
    filled: true,
  );
}

/// Whether the first of [pieces], which begins what was read, may go on in a run
/// above it (S1032): a compaction, or a run whose first place it holds, as a
/// compaction above it bounds its places, never its run. One that [runs], the run
/// open before each of [items], tells to go on above is held from its open lines
/// as any long one, its places before them told by its stamps.
bool _mayGoOnAbove(
  List<ChatItem> items,
  List<_Piece> pieces,
  List<OpenRun?> runs,
) {
  final _Piece(:kind, :first) = pieces.first;
  return switch (kind) {
    _PieceKind.bubble => false,
    _PieceKind.run => switch (runs[first]) {
      (id: null, at: _) => true,
      _ => false,
    },
    _PieceKind.alone => items[first].kind == ChatItemKind.compaction,
  };
}

/// Where [piece], a run, shows open from: its fourth line from the end,
/// counting a rest as the lines it stands for; its first when it has no
/// more.
int _openFrom(_Piece piece, List<ChatItem> items) {
  var lines = 0;
  for (final index in piece.lines.reversed) {
    final item = items[index];
    lines += item.kind == ChatItemKind.runRest ? (item.wholeLength ?? 1) : 1;
    if (lines >= runOpenLines) return index;
  }
  return piece.start;
}

/// The rest of a run that stands for its [lines] of [items], by their
/// places, which a fill doesn't hold (A170): how many places they are, a
/// rest among them as many as it stands for, as the run's stamps count
/// them; the cursor whose pages, read back, reach them; where the turns
/// stand [after] them; named by the first, or the first a rest there
/// stands for, at its time, and stamped as it is (S238), at the first of
/// the places it stands for.
ChatItem _restOf(
  List<ChatItem> items,
  List<int> lines, {
  required String? cursor,
  required ChatPageLead after,
}) {
  final firstItem = items[lines.first];
  final firstId = firstItem.kind == ChatItemKind.runRest
      ? restFirstId(firstItem)
      : firstItem.id;
  return ChatItem(
    id: '$restPrefix$firstId',
    kind: ChatItemKind.runRest,
    truncated: false,
    running: false,
    queued: false,
    wholeLength: lines.fold<int>(
      0,
      (sum, index) => sum + placesOf(items[index]),
    ),
    wholeAt: cursor,
    lead: after,
    at: firstItem.at,
    runId: firstItem.runId,
    runAt: firstItem.runAt,
    // It stands for its transcript's places (S242).
    fromTranscript: true,
  );
}

enum _PieceKind { bubble, run, alone }

/// A piece the thread draws, of the items from [start] to [end]: the
/// first it draws, [first], and those after it the piece keeps, the
/// thread's own that it draws nothing of among them; a run's lines by
/// their places. One that [goesOn] is of the run the pieces before it are, a
/// compaction or the lines after one, and takes no row of its own.
final class _Piece {
  _Piece(this.kind, this.start, {this.goesOn = false})
    : first = start,
      end = start + 1;

  final _PieceKind kind;
  final bool goesOn;
  final int start;
  final int first;
  int end;
  final lines = <int>[];
}
