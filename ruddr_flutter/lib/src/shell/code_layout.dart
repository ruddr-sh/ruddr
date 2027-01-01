import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show clampDouble, listEquals, mapEquals, precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/widgets.dart';

import '../model/review.dart' show ReviewChange, ReviewFile, ReviewLineKind;
import '../theme/motion.dart';
import '../widgets/opens_in_sight.dart';
import '../widgets/rows_ground.dart';
import '../widgets/still_list.dart' show StillStood;
import '../widgets/still_read.dart';
import '../widgets/wheel_glide.dart' show WheelGlidePosition;
import 'code_wrap.dart';
import 'page_blocks.dart' show PageLook;
import 'page_pictures.dart' show PagePictures;
import 'review_code.dart';

// The rows of a pane of code as they're laid out (A133; lifted from Files'
// rows worked out once, A118), for Files and the review alike: where each
// starts, how tall each stands as its lines wrap (A134), and which stands
// where, worked out once each time the rows, the wrap or the pane's width
// change, never for a frame. Only the lines within a few views of the
// code's measure their wrap (A164): those it can come to show as it
// scrolls, measured before its list lays them out; the rest stand as many
// rows as their length takes in the code's columns, as their own are,
// unwrapped, until the view comes near them. A row that moves, a fold
// growing open, a change
// folding into its divider, a definition's card growing or a thread opening
// inline, moves its own height alone, and the code follows it with no
// build. The code's rows stand where it places them (A367; [CodeRowsSliver]),
// each as tall as it has it, and every place in the code's view is read
// from here ([CodeLayout.inView]), its tip's, its clicks', its jumps' and
// what keeps a row still, so that what's drawn is what it places; but for
// a thread's card, which is measured as it's laid out, the rows under it
// standing again once the frame is drawn. A card taller than the view has no
// scroll of its own (A708): its blocks stand still under what you read as rows
// do.

/// The rows a pane of code shows and where they stand: those laid out with
/// [lay], their places worked out once, each line as many rows tall as its
/// pane wraps it ([wrapAt]); while some of them move, their heights as they
/// move, the code placed again on [moved] once for each frame of it,
/// however many move, with no build; once all have come to rest, the rows
/// at rest, told to its listeners.
/// What the cursor's line ends with past its text (A153's blame), in a
/// line's own pixels: its row's [id], the [room] it takes whole, and the
/// [lead] its first words take.
typedef CodeCursorRoom = ({Object id, double room, double lead});

/// The row the code's view's top stands in ([CodeLayout.landingAt]): its
/// id, [row]; how far above the view's top its top stands, as a [share] of
/// its height; and at which of its wraps its lines stood then, [wrapped].
typedef CodeLanding = ({Object row, double share, int wrapped});

/// A thread's [card] open under its lines as it stood: its [blocks], and what the
/// [words] of each are in, by its id ([CodeCard.wordsStand]).
typedef CardStood = ({
  CodeCard card,
  List<StillStood> blocks,
  Map<Object, List<StillStood>> words,
});

/// The code's rows as its view last laid them out ([CodeRowsSliver]): all
/// of them, [rows], and of those it laid out, in order, the index [at]
/// among them, and where each stood down the code, its [top]
/// ([CodeLayout.offsetOf]), and how [tall]; where the code started down its
/// scroll, [start] ([CodeLayout.startsAt]), where the scroll stood,
/// [pixels], and its view, [view] tall; how many rows of lines on their way
/// stood then, [coming]; and whether some of them were moving, [moves]. Of the
/// threads among them that stood open, each card by its row's index, [cards],
/// with its blocks as they stood.
typedef CodeStood = ({
  List<CodeRow> rows,
  List<({int at, double top, double tall})> laid,
  Map<int, CardStood> cards,
  double start,
  double pixels,
  double view,
  int coming,
  bool moves,
});

/// A thread's card open under its lines, as its row holds it (A708): what the
/// code's rows read of it, to keep what you read in it still and to go to
/// what's new in it. A thread that stands as two cards, one under the other,
/// is read as one ([CodeCards]).
abstract interface class CodeCard {
  /// What the box at the foot of a row's card [part] is known by among its
  /// blocks: all that stands under its thread.
  static Object boxOf(int part) => ('box', part);
  static bool isBox(Object? block) => switch (block) {
    ('box', int _) => true,
    _ => false,
  };

  /// Which of its row's cards it is, from the first down.
  int get part;

  /// Its blocks, each where it stands down its row, from the first down, its
  /// box last ([boxOf]), as they were last laid out.
  List<StillStood> get stands;

  /// What the words of a block are in, by the block's id, each where it stands
  /// down its row ([StillItem.ofWords]): in a comment longer than the view, it's
  /// one of these that you read (A813).
  Map<Object, List<StillStood>> get wordsStand;

  /// The block your cursor is in, its box or a draft you edit in its place;
  /// null for none of it.
  Object? get written;

  /// The card itself, or of the two it's read for the one your cursor is in,
  /// else the last, which what comes at the row's end is in.
  CodeCard get front;

  /// Its card that is the row's [part]; null for none.
  CodeCard? ofPart(int part);

  /// The block you open or fold something in, while that moves
  /// ([StillOpens]); null while you do nothing of it.
  Object? get opened;

  /// How far down its row it starts, and how tall it stands with all it shows.
  double get top;
  double get tall;

  /// How tall its head is; and how far down its row that reaches while it's
  /// kept in sight over what the card shows, 0 while it stands at its top.
  double get headTall;
  double get headFoot;

  /// The first of its blocks you haven't read; null for none.
  Object? get news;

  /// Whether its block [id] is a message of its thread.
  bool says(Object id);

  /// How far down its row what you write in, where [field] is, ends: the block
  /// it's in, as a draft you edit in its place; null for its box at its foot.
  double? footOf(RenderObject field);

  /// Whether [field] is in it.
  bool holds(RenderObject field);
}

/// The cards of a thread's row, one under the other, as one (A786): GitHub's,
/// and your talk's with the agent under it.
class CodeCards implements CodeCard {
  const CodeCards(this.cards);

  final List<CodeCard> cards;

  @override
  int get part => 0;

  @override
  List<StillStood> get stands => [for (final card in cards) ...card.stands];

  @override
  Map<Object, List<StillStood>> get wordsStand => {
    for (final card in cards) ...card.wordsStand,
  };

  @override
  Object? get written => _first((card) => card.written);

  @override
  Object? get opened => _first((card) => card.opened);

  @override
  CodeCard get front =>
      cards.where((card) => card.written != null).firstOrNull ?? cards.last;

  @override
  CodeCard? ofPart(int part) =>
      cards.where((card) => card.part == part).firstOrNull;

  @override
  double get top => cards.first.top;

  /// From the first one's top to the last one's foot, the room between them too.
  @override
  double get tall => cards.last.top + cards.last.tall - top;

  @override
  double get headTall => front.headTall;

  /// Only one of them is kept in sight at a time: the one that passes.
  @override
  double get headFoot =>
      _first((card) => card.headFoot > 0 ? card.headFoot : null) ?? 0;

  @override
  Object? get news => _first((card) => card.news);

  @override
  bool says(Object id) => cards.any((card) => card.says(id));

  /// The box of one with another under it ends where that card does.
  @override
  double? footOf(RenderObject field) {
    final card = cards.where((card) => card.holds(field)).firstOrNull;
    return card?.footOf(field) ??
        (card == null || card == cards.last ? null : card.stands.last.foot);
  }

  @override
  bool holds(RenderObject field) => cards.any((card) => card.holds(field));

  T? _first<T>(T? Function(CodeCard card) read) {
    for (final card in cards) {
      if (read(card) case final found?) return found;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is CodeCards && listEquals(other.cards, cards);

  @override
  int get hashCode => Object.hashAll(cards);
}

/// The room what a line says at its end takes past its text, in a line's
/// own pixels (A150, S201): show diff's or hide diff's, [diff], and the
/// same change's count, `same change ×3`, [same] before its number, each
/// of whose digits takes [digit].
@immutable
final class CodeEnds {
  const CodeEnds({this.diff = 0, this.same = 0, this.digit = 0});

  static const none = CodeEnds();

  final double diff;
  final double same;
  final double digit;

  /// The room the same change's count takes, standing in [count] places.
  double sameOf(int count) => same + digit * '$count'.length;

  @override
  bool operator ==(Object other) =>
      other is CodeEnds &&
      other.diff == diff &&
      other.same == same &&
      other.digit == digit;

  @override
  int get hashCode => Object.hash(diff, same, digit);
}

class CodeLayout extends ChangeNotifier {
  CodeLayout({this.pictures}) {
    pictures?.addListener(redrawn);
  }

  /// Where the pictures of its pages' blocks come from (A706); none draws their
  /// names. It follows them for as long as it's kept, on screen or not.
  final PagePictures? pictures;
  List<CodeRow> _rows = const [];
  List<CodeRow> _settled = const [];

  /// The rows as they stand now: those moving while any moves, then those
  /// at rest.
  List<CodeRow> get rows => _rows;

  /// The rows as they come to rest, where a pick or a peek aims.
  List<CodeRow> get settled => _settled;

  /// How its lines stand across its pane: wrapped at its width or not; and
  /// how many columns of its type a row holds then ([CodeWrap.columns]).
  CodeWrap _wrap = CodeWrap.none;
  CodeWrap get wrap => _wrap;
  int _columns = CodeWrap.none.columns;

  /// How wide its pane stands from side to side, in the pane's pixels
  /// ([wrapAt]): what an aside's words wrap at ([CodeAside.words]).
  double _across = double.infinity;

  /// How wide its pane stands from side to side, as it was last laid out.
  double get across => _across;

  /// How a page's blocks are set in its pane ([CodeBlock]); none until it's
  /// laid out.
  PageLook? _page;
  PageLook? get page => _page;

  /// How tall [row], a page's block, stands now, as its motions have it, its
  /// words measured once for each width ([PageLook.heightOf]).
  double _blockOf(CodeBlock row) =>
      _page?.heightOf(row, _across) ?? _metrics.line;

  /// The blocks measured at their pane's width, and from what of their pictures
  /// ([_blockOf]).
  final _blocks = Expando<(double, PageLook, Object?)>();

  /// Whether [row] was measured as its pane sets it now ([_known]).
  bool _knownBlock(CodeBlock row) => switch (_blocks[row.part]) {
    (final across, final page, final drawn) =>
      across == _across &&
          identical(page, _page) &&
          drawn == pictures?.drawnFrom(row),
    null => false,
  };

  /// [row]'s own height at rest, measured now.
  double _measuredBlock(CodeBlock row) {
    if (_page case final page? when !_knownBlock(row)) {
      _blocks[row.part] = (_across, page, pictures?.drawnFrom(row));
      _linesMeasured++;
    }
    return _blockOf(row);
  }

  /// How tall each aside stands as its words wrap, as measured at the width
  /// it was ([_asideOf]).
  final _asides = Expando<(double, double)>();

  /// How tall the aside saying [words] stands at the pane's width, measured
  /// once for each.
  double _asideOf(CodeAsideWords words) {
    if (_asides[words] case (final across, final tall) when across == _across) {
      return tall;
    }
    final tall = words.heightIn(_across);
    _asides[words] = (_across, tall);
    _linesMeasured++;
    return tall;
  }

  /// How tall its rows stand on the device it's drawn on, the desktop's
  /// real size or the phone's own ([wrapAt]).
  CodeMetrics _metrics = CodeMetrics.desktop;
  CodeMetrics get metrics => _metrics;

  /// How much room what a line says at its end takes past its text
  /// ([wrapAt]): show diff or hide diff, on the line that says it
  /// ([CodeLine.saysDiff]), and the same change's count, on its change's
  /// first line ([CodeLine.same]).
  CodeEnds _ends = CodeEnds.none;

  /// The room [row]'s ends take past its text as its rows wrap: show
  /// diff's on a line whose room moves with it ([CodeLine.endsRoom]), and
  /// the same change's.
  double _wrapRoomOf(CodeLine row) =>
      (row.endsRoom != null ? _ends.diff : 0) +
      _sameRoomOf(row) +
      _cursorLeadOf(row);

  /// The room the same change's count takes on [row] ([CodeLine.same]).
  double _sameRoomOf(CodeLine row) => switch (row.same) {
    final count? => _ends.sameOf(count),
    null => 0,
  };

  /// The cursor's line and what it ends with past its text ([endCursor]).
  CodeCursorRoom? _cursorEnd;

  /// The lines a row more of the cursor's end stands on, by their rows'
  /// ids: the cursor's, its row growing open as its motion goes, and those
  /// it left, their rows folding away; each with its end's first words'
  /// room, and how far its row stands, from 0 to 1.
  final _cursorRows = <Object, ({double lead, Animation<double> grown})>{};

  /// The room the cursor's end takes on [row] as its rows wrap: its first
  /// words' ([CodeCursorRoom.lead]), on a line its row more stands on.
  double _cursorLeadOf(CodeLine row) => _cursorRows[row.id]?.lead ?? 0;

  /// Whether the cursor's end, its first words taking [lead], takes [row]
  /// a row more: its line wrapped, its last row not holding them past
  /// what it ends with already ([withEndsRoom]).
  bool _rowMoreOf(CodeLine row, double lead) {
    final wrap = _wrapOf(row);
    if (!wrap.wraps || lead <= 0) return false;
    final rows = rowsOf(row);
    final ends = (row.endsRoom != null ? _ends.diff : 0) + _sameRoomOf(row);
    return withEndsRoom(rows, row.line.text, wrap, ends + lead).count >
        withEndsRoom(rows, row.line.text, wrap, ends).count;
  }

  /// Each line's rows, as worked out for the wrap they were ([rowsOf]);
  /// and those of each line with show diff's room, from its line's rows and
  /// the room it took ([endsRowOf]).
  final _lineRows = Expando<(CodeWrap, CodeRows)>();
  final _endsRows = Expando<(CodeRows, double, CodeRows)>();

  /// How a definition's card wraps its lines, as its pane's do; and the
  /// rows of each card's lines, by its lines, as worked out for the wrap
  /// they were ([peekRowsOf]).
  CodeWrap _peekWrap = CodeWrap.none;
  final _peekRows = Expando<(CodeWrap, List<CodeRows>)>();

  /// Each of [rows]' own height at rest, a line's text's as its lines
  /// wrap, and whether it's measured: a line the code's view isn't near
  /// stands as many rows as its length takes ([_rowsOfLength]) until it
  /// comes near ([viewAt]), each time the rows stand anew. How tall show diff's row of its own stands, for a
  /// line whose room takes one ([endsRowOf]), which it takes as far as its
  /// room stands; and, for a line growing open with the lines around it,
  /// how tall those before it stand, and all of them together.
  Float64List _own = Float64List(0);
  Uint8List _measured = Uint8List(0);
  Float64List? _endsRow;

  /// Each line whose row past its text the same change's count takes
  /// alone ([CodeLine.same]), which stands at rest, show diff's room or
  /// not (S201).
  Float64List? _sameRow;
  Float64List? _above;
  Float64List? _whole;

  /// The rows growing open from under an aside, or folding back into it
  /// ([CodeAside.growth]): the run each stands in, the innermost where one
  /// opens among another's rows; and how tall each of them stands uncut,
  /// summed as each is measured, so that a run of many lines is measured
  /// only as the code's window comes to it; none for a row in none (A296).
  List<_Run?>? _runOf;
  _Sums? _runSums;

  /// How wide its widest line measured stands whole, in a line's own
  /// pixels, with what stands at its end: how far the code scrolls
  /// sideways, unwrapped. A line's width is read as it's measured, as the
  /// code's view comes within a few views of it, as its height is (A164):
  /// so it takes in every line the view shows or can come to show as it
  /// scrolls, a rare character outside the code's columns drawn as wide as
  /// its measure says (review-speed/p4 B), and grows as the view comes to
  /// wider lines, never past the widest of them.
  double _widest = 0;

  /// How wide its widest line stands whole ([_widest]), the cursor's line
  /// with what it ends with among them ([endCursor]).
  double get widest {
    final end = _cursorEnd;
    final at = end == null ? null : indexOf(end.id);
    final row = at == null ? null : _rows[at];
    if (end == null || row is! CodeLine) return _widest;
    return math.max(_widest, _widthOf(row, rowsOf(row)) + end.room);
  }

  /// How many of [rows] stand for lines on their way ([CodeComing]).
  int _coming = 0;

  /// How many times its lines wrapped anew, at another width or wrap
  /// ([wrapAt]).
  int _wrapped = 0;

  /// The heights of the still ones of [rows], those that move counting
  /// none, summed as they change ([_Sums]): where each starts down the code
  /// but for the heights of those that move. Those that move, by their
  /// indexes in order; and what they move by.
  _Sums _still = _Sums(Float64List(0));
  List<int> _moving = const [];
  Set<Animation<double>> _motions = const {};

  /// The rows that move now, by their indexes in order.
  List<int> get moving => _moving;

  /// How tall the moving rows are together, up to each of them in order,
  /// as they stand this frame: worked out once a frame, as the first place
  /// is asked after their motions moved, so that each place asked is a
  /// search, not a sum, however many rows move, as a large change's lines
  /// do as it folds into its divider.
  List<double>? _movedBy;

  /// Where each of [settled] starts, and, last, where their foot is, once
  /// asked while they aren't the rows that stand ([settledOffsetOf]); each
  /// row's index by its id, worked out as they're placed.
  Float64List? _settledOffsets;
  _RowIndex _index = _RowIndex();

  /// Where the code's view last stood ([viewAt]), down the code, and how
  /// tall: none before it's laid out.
  double? _viewTop;
  double _viewTall = 0;

  /// Where its rows' first place, the room above the first ([metrics]'s
  /// top) in, stands down the scroll that lays them out, as last laid out
  /// ([CodeRowsSliver]): past what stands over them there, as History's
  /// commits over a file's lines; none where they're all it scrolls.
  double get startsAt => _startsAt;
  double _startsAt = 0;
  set startsAt(double at) {
    if (at == _startsAt) return;
    _startsAt = at;
    if (!_gone) _started.tick();
  }

  /// Ticks as where its rows start moves ([startsAt]), as the code's rows
  /// are laid out: heard by what paints over them where they stand, as
  /// History's file row pinned under its commit, never by what builds,
  /// since it ticks mid-layout.
  Listenable get started => _started;
  final _started = _Ticks();

  /// The row the code's view holds where it stands ([holdCodeRow]), its
  /// leading edge [CodeHeld.at] down the view, as its rows move and stand
  /// anew: laid out there by the code's rows ([CodeRowsSliver]) each time
  /// they're laid out, in place of the row you read ([staysBy]), which
  /// they keep otherwise; none while none is held. Read as they're laid
  /// out, never heard: a row is held where it stands, and let go where the
  /// rows last laid it out, so that neither moves a row, and a hold let go
  /// as a scroll starts in the view's own layout, or after the code has
  /// gone, lays nothing out again.
  CodeHeld? held;

  /// Which of its rows stays where it stands in the view as those over it
  /// change, by its id: the one under the pointer or your finger, the one
  /// you tapped, or the first you read ([StillRead]; A575), told by what
  /// draws the code ([CodeRestsOn]).
  final reading = StillRead<Object>();

  /// The line a page's block stands for, by the block's row, where a line of its
  /// file brought it there, as its file's lines did before its page took their
  /// place: the one you read in it, until you scroll. A block says no line of
  /// its own but its first.
  ({Object row, CodeLineAt line})? _lineIn;

  /// The line you read in [row], a page's block; none for any other, nor one
  /// that stands for its first.
  CodeLineAt? lineReadIn(CodeRow row) => switch (_lineIn) {
    (row: final id, :final line) when row is CodeBlock && row.id == id => line,
    _ => null,
  };

  /// What finds row [at] of [rows] again as they stand anew ([codeRowKeyOf]): a
  /// page's block by the line you read in it.
  CodeRowKey keyOf(List<CodeRow> rows, int at) =>
      lineReadIn(rows[at]) ?? codeRowKeyOf(rows, at);

  /// Where the row [key] names stands, that you go on reading there.
  int? _readsOn(CodeRowKey key) {
    final at = key.indexIn(this);
    if (at != null && key is CodeLineAt && _rows[at] is CodeBlock) {
      _lineIn = (row: _rows[at].id, line: key);
    }
    return at;
  }

  /// How far down the view what the code keeps over its rows reaches, as
  /// the scopes around its top line: what stands under it isn't in sight.
  double keptOver = 0;

  /// The rows as the view last laid them out; none before.
  CodeStood? stood;

  /// Whether the row you read stayed as the rows were last laid out
  /// ([staysBy]), so that its scroll keeps the room it stands in.
  bool _stayed = false;
  bool get stayed => _stayed;

  /// The row that stays in the view, [pixels] down its scroll, as the rows
  /// were last laid out ([stood]): its index among those rows. As a new
  /// note's box opens, the line it's on, whatever the pointer rests on: it's
  /// what you're about to write about. Null for none.
  int? staysAt(double pixels) => _staying(pixels)?.at;

  /// The row that stays ([staysAt]), and of a thread open under its lines,
  /// which can stand taller than the view, the block of its card that does, by
  /// its id: null for the row itself (A708).
  ({int at, Object? block})? _staying(double pixels) {
    final stood = this.stood;
    if (stood == null) return null;
    final (
      :rows,
      :laid,
      :cards,
      :start,
      pixels: was,
      :view,
      coming: _,
      :moves,
    ) = stood;
    final scrolled = (pixels - was).abs() > precisionErrorTolerance;
    if (scrolled) {
      reading.scrolled();
      _came = null;
      _lineIn = null;
    }
    final down = pixels - start;
    if (_notedAs(stood, down) case final noted?) {
      return (at: noted, block: null);
    }
    if (_openedAt(stood) case final opened?) return opened;
    if (_writtenAt(stood, down) case final written?) return written;
    final atTop = down <= _metrics.top;
    // Where still bars fill the view's top and their lines come, the line in
    // the place of the top one stays, however many rows it wraps into.
    final first = keptOver + down;
    final top = laid.where((each) => each.top + each.tall > first).firstOrNull;
    final cameAtTop =
        top != null && rows[top.at] is CodeComing && _coming != stood.coming;
    // Once you jumped up past the rows laid out until then, those still in
    // sight are the ones down the view: what you read is over them, and known
    // once it's laid out. Only what the pointer rests on is among them.
    final reaches =
        !scrolled ||
        laid.isEmpty ||
        laid.first.at == 0 ||
        laid.first.top <= first;
    final stays = reading.stays(
      [
        // One growing open from nothing among them, as the first line of the
        // fold you click does, which stays as it grows.
        for (final (:at, :top, :tall) in laid)
          if (reaches && (tall > 0 || moves)) ...[
            (
              what: rows[at].id,
              top: top - down,
              foot: top + tall - down,
              leaves: cameAtTop || _leaves(rows, at),
            ),
            if (cards[at] case final card? when !_folds(rows, at))
              ..._readOf(card, rows[at].id, top - down, view: view),
          ],
      ],
      from: keptOver,
      to: view,
      atTop: atTop,
      under: (on) => _stoodUnder(on, pixels),
      moves: moves,
    );
    if (stays == null) {
      // With no row in sight to read, what takes the top one's place.
      return !reaches || atTop || top == null || top.top >= down + view
          ? null
          : (at: top.at, block: null);
    }
    final (row, block) = switch (stays) {
      (:final Object row, :final Object block) => (row, block),
      _ => (stays, null),
    };
    final at = laid.where((each) => rows[each.at].id == row).firstOrNull?.at;
    return at == null ? null : (at: at, block: block);
  }

  /// What's read of [card], as row [row] showed it [at] down the view, [view]
  /// tall, by the row's id and the block's or what its words are in ([readOf]).
  Iterable<StillPlace<Object>> _readOf(
    CardStood card,
    Object row,
    double at, {
    required double view,
  }) sync* {
    StillPlace<Object> placed(StillStood each) => (
      what: (row: row, block: each.id),
      top: at + each.top,
      foot: at + each.foot,
      leaves: each.leaves,
    );
    for (final block in card.blocks) {
      yield* readOf(
        placed(block),
        [...?card.words[block.id]?.map(placed)],
        from: keptOver,
        to: view,
      );
    }
  }

  /// The line a new note's box opens under ([CodeThread]), its index among
  /// the rows as they [stood], the view [down] them: from the first layout
  /// that has the box there until it stands open. Null for none in sight.
  int? _notedAs(CodeStood stood, double down) {
    final at = indexOf(const ('thread', null));
    if (at == null) return null;
    final CodeThread(:growth, :under) = _rows[at] as CodeThread;
    if (growth.isDismissed || growth is CodeMotion && growth.falls) return null;
    int? line;
    for (final (at: each, :top, :tall) in stood.laid) {
      final row = stood.rows[each];
      if (row is CodeThread && row.note == null) {
        if (row.under == under && !stood.moves) return null;
      } else if (row.id == under &&
          top + tall - down > keptOver &&
          top - down < stood.view) {
        line = each;
      }
    }
    return line;
  }

  /// The block of a thread's card you open or fold something in, among the
  /// rows as they [stood]: it stays before all else, what you write in too, so
  /// that what you pressed is still under the pointer (A722). Null for none.
  ({int at, Object block})? _openedAt(CodeStood stood) {
    for (final MapEntry(key: at, value: stands) in stood.cards.entries) {
      final opened = stands.card.opened;
      if (opened == null || _folds(stood.rows, at)) continue;
      if (_stoodIn(stands, opened) != null) return (at: at, block: opened);
    }
    return null;
  }

  /// Block [id] of [card], or what words of one are in, as it stood; null for
  /// neither.
  static StillStood? _stoodIn(CardStood card, Object id) => [
    ...card.blocks,
    ...card.words.values.expand((words) => words),
  ].where((each) => each.id == id).firstOrNull;

  /// What you write in, in sight as the rows [stood], the view [down] them: a
  /// thread's index among them, and its card's box, or the draft of it you
  /// edit. It stays where it stands, whatever comes over it and wherever the
  /// pointer rests (A708). Null for none.
  ({int at, Object block})? _writtenAt(CodeStood stood, double down) {
    for (final (:at, :top, tall: _) in stood.laid) {
      final card = stood.cards[at];
      final written = card?.card.written;
      if (written == null || _folds(stood.rows, at)) continue;
      final block = card!.blocks
          .where((each) => each.id == written)
          .firstOrNull;
      final inSight =
          block != null &&
          top + block.foot - down > keptOver &&
          top + block.top - down < stood.view;
      return inSight ? (at: at, block: written) : null;
    }
    return null;
  }

  /// Whether row [at] of [was], the rows as they stood, shows a thread that
  /// folds into its line now, what its card holds going with it.
  bool _folds(List<CodeRow> was, int at) {
    final now = indexOf(was[at].id);
    return switch (now == null ? null : _rows[now]) {
      CodeThread(:final growth) =>
        growth.isDismissed || growth is CodeMotion && growth.falls,
      _ => false,
    };
  }

  /// The row you read ([staysAt]) among its rows as they stand; null for
  /// none, as at the code's top, or once they were laid out anew.
  int? readAt(double pixels) =>
      identical(stood?.rows, _rows) ? staysAt(pixels) : null;

  /// The row that stood at [on], down the view [pixels] down its scroll, or
  /// the block of a thread's card there ([_staying]); null under what's kept
  /// over the rows, and past them.
  Object? _stoodUnder(Offset on, double pixels) {
    final stood = this.stood;
    if (stood == null || on.dy < keptOver || on.dy >= stood.view) return null;
    final down = pixels - stood.start + on.dy;
    for (final (:at, :top, :tall) in stood.laid) {
      if (down < top || down >= top + tall) continue;
      final row = stood.rows[at].id;
      final within = down - top;
      if (stood.cards[at] case final card?
          when within >= card.card.headFoot && !_folds(stood.rows, at)) {
        final read = _readOf(card, row, on.dy - within, view: stood.view);
        for (final (:what, :top, :foot, :leaves) in read) {
          if (on.dy < top || on.dy >= foot) continue;
          final ofWords = card.blocks.every(
            (each) => what != (row: row, block: each.id),
          );
          return leaves && ofWords ? null : what;
        }
        // Between a block's words, or on the line of a picture on its way: what
        // stays is one of those in sight.
        if (card.blocks.any(
          (each) => within >= each.top && within < each.foot,
        )) {
          return null;
        }
      }
      return row;
    }
    return null;
  }

  /// You let go of what the pointer or your finger rests on, a pointer that
  /// [hovers] still resting there.
  void lifts({required bool hovers}) => reading.lifts(
    (on) => _stoodUnder(on, stood?.pixels ?? 0),
    hovers: hovers,
  );

  /// Whether row [at] of [was], the rows as they stood, has nothing you go
  /// on reading: a line's still bars, or a row gone, or gone once the rows
  /// that move come to rest; not a fold that opened, which its first line
  /// stands for.
  bool _leaves(List<CodeRow> was, int at) {
    final row = was[at];
    if (row is CodeComing) return true;
    final now = indexOf(row.id);
    if (now == null) {
      // A block's, or a line's its page's block took the place of, stands on in
      // what its file reads as now.
      final stands = keyOf(was, at).indexIn(this);
      return stands == null ||
          (row is! CodeFold &&
              row is! CodeBlock &&
              _rows[stands] is! CodeBlock);
    }
    // By its motions now, which start as it's told to go.
    if (!_moves || _rows[now].motions.isEmpty) return false;
    final index = _settledIndex ??= _RowIndex.placed(_settled);
    return index.of(row.id, _settled) == null;
  }

  _RowIndex? _settledIndex;

  /// Whether some of its rows move, those at rest not standing yet.
  bool get _moves => !identical(_rows, _settled);

  /// How many lines it has measured as its pane wraps them, and asides'
  /// words ([CodeAside.words]), each once for each wrap (A164): those within
  /// a few views of the code's, as it opens and as it scrolls, and those a
  /// jump goes to.
  int _linesMeasured = 0;
  int get linesMeasured => _linesMeasured;

  final _moved = _Ticks();

  /// Whether its rows moved since [moved] last ticked; and whether it's
  /// gone.
  bool _untold = false;
  bool _gone = false;

  /// Its lines' tokens and spans, kept with them as the rows change
  /// ([CodeLineCache]), for the desktop's code and the phone's.
  final lines = CodeLineCache();

  /// Ticks as the rows that move do, once a frame, for what follows their
  /// places, as the code's list and a margin's cards; and once their
  /// heights change with the wrap.
  Listenable get moved => _moved;

  /// [row]'s line's rows as its pane wraps it now, at the room its inset
  /// leaves it ([CodeLine.inset]), measured once for each wrap.
  CodeRows rowsOf(CodeLine row) {
    final line = row.line;
    final wrap = _wrapOf(row);
    final kept = _lineRows[line];
    if (kept != null) {
      if (identical(kept.$1, wrap)) return kept.$2;
      // Kept for the same wrap as it stood before, as it's turned off and
      // on again: kept for this one, as it's asked again.
      if (kept.$1 == wrap) {
        _lineRows[line] = (wrap, kept.$2);
        return kept.$2;
      }
    }
    final rows = lineRowsOf(line.text, wrap);
    _lineRows[line] = (wrap, rows);
    _linesMeasured++;
    return rows;
  }

  /// How [row]'s line wraps: as its pane's lines do, at the room its inset
  /// leaves it ([CodeWrap.within]; A365), worked out once for each wrap and
  /// inset; one among a page's blocks, always ([CodeLine.onPage]).
  CodeWrap _wrapOf(CodeLine row) {
    if (row.onPage) return _pageWrap ??= _wrap.wrapped;
    final inset = row.inset;
    if (inset.horizontal <= 0) return _wrap;
    return _within[inset.horizontal] ??= _wrap.within(inset);
  }

  final _within = <double, CodeWrap>{};
  CodeWrap? _pageWrap;

  /// Whether [row]'s line was measured as its pane wraps it now: a plain
  /// line stands as it measured then, wherever it stands, so that the rows
  /// stand as tall once rows stand anew as before it, and a jump that
  /// measured the rows it landed among stays where they put it (A164).
  bool _known(CodeLine row) => _lineRows[row.line]?.$1 == _wrapOf(row);

  /// How tall [row] stands at rest as far as it's known without measuring
  /// it: as its length takes it, a plain line or an aside's words not
  /// measured at this wrap yet; none for one that's known, or whose height
  /// nothing wraps.
  double? _estimateOf(CodeRow row) => switch (row) {
    final CodeLine line when _plain(line) && !_known(line) =>
      _rowsOfLineLength(line) * _metrics.line,
    CodeAside(:final words?) when _asides[words]?.$1 != _across =>
      words.estimateIn(_across),
    // One that moves, or says show diff, is measured as it's placed.
    final CodeBlock block
        when !block.moves && !block.first && !_knownBlock(block) =>
      _page?.estimateOf(block, _across),
    _ => null,
  };

  /// How many rows a line of [length] code units takes, as far as it's
  /// known without measuring it, reading nothing of it but its length: as
  /// many as that takes in its type's columns, which are its own
  /// unwrapped, and theirs, or one fewer, wrapped, a row breaking where it
  /// can; as [wrap] has a row that stands otherwise than its pane's.
  int _rowsOfLength(int length, [CodeWrap? wrap]) {
    final room = wrap?.columns ?? _columns;
    final wraps = (wrap ?? _wrap).wraps;
    return !wraps || length <= room ? 1 : (length + room - 1) ~/ room;
  }

  /// How many rows [row]'s line takes as far as its length says
  /// ([_rowsOfLength]), at the room its inset leaves it.
  int _rowsOfLineLength(CodeLine row) => _rowsOfLength(
    row.line.text.length,
    row.inset.horizontal <= 0 && !row.onPage ? null : _wrapOf(row),
  );

  /// How wide [row] stands unwrapped, its line's [rows] whole, with show
  /// diff at its end, past its text, on its check's line, and the same
  /// change's count before it, and its inset's room ([CodeLine.inset]):
  /// what the lines scroll sideways to take in ([widest]), but for one among
  /// a page's blocks, which never does.
  double _widthOf(CodeLine row, CodeRows rows) => row.onPage
      ? 0
      : rows.width +
            (row.saysDiff ? _ends.diff : 0) +
            _sameRoomOf(row) +
            row.inset.horizontal / _wrap.zoom;

  /// [row]'s rows as its pane draws it now: its line's ([rowsOf]), with
  /// the row of its own show diff takes past its text on the line that says
  /// it ([CodeLine.saysDiff]; [endsRowOf]).
  CodeRows rowsAt(CodeLine row) =>
      (row.saysDiff || row.same != null || _cursorLeadOf(row) > 0) &&
          endsRowOf(row)
      ? _withEnds(row)
      : rowsOf(row);

  /// Whether show diff's room past [row]'s text takes a row of its own, its
  /// text's last row not holding it ([withEndsRoom]), on a line that has
  /// that room ([CodeLine.endsRoom]); worked out once for each wrap.
  bool endsRowOf(CodeLine row) =>
      (row.endsRoom != null || row.same != null || _cursorLeadOf(row) > 0) &&
      _wrapRoomOf(row) > 0 &&
      _withEnds(row).count > rowsOf(row).count;

  CodeRows _withEnds(CodeLine row) {
    final rows = rowsOf(row);
    final ends = _wrapRoomOf(row);
    final kept = _endsRows[row.line];
    if (kept != null && identical(kept.$1, rows) && kept.$2 == ends) {
      return kept.$3;
    }
    final room = withEndsRoom(rows, row.line.text, _wrapOf(row), ends);
    _endsRows[row.line] = (rows, ends, room);
    return room;
  }

  /// The rows of [peek]'s lines as its card wraps them (L216; [peekWrapOf]),
  /// as the code's lines wrap, worked out once for each wrap; none while
  /// its definition is on its way.
  List<CodeRows>? peekRowsOf(CodePeek peek) {
    final lines = peek.read?.lines;
    if (lines == null) return null;
    // A list's places stand one row each, cut at the card's end (A136).
    if (peek.read?.uses != null) {
      return [for (final _ in lines) const CodeRows([], width: 0)];
    }
    final wrap = _peekWrap;
    final kept = _peekRows[lines];
    if (kept != null && (identical(kept.$1, wrap) || kept.$1 == wrap)) {
      return kept.$2;
    }
    final rows = [for (final line in lines) lineRowsOf(line, wrap)];
    _peekRows[lines] = (wrap, rows);
    return rows;
  }

  /// The rows [line], one of a definition's file's lines its card reads as
  /// it scrolls (L382), stands in as its card wraps its lines.
  CodeRows peekLineRowsOf(String line) => lineRowsOf(line, _peekWrap);

  /// How tall [peek]'s card is drawn, its lines as it wraps them: as tall
  /// as it stands open while it glides shorter into what it read, and as
  /// tall as it settles at while it glides taller, cut at its foot as it
  /// grows, so that what it read stands whole in it all along.
  double cardOf(CodePeek peek) {
    final rows = peekRowsOf(peek);
    return math.max(peek.wholeIn(rows), peek.settledIn(rows));
  }

  /// How tall [row], not a line, stands now: a definition's card with its
  /// lines as it wraps them, where the device draws one; a thread inline as
  /// far as it has grown, its card as last measured; an aside as its words
  /// wrap.
  double _heightOf(CodeRow row) => switch (row) {
    CodeAside(:final words?) => _asideOf(words),
    final CodeBlock block => _blockOf(block),
    final CodePeek peek when _metrics.drawsPeek => peek.heightIn(
      peekRowsOf(peek),
    ),
    final CodeThread thread when _metrics.drawsPeek => thread.heightIn(
      _cards[thread.id],
    ),
    _ => _metrics.heightOf(row),
  };

  /// How tall each thread inline stands open, its card with the room around
  /// it, by its row's id, as last measured ([measured]); and whether the
  /// rows stand again for one that changed, once the frame is drawn.
  final _cards = <Object, double>{};
  bool _measuring = false;

  /// The cards its threads show, by their rows' ids, the one that came last
  /// last, as one going from a look to another draws both for a while (A708).
  final _standing = <Object, List<CodeCard>>{};

  void cardStands(Object id, CodeCard card) => (_standing[id] ??= []).add(card);

  void cardGone(Object id, CodeCard card) {
    final cards = _standing[id]?..remove(card);
    if (cards?.isEmpty ?? false) _standing.remove(id);
  }

  /// The card of the thread its row [id] names shows, or its two as one
  /// ([CodeCards]); null while it shows none, folded or never laid out.
  CodeCard? cardIn(Object id) {
    final standing = _standing[id];
    if (standing == null) return null;
    final parts = {for (final card in standing) card.part: card};
    if (parts.length < 2) return standing.last;
    return CodeCards([
      for (final part in parts.keys.toList()..sort()) parts[part]!,
    ]);
  }

  /// How tall the thread its row [id] names stands open, as last measured
  /// ([measured]); null before.
  double? wholeOf(Object id) => _cards[id];

  /// The card row [index] shows while its thread stands open, neither opening
  /// nor folding.
  CodeCard? _openAt(int index) => switch (_rows[index]) {
    CodeThread(:final id, :final growth, :final shown)
        when growth.isCompleted && shown.isCompleted =>
      cardIn(id),
    _ => null,
  };

  /// The block that stays of the card the row [id] names shows, as its rows
  /// are laid out ([_staying]); null for none of it.
  Object? staysIn(Object id) => _readIn?.row == id ? _readIn?.block : null;
  ({Object row, Object? block})? _readIn;

  /// The first of what came in a card whose foot the view follows
  /// ([_footBy]), until you scroll.
  ({Object row, Object block})? _came;

  /// How many times a thread's card was laid out taller or shorter than it
  /// stood ([measured]): what the code's rows read to lay themselves out
  /// again in the same frame ([CodeRowsSliver]).
  int get cardsMeasured => _cardsMeasured;
  int _cardsMeasured = 0;

  /// What a card shows came to stand taller or shorter, which moves its blocks
  /// though the card itself may glide there a frame behind them: the rows are
  /// laid out again in the same frame for the block that stays ([staysBy]), as
  /// for a card [measured] anew.
  void blocksMoved() => _cardsMeasured++;

  /// The thread inline named [id] stands [whole] tall open, as its card was
  /// laid out ([CodeThreadBox]): it stands so at once, and the rows under it
  /// where it leaves them ([offsetOf]), as its card grows, a reply coming
  /// in or a box growing a line; once the frame is drawn, what follows
  /// their places hears of it.
  void measured(Object id, double whole) {
    if (_cards[id] == whole) return;
    final at = indexOf(id);
    final was = at == null ? 0.0 : _uncutAt(at);
    _cards[id] = whole;
    if (at != null) _grew(at, _uncutAt(at) - was);
    _cardsMeasured++;
    if (_measuring) return;
    _measuring = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (_gone) return;
      _settledOffsets = null;
      _place(_rows);
      _moved.tick();
      notifyListeners();
    });
  }

  /// A picture came, or can't be drawn after all: each row measured by what
  /// there was of it before, built or not, stands as tall as it is now, the rows
  /// under it where it leaves them, and the row you read where it stood
  /// ([CodeRowsSliver]).
  void redrawn() {
    if (_gone) return;
    for (var at = 0; at < _rows.length; at++) {
      if (_measured[at] == 0) continue;
      if (_rows[at] case final CodeBlock block when !_knownBlock(block)) {
        final was = _own[at];
        _own[at] = _measuredBlock(block);
        _grew(at, _own[at] - was);
      }
    }
    _moved.tick();
    notifyListeners();
  }

  /// Whether row [index] is a thread that stands open, or is on its way, and
  /// whose card was never laid out, so that how tall it stands isn't known.
  bool _waitsForCard(int index) => switch (_rows[index]) {
    CodeThread(:final id, :final growth) =>
      _metrics.drawsPeek && !_cards.containsKey(id) && growth.value > 0,
    _ => false,
  };

  /// How tall [row] stands at rest, a line as many rows as it wraps into.
  /// A change's removed lines folding together stand outside the code's
  /// window ([codeRowsOf]), as many rows as each is known to take.
  double restOf(CodeRow row) => switch (row) {
    final CodeLine line => rowsAt(line).count * _metrics.line,
    CodeFolding(:final lines) =>
      lines.fold(0, (rows, line) => rows + _rowsOfLength(line.text.length)) *
          _metrics.line,
    _ => _heightOf(row),
  };

  /// Its lines wrap as [wrap] has it, as its pane is laid out at a width or
  /// its wrap is turned on or off: the rows stand again, each line as many
  /// rows tall as it takes, and, once the frame is drawn, what follows
  /// their places hears of it ([moved]). A line that says show diff, or
  /// the same change's count, takes the room [ends] has for it past its
  /// text. A file whose lines are on their way stands a row for each they
  /// will take, a line's height each ([CodeComing]; review.md, *Round 5*'s
  /// *Loading*). An aside's words wrap at the pane's width, [across]
  /// ([CodeAside.words]), and a page's blocks at the same, set as [page] has
  /// them ([CodeBlock]). Whether any height changed.
  bool wrapAt(
    CodeWrap wrap, {
    CodeMetrics metrics = CodeMetrics.desktop,
    CodeEnds ends = CodeEnds.none,
    double across = double.infinity,
    PageLook? page,
    CodeGutter gutter = CodeGutter.desktop,
  }) {
    if (wrap == _wrap &&
        metrics == _metrics &&
        ends == _ends &&
        across == _across &&
        page == _page) {
      return false;
    }
    if (page != _page) _page = page;
    _wrap = wrap;
    _across = across;
    _columns = wrap.columns;
    _within.clear();
    _pageWrap = null;
    _peekWrap = peekWrapOf(wrap, gutter);
    _metrics = metrics;
    _ends = ends;
    _settledOffsets = null;
    _wrapped++;
    _place(_rows);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_gone) _moved.tick();
    });
    return true;
  }

  /// The cursor's line, [end]'s row, ends with what takes its room past its
  /// text, its first words its lead; or no line does, for none. Unwrapped,
  /// the lines scroll sideways as far as it reaches ([widest]). Wrapped, a
  /// line whose last row doesn't hold its first words takes a row more,
  /// growing open as the motion [move] gives it goes, from 0 to 1, the code
  /// below gliding down; the line it leaves folds that row away as its own
  /// motion goes, from 1 to 0, the code gliding back up (motion.md: what
  /// opens grows from where it was asked, and folds back there). With no
  /// [move], at once. The rows stand again as such a row comes or goes,
  /// and, once the frame is drawn, what follows their places hears of it
  /// ([moved]). Whether any height changed.
  bool endCursor(
    CodeCursorRoom? end, {
    Animation<double> Function(Object id, {required bool opens})? move,
  }) {
    final was = _cursorEnd;
    _cursorEnd = end;
    final before = {..._cursorRows};
    if (was?.id == end?.id) {
      if (was?.lead == end?.lead) return false;
      // Its words read again, as its blame came: the same row, its room
      // as they take it now.
      final kept = end == null ? null : _cursorRows[end.id];
      if (end != null && kept != null) {
        _cursorRows[end.id] = (lead: end.lead, grown: kept.grown);
      }
    } else {
      // The line it left folds its row away; the one it's on grows one.
      if (was != null) {
        if (_cursorRows.remove(was.id) case final kept?) {
          _endMotion(
            was.id,
            kept.lead,
            move?.call(was.id, opens: false) ?? kAlwaysDismissedAnimation,
          );
        }
      }
      if (end != null) {
        final at = indexOf(end.id);
        final row = at == null ? null : _rows[at];
        if (row is CodeLine && _rowMoreOf(row, end.lead)) {
          _endMotion(
            end.id,
            end.lead,
            move?.call(end.id, opens: true) ?? kAlwaysCompleteAnimation,
          );
        }
      }
    }
    _dropFolded();
    // No line's rows changed, as along lines whose last rows hold it.
    if (mapEquals(before, _cursorRows)) return false;
    _settledOffsets = null;
    _place(_rows);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_gone) _moved.tick();
    });
    return true;
  }

  /// [id]'s line stands its cursor's row more, its first words [lead], as
  /// far as [grown] goes, heard of as it moves.
  void _endMotion(Object id, double lead, Animation<double> grown) {
    _cursorRows[id] = (lead: lead, grown: grown);
    if (!grown.isAnimating) return;
    grown
      ..addListener(_endTicked)
      ..addStatusListener(_endRested);
  }

  void _endTicked() {
    _movedBy = null;
    _ticked();
  }

  /// A cursor's row more came to rest: once none moves, the rows stand
  /// again, those folded away gone.
  void _endRested(AnimationStatus status) {
    if (_gone || _cursorRows.values.any((each) => each.grown.isAnimating)) {
      return;
    }
    _dropFolded();
    _settledOffsets = null;
    _place(_rows);
    _untold = false;
    _moved.tick();
    notifyListeners();
  }

  /// The rows more of lines the cursor left, once folded away, and the
  /// motions of those at rest, no longer heard.
  void _dropFolded() {
    for (final MapEntry(key: id, value: (:grown, lead: _)) in [
      ..._cursorRows.entries,
    ]) {
      if (grown.isAnimating) continue;
      grown
        ..removeListener(_endTicked)
        ..removeStatusListener(_endRested);
      if (grown.value <= 0 && id != _cursorEnd?.id) _cursorRows.remove(id);
    }
  }

  /// Lays out [rows], those of them that move moving as their motions go
  /// ([CodeRow.motions]), and [settled], as they'll stand at rest, [rows]
  /// unless given: [rows] stand until none of their motions moves, then
  /// [settled] do. Its listeners hear of it once.
  void lay(List<CodeRow> rows, {List<CodeRow>? settled}) {
    for (final motion in _motions) {
      motion
        ..removeListener(_ticked)
        ..removeStatusListener(_rested);
    }
    _settled = settled ?? rows;
    _settledOffsets = null;
    _settledIndex = null;
    _motions = {
      if (!identical(rows, _settled))
        for (final row in rows) ...row.motions,
    };
    if (_motions.any((motion) => motion.isAnimating)) {
      for (final motion in _motions) {
        motion
          ..addListener(_ticked)
          ..addStatusListener(_rested);
      }
      _place(rows);
    } else {
      _motions = const {};
      _place(_settled);
    }
    notifyListeners();
  }

  /// Has its rows laid out again as they are, for the row it holds to stand
  /// where it's [held], as code that was kept out of sight comes back: with
  /// nothing changed in it, nothing else lays it out.
  void layAgain() => notifyListeners();

  /// [rows] stand: each one's own height, where each still one starts, and
  /// which move. A line stands as many rows as its length takes
  /// ([_rowsOfLength]), reading nothing more of it, unless it was measured
  /// at this wrap ([_known]), something stands at its end or it moves,
  /// which few do, or the code's view stands within a few views of it
  /// ([viewAt]), which measure it; an aside's words likewise
  /// ([_estimateOf]). A run's plain lines growing open from
  /// under an aside, or folding back into it, many as they can be, move
  /// as they stand, measured as a still line is ([_runOf]).
  void _place(List<CodeRow> rows) {
    _rows = rows;
    _heads = null;
    _settledOffsets = null;
    final count = rows.length;
    final own = _own = Float64List(count);
    final measured = _measured = Uint8List(count);
    _endsRow = _sameRow = _above = _whole = null;
    _runOf = null;
    _runSums = null;
    _widest = 0;
    final index = _index = _RowIndex();
    final tall = _metrics.line;
    // The rows growing open from under an aside, or folding back into it,
    // their lines measured as still ones are, as the code's window comes
    // to them.
    final runOf = _motions.isEmpty ? null : _runsOf(rows);
    // The lines growing open together, from the first of them, and how
    // tall those so far stand.
    var from = 0;
    var sum = 0.0;
    var coming = 0;
    void opening(int at, CodeRow row) {
      final opens = row.opens;
      if (opens == null) return;
      final above = _above ??= Float64List(count);
      final whole = _whole ??= Float64List(count);
      if (opens.at == 0) {
        from = at;
        sum = 0;
      }
      above[at] = sum;
      sum += own[at];
      if (opens.at == opens.count - 1) {
        for (var each = from; each <= at; each++) {
          whole[each] = sum;
        }
      }
    }

    for (var at = 0; at < count; at++) {
      final row = rows[at];
      if (row is! CodeLine) {
        if (row is CodeComing) coming++;
        index.other(at, row);
        if (_estimateOf(row) case final estimate?) {
          own[at] = estimate;
        } else {
          // A change's removed lines folding together, as tall as their rows.
          own[at] = switch (row) {
            CodeFolding() => restOf(row),
            final CodeBlock block => _measuredBlock(block),
            _ => _heightOf(row),
          };
          measured[at] = 1;
        }
        opening(at, row);
        continue;
      }
      index.line(at, row);
      if (_plain(row) && !_known(row)) {
        own[at] = _rowsOfLineLength(row) * tall;
        continue;
      }
      _measureLine(at, row);
      opening(at, row);
    }
    index.done();
    // The cursor's lines, each standing what it ends with, and those whose
    // row more grows or folds, which move with it.
    final ending = <int>[];
    for (final MapEntry(key: id, value: (:grown, lead: _))
        in _cursorRows.entries) {
      final at = index.of(id, rows);
      if (at == null || rows[at] is! CodeLine) continue;
      _measureLine(at, rows[at] as CodeLine);
      if (grown.isAnimating) ending.add(at);
    }
    if (runOf != null) _sumRuns(runOf);
    final still = Float64List(count);
    final moving = <int>[];
    final moves = _motions.isNotEmpty;
    for (var at = 0; at < count; at++) {
      if (moves && (rows[at].moves || runOf?[at] != null)) {
        moving.add(at);
      } else {
        still[at] = heightAt(at);
      }
    }
    for (final at in ending) {
      // Moving already with its own motion.
      if (moves && rows[at].moves) continue;
      still[at] = 0;
      moving.add(at);
    }
    if (ending.isNotEmpty) moving.sort();
    _still = _Sums(still);
    _moving = moving;
    _movedBy = null;
    _coming = coming;
    // The lines within a few views of where the code's view stood, which
    // its rows lay out as they're laid out again.
    if (_viewTop case final top?) _measureWindow(rowAt(top), _viewTall);
  }

  /// The run each of [rows] stands in ([_Run]), after an aside whose rows
  /// grow open or fold back ([CodeAside.growth]), up to the next aside no
  /// deeper than it; none with none.
  static List<_Run?>? _runsOf(List<CodeRow> rows) {
    List<_Run?>? runOf;
    // Those not ended yet, each deeper than the one before, and its aside's
    // depth.
    final open = <(int, _Run)>[];
    void end(int depth, int at) {
      while (open.isNotEmpty && open.last.$1 >= depth) {
        open.removeLast().$2.to = at;
      }
    }

    for (final (at, row) in rows.indexed) {
      if (row is CodeAside) end(row.depth, at);
      final run = open.lastOrNull?.$2;
      if (run != null) (runOf ??= List.filled(rows.length, null))[at] = run;
      if (row case CodeAside(:final growth?, :final depth)) {
        final under = _Run(growth, from: at + 1, outer: run);
        run?.inner.add(under);
        open.add((depth, under));
      }
    }
    end(0, rows.length);
    return runOf;
  }

  /// How tall each row of a run ([_runsOf]) stands at rest, summed, as
  /// [heightAt] cuts it.
  void _sumRuns(List<_Run?> runOf) {
    final own = _own;
    final heights = Float64List(own.length);
    for (var at = 0; at < own.length; at++) {
      if (runOf[at] != null) heights[at] = own[at];
    }
    _runOf = runOf;
    _runSums = _Sums(heights);
  }

  /// How tall the rows of [run] before row [index] stand together, its own
  /// uncut and those of each run among them as far as that run has them.
  double _beforeIn(_Run run, int index) {
    final sums = _runSums!;
    var tall = sums.before(index) - sums.before(run.from);
    for (final inner in run.inner) {
      if (inner.to > index) break;
      final whole = _beforeIn(inner, inner.to);
      tall -= whole - _reachOf(inner, whole);
    }
    return tall;
  }

  /// How far down its rows [run] reaches now, [whole] tall in all.
  static double _reachOf(_Run run, double whole) =>
      whole * run.growth.value.clamp(0.0, 1.0);

  /// Whether [row] stands as its line's rows alone, as most lines do: no
  /// motion of its own, and nothing at its end past its text.
  static bool _plain(CodeLine row) =>
      row.folding == null &&
      row.opens == null &&
      row.endsRoom == null &&
      row.same == null &&
      !row.saysDiff;

  /// Measures [row], row [at] of [rows], as its pane wraps it: its own
  /// height, show diff's row and the same change's past its text, and how
  /// wide it stands whole, with show diff at its end, past its text, on its
  /// check's line, and the same change's count before it ([widest]).
  void _measureLine(int at, CodeLine row) {
    final lineRows = rowsOf(row);
    _own[at] = lineRows.count * _metrics.line;
    _measured[at] = 1;
    if (endsRowOf(row)) {
      (_endsRow ??= Float64List(_rows.length))[at] = 1;
      if (row.same != null &&
          withEndsRoom(
                lineRows,
                row.line.text,
                _wrapOf(row),
                _sameRoomOf(row),
              ).count >
              lineRows.count) {
        (_sameRow ??= Float64List(_rows.length))[at] = 1;
      }
    }
    final width = _widthOf(row, lineRows);
    if (width > _widest) _widest = width;
  }

  /// Measures row [at] of [rows], a line or an aside's words not measured
  /// yet, as the code's window comes to it: the rows under it stand where it
  /// leaves them. Such a row stands still, as nothing at its end moves it
  /// ([_plain]).
  void _measureAt(int at) {
    if (_measured[at] != 0) return;
    final was = _own[at];
    switch (_rows[at]) {
      case final CodeLine row:
        _measureLine(at, row);
      case CodeAside(:final words?):
        _own[at] = _asideOf(words);
        _measured[at] = 1;
      case final CodeBlock block:
        _own[at] = _measuredBlock(block);
        _measured[at] = 1;
      default:
        return;
    }
    _grew(at, _own[at] - was);
  }

  /// Row [at] stands [by] taller at rest, a line measured or a thread's
  /// card laid out anew: the sums its place and those under it are read
  /// from take it at once. A run's row moves: its run's sums take it, its
  /// place worked out again as each moving row's is; another moving row's
  /// height is read as it stands.
  void _grew(int at, double by) {
    if (by == 0) return;
    if (_runOf?[at] != null) {
      _runSums!.add(at, by);
      _movedBy = null;
    } else if (_movingAt(at)) {
      _movedBy = null;
    } else {
      _still.add(at, by);
    }
    _settledOffsets = null;
  }

  /// How many of the moving rows stand above row [index].
  int _movingAbove(int index) {
    var low = 0, high = _moving.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_moving[middle] < index) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// Whether row [index] moves now.
  bool _movingAt(int index) {
    final above = _movingAbove(index);
    return above < _moving.length && _moving[above] == index;
  }

  /// Measures the lines within [beyond] views of [mark], each [tall]: those
  /// above it, and those down to as many views past its view's foot. A
  /// run's row counts as tall as it stands at rest, so that the lines of a
  /// run growing open from none are those it can come to show, never all
  /// of it.
  void _measureWindow(int? mark, double tall, {int beyond = codeViewsBeyond}) {
    if (mark == null || tall <= 0) return;
    final reach = beyond * tall;
    final first = rowAt(offsetOf(mark) - reach) ?? 0;
    var down = 0.0;
    double? marked;
    for (var at = first; at < _rows.length; at++) {
      if (at == mark) marked = down;
      if (marked != null && down - marked >= reach + tall) return;
      _measureAt(at);
      down += _runOf?[at] == null ? heightAt(at) : _uncutAt(at);
    }
  }

  /// The code's view stands [top] down the code, [tall]: the lines within
  /// [codeViewsBeyond] views of it, those it can come to show as it
  /// scrolls, are measured before its rows are laid out (A164), and again
  /// around where it stood each time the rows stand anew.
  void viewAt(double top, double tall) {
    _viewTop = top;
    _viewTall = tall;
    _measureWindow(rowAt(top), tall);
  }

  /// The code's view goes to row [index] of [rows], [tall], whatever moves
  /// ([goToCodeRow]; A164): the lines within a view more of it than
  /// [viewAt] measures are measured first, so that where the view lands, a
  /// little short of it, needs none more. A row that moves was measured as
  /// it came to move ([_place]), but a run's line ([_runOf]), measured here
  /// as a still one is.
  void measureAround(int index, double tall) {
    if (index < 0 || index >= _rows.length) return;
    _measureWindow(index, tall, beyond: codeViewsBeyond + 1);
  }

  /// Measures the lines that stand from [from] down the code to [to], those
  /// the code's rows are about to lay out ([CodeRowsSliver]): a jump's or a
  /// correction's that the view's window hasn't come to, so that each is
  /// laid out as tall as it stands, and the rows under it where they stand.
  void measureBetween(double from, double to) {
    final first = rowAt(from);
    if (first == null) return;
    for (var at = first; at < _rows.length && offsetOf(at) < to; at++) {
      _measureAt(at);
    }
  }

  /// How tall row [index] of [rows] stands as the code's rows lay it out:
  /// a line the code's window hasn't come to measured first, so that none
  /// is drawn shorter or taller than its rows.
  double laidOutAt(int index) {
    _measureAt(index);
    return heightAt(index);
  }

  /// How tall row [index] of [rows] stands now: a line as many rows as it
  /// wraps into, with show diff's row as far as its room stands, as far as
  /// it has folded or grown open.
  double heightAt(int index) {
    var height = _uncutAt(index);
    var run = _runOf?[index];
    if (run == null) return height;
    // As much of it as stands above where its run reaches now, and then
    // above where each run around that one does.
    var above = _beforeIn(run, index);
    while (run != null) {
      final reach = _reachOf(run, _beforeIn(run, run.to));
      height = (reach - above).clamp(0.0, height);
      final outer = run.outer;
      if (outer == null) break;
      above = math.min(above, reach) + _beforeIn(outer, run.from);
      run = outer;
    }
    return height;
  }

  /// How tall row [index] stands now, as it would standing in no run
  /// growing open from under an aside ([CodeAside.growth]): as its own
  /// motions have it. A row in such a run is laid out this tall, cut where
  /// the run reaches ([heightAt]).
  double uncutAt(int index) {
    _measureAt(index);
    return _uncutAt(index);
  }

  double _uncutAt(int index) {
    final row = _rows[index];
    var own = _own[index];
    if (_endsRow?[index] case final rooms? when rooms > 0 && row is CodeLine) {
      // A row the same change's count takes alone stands at rest; one show
      // diff's room takes moves with it, and one the cursor's end takes
      // with its motion.
      final room = (_sameRow?[index] ?? 0) > 0
          ? 1.0
          : math.max(
              row.endsRoom?.value ?? 0,
              _cursorRows[row.id]?.grown.value ?? 0,
            );
      own += rooms * _metrics.line * room;
    }
    return switch (row) {
      CodeLine(opens: final opens?) ||
      CodeBlock(opens: final opens?) => openedHeightIn(
        opens,
        own: own,
        above: _above![index],
        whole: _whole![index],
        fold: _metrics.fold,
      ),
      CodeLine(folding: null) => own,
      CodeLine(divider: true, :final folded) =>
        own + (_metrics.fold - own) * folded,
      CodeLine(:final folded) ||
      CodeFolding(:final folded) => own * (1 - folded),
      CodeAside(words: _?) => own,
      // One gone folds away as a line does, or into its change's divider; any
      // other as its words have it.
      CodeBlock(kind: ReviewLineKind.removed, :final folded, :final divider) =>
        divider ? own + (_metrics.fold - own) * folded : own * (1 - folded),
      final CodeBlock block => block.moves ? _blockOf(block) : own,
      _ => _heightOf(row),
    };
  }

  /// The rows' motions moved: their places are worked out again as asked,
  /// and [moved] ticks once all of the frame's motions have. Flutter moves
  /// every animation of a frame first, then runs what they leave for the
  /// frame's microtasks, then builds and lays it out: [moved] ticks there,
  /// once, however many motions moved.
  void _ticked() {
    _movedBy = null;
    if (_untold) return;
    _untold = true;
    scheduleMicrotask(_tell);
  }

  void _tell() {
    if (!_untold || _gone) return;
    _untold = false;
    _moved.tick();
  }

  /// A motion ended: once none moves, the rows at rest stand.
  void _rested(AnimationStatus status) {
    if (status.isAnimating || _motions.any((motion) => motion.isAnimating)) {
      return;
    }
    for (final motion in _motions) {
      motion
        ..removeListener(_ticked)
        ..removeStatusListener(_rested);
    }
    _motions = const {};
    _place(_settled);
    _untold = false;
    _moved.tick();
    notifyListeners();
  }

  /// Where row [index] of [rows] starts down the code, its metrics' top in, as
  /// those above it stand now; at [index] past them, where their foot is.
  double offsetOf(int index) {
    final y = _metrics.top + _still.before(index);
    if (_moving.isEmpty) return y;
    final movedBy = _movedBy ??= _movingHeights();
    return y + movedBy[_movingAbove(index)];
  }

  /// How tall the moving rows are together up to each of them, as they
  /// stand now: none before the first, all of them past the last.
  List<double> _movingHeights() {
    final heights = List<double>.filled(_moving.length + 1, 0);
    for (final (at, row) in _moving.indexed) {
      heights[at + 1] = heights[at] + heightAt(row);
    }
    return heights;
  }

  /// How tall the code is, with the room at its foot, as it stands now.
  double get extent => offsetOf(_rows.length) + _metrics.foot;

  /// How tall the code stands from its last line's last row down: that
  /// row, what stands under it, as its file's end, and the room at its
  /// foot; all of it while no line stands, what the room past its end
  /// leaves in its view as it scrolls as far as it goes ([CodeRoomPast]).
  double get fromLastRow {
    for (var at = _rows.length - 1; at >= 0; at--) {
      switch (_rows[at]) {
        case CodeLine():
          return extent - offsetOf(at + 1) + _metrics.line;
        case CodeBlock():
          return extent - offsetOf(at);
        default:
      }
    }
    return extent;
  }

  /// The row the code's view's top stands in, [top] down the code, as its
  /// lines wrapping anew keeps it there ([rewrappedAt]); none with no rows.
  CodeLanding? landingAt(double top) {
    final at = rowAt(top);
    if (at == null) return null;
    final down = top - offsetOf(at);
    final tall = offsetOf(at + 1) - offsetOf(at);
    return (
      row: _rows[at].id,
      share: tall > 0 ? down / tall : 0,
      wrapped: _wrapped,
    );
  }

  /// How far the view goes, [pixels] down its scroll, for the row that
  /// stays ([staysAt]) to stand where it stood, whatever the rows over it
  /// became, or the block of a thread's card that does, whatever came or went
  /// round it (A708), and then on, for the foot of the card you read in, that
  /// stood in sight, to do so still as a reply grows it ([_footBy]); null for
  /// none. A row that starts over the view and shrinks
  /// keeps its last line in sight, as a thread folding into its own.
  /// Never over the scroll's start, [least], but as lines on their way
  /// come, which stand where they'll stand from the start (review.md,
  /// *Round 5*'s *Loading*).
  double? staysBy(double pixels, {required double least}) {
    final stood = this.stood;
    if (stood == null) return null;
    final staying = _staying(pixels);
    _readIn = staying == null
        ? null
        : (row: stood.rows[staying.at].id, block: staying.block);
    final read = staying == null
        ? null
        : _blockBy(stood, staying.at, staying.block) ??
              _rowBy(stood, staying.at, pixels);
    var by = read?.by ?? 0;
    if (by < 0 && _coming == stood.coming) {
      by = math.max(by, math.min(0, least - pixels));
    }
    if (read == null) return null;
    final (:at, :block) = staying!;
    if (block == null || block != stood.cards[at]?.card.written) {
      by = CodeCard.isBox(block)
          ? math.max(
              _boxBy(stood, at, pixels, by, box: block!),
              math.min(by, math.min(0, least - pixels)),
            )
          : by + _footBy(stood, at, pixels + by);
    }
    if (by != 0) {
      // Where it stands once the view has gone as far, for the layout that
      // comes after.
      final at = read.at;
      final there = at < _rows.length;
      this.stood = (
        rows: _rows,
        laid: [if (there) (at: at, top: offsetOf(at), tall: heightAt(at))],
        cards: {
          if (there)
            if (_openAt(at) case final card?) at: _standsNow(card),
        },
        start: startsAt,
        pixels: pixels + by,
        view: stood.view,
        coming: _coming,
        moves: _moves,
      );
    }
    return by;
  }

  static CardStood _standsNow(CodeCard card) =>
      (card: card, blocks: card.stands, words: card.wordsStand);

  /// How far row [at] of the rows as they [stood] moved since, the view
  /// [pixels] down its scroll, and its index now ([staysBy]).
  ({double by, int at}) _rowBy(CodeStood stood, int at, double pixels) {
    final was = stood.laid.firstWhere((each) => each.at == at);
    final now = _nowAt(stood.rows, at);
    _stayed = true;
    var by = now.top - was.top;
    // Until you scroll, though nothing moved it yet: what comes grows a tick at
    // a time, and can stand whole in sight before it.
    if (now.at < _rows.length) reading.keeps(_rows[now.at].id);
    final over = keptOver + pixels - stood.start - was.top;
    if (over > 0 && now.tall < was.tall) {
      final shown = math.min(was.tall - over, math.min(now.tall, _lastShown));
      by -= math.max(0, over + shown - now.tall);
    }
    return (by: by, at: now.at);
  }

  /// How far [block] of the card row [at] showed as the rows [stood] moved
  /// since, or what took its place, under the last block over it that still
  /// stands; and the row's index now. Null for no block of it, or once its
  /// thread folds, whose row stays then ([_rowBy]).
  ({double by, int at})? _blockBy(CodeStood stood, int at, Object? block) {
    final before = stood.cards[at]?.blocks;
    final index = indexOf(stood.rows[at].id);
    if (block == null || before == null || index == null) return null;
    final card = _openAt(index);
    if (card == null) return null;
    final row = stood.laid.firstWhere((each) => each.at == at);
    for (final MapEntry(key: of, value: words)
        in stood.cards[at]!.words.entries) {
      final was = words.where((each) => each.id == block).firstOrNull;
      if (was == null) continue;
      final now = card.wordsStand[of]
          ?.where((each) => each.id == block)
          .firstOrNull;
      // Its words written anew, in fewer: the block they're of.
      if (now == null) return _blockBy(stood, at, of);
      _stayed = true;
      reading.keeps((row: _rows[index].id, block: block));
      return (by: offsetOf(index) + now.top - row.top - was.top, at: index);
    }
    final now = card.stands;
    final was = before.indexWhere((each) => each.id == block);
    if (was < 0) return null;
    ({Object id, double top})? stands;
    if (now.where((each) => each.id == block).firstOrNull case final still?) {
      stands = (id: block, top: still.top);
    } else {
      for (var over = was - 1; over >= 0 && stands == null; over--) {
        final last = now.indexWhere((each) => each.id == before[over].id);
        if (last < 0) continue;
        stands = last + 1 < now.length
            ? (id: now[last + 1].id, top: now[last + 1].top)
            : (id: now[last].id, top: now[last].foot);
      }
    }
    if (stands == null) return null;
    _stayed = true;
    final by = offsetOf(index) + stands.top - row.top - before[was].top;
    reading.keeps((row: _rows[index].id, block: stands.id));
    return (by: by, at: index);
  }

  /// How much further the view goes, [pixels] down its scroll, for the foot of
  /// the card row [at] showed, which stood in sight as the rows [stood], to do
  /// so still as what comes at its thread's end grows it (A708), but never so
  /// far that the first line of what came leaves the view, under the card's
  /// head. None for a row that shows no card, as a line you read, which stays
  /// (A575). What you open in it leaves its foot, which follows what comes and
  /// never what you open (A722); and what you write in its box, which grows
  /// that alone, is followed by the box itself ([BoxesCarried]), as in a draft
  /// you edit.
  double _footBy(CodeStood stood, int at, double pixels) {
    final was = stood.cards[at];
    final index = was == null ? null : indexOf(stood.rows[at].id);
    final card = index == null ? null : _openAt(index);
    if (was == null || index == null || card != was.card) return 0;
    if (card!.opened != null) return 0;
    final tall = stood.laid.firstWhere((each) => each.at == at).tall;
    if (heightAt(index) <= tall ||
        card.stands.last.top <= was.blocks.last.top ||
        !_footStood(stood, at)) {
      return 0;
    }
    final starts = offsetOf(index) - (pixels - startsAt);
    final over =
        starts +
        heightAt(index) -
        math.max(_footAt(stood, at), stood.view - _metrics.foot);
    if (over <= 0) return 0;
    final held = card.stands.where((each) => !CodeCard.isBox(each.id));
    final came = _cameTo(stood, at, card) ?? held.lastOrNull;
    if (came == null) return over;
    return math.min(over, math.max(0, _underHead(card, starts + came.top)));
  }

  /// How far the view goes, [pixels] down its scroll, of the [by] that holds
  /// the box of the card row [at] showed where it stood, with your cursor not
  /// in it: its foot in sight, with some of its thread over it, a reply that
  /// came there is followed no further than its first line, under the card's
  /// head ([_footBy]), and back up to it where what was over it folds away
  /// meanwhile, under N more.
  double _boxBy(
    CodeStood stood,
    int at,
    double pixels,
    double by, {
    required Object box,
  }) {
    final was = stood.cards[at];
    final index = indexOf(stood.rows[at].id);
    final card = index == null ? null : _openAt(index);
    if (was == null ||
        index == null ||
        card == null ||
        card != was.card ||
        !_footStood(stood, at) && _came?.row != stood.rows[at].id) {
      return by;
    }
    // With none of its thread in sight over it, the box isn't what you read:
    // the lines under it are, and stay (A575).
    final row = stood.laid.firstWhere((each) => each.at == at);
    final stands = was.blocks.firstWhere((each) => each.id == box);
    final over = row.top + stands.top - (stood.pixels - stood.start) - keptOver;
    if (over < _metrics.line) return by;
    final came = _cameTo(stood, at, card);
    if (came == null) return by;
    final starts = offsetOf(index) - (pixels - startsAt);
    return math.min(by, _underHead(card, starts + came.top));
  }

  /// Where the foot of row [at] stood down the view, and whether that was in
  /// sight, as the rows [stood].
  double _footAt(CodeStood stood, int at) {
    final (at: _, :top, :tall) = stood.laid.firstWhere((each) => each.at == at);
    return top + tall - (stood.pixels - stood.start);
  }

  bool _footStood(CodeStood stood, int at) {
    final foot = _footAt(stood, at);
    return foot > keptOver && foot <= stood.view + .5;
  }

  /// How far what stands [top] down the view is from the foot of [card]'s head,
  /// kept in sight over it.
  double _underHead(CodeCard card, double top) =>
      top - keptOver - card.headTall;

  /// The first message that came at the end of [card]'s thread, row [at]'s,
  /// since the rows [stood], or that came before and opens in still ([_came]);
  /// null for none, as for a draft that comes over what's there, or N more.
  StillStood? _cameTo(CodeStood stood, int at, CodeCard card) {
    final id = stood.rows[at].id;
    final known = {for (final each in stood.cards[at]!.blocks) each.id};
    final said = card.stands.where((each) => card.says(each.id)).toList();
    final end = said.lastIndexWhere((each) => known.contains(each.id)) + 1;
    if (said.skip(end).firstOrNull case final first?) {
      _came = (row: id, block: first.id);
    }
    return card.stands
        .where((each) => _came == (row: id, block: each.id))
        .firstOrNull;
  }

  /// How much of a row that shrinks over the view's top stays in sight: a
  /// folded thread's line.
  static const _lastShown = threadFoldHeight;

  /// Where row [at] of [was], the rows as they stood, stands now, and how
  /// tall: found as [keyOf] finds it; with it gone, what took its place,
  /// under the row over it.
  ({int at, double top, double tall}) _nowAt(List<CodeRow> was, int at) {
    ({int at, double top, double tall}) stands(int at) =>
        (at: at, top: offsetOf(at), tall: heightAt(at));
    if (identical(was, _rows)) return stands(at);
    if (_readsOn(keyOf(was, at)) case final now?) return stands(now);
    for (var over = at - 1; over >= 0; over--) {
      if (indexOf(was[over].id) case final now?) {
        return (at: now + 1, top: offsetOf(now + 1), tall: 0);
      }
    }
    return (at: 0, top: offsetOf(0), tall: 0);
  }

  /// Where the code's view's top stands now so that it stands in
  /// [landing]'s row by the same share of the row's height as it stood, as
  /// its lines wrapped anew since, at another width or wrap: a line in three
  /// rows, two of them above the view's top, stands two thirds above it in
  /// its one row at a wider width, and two rows again back at the first
  /// (A353). What showed of it shows again in the same share, as much of
  /// what you read under it. None while they wrap as they did, or with its
  /// row gone.
  double? rewrappedAt(CodeLanding landing) {
    if (_wrapped == landing.wrapped) return null;
    final at = indexOf(landing.row);
    if (at == null) return null;
    final top = offsetOf(at);
    return top + landing.share * (offsetOf(at + 1) - top);
  }

  /// How far down [position]'s view can stand, as the code stands now:
  /// past its scroll's extent while its rows haven't been laid out with
  /// the lines just measured ([measureAround]), which their next layout
  /// takes.
  double reach(ScrollPosition position) => math.max(
    position.maxScrollExtent,
    startsAt + extent - position.viewportDimension,
  );

  /// Where row [index] of [settled] starts down the code, its metrics' top
  /// in, as its lines wrap; at [index] past them, where their foot is: as
  /// [rows] stand while they're the same, none moving, else each line as
  /// it was measured at this wrap ([_known]), else as its length takes at
  /// rest ([_rowsOfLength]), as they'll stand once they settle ([_place]).
  double settledOffsetOf(int index) {
    if (identical(_settled, _rows) && _moving.isEmpty) return offsetOf(index);
    final offsets = _settledOffsets ??= () {
      final offsets = Float64List(_settled.length + 1);
      var y = _metrics.top;
      for (final (at, row) in _settled.indexed) {
        offsets[at] = y;
        y += _estimateOf(row) ?? restOf(row);
      }
      offsets[_settled.length] = y;
      return offsets;
    }();
    return offsets[index];
  }

  /// The index of the row named [id] among [rows]; none for one that
  /// isn't there.
  int? indexOf(Object id) => _index.of(id, _rows);

  /// The row [down] the code, past its top, as it stands now: the first
  /// above it, the last past them all; none for no rows.
  int? rowAt(double down) {
    if (_rows.isEmpty) return null;
    if (down < _metrics.top) return 0;
    var low = 0, high = _rows.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (offsetOf(middle) <= down) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// How far down the code's view, its top [pixels] down its scroll, row
  /// [index]'s leading edge stands: the one reading of where a row stands
  /// in the view (A367), which every path that reads or sets one reads,
  /// the room above the first row counted, where the code's rows lay it
  /// out ([CodeRowsSliver]).
  double inView(int index, double pixels) =>
      startsAt + offsetOf(index) - pixels;

  /// Where the code's view's top stands down its scroll so that row
  /// [index]'s leading edge stands [down] the view ([inView]).
  double scrollFor(int index, double down) => startsAt + offsetOf(index) - down;

  /// The aside that stays at the view's top, scrolled by [pixels]
  /// ([CodeAside.keeps]), and where down the view it stands: at its top, or as
  /// far over it as the next aside that isn't one of its rows has pushed it.
  /// None while the one the view's top is in stands there itself, or doesn't
  /// stay.
  ({CodeAside row, double top})? keptAt(double pixels) {
    final heads = _heads ??= [
      for (final (at, row) in _rows.indexed)
        if (row is CodeAside && !row.within) at,
    ];
    if (heads.isEmpty) return null;
    var next = 0, end = heads.length;
    while (next < end) {
      final middle = (next + end) ~/ 2;
      if (inView(heads[middle], pixels) < 0) {
        next = middle + 1;
      } else {
        end = middle;
      }
    }
    if (next == 0) return null;
    final row = _rows[heads[next - 1]] as CodeAside;
    if (!row.keeps) return null;
    final under = next < heads.length
        ? inView(heads[next], pixels)
        : offsetOf(_rows.length - 1) +
              heightAt(_rows.length - 1) +
              startsAt -
              pixels;
    final top = math.min(0.0, under - row.height);
    return top <= -row.height ? null : (row: row, top: top);
  }

  /// The asides that stand among no other's rows, by their indexes, once asked
  /// for the rows as they stand ([keptAt]).
  List<int>? _heads;

  /// The row [down] the code's view, its top [pixels] down its scroll
  /// ([inView]): the first above it, the first for the room above them,
  /// the last past them all; none for no rows.
  int? rowInView(double down, double pixels) => rowAt(pixels - startsAt + down);

  @override
  void dispose() {
    pictures?.removeListener(redrawn);
    for (final motion in _motions) {
      motion
        ..removeListener(_ticked)
        ..removeStatusListener(_rested);
    }
    for (final (:grown, lead: _) in _cursorRows.values) {
      grown
        ..removeListener(_endTicked)
        ..removeStatusListener(_endRested);
    }
    _gone = true;
    _moved.dispose();
    _started.dispose();
    super.dispose();
  }
}

/// How tall a pane of code's rows stand on the device it's drawn on: a
/// line's row, a divider, the room over the first row and under the last,
/// and a file's head. The desktop's are the review's real size, each row
/// as tall as it says ([CodeRow.height]); the phone draws its code at its
/// own size (L204), a divider and a generated file's alike, and no
/// definition's card.
@immutable
class CodeMetrics {
  const CodeMetrics._({
    required this.line,
    required this.fold,
    required this.top,
    required this.foot,
    this.head,
  });

  /// The desktop's, at the review's real size.
  static const desktop = CodeMetrics._(
    line: codeLineHeight,
    fold: codeFoldHeight,
    top: codeTop,
    foot: codeFoot,
  );

  /// History's, whose commit's files stand among the code's rows, each
  /// open one's lines in a box under its row (page 72's `.hcode`; A296):
  /// the desktop's lines, the room over and under them its own rows'.
  static const boxed = CodeMetrics._(
    line: codeLineHeight,
    fold: codeFoldHeight,
    top: 0,
    foot: 0,
  );

  /// A check's log's (A750; design page 149): the desktop's lines under its
  /// steps' heads, with no room over the first.
  static const log = CodeMetrics._(
    line: codeLineHeight,
    fold: codeFoldHeight,
    top: 0,
    foot: 14,
  );

  /// The same on the phone, its lines [grown] times as tall as at 100 %.
  const CodeMetrics.phoneLog({required double head, required double grown})
    : this._(
        line: ReviewPhoneCode.lineHeight * grown,
        fold: ReviewPhoneCode.foldHeight * grown,
        top: 0,
        foot: 14,
        head: head,
      );

  /// The phone's, its file's head [head] tall, as its type lays it out, its
  /// lines and dividers [grown] times as tall as at 100 %, as its type is,
  /// with [foot] under its last row; with no [room] over and under its rows,
  /// History's, whose rows stand among its own ([ReviewPhoneCode.around]).
  const CodeMetrics.phone({
    required double head,
    double grown = 1,
    double foot = ReviewPhoneCode.roomUnder,
    bool room = true,
  }) : this._(
         line: ReviewPhoneCode.lineHeight * grown,
         fold: ReviewPhoneCode.foldHeight * grown,
         top: room ? ReviewPhoneCode.top : 0,
         foot: room ? foot : 0,
         head: head,
       );

  final double line;
  final double fold;
  final double top;
  final double foot;

  /// A file's head on the phone; none on the desktop, whose rows say.
  final double? head;

  /// Whether a definition's card stands in its code: on the desktop, not
  /// the phone.
  bool get drawsPeek => head == null;

  /// How tall [row], not a line, stands.
  double heightOf(CodeRow row) => switch ((head, row)) {
    (null, _) || (_, CodeAside()) => row.height,
    (final head?, CodeHead()) => head,
    (_, CodePeek() || CodeThread() || CodePile()) => 0,
    (_, CodeComing()) => line,
    _ => fold,
  };

  @override
  bool operator ==(Object other) =>
      other is CodeMetrics &&
      other.line == line &&
      other.fold == fold &&
      other.top == top &&
      other.foot == foot &&
      other.head == head;

  @override
  int get hashCode => Object.hash(line, fold, top, foot, head);
}

class _Ticks extends ChangeNotifier {
  void tick() => notifyListeners();
}

/// Rows growing open from under an aside, or folding back into it
/// ([CodeAside.growth]), by their indexes, those of the runs among them
/// ([inner]) theirs too: each as much of itself as stands above where they
/// all reach.
final class _Run {
  _Run(this.growth, {required this.from, required this.outer});

  final Animation<double> growth;

  /// The first of them, and the row after the last.
  final int from;
  late final int to;

  /// The run its aside stands in; none for one that stands in none.
  final _Run? outer;

  /// The runs whose asides stand among its rows, in order.
  final inner = <_Run>[];
}

/// Rows' heights summed so that the sum up to any of them, and a change of
/// one, each take as many steps as their count has bits (a Fenwick tree,
/// as positioned_sliver_list sums its own): the rows of a long file stand
/// where those measured around the code's view leave them, without adding
/// them all up again for each (A164).
final class _Sums {
  _Sums(Float64List heights) : _tree = Float64List(heights.length + 1) {
    final tree = _tree;
    for (var at = 1; at < tree.length; at++) {
      tree[at] += heights[at - 1];
      final up = at + (at & -at);
      if (up < tree.length) tree[up] += tree[at];
    }
  }

  final Float64List _tree;

  /// How tall the rows before row [index] stand together.
  double before(int index) {
    var sum = 0.0;
    for (var at = index; at > 0; at -= at & -at) {
      sum += _tree[at];
    }
    return sum;
  }

  /// Row [index] stands [by] taller.
  void add(int index, double by) {
    for (var at = index + 1; at < _tree.length; at += at & -at) {
      _tree[at] += by;
    }
  }
}

/// Each of a pane's rows' index among them by its id, worked out as they're
/// placed, with no id made or hashed for each (A164): its lines by runs,
/// each of a file's change's lines of one kind whose numbers follow on, a
/// line's index as far past its run's first as its number stands past
/// theirs; the rest of its rows, few, by their ids.
final class _RowIndex {
  _RowIndex();

  /// Each of [rows], placed.
  factory _RowIndex.placed(List<CodeRow> rows) {
    final index = _RowIndex();
    for (final (at, row) in rows.indexed) {
      row is CodeLine ? index.line(at, row) : index.other(at, row);
    }
    return index..done();
  }

  final _others = <Object, int>{};

  /// Each run's first row's index and number, and how many rows it holds;
  /// and the runs of each file's change's lines of each kind, by their
  /// file's path, their change's id and their kind, in order.
  final _starts = <int>[];
  final _firsts = <int>[];
  final _counts = <int>[];
  final _runs = <(String, String?, ReviewLineKind), List<int>>{};

  /// The last line placed: its file, its change and its kind, and the
  /// number the next of its run stands at; none past a row not a line.
  ReviewFile? _file;
  ReviewChange? _change;
  ReviewLineKind? _kind;
  int? _next;

  /// How many rows the last run holds so far, told to [_counts] as the
  /// next starts, or as the rows are all placed ([done]).
  var _last = 0;

  /// [row], not a line, stands at [at].
  void other(int at, CodeRow row) {
    _others[row.id] = at;
    _next = null;
  }

  /// All the rows are placed.
  void done() {
    if (_starts.isNotEmpty) _counts[_counts.length - 1] = _last;
  }

  /// [row], a line, stands at [at]: the next of the run before it, or the
  /// first of one.
  void line(int at, CodeLine row) {
    final line = row.line;
    final kind = line.kind;
    final number = identical(kind, ReviewLineKind.removed)
        ? line.oldLine
        : line.newLine;
    if (number == null) return other(at, row);
    if (identical(number, _next) &&
        identical(kind, _kind) &&
        identical(row.file, _file) &&
        identical(row.change, _change)) {
      _last++;
      _next = number + 1;
      return;
    }
    if (_starts.isNotEmpty) _counts[_counts.length - 1] = _last;
    _last = 1;
    (_runs[(row.file.path, row.change?.id, kind)] ??= []).add(_starts.length);
    _starts.add(at);
    _firsts.add(number);
    _counts.add(1);
    _file = row.file;
    _change = row.change;
    _kind = kind;
    _next = number + 1;
  }

  /// The index of the row named [id] among [rows]: a line's in the last run
  /// of its file's change's lines of its kind starting at its number or
  /// before it, each of them in turn for runs out of their numbers' order;
  /// none for one that isn't there.
  int? of(Object id, List<CodeRow> rows) {
    if (id case (
      'line',
      final String path,
      final String? change,
      final int? old,
      final int? fresh,
    )) {
      final kind = fresh == null
          ? ReviewLineKind.removed
          : old == null
          ? ReviewLineKind.added
          : ReviewLineKind.context;
      final number = fresh ?? old;
      final runs = _runs[(path, change, kind)];
      if (runs != null && number != null) {
        var low = 0, high = runs.length - 1;
        while (low < high) {
          final middle = (low + high + 1) ~/ 2;
          if (_firsts[runs[middle]] <= number) {
            low = middle;
          } else {
            high = middle - 1;
          }
        }
        if (_in(runs[low], number, id, rows) case final at?) return at;
        for (final run in runs.reversed) {
          if (_in(run, number, id, rows) case final at?) return at;
        }
      }
    }
    return _others[id];
  }

  /// The index of the line named [id], numbered [number], in [run]; none
  /// past it.
  int? _in(int run, int number, Object id, List<CodeRow> rows) {
    final within = number - _firsts[run];
    if (within < 0 || within >= _counts[run]) return null;
    final at = _starts[run] + within;
    return rows[at].id == id ? at : null;
  }
}

/// A row of a pane of code in its one list, named [id] in [layout], as
/// tall as [layout] has it now ([CodeLayout.heightAt]), its [child] laid
/// out at that height: laid out again for each tick of its
/// [CodeLayout.moved], with no build, as it grows or folds, so that what
/// the list measures of it is always what [layout] places, and the list's
/// estimates, [layout]'s heights too, are never corrected (review-speed/p4
/// B).
///
/// A line's [child] stands [whole] in it, as tall as at rest, drawn whole
/// from its top as the row folds; cut to the row only while its change's
/// divider, [over] tall, fades in over it and is the taller.
class CodeRowBox extends SingleChildRenderObjectWidget {
  CodeRowBox({
    super.key,
    required this.layout,
    required this.id,
    required this.rest,
    this.whole = false,
    this.over = 0,
    this.rise,
    required Widget child,
  }) : super(
         child: switch (rise) {
           final rise? => FadeTransition(opacity: rise, child: child),
           null => child,
         },
       );

  final CodeLayout layout;
  final Object id;

  /// How tall it stands at rest ([CodeLayout.restOf]): laid out again once
  /// that changes, as its line wraps into more rows or fewer.
  final double rest;

  final bool whole;
  final double over;

  /// What it fades in by, where still bars stood for it ([ReviewCode.riseOf]):
  /// the ground its list draws for it ([RenderCodeRowBox.line]) comes with it;
  /// null for one that stands.
  final Animation<double>? rise;

  @override
  RenderCodeRowBox createRenderObject(BuildContext context) =>
      RenderCodeRowBox(layout, id, rest, whole: whole, over: over, rise: rise);

  @override
  void updateRenderObject(BuildContext context, RenderCodeRowBox renderObject) {
    renderObject
      ..codeLayout = layout
      ..id = id
      ..rest = rest
      ..whole = whole
      ..over = over
      ..rise = rise;
  }
}

class RenderCodeRowBox extends RenderProxyBox {
  RenderCodeRowBox(
    this._layout,
    this._id,
    this._rest, {
    this._whole = false,
    this._over = 0,
    this._rise,
  });

  /// What it fades in by ([CodeRowBox.rise]), and how far it has.
  Animation<double>? _rise;
  Animation<double>? get rise => _rise;
  set rise(Animation<double>? value) {
    if (identical(value, _rise)) return;
    if (attached) {
      _rise?.removeListener(_rises);
      value?.addListener(_rises);
    }
    _rise = value;
    _rises();
  }

  double get risen => _rise?.value ?? 1;

  void _rises() => line?.rowRose();

  bool _whole;
  set whole(bool value) {
    if (value == _whole) return;
    _whole = value;
    markNeedsLayout();
  }

  double _over;
  set over(double value) {
    if (value == _over) return;
    _over = value;
    markNeedsLayout();
  }

  double _rest;
  set rest(double value) {
    if (value == _rest) return;
    _rest = value;
    markNeedsLayout();
  }

  CodeLayout _layout;
  set codeLayout(CodeLayout value) {
    if (identical(value, _layout)) return;
    if (attached) {
      _layout.moved.removeListener(markNeedsLayout);
      value.moved.addListener(markNeedsLayout);
    }
    _layout = value;
    markNeedsLayout();
  }

  Object _id;
  set id(Object value) {
    if (value == _id) return;
    _id = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _layout.moved.addListener(markNeedsLayout);
    _rise?.addListener(_rises);
  }

  @override
  void detach() {
    _layout.moved.removeListener(markNeedsLayout);
    _rise?.removeListener(_rises);
    super.detach();
  }

  /// Whether it stands cut, as a run growing open from under an aside cuts
  /// it ([CodeAside.growth]): its child laid out whole, drawn as far as it
  /// stands; or as a divider taller than it fades in over its line
  /// ([CodeRowBox.over]).
  bool _cut = false;

  /// The line, or the page's block, whose ground its list draws for it; null for
  /// a row of anything else.
  RenderCodeLine? line;

  @override
  void performLayout() {
    final at = _layout.indexOf(_id);
    final height = at == null ? 0.0 : _layout.laidOutAt(at);
    size = constraints.constrain(Size(constraints.maxWidth, height));
    final uncut = at == null ? height : _layout.uncutAt(at);
    _cut = uncut > height || _over > height;
    child?.layout(
      _whole
          ? BoxConstraints(
              minWidth: size.width,
              maxWidth: size.width,
              maxHeight: _rest,
            )
          : uncut > height
          ? BoxConstraints.tightFor(width: size.width, height: uncut)
          : BoxConstraints.tight(size),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_cut) {
      _cutClip.layer = null;
      return super.paint(context, offset);
    }
    _cutClip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _cutClip.layer,
    );
  }

  final _cutClip = LayerHandle<ClipRectLayer>();

  /// Where it cuts what it draws, as it's drawn: as far as it stands, while
  /// it stands cut.
  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _cut ? Offset.zero & size : null;

  @override
  void dispose() {
    _cutClip.layer = null;
    super.dispose();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final at = _layout.indexOf(_id);
    return constraints.constrain(
      Size(constraints.maxWidth, at == null ? 0 : _layout.heightAt(at)),
    );
  }
}

/// A row the code's view holds where it stands ([CodeLayout.held]): the
/// row [key] finds, its leading edge [at] down the view ([CodeLayout.inView]);
/// with [past], in the room past the code's end too, where the rows leave too
/// little code under it ([CodeScrollController]).
final class CodeHeld {
  CodeHeld(this.key, this.at, {this.past = false});

  final CodeRowKey key;
  final double at;
  final bool past;
}

/// Tells [layout] where the pointer or your finger rests on [child], its
/// code's view, for the row there to stay ([CodeLayout.reading]).
class CodeRestsOn extends StatelessWidget {
  const CodeRestsOn({super.key, required this.layout, required this.child});

  final CodeLayout layout;
  final Widget child;

  @override
  Widget build(BuildContext context) => RestsOn(
    onRests: (event) => layout.reading.restsAt(event.localPosition),
    onPresses: layout.reading.presses,
    onLifts: layout.lifts,
    onLeaves: layout.reading.restsNowhere,
    child: child,
  );
}

/// The code's rows, each where [layout] places it and as tall as it has it
/// (A367): their lookups are the layout's, where a row starts
/// ([CodeLayout.offsetOf]) and which row stands at a place
/// ([CodeLayout.rowAt]), a search through its sums, so that nothing is
/// estimated, and every path that reads or sets where a row stands in the
/// view reads what's drawn ([CodeLayout.inView]). Flutter's own sliver of
/// rows of known heights, as [SliverVariedExtentList] is, whose lookups walk
/// every row before the one asked: a list that learns its rows' heights as
/// it lays them out, as positioned_sliver_list's, guesses where those it
/// hasn't laid out stand, and its guesses part from the layout's, by 5,065
/// px after a jump of 2,000 down a file shown whole, a click on a word there
/// putting no caret (A367's map). Laid out again for each tick of the
/// layout's motions ([CodeLayout.moved]) and each time its rows stand anew,
/// under the room above the code's first row its padding gives, the
/// layout's metrics' top.
///
/// Whatever changes among them, a thread over what you read growing, lines
/// measured as the view comes near them or rows moving, it keeps the row you
/// read where it stood as they were last laid out ([CodeLayout.staysBy]);
/// while the view holds a row ([CodeLayout.held]), that row where it's
/// held, never above the scroll's start.
class CodeRowsSliver extends SliverMultiBoxAdaptorWidget {
  const CodeRowsSliver({
    super.key,
    required this.layout,
    required super.delegate,
  });

  final CodeLayout layout;

  @override
  RenderCodeRowsSliver createRenderObject(BuildContext context) =>
      RenderCodeRowsSliver(
        layout,
        childManager: context as SliverMultiBoxAdaptorElement,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCodeRowsSliver renderObject,
  ) => renderObject.codeLayout = layout;
}

class RenderCodeRowsSliver extends RenderSliverFixedExtentBoxAdaptor
    with OpensInSight {
  RenderCodeRowsSliver(this._layout, {required super.childManager});

  CodeLayout _layout;
  set codeLayout(CodeLayout value) {
    if (identical(value, _layout)) return;
    if (attached) {
      _unhear(_layout);
      _hear(value);
    }
    _layout = value;
    markNeedsLayout();
  }

  void _hear(CodeLayout layout) {
    layout.addListener(markNeedsLayout);
    layout.moved.addListener(markNeedsLayout);
  }

  void _unhear(CodeLayout layout) {
    layout.removeListener(markNeedsLayout);
    layout.moved.removeListener(markNeedsLayout);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hear(_layout);
  }

  @override
  void detach() {
    _unhear(_layout);
    super.detach();
  }

  /// Where its rows start among the layout's places: under the room above
  /// the first, which its padding gives.
  double get _top => _layout.metrics.top;

  @override
  double? get itemExtent => null;

  @override
  ItemExtentBuilder? get itemExtentBuilder => _heightOf;

  double? _heightOf(int index, SliverLayoutDimensions _) =>
      index < _layout.rows.length ? _layout.heightAt(index) : null;

  @override
  double indexToLayoutOffset(double itemExtent, int index) =>
      _layout.offsetOf(index) - _top;

  /// Whether this pass ends at a thread whose card was never laid out, the
  /// rows under it still to come: where they stand, and which of them are
  /// in sight, is its card's to say (A601).
  var _endsAtCard = false;
  var _pastCards = false;

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset, double itemExtent) =>
      _layout.rowAt(scrollOffset + _top) ?? 0;

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset, double itemExtent) {
    final last = _layout.rowAt(scrollOffset + _top) ?? 0;
    if (_pastCards) return last;
    final first = getMinChildIndexForScrollOffset(
      constraints.scrollOffset + constraints.cacheOrigin,
      itemExtent,
    );
    // Those it built already and still shows stay, whatever stands among
    // them.
    final next = switch (lastChild) {
      final built? when indexOf(firstChild!) <= last => indexOf(built) + 1,
      _ => first,
    };
    for (var index = math.max(first, next); index < last; index++) {
      if (!_layout._waitsForCard(index)) continue;
      _endsAtCard = true;
      return index;
    }
    return last;
  }

  @override
  double computeMaxScrollOffset(
    SliverConstraints constraints,
    double itemExtent,
  ) => _layout.offsetOf(_layout.rows.length) - _top;

  @override
  double estimateMaxScrollOffset(
    SliverConstraints constraints, {
    int? firstIndex,
    int? lastIndex,
    double? leadingScrollOffset,
    double? trailingScrollOffset,
  }) => computeMaxScrollOffset(constraints, 0);

  /// How far a row it keeps may stand from where it's kept, in pixels:
  /// less than any frame draws, past what a long file's places round to,
  /// a million pixels down, so that it never moves its view for a
  /// rounding, once each frame.
  static const _drawsNone = 1e-6;

  /// How many times more at most it lays its rows out in a frame as
  /// threads' cards are laid out anew, a card that grows a thread under
  /// it's cards among them.
  static const _passes = 3;

  /// Whether it's laying its rows out now.
  var _layingOut = false;

  /// A thread's card it holds changed ([RenderCodeThreadBox.markNeedsLayout]),
  /// in [wraps]: its rows laid out again, the card's with them, through
  /// what wraps it, so that it's measured as they're laid out
  /// ([CodeLayout.measured]); unless it's laying them out now, which
  /// measures the card, or another is, which a layout can't change, but for
  /// one these rows stand in, which builds them as it lays itself out, as the
  /// pane's does.
  void _cardChanged(List<RenderObject> wraps) {
    if (_layingOut) return;
    var elsewhere = false;
    assert(() {
      elsewhere = (owner?.debugDoingLayout ?? false) && !_debugBuiltInLayout();
      return true;
    }());
    if (elsewhere) return;
    for (final wrap in wraps) {
      wrap.markNeedsLayout();
    }
    markNeedsLayout();
  }

  /// Whether what lays itself out now holds these rows and builds what's in it
  /// meanwhile, which lets them ask for a layout.
  bool _debugBuiltInLayout() {
    final laying = RenderObject.debugActiveLayout;
    if (laying == null || !laying.debugDoingThisLayoutWithCallback) {
      return false;
    }
    for (var up = parent; up != null; up = up.parent) {
      if (up == laying) return true;
    }
    return false;
  }

  @override
  void performLayout() {
    _layingOut = true;
    try {
      _layOut();
    } finally {
      _layingOut = false;
    }
  }

  void _layOut() {
    final layout = _layout;
    layout.startsAt = constraints.precedingScrollExtent - _top;
    // The lines it's about to lay out measured first, as tall as they
    // stand, where the view's window hasn't come to them, as a jump's.
    final from = constraints.scrollOffset + constraints.cacheOrigin + _top;
    layout.measureBetween(from, from + constraints.remainingCacheExtent);
    // A thread whose card it lays out taller or shorter than it stood
    // stands so at once ([CodeLayout.measured]): its rows laid out again in
    // the same frame, the thread as tall as it stands now, the rows under
    // it where it leaves them and the row you read kept where it stood
    // ([CodeLayout.staysBy]).
    for (var pass = 0; ; pass++) {
      if (_kept() case final by? when by.abs() > _drawsNone) {
        geometry = SliverGeometry(scrollOffsetCorrection: by);
        return;
      }
      final cards = layout.cardsMeasured;
      _endsAtCard = false;
      super.performLayout();
      final measured = layout.cardsMeasured != cards;
      if (_endsAtCard) {
        // Then the rows under it, however many cards stand in sight; past
        // it anyway, were it drawn by what measures none.
        _pastCards = !measured;
        pass--;
        continue;
      }
      if (!measured || pass == _passes) break;
    }
    _pastCards = false;
    fillAfterOpening();
    // Each row after the first it laid out from where the one over it
    // ends, as they're drawn: the sums the layout reads a row's place from
    // add up apart from each height added in turn, by a rounding, and rows
    // meet exactly.
    RenderBox? over;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (over != null) {
        (child.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset =
            childScrollOffset(over)! + paintExtentOf(over);
      }
      over = child;
    }
    _layGrounds();
    final rows = layout.rows;
    // Where the layout places each, the place [_kept] reads it at again.
    layout.stood = (
      rows: rows,
      laid: [
        for (var child = firstChild; child != null; child = childAfter(child))
          if (indexOf(child) < rows.length)
            (
              at: indexOf(child),
              top: layout.offsetOf(indexOf(child)),
              tall: paintExtentOf(child),
            ),
      ],
      cards: {
        for (var child = firstChild; child != null; child = childAfter(child))
          if (indexOf(child) < rows.length)
            if (layout._openAt(indexOf(child)) case final card?)
              indexOf(child): CodeLayout._standsNow(card),
      },
      start: layout.startsAt,
      pixels: _pixels ?? 0,
      view: constraints.viewportMainAxisExtent,
      coming: layout._coming,
      moves: layout._moves,
    );
  }

  /// The row [child] holds, whose line's ground is laid under them all; null for
  /// one of anything else.
  static RenderCodeRowBox? _rowIn(RenderBox child) {
    RenderBox? box = child;
    while (box is RenderProxyBox) {
      if (box is RenderCodeRowBox) return box.line == null ? null : box;
      box = box.child;
    }
    return null;
  }

  /// Says which of its rows' grounds it draws, under all of them ([paint]): each
  /// but one that moves, drawn whole over the rows under it as it folds, and one
  /// that such a row reaches over, whose own ground covers it.
  void _layGrounds() {
    final rows = _layout.rows;
    var reach = double.negativeInfinity;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final index = indexOf(child);
      if (index >= rows.length) break;
      final top = childScrollOffset(child)!;
      final foot = top + paintExtentOf(child);
      final row = _rowIn(child);
      final line = row?.line;
      final isCut = row?._cut ?? false;
      final to = switch (rows[index]) {
        _ when isCut => foot,
        CodeFolding() => foot + _layout.metrics.line,
        final CodeLine line => top + math.max(foot - top, _layout.restOf(line)),
        _ => foot,
      };
      line?.isLaid =
          !isCut &&
          top >= reach - _meets &&
          to <= foot + _meets &&
          line.tall <= foot - top + _meets;
      reach = math.max(reach, to);
    }
  }

  /// How far apart two heights stand that are the same, at most: what a sum of
  /// them rounds to.
  static const _meets = 1e-3;

  @override
  void paint(PaintingContext context, Offset offset) {
    final ground = RowsGround();
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final top = childMainAxisPosition(child);
      if (top >= constraints.remainingPaintExtent) break;
      final tall = paintExtentOf(child);
      if (top + tall <= 0) continue;
      _rowIn(child)?.line?.layGround(
        ground,
        offset + Offset(0, top) & Size(constraints.crossAxisExtent, tall),
      );
    }
    if (!ground.isEmpty) ground.paint(context.canvas);
    super.paint(context, offset);
  }

  /// Its view's scroll; null in none.
  ViewportOffset? get _offset => switch (RenderAbstractViewport.maybeOf(this)) {
    final RenderViewportBase viewport => viewport.offset,
    _ => null,
  };
  double? get _pixels => _offset?.pixels;

  /// How far its view's top moves for the row it keeps to stand where it
  /// stood: the row the view holds ([CodeLayout.held]) where it's held,
  /// never above the scroll's start; else the row you read, as its rows were
  /// last laid out ([CodeLayout.staysBy]). None for no such row.
  double? _kept() {
    final layout = _layout;
    final offset = _offset;
    if (offset == null) return null;
    final least = offset is ScrollPosition && offset.hasContentDimensions
        ? offset.minScrollExtent
        : 0.0;
    layout._stayed = false;
    if (layout.held case final held?) {
      layout.reading.scrolled();
      layout._readIn = null;
      final index = layout._readsOn(held.key);
      if (index == null) return null;
      return math.max(layout.scrollFor(index, held.at), least) - offset.pixels;
    }
    return layout.staysBy(offset.pixels, least: least);
  }
}

/// A thread inline in a pane of code, named [id] in [layout] ([CodeThread]):
/// its [child], what it shows folded or open, laid out at the row's width
/// as tall as it takes, the code's scroll carrying it (A708), and measured
/// there ([CodeLayout.measured]); itself as tall as
/// the row has grown, its child cut at its foot. Laid out again for each
/// tick of the layout's motions, as its row's are.
class CodeThreadBox extends SingleChildRenderObjectWidget {
  const CodeThreadBox({
    super.key,
    required this.layout,
    required this.id,
    required super.child,
  });

  final CodeLayout layout;
  final Object id;

  @override
  RenderCodeThreadBox createRenderObject(BuildContext context) =>
      RenderCodeThreadBox(layout, id);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCodeThreadBox renderObject,
  ) {
    renderObject
      ..codeLayout = layout
      ..id = id;
  }
}

class RenderCodeThreadBox extends RenderCodeRowBox {
  RenderCodeThreadBox(CodeLayout layout, Object id) : super(layout, id, 0);

  /// Its card changed, a motion of its own, a reply coming in or a box
  /// growing a line: the code's rows laid out again with it, in the same
  /// frame, as a list that reads its rows' sizes would, so that the rows
  /// under it move as its card grows ([CodeLayout.measured]). They give it,
  /// through what wraps each row they hold, as a boundary to paint, the
  /// height its card was last measured at, which makes it a box laid out
  /// on its own.
  @override
  void markNeedsLayout() {
    super.markNeedsLayout();
    final wraps = <RenderObject>[];
    for (var up = parent; up != null; up = up.parent) {
      if (up is RenderCodeRowsSliver) {
        up._cardChanged(wraps);
        return;
      }
      if (up is! RenderProxyBox) return;
      wraps.add(up);
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final child = this.child;
    if (child != null) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      _layout.measured(_id, child.size.height);
    }
    final at = _layout.indexOf(_id);
    size = constraints.constrain(
      Size(width, at == null ? 0 : _layout.heightAt(at)),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      (Offset.zero & size).contains(position) &&
      super.hitTestChildren(result, position: position);

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// The code's one clock for its lines' motions (A133): each motion by its
/// key, from where it stood as it started, over its time, on the app's
/// curve, all on one ticker that ticks while any moves. What reads a motion
/// listens to it alone, with no build, so no line needs a clock of its own.
class CodeClock {
  CodeClock(TickerProvider vsync) {
    _ticker = vsync.createTicker(_ticked);
  }

  late final Ticker _ticker;
  Duration _now = Duration.zero;
  final _motions = <Object, CodeMotion>{};

  /// [key]'s motion to [to] over [duration], from where the one before it
  /// for [key] stands, else from [from]; one of no time stands at [to] at
  /// once.
  CodeMotion move(
    Object key, {
    required double from,
    required double to,
    required Duration duration,
  }) {
    final before = _motions.remove(key);
    before?._left();
    final start = before?.value ?? from;
    final motion = CodeMotion._(this, start, to, _now, duration);
    if (duration == Duration.zero || start == to) {
      motion._end();
      return motion;
    }
    _motions[key] = motion;
    if (!_ticker.isActive) {
      _now = Duration.zero;
      motion._from = Duration.zero;
      unawaited(_ticker.start());
    }
    return motion;
  }

  /// [key]'s motion while it moves; none once it has come to rest.
  CodeMotion? of(Object key) => _motions[key];

  void _ticked(Duration elapsed) {
    _now = elapsed;
    for (final motion in [..._motions.values]) {
      motion._ticked(elapsed);
      if (!motion.isAnimating) {
        _motions.removeWhere((_, each) => identical(each, motion));
      }
    }
    if (_motions.isEmpty) _ticker.stop();
  }

  void dispose() {
    _motions.clear();
    _ticker.dispose();
  }
}

/// A motion of the code's clock ([CodeClock]): from [_start] to [_to] over
/// its time on the app's curve, moving forward until it comes to rest.
class CodeMotion extends Animation<double>
    with
        AnimationEagerListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  CodeMotion._(this._clock, this._start, this._to, this._from, this._time)
    : _value = _start;

  final CodeClock _clock;
  final double _start;
  final double _to;
  Duration _from;
  final Duration _time;
  double _value;
  AnimationStatus _status = AnimationStatus.forward;

  @override
  double get value => _value;

  @override
  AnimationStatus get status => _status;

  /// Whether it goes down, as a thread folding away does: its [status] says
  /// forward all the same.
  bool get falls => _to < _start;

  /// Ends once it moves no more: at rest, or as another takes its place
  /// ([CodeClock.move]).
  Future<void> get rested => _rested.future;
  final _rested = Completer<void>();
  void _left() {
    if (!_rested.isCompleted) _rested.complete();
  }

  void _ticked(Duration now) {
    if (_status != AnimationStatus.forward) return;
    final t = ((now - _from).inMicroseconds / _time.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    _value = _start + (_to - _start) * Motion.curve.transform(t);
    notifyListeners();
    if (t >= 1) _end();
  }

  /// Comes to rest at its end, as told to its listeners.
  void _end() {
    if (_status == AnimationStatus.completed) return;
    _value = _to;
    _status = AnimationStatus.completed;
    _left();
    notifyListeners();
    notifyStatusListeners(_status);
  }

  @override
  String toString() =>
      'CodeMotion(${_start.toStringAsFixed(2)} → '
      '${_to.toStringAsFixed(2)}, ${_value.toStringAsFixed(2)}, '
      '${_clock._motions.length} moving)';
}

/// The scroll of a review's code, whose wheel glides
/// ([WheelGlidePosition]), which gives what stays in its view the room it
/// stands in, by [layout]: the row you read ([CodeLayout.staysBy]; A575), as
/// files' lines come (review.md, *Round 5*'s *Loading*: what comes paints
/// the rows that stand, and the scroll never stops for it) and as rows go
/// from around it; the row the view holds as a click opens or folds it
/// ([CodeHeld.past]; A416); and as its lines wrap anew at another width, the
/// row its top stands in, the same share of it above (A353): even where
/// that takes the view above the code's start or past its end. That room
/// goes as a later scroll or jump takes the view back into the code.
class CodeScrollController extends ScrollController {
  CodeScrollController(this.layout);

  final CodeLayout layout;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _CodeScrollPosition(
    layout,
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
  );
}

class _CodeScrollPosition extends ScrollPositionWithSingleContext
    with WheelGlidePosition {
  _CodeScrollPosition(
    this.layout, {
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  final CodeLayout layout;

  /// The row its view's top stood in as it was last laid out; how tall its
  /// view was, and how far the code's rows took it since ([correctBy]).
  CodeLanding? _landing;
  double? _viewed;
  double _taken = 0;

  /// The room above the code's start and past its end its view stands in,
  /// kept for the row you read as a file's lines came or rows went under
  /// it, or for the one it holds as rows folded away, each going as the view
  /// comes back into the code.
  double _above = 0;
  double _past = 0;

  @override
  double get minScrollExtent => super.minScrollExtent - _above;

  @override
  double get maxScrollExtent => super.maxScrollExtent + _past;

  @override
  void correctBy(double correction) {
    _taken += correction;
    super.correctBy(correction);
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    if (hasPixels) {
      if (_landing case final landing?) {
        // Its lines wrapped anew, as a review given the window or docked
        // again does (A353): it stands by the same share of its top row, in
        // the room past the code's ends where the code ends short of it, as
        // a short file given the window fits it whole; wrapped back it
        // stands where it did.
        if (layout.rewrappedAt(landing) case final down?) {
          final to = layout.startsAt + down;
          _landing = null;
          _above = math.max(0, minScrollExtent - to);
          _past = math.max(0, to - maxScrollExtent);
          if ((to - pixels).abs() > precisionErrorTolerance) {
            correctPixels(to);
            return false;
          }
        }
      }
      if (layout.held?.past ?? false) {
        // The row it holds stands where it's held, though the rows that fold
        // away under it leave the code's end over the view's foot.
        _past = math.max(_past, pixels - maxScrollExtent);
      } else if (layout.stayed &&
          hasContentDimensions &&
          _viewed == viewportDimension) {
        // So does the row you read, whatever became of those around it; but
        // for as far as you had scrolled past the code's ends.
        final stood = pixels - _taken;
        final over = math.max(0.0, this.minScrollExtent - stood);
        final under = math.max(0.0, stood - this.maxScrollExtent);
        _above = math.max(_above, minScrollExtent - pixels - over);
        _past = math.max(_past, pixels - under - maxScrollExtent);
      }
      _above = clampDouble(minScrollExtent - pixels, 0, _above);
      _past = clampDouble(pixels - maxScrollExtent, 0, _past);
    }
    final applied = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    if (applied && hasPixels) {
      _landing = layout.landingAt(pixels - layout.startsAt);
      _viewed = viewportDimension;
      _taken = 0;
    }
    return applied;
  }
}
