import '../generated/protocol.dart';
import 'transcript_place.dart';

/// A line of a chat's transcripts, or what Ruddr did among them: where it
/// stands, and when it's dated.
typedef PlacedLine = ({TranscriptPlace place, DateTime at});

/// Whether [line] comes after [other] by their places alone, in one
/// transcript: never in two, whose order their chat tells
/// ([TranscriptOrder]).
bool placedAfter(int chatId, PlacedLine line, PlacedLine other) =>
    line.place.isAfter(other.place) ?? false;

/// A stretch of a chat's transcript [row] (S648): its lines from [from] to
/// [to], null for on to its end, none of the chat's other transcripts'
/// between them, and [at], when it began. It's the row's [part]th, counted
/// from 0: a transcript its chat never came back to is one.
typedef TranscriptStretch = ({
  ChatTranscript row,
  int part,
  int from,
  int? to,
  DateTime at,
});

/// The stretches of [rows], a chat's transcripts, in their order, by when
/// each began: a transcript the chat came back to has one for each of its
/// parts, as [partsOf] gives them ([ChatTranscript.parts]).
List<TranscriptStretch> stretchesOf(
  List<ChatTranscript> rows, {
  required List<TranscriptPart> Function(ChatTranscript row) partsOf,
}) =>
    <TranscriptStretch>[
      for (final row in rows)
        if (partsOf(row) case final parts when parts.length > 1)
          for (final (index, part) in parts.indexed)
            (
              row: row,
              part: index,
              from: part.from,
              to: parts.elementAtOrNull(index + 1)?.from,
              at: part.at,
            )
        else
          (row: row, part: 0, from: 0, to: null, at: row.at),
    ]..sort((a, b) {
      final byTime = a.at.compareTo(b.at);
      if (byTime != 0) return byTime;
      final byId = a.row.id!.compareTo(b.row.id!);
      return byId != 0 ? byId : a.part.compareTo(b.part);
    });

/// The order of the lines of one chat's transcripts (S674): each stands in
/// its stretch, and the stretches in theirs ([stretchesOf]), so what a chat
/// that left an agent and came back to it holds reads as it came. The
/// stretch its agent writes in now, the last of [current], comes after every
/// other. One a launch went on from counts before its label tells it's in,
/// as its agent's lines come first.
///
/// A transcript a session was taken back up in with no part kept of it, as
/// `/resume` in the agent does, or any before S648, says nowhere where the
/// lines written since begin: those go by their dates against another
/// transcript's ([_untold]).
final class TranscriptOrder {
  TranscriptOrder(List<ChatTranscript> rows, {this.current})
    : _stretches = stretchesOf(
        rows,
        partsOf: (row) => row.parts ?? const <TranscriptPart>[],
      ) {
    final last = _lastOf(current);
    if (last >= 0) _stretches.add(_stretches.removeAt(last));
  }

  /// The transcript the chat's agent writes now, by its path; null for none.
  final String? current;

  final List<TranscriptStretch> _stretches;

  /// Whether [line] comes after [other]: by their places in one transcript,
  /// else by their stretches', one in no transcript listed yet the newest
  /// but for [current]'s.
  bool comesAfter(PlacedLine line, PlacedLine other) {
    if (line.place.isAfter(other.place) case final after?) return after;
    if (other.place == TranscriptPlace.start) return true;
    if (line.place == TranscriptPlace.start) return false;
    final its = _nthOf(line.place);
    final others = _nthOf(other.place);
    if (its >= 0 &&
        others >= 0 &&
        (_untold(_stretches[its], _stretches[others]) ||
            _untold(_stretches[others], _stretches[its]))) {
      return _datedAfter(line, other);
    }
    final rank = _rankOf(line.place, its).compareTo(
      _rankOf(other.place, others),
    );
    return rank == 0 ? _datedAfter(line, other) : rank > 0;
  }

  /// The stretches that can hold what comes after [place], in their order:
  /// the one it stands in and each after it, all of them for
  /// [TranscriptPlace.start], and the current one alone for one in no
  /// transcript listed. What was done where the current one begins was done
  /// once the chat came back, none of its lines read yet.
  List<TranscriptStretch> since(TranscriptPlace place) {
    if (place == TranscriptPlace.start) return List.of(_stretches);
    final now = _lastOf(current);
    final nth = _nthOf(place);
    final resumed =
        now >= 0 &&
        place.path == current &&
        place.offset == _stretches[now].from - 1;
    return nth < 0 || resumed
        ? [if (now >= 0) _stretches[now]]
        : _stretches.sublist(nth);
  }

  /// The stretches of [current], in their order.
  List<TranscriptStretch> get ofCurrent => [
    for (final stretch in _stretches)
      if (stretch.row.path == current) stretch,
  ];

  /// Whether nothing tells where [one]'s lines stand against [other]'s: its
  /// session was taken up again after [other] began, no part kept of it,
  /// while it was there before [other], or [other]'s was taken up so too.
  /// Never the one the agent writes in now, after which none was.
  bool _untold(TranscriptStretch one, TranscriptStretch other) {
    final row = one.row;
    if (one.to != null ||
        row.source != 'resume' ||
        !row.at.isAfter(other.at) ||
        (other.row.path == current && other.to == null)) {
      return false;
    }
    return one.part > 0
        ? one.at.isBefore(other.at)
        : row.id! < other.row.id! ||
              (other.part == 0 &&
                  other.to == null &&
                  other.row.source == 'resume');
  }

  /// Where [place]'s stretch comes, [nth] of those listed: the current one
  /// the last, after one in no transcript listed.
  int _rankOf(TranscriptPlace place, int nth) {
    final now = _lastOf(current);
    return place.path == current && nth == now
        ? _stretches.length + 1
        : nth < 0
        ? _stretches.length
        : nth;
  }

  /// Which stretch [place] stands in, by its place among them; -1 for one
  /// in no transcript listed.
  int _nthOf(TranscriptPlace place) => _stretches.lastIndexWhere(
    (stretch) =>
        stretch.row.path == place.path &&
        (stretch.part == 0 || stretch.from <= place.offset),
  );

  /// The last stretch of the transcript at [path], by its place among them;
  /// -1 for none.
  int _lastOf(String? path) => _stretches.lastIndexWhere(
    (stretch) => stretch.row.path == path && stretch.to == null,
  );

  /// Whether [line] is dated after [other], to the millisecond, as lines
  /// are.
  static bool _datedAfter(PlacedLine line, PlacedLine other) =>
      line.at.millisecondsSinceEpoch > other.at.millisecondsSinceEpoch;
}
