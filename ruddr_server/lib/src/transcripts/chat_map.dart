import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../generated/protocol.dart' show ChatItem, MapDay, MapStretch;
import '../machine/disk_writes.dart';
import '../reads_aside.dart';
import '../serial.dart';
import 'file_tail.dart' show WholeLines;
import 'page_lead.dart';
import 'whose_turns.dart' show WhoseTurns, YourJobs;

/// Where the turns stand at a stretch's top, and the run open there
/// (A171): whose turn it is, whether the agent's latest step was its
/// words, the id of the item that started the turn, null for the turn
/// before the chat's first, and the run, by its first line's id, with how
/// many places it reached (S238), as the map's fold and its stamps leave
/// them.
typedef StretchLead = ({
  bool yours,
  bool turnEnded,
  String? start,
  OpenRun run,
});

/// A stretch of a chat's map as it is kept (S119): where the page that
/// holds it ends, by its transcript and offset, the transcripts a read
/// from there goes on through, newest first, what the thread draws of
/// it, and where the turns and the run stand at its top ([lead], A171).
final class KeptStretch {
  KeptStretch({
    required this.session,
    required this.offset,
    required this.path,
    required this.first,
    required this.from,
    required this.to,
    required this.messages,
    required this.runs,
    required this.lines,
    required this.lead,
  });

  /// The session of the transcript its top is in, and its top's offset
  /// there: a line's end.
  final String session;
  final int offset;

  /// The sessions a page read from its top goes through, newest first,
  /// its own first: the chat's order as it was cut.
  final List<String> path;

  /// Its first item's time among its transcript's, in the order a page
  /// reads them, where its page's recorded lines begin; null for none.
  final DateTime? first;

  /// Its oldest item's time and its newest's.
  final DateTime from;
  final DateTime to;

  final int messages;
  final int runs;
  final int lines;

  /// Where the turns and the run stand at its top; null in a map kept
  /// before them, which is cut anew.
  final StretchLead? lead;

  Map<String, Object?> toJson() => {
    'session': session,
    'offset': offset,
    'path': path,
    'first': first?.millisecondsSinceEpoch,
    'from': from.millisecondsSinceEpoch,
    'to': to.millisecondsSinceEpoch,
    'messages': messages,
    'runs': runs,
    'lines': lines,
    if (lead case final lead?) 'lead': _leadJson(lead),
  };

  static KeptStretch? fromJson(Object? json) {
    if (json case {
      'session': final String session,
      'offset': final int offset,
      'path': final List<Object?> path,
      'first': final int? first,
      'from': final int from,
      'to': final int to,
      'messages': final int messages,
      'runs': final int runs,
      'lines': final int lines,
    } when path.every((session) => session is String)) {
      return KeptStretch(
        session: session,
        offset: offset,
        path: path.cast<String>(),
        first: _time(first),
        from: _time(from)!,
        to: _time(to)!,
        messages: messages,
        runs: runs,
        lines: lines,
        lead: _leadOf(json['lead']),
      );
    }
    return null;
  }
}

/// [lead] as a kept map writes it: whose turn, whether it ended, the item
/// that started it, and the run's places, then its first line's id, none
/// when no run is open.
Map<String, Object?> _leadJson(StretchLead lead) => {
  'yours': lead.yours,
  'turnEnded': lead.turnEnded,
  'start': lead.start,
  'run': [lead.run.at, ?lead.run.id],
};

/// The lead [json] tells, as [_leadJson] wrote it; null for none, or one
/// written before it named its turn's start, which is cut anew.
StretchLead? _leadOf(Object? json) {
  if (json case {
    'yours': final bool yours,
    'turnEnded': final bool turnEnded,
    'start': final String? start,
    'run': final List<Object?> run,
  }) {
    final OpenRun? open = switch (run) {
      [final int at] => (id: null, at: at),
      [final int at, final String id] => (id: id, at: at),
      _ => null,
    };
    if (open == null) return null;
    return (yours: yours, turnEnded: turnEnded, start: start, run: open);
  }
  return null;
}

/// [stand] as a map's pieces keep it: 1 for yours or 0, 1 for a turn
/// that ended or 0, then the item that started it.
List<Object?> _standJson(TurnStand stand) => [
  if (stand.yours) 1 else 0,
  if (stand.turnEnded) 1 else 0,
  stand.start,
];

List<Object?>? _standJsonOf(TurnStand? stand) =>
    stand == null ? null : _standJson(stand);

/// The stand [json] tells, as [_standJson] wrote it; null for none.
TurnStand? _standOf(Object? json) => switch (json) {
  [final int yours, final int turnEnded, final String? start] => (
    yours: yours == 1,
    turnEnded: turnEnded == 1,
    start: start,
  ),
  _ => null,
};

/// What the thread draws a piece of a chat's history as ([ThreadFold]):
/// a message, a run of lines, or a line alone.
enum PieceKind { message, run, alone }

/// Where a piece of a chat's history starts in its transcripts (S598):
/// the session of the transcript, the offset of the line, and how many of
/// the items that line draws come before it, which another piece holds.
typedef LinePlace = ({String session, int offset, int skip});

/// Where the turns stand at an item of a chat (S598): whose turn, whether
/// it ended, and the item that started it, as a [StretchLead] tells them.
typedef TurnStand = ({bool yours, bool turnEnded, String? start});

/// A line of a run among its last four (S598): where it starts in the
/// transcripts, or, for one of Ruddr's own, its id; its time; and where
/// the turns stand before it.
typedef RunLine = ({
  LinePlace? place,
  String? recorded,
  DateTime at,
  TurnStand stand,
});

/// A piece the thread draws of a chat's history, as its map keeps it
/// (S598): a message, a run or a line alone; where its lines start in the
/// transcripts, what a page reads it from on to where the next piece's
/// start, and the id of Ruddr's own line it is, for one; its time, and
/// where the turns and the run stand before it. It keeps the calls of yours, made before it, that its
/// notices name, which tell whose turn they start; and Ruddr's own lines
/// that join it and draw nothing of their own, by their ids.
///
/// A run keeps more: its run, by its first line's id, as its places'
/// stamps name it (S238), and its first place there, how many places it
/// holds, its last four lines, which show as it opens, and Ruddr's own
/// lines among its lines, by how many places come before each. What a page
/// holds of it is those four lines, read again, and a rest for the places
/// before them. While each line after its first leaves the turns as that
/// first left them, it keeps where they stand there, [inner]: what a page
/// that reads on from inside it tells of the lines it reads there.
final class KeptPiece {
  KeptPiece({
    required this.kind,
    required this.place,
    required this.recorded,
    required this.at,
    required this.lead,
  });

  final PieceKind kind;

  /// Where its lines start in the transcripts: its first item's, or for
  /// one of Ruddr's own lines, the first of the transcripts' items that
  /// came after it, null until one does.
  LinePlace? place;

  /// The id of Ruddr's own line it is, where [place] is null.
  final String? recorded;

  /// Its first item's time.
  final DateTime at;

  /// Where the turns and the run stand before it.
  final StretchLead lead;

  /// The calls of yours, made before it, that its notices name.
  final calls = <String>[];

  /// Ruddr's own lines that join it and draw nothing of their own, by
  /// their ids.
  final joined = <String>[];

  /// A run's run, by its first line's id; null until a line with a place
  /// joins it.
  String? runId;

  /// A run's first place in [runId]'s run.
  int from = 0;

  /// The id of a run's first line with a place, which a rest from its
  /// first place is named by, as a fill's are; null until one joins it.
  String? firstId;

  /// How many of [runId]'s places a run holds.
  int places = 0;

  /// A run's last four lines, oldest first.
  final open = <RunLine>[];

  /// Ruddr's own lines among a run's lines, each by its id and how many of
  /// its [places] come before it.
  final ruddrs = <({String id, int at})>[];

  /// Where the turns stand before each line of a run after its first,
  /// while every one leaves them as its first did; null before a second
  /// line joins it.
  TurnStand? inner;

  /// Whether [inner] still holds: false once a line left the turns
  /// otherwise.
  bool steady = true;

  /// It as a map's file keeps it, each session by its place in
  /// [sessions], which it adds to.
  Object? toJson(Map<String, int> sessions) {
    List<Object?>? placeJson(LinePlace? place) => place == null
        ? null
        : [
            sessions.putIfAbsent(place.session, () => sessions.length),
            place.offset,
            if (place.skip > 0) place.skip,
          ];
    return {
      'k': kind.index,
      'p': ?placeJson(place),
      'r': ?recorded,
      't': at.millisecondsSinceEpoch,
      'l': _leadJson(lead),
      if (calls.isNotEmpty) 'c': calls,
      if (joined.isNotEmpty) 'j': joined,
      if (kind == PieceKind.run) ...{
        'u': [
          from,
          places,
          if (runId != null) ...[runId, ?firstId],
        ],
        'o': [
          for (final line in open)
            [
              placeJson(line.place) ?? line.recorded,
              line.at.millisecondsSinceEpoch,
              if (!steady || line.stand != inner) _standJson(line.stand),
            ],
        ],
        if (ruddrs.isNotEmpty)
          'd': [
            for (final line in ruddrs) [line.id, line.at],
          ],
        // Steady with no line after its first yet: 0.
        if (steady) 'i': _standJsonOf(inner) ?? 0,
      },
    };
  }

  /// [json]'s piece, as [toJson] wrote it with [sessions]; null for what
  /// it didn't.
  static KeptPiece? fromJson(Object? json, List<String> sessions) {
    LinePlace? placeOf(Object? json) => switch (json) {
      [final int session, final int offset] when session < sessions.length => (
        session: sessions[session],
        offset: offset,
        skip: 0,
      ),
      [final int session, final int offset, final int skip]
          when session < sessions.length =>
        (session: sessions[session], offset: offset, skip: skip),
      _ => null,
    };
    if (json case {
      'k': final int kind,
      't': final int at,
      'l': final Object? lead,
    } when kind >= 0 && kind < PieceKind.values.length) {
      final stands = _leadOf(lead);
      if (stands == null) return null;
      final piece = KeptPiece(
        kind: PieceKind.values[kind],
        place: placeOf(json['p']),
        recorded: switch (json['r']) {
          final String id => id,
          _ => null,
        },
        at: _time(at)!,
        lead: stands,
      );
      if (json['c'] case final List<Object?> calls) {
        piece.calls.addAll(calls.whereType<String>());
      }
      if (json['j'] case final List<Object?> joined) {
        piece.joined.addAll(joined.whereType<String>());
      }
      if (piece.kind != PieceKind.run) return piece;
      final inner = _standOf(json['i']);
      piece
        ..inner = inner
        ..steady = json['i'] != null;
      switch (json['u']) {
        case [final int from, final int places]:
          piece
            ..from = from
            ..places = places;
        case [final int from, final int places, final String runId]:
          piece
            ..from = from
            ..places = places
            ..runId = runId;
        case [
          final int from,
          final int places,
          final String runId,
          final String firstId,
        ]:
          piece
            ..from = from
            ..places = places
            ..runId = runId
            ..firstId = firstId;
        default:
          return null;
      }
      if (json['o'] case final List<Object?> open) {
        for (final line in open) {
          if (line case [final Object? where, final int at, ...final rest]) {
            final stand = rest.isEmpty ? inner : _standOf(rest.first);
            if (stand == null) return null;
            piece.open.add((
              place: placeOf(where),
              recorded: where is String ? where : null,
              at: _time(at)!,
              stand: stand,
            ));
          } else {
            return null;
          }
        }
      } else {
        return null;
      }
      if (json['d'] case final List<Object?> ruddrs) {
        for (final line in ruddrs) {
          if (line case [final String id, final int at]) {
            piece.ruddrs.add((id: id, at: at));
          } else {
            return null;
          }
        }
      }
      return piece;
    }
    return null;
  }
}

/// A day's start as a chat's map keeps it (S119): the day, the stretch it
/// starts in, and its first item.
typedef KeptDay = ({String day, int stretch, String itemId, DateTime at});

/// How much of a chat's map its file holds that no later cut changes
/// (S789): how many of its stretches, days, recorded lines and pieces.
typedef KeptUpTo = ({int stretches, int days, int recorded, int pieces});

/// A chat's map as it is kept (S119): its stretches, cut once each, the
/// oldest first; where its days start; how far each of its transcripts is
/// cut, by session; and the fold as the newest stretch cut leaves it, with
/// the recorded lines its stretches hold.
final class KeptMap {
  KeptMap({required this.fold, this.run = noRun});

  final stretches = <KeptStretch>[];
  final days = <KeptDay>[];

  /// The sessions its stretches' pages read, each once (S922): each stretch
  /// names all those before its own, so an old chat's thousands name its
  /// hundreds over and over.
  Set<String> get sessions {
    for (; _sessionsOf < stretches.length; _sessionsOf++) {
      _sessions.addAll(stretches[_sessionsOf].path);
    }
    return _sessions;
  }

  final _sessions = <String>{};

  /// How many of its stretches [_sessions] holds the sessions of.
  var _sessionsOf = 0;

  /// Each transcript's offset its stretches are cut to, a line's end, and
  /// its path, by session.
  final cutTo = <String, ({String path, int offset})>{};

  /// The fold as the newest stretch cut leaves it.
  ThreadFold fold;

  /// The run open as the newest stretch cut leaves it (S238; A171), which
  /// the next cut's stamps go on from.
  OpenRun run;

  /// Whether a note of yours began the turn under way as the newest stretch cut
  /// leaves it, and the jobs left in such turns ([WhoseTurns]; S941): what whose
  /// the words read after it are goes by.
  var noted = false;
  final noteJobs = YourJobs();

  /// Whether a turn of yours is under way as the newest stretch cut leaves it, by
  /// your message or by a job's end.
  bool get inYours => fold.yours && !fold.turnEnded;

  /// Whether each of its stretches keeps its lead (A171): a map kept
  /// before them has none, and is cut anew.
  bool get hasLeads => stretches.every((stretch) => stretch.lead != null);

  /// Whether it keeps what the thread draws of it piece by piece (S598): a
  /// map kept before pieces were keeps none, and is cut anew.
  bool get hasPieces => pieces != null;

  /// Whether it holds where each of its chat's recorded [lines] stands
  /// (S598): one recorded since it was cut stands by its time among its
  /// pieces, as a page reads them, unless its time falls among the places
  /// a run's rest stands for, older than the run's last four lines, where
  /// only a cut tells it. Then the map no longer holds, and is cut anew.
  bool holdsLines(List<ChatItem> lines) {
    final top = stretches.lastOrNull?.to;
    final kept = pieces;
    if (top == null || kept == null) return true;
    final late = [
      for (final line in lines)
        if (!recorded.contains(line.id) && line.at.isBefore(top)) line.at,
    ];
    if (late.isEmpty) return true;
    return !kept.any(
      (piece) =>
          piece.kind == PieceKind.run &&
          piece.open.isNotEmpty &&
          late.any(
            (at) => at.isAfter(piece.at) && at.isBefore(piece.open.first.at),
          ),
    );
  }

  /// The whole lines of each of its chat's transcripts, by its path, as its
  /// last read found them (FileTail.linesOf), its newest last: null for one
  /// that wasn't there. One of another writing since has it cut anew (S803),
  /// and a read for a line takes from here all but the transcript the line
  /// came into (S922). None for one loaded, until its first read.
  var lines = const <String, WholeLines?>{};

  /// How many stretches it had as a part of a long history last gave nothing to
  /// cut onto it, all that's left waiting for a call that still runs (S945):
  /// until it has more, that's read in one go. Null where none did.
  int? waitsAt;

  /// Its stretches as its chat's map tells them, each made once (S803): a
  /// chat of years has thousands, which a line its agent writes doesn't
  /// change. All but its newest, whose cursor the next cut moves.
  final told = <MapStretch>[];

  /// Where its [days] start as its chat's map tells them, each made once
  /// (S820).
  final toldDays = <MapDay>[];

  /// The transcripts' rows the cursors of [told] name.
  String toldOf = '';

  /// The ids of the server's recorded lines its stretches hold, each held
  /// once.
  final recorded = <String>{};

  /// What the thread draws of its stretches, piece by piece, the oldest
  /// first (S598), the last of them a run that may go on as the next cut
  /// comes; null in a map kept before pieces were, which is cut anew.
  List<KeptPiece>? pieces = [];

  /// Which rules its pieces were cut by: another map's are cut anew.
  static const pieceRules = 1;

  /// The threads' spans its stretches leave out of the chat, as they were
  /// as it was cut, up to where it is cut (S94): another map is cut anew.
  String leftOut = '';

  /// The runs of tries of a lost connection or capacity that reach into
  /// its stretches, as they were as it was cut (S244): each one's lines
  /// stand for its tries', which its stretches leave out, so another map
  /// is cut anew.
  String runs = '';

  /// Which rules its [runs] were told by: with the usage limits, whose lines
  /// stand for their refusals (L689).
  static const runRules = 1;

  /// Whether its [runs] tell the usage limits too ([runRules]). One kept
  /// before they did names no rules, and holds by what it was cut with: a
  /// chat of gigabytes isn't read again for a limit's line. Its next cut
  /// tells them.
  var tellsLimits = true;

  /// What its file holds of it, as this server wrote or read it (S789):
  /// up to where, the size of its first line, the map whole as it was then,
  /// and the file's. Null until it does, and what's cut is then written
  /// whole.
  ({KeptUpTo upTo, int whole, int size})? file;

  /// How much of it no later cut changes: all of it but its last piece,
  /// which the next lines may join, and those before it that still wait for
  /// their place.
  KeptUpTo get settled {
    final pieces = this.pieces ?? const [];
    var last = pieces.isEmpty ? 0 : pieces.length - 1;
    while (last > 0 && pieces[last - 1].place == null) {
      last--;
    }
    return (
      stretches: stretches.length,
      days: days.length,
      recorded: recorded.length,
      pieces: last,
    );
  }

  /// Its text as a line of its file keeps it, a JSON object: whole, or what
  /// it holds past [from] alone (S789), and the rest of what it keeps. It's
  /// handed to [write] [chunk] characters or so at a time, each encoded in
  /// a turn of the loop of its own, and written before the next is (S598):
  /// a map of thousands of pieces takes tens of milliseconds to encode
  /// whole, and a copy of it to encode elsewhere as long, which the
  /// server's every stream would wait for.
  Future<void> writeTo(
    Future<void> Function(String text) write, {
    KeptUpTo from = (stretches: 0, days: 0, recorded: 0, pieces: 0),
    int chunk = 32 * 1024,
  }) async {
    final out = StringBuffer();
    Future<void> add(String text) async {
      out.write(text);
      if (out.length < chunk) return;
      final whole = out.toString();
      out.clear();
      await write(whole);
    }

    await add('{"stretches":[');
    for (var at = from.stretches; at < stretches.length; at++) {
      await add(
        '${at > from.stretches ? ',' : ''}'
        '${jsonEncode(stretches[at].toJson())}',
      );
    }
    await add(']');
    for (final MapEntry(:key, :value) in _headJson(from).entries) {
      await add(',${jsonEncode(key)}:${jsonEncode(value)}');
    }
    if (pieces case final pieces?) {
      final sessions = <String, int>{};
      await add(
        ',"pieceRules":$pieceRules,"piecesFrom":${from.pieces},"pieces":[',
      );
      for (var at = from.pieces; at < pieces.length; at++) {
        await add(
          '${at > from.pieces ? ',' : ''}'
          '${jsonEncode(pieces[at].toJson(sessions))}',
        );
      }
      await add('],"pieceSessions":${jsonEncode([...sessions.keys])}');
    }
    out.write('}');
    await write(out.toString());
  }

  /// What it keeps but its stretches and pieces, its days and recorded
  /// lines those past [from].
  Map<String, Object?> _headJson(KeptUpTo from) => {
    'days': [
      for (final day in days.skip(from.days))
        {
          'day': day.day,
          'stretch': day.stretch,
          'item': day.itemId,
          'at': day.at.millisecondsSinceEpoch,
        },
    ],
    'cutTo': {
      for (final MapEntry(key: session, :value) in cutTo.entries)
        session: {'path': value.path, 'offset': value.offset},
    },
    'fold': fold.toJson(),
    'run': [run.at, ?run.id],
    'noted': noted,
    'noteJobs': [...noteJobs.names],
    'foldRules': ThreadFold.rules,
    'recorded': [...recorded.skip(from.recorded)],
    'leftOut': leftOut,
    'runs': runs,
    if (tellsLimits) 'runRules': runRules,
  };

  /// The map the [lines] of its file tell, as [writeTo] wrote each: whole
  /// in the first, and what each cut added in one of its own (S789), up to
  /// one a stop left unwritten, whose cut is made again. It's for a chat
  /// made at [createdAt]; null for what [writeTo] didn't write, and for one
  /// folded by other rules of whose turn it is ([ThreadFold.rules]), whose
  /// stretches count otherwise, as one kept before they were named.
  static KeptMap? fromLines(List<Uint8List> lines, {DateTime? createdAt}) {
    final decoder = utf8.decoder.fuse(json.decoder);
    final map = KeptMap(fold: ThreadFold(createdAt: createdAt));
    var size = 0;
    for (final (index, line) in lines.indexed) {
      final Object? told;
      try {
        told = decoder.convert(line);
      } on FormatException {
        if (index == 0) rethrow;
        break;
      }
      if (!map._take(told, createdAt: createdAt)) return null;
      size += line.length + (index > 0 ? 1 : 0);
    }
    return map
      ..file = (upTo: map.settled, whole: lines.first.length, size: size);
  }

  /// Takes what [json], a line of its file, tells onto what the lines
  /// before it told; false for what [writeTo] didn't write.
  bool _take(Object? json, {DateTime? createdAt}) {
    if (json case {
      'stretches': final List<Object?> stretches,
      'days': final List<Object?> days,
      'cutTo': final Map<String, Object?> cutTo,
      'fold': final Object? fold,
      'foldRules': ThreadFold.rules,
      'recorded': final List<Object?> recorded,
      'leftOut': final String leftOut,
    }) {
      final folded = ThreadFold.fromJson(fold, createdAt: createdAt);
      final (bool, List<Object?>)? whose = switch ((
        json['noted'],
        json['noteJobs'],
      )) {
        (final bool noted, final List<Object?> jobs) => (noted, jobs),
        // One kept before S941 tells neither: whether a turn under way where
        // it's cut is a note's isn't known, and nothing is read back for it
        // (S992).
        (null, null) => (false, const []),
        _ => null,
      };
      if (folded == null || whose == null) return false;
      this
        ..fold = folded
        ..run = switch (json['run']) {
          [final int at] => (id: null, at: at),
          [final int at, final String id] => (id: id, at: at),
          // One kept before its run (A171) keeps no leads either, and is
          // cut anew.
          _ => noRun,
        }
        ..noted = whose.$1
        ..noteJobs.addAll(whose.$2.whereType<String>())
        ..leftOut = leftOut
        // One kept before runs were (S244) holds none.
        ..runs = switch (json['runs']) {
          final String runs => runs,
          _ => '',
        }
        ..tellsLimits = json['runRules'] == runRules;
      for (final json in stretches) {
        final stretch = KeptStretch.fromJson(json);
        if (stretch == null) return false;
        this.stretches.add(stretch);
      }
      for (final day in days) {
        if (day case {
          'day': final String name,
          'stretch': final int stretch,
          'item': final String itemId,
          'at': final int at,
        } when stretch >= 0 && stretch < this.stretches.length) {
          this.days.add((
            day: name,
            stretch: stretch,
            itemId: itemId,
            at: _time(at)!,
          ));
        } else {
          return false;
        }
      }
      for (final MapEntry(key: session, :value) in cutTo.entries) {
        if (value case {
          'path': final String path,
          'offset': final int offset,
        }) {
          this.cutTo[session] = (path: path, offset: offset);
        } else {
          return false;
        }
      }
      this.recorded.addAll(recorded.whereType<String>());
      pieces = _piecesOf(json);
      return true;
    }
    return false;
  }

  /// Its pieces, with those [json], a line of its file, tells; null for one
  /// kept before its pieces were (S598), or by other rules, which is cut
  /// anew.
  List<KeptPiece>? _piecesOf(Map<Object?, Object?> json) {
    final before = pieces;
    if (json case {
      'pieceRules': pieceRules,
      'pieceSessions': final List<Object?> sessions,
      'pieces': final List<Object?> told,
    } when before != null && sessions.every((session) => session is String)) {
      final from = switch (json['piecesFrom']) {
        final int from => from,
        // A whole one, kept before a line told what a cut added.
        _ => 0,
      };
      if (from > before.length) return null;
      final named = sessions.cast<String>();
      // What that cut's first lines joined, or gave a place, is told anew.
      before.length = from;
      for (final json in told) {
        final piece = KeptPiece.fromJson(json, named);
        if (piece == null) return null;
        before.add(piece);
      }
      return before;
    }
    return null;
  }
}

/// How a read of a chat's map went (S342), as a model's build time says it.
enum MapRead {
  /// Its kept map as it was, nothing new cut: what its transcripts gained
  /// since, if anything, stays its uncut end; or none, for a chat the
  /// server doesn't have.
  kept,

  /// Its kept map, with what its transcripts gained since cut onto it.
  extended,

  /// Cut anew from its transcripts' first lines: none was kept, or the one
  /// kept no longer holds for them.
  cutAnew,
}

/// Where each chat's map is kept (S119), one file each, `<chat>.json`, as
/// a chat's links are (S103); with no folder, in memory alone. A file's
/// first line is the map whole, and each line after it what one cut added
/// (S789): a chat's cut costs what's new, however long the chat.
final class MapKeeper {
  MapKeeper({
    this.directory,
    this.readAside = readOnLoop,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// What reads a kept map, a large one of some megabytes, off the server's
  /// loop (S808); on it, without one.
  final ReadAside readAside;

  final String? directory;
  final void Function(String message) _log;

  /// Each chat's writes of its map's file, and its removal, one at a time: a
  /// map forgotten as it's written never comes back.
  final _files = KeyedSerial<int>('map files');

  /// Done once what's being written of chat [chatId]'s map is: until then
  /// nothing changes that map ([keep]).
  Future<void> written(int chatId) => _files.idleOf(chatId);

  /// Done once every map being written is.
  Future<void> close() => _files.idle;

  File? _fileOf(int chatId) =>
      directory == null ? null : File('$directory/$chatId.json');

  /// Chat [chatId]'s kept map, made at [createdAt]; null for none, or one
  /// that can't be read, which is cut anew. Asked again while it loads, it's
  /// loaded once, for whoever asks (S840).
  ///
  /// Throws [ReadsOver] as the server stops: its map is kept still, and a stop
  /// never waits for the chat's transcripts to be read whole (S828).
  Future<KeptMap?> load(int chatId, {DateTime? createdAt}) =>
      _loading[chatId] ??= _load(chatId, createdAt).whenComplete(() {
        _loading.remove(chatId);
      });

  final _loading = <int, Future<KeptMap?>>{};

  Future<KeptMap?> _load(int chatId, DateTime? createdAt) async {
    final path = _fileOf(chatId)?.path;
    if (path == null) return null;
    await written(chatId);
    try {
      final (:there, :map) = await readAside(() => _mapAt(path, createdAt));
      if (there && map == null) {
        _log('chat $chatId\'s kept map is no map: cutting anew');
      }
      return map;
    } on ReadsOver {
      rethrow;
    } on Object catch (error) {
      _log('could not read chat $chatId\'s kept map: $error');
      return null;
    }
  }

  static Future<({bool there, KeptMap? map})> _mapAt(
    String path,
    DateTime? createdAt,
  ) async {
    final Uint8List bytes;
    try {
      bytes = await File(path).readAsBytes();
    } on PathNotFoundException {
      return (there: false, map: null);
    }
    final lines = <Uint8List>[];
    for (var from = 0; from <= bytes.length;) {
      final end = bytes.indexOf(_newline, from);
      final to = end < 0 ? bytes.length : end;
      lines.add(Uint8List.sublistView(bytes, from, to));
      from = to + 1;
    }
    return (there: true, map: KeptMap.fromLines(lines, createdAt: createdAt));
  }

  static const _newline = 0x0a;

  /// Keeps chat [chatId]'s [map]: what was cut since its file was written,
  /// as a line of its own (S789), or the map whole ([_keepWhole]) where the
  /// file isn't what this map was last kept as, or its lines together are
  /// as long as its first. Nobody waits for it but the chat's map's next
  /// cut, which alone changes what it writes ([written]; S820). A stop
  /// before it, or midway, leaves the map as it was kept before, and what
  /// came since is cut again. One that fails is logged: memory keeps it.
  Future<void> keep(int chatId, KeptMap map) =>
      _files.run(chatId, () => _keep(chatId, map));

  Future<void> _keep(int chatId, KeptMap map) async {
    final file = _fileOf(chatId);
    if (file == null) return;
    final before = map.file;
    map.file = null;
    try {
      if (before != null &&
          before.size < 2 * before.whole &&
          (await file.stat()).size == before.size) {
        final raf = await file.open(mode: FileMode.append);
        final int size;
        try {
          await raf.writeString('\n');
          await map.writeTo(raf.writeString, from: before.upTo);
          await raf.flush();
          size = await raf.length();
        } finally {
          await raf.close();
        }
        map.file = (upTo: map.settled, whole: before.whole, size: size);
      } else {
        await _keepWhole(file, map);
      }
    } on Object catch (error) {
      DiskWrites.heard(error);
      _log('could not keep chat $chatId\'s map: $error');
    }
  }

  /// Keeps [map] in [file] whole, written beside it and then put in its
  /// place, encoded a slice at a time ([KeptMap.writeTo]).
  static Future<void> _keepWhole(File file, KeptMap map) async {
    final written = File('${file.path}.new');
    await file.parent.create(recursive: true);
    final raf = await written.open(mode: FileMode.write);
    final int size;
    try {
      await map.writeTo(raf.writeString);
      await raf.flush();
      size = await raf.length();
    } finally {
      await raf.close();
    }
    await written.rename(file.path);
    map.file = (upTo: map.settled, whole: size, size: size);
  }

  /// Forgets chat [chatId]'s kept map.
  Future<void> forget(int chatId) => _files.run(chatId, () => _forget(chatId));

  Future<void> _forget(int chatId) async {
    final file = _fileOf(chatId);
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (error) {
      _log('could not forget chat $chatId\'s map: $error');
    }
  }
}

DateTime? _time(int? ms) =>
    ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
