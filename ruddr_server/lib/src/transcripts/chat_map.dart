import 'dart:convert';
import 'dart:io';

import 'page_lead.dart';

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

/// A day's start as a chat's map keeps it (S119): the day, the stretch it
/// starts in, and its first item.
typedef KeptDay = ({String day, int stretch, String itemId, DateTime at});

/// A chat's map as it is kept (S119): its stretches, cut once each, the
/// oldest first; where its days start; how far each of its transcripts is
/// cut, by session; and the fold as the newest stretch cut leaves it, with
/// the recorded lines its stretches hold.
final class KeptMap {
  KeptMap({required this.fold, this.run = noRun});

  final stretches = <KeptStretch>[];
  final days = <KeptDay>[];

  /// Each transcript's offset its stretches are cut to, a line's end, and
  /// its path, by session.
  final cutTo = <String, ({String path, int offset})>{};

  /// The fold as the newest stretch cut leaves it.
  ThreadFold fold;

  /// The run open as the newest stretch cut leaves it (S238; A171), which
  /// the next cut's stamps go on from.
  OpenRun run;

  /// Whether each of its stretches keeps its lead (A171): a map kept
  /// before them has none, and is cut anew.
  bool get hasLeads => stretches.every((stretch) => stretch.lead != null);

  /// The ids of the server's recorded lines its stretches hold, each held
  /// once.
  final recorded = <String>{};

  /// The threads' spans its stretches leave out of the chat, as they were
  /// as it was cut, up to where it is cut (S94): another map is cut anew.
  String leftOut = '';

  /// The runs of tries of a lost connection or capacity that reach into
  /// its stretches, as they were as it was cut (S244): each one's lines
  /// stand for its tries', which its stretches leave out, so another map
  /// is cut anew.
  String runs = '';

  Map<String, Object?> toJson() => {
    'stretches': [for (final stretch in stretches) stretch.toJson()],
    'days': [
      for (final day in days)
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
    'foldRules': ThreadFold.rules,
    'recorded': [...recorded],
    'leftOut': leftOut,
    'runs': runs,
  };

  /// [json]'s map, as [toJson] wrote it, for a chat made at [createdAt];
  /// null for what it didn't write, and for one folded by other rules of
  /// whose turn it is ([ThreadFold.rules]), whose stretches count otherwise,
  /// as one kept before they were named.
  static KeptMap? fromJson(Object? json, {DateTime? createdAt}) {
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
      if (folded == null) return null;
      final OpenRun run = switch (json['run']) {
        [final int at] => (id: null, at: at),
        [final int at, final String id] => (id: id, at: at),
        // One kept before its run (A171) keeps no leads either, and is cut
        // anew.
        _ => noRun,
      };
      final map = KeptMap(fold: folded, run: run)
        ..leftOut = leftOut
        // One kept before runs were (S244) holds none.
        ..runs = switch (json['runs']) {
          final String runs => runs,
          _ => '',
        };
      for (final json in stretches) {
        final stretch = KeptStretch.fromJson(json);
        if (stretch == null) return null;
        map.stretches.add(stretch);
      }
      for (final day in days) {
        if (day case {
          'day': final String name,
          'stretch': final int stretch,
          'item': final String itemId,
          'at': final int at,
        } when stretch >= 0 && stretch < map.stretches.length) {
          map.days.add((
            day: name,
            stretch: stretch,
            itemId: itemId,
            at: _time(at)!,
          ));
        } else {
          return null;
        }
      }
      for (final MapEntry(key: session, :value) in cutTo.entries) {
        if (value case {
          'path': final String path,
          'offset': final int offset,
        }) {
          map.cutTo[session] = (path: path, offset: offset);
        } else {
          return null;
        }
      }
      map.recorded.addAll(recorded.whereType<String>());
      return map;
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
/// a chat's links are (S103); with no folder, in memory alone.
final class MapKeeper {
  MapKeeper({this.directory, void Function(String message)? log})
    : _log = log ?? ((_) {});

  final String? directory;
  final void Function(String message) _log;

  File? _fileOf(int chatId) =>
      directory == null ? null : File('$directory/$chatId.json');

  /// Chat [chatId]'s kept map, made at [createdAt]; null for none, or one
  /// that can't be read.
  Future<KeptMap?> load(int chatId, {DateTime? createdAt}) async {
    final file = _fileOf(chatId);
    if (file == null || !await file.exists()) return null;
    try {
      final map = KeptMap.fromJson(
        jsonDecode(await file.readAsString()),
        createdAt: createdAt,
      );
      if (map == null) _log('chat $chatId\'s kept map is no map: cutting anew');
      return map;
    } on Object catch (error) {
      _log('could not read chat $chatId\'s kept map: $error');
      return null;
    }
  }

  /// Keeps chat [chatId]'s [map], written whole and then put in its place,
  /// so a stop midway leaves the last whole one. One that fails is logged:
  /// memory keeps it.
  Future<void> keep(int chatId, KeptMap map) async {
    final file = _fileOf(chatId);
    if (file == null) return;
    final written = File('${file.path}.new');
    try {
      await file.parent.create(recursive: true);
      await written.writeAsString(jsonEncode(map.toJson()), flush: true);
      await written.rename(file.path);
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s map: $error');
    }
  }

  /// Forgets chat [chatId]'s kept map.
  Future<void> forget(int chatId) async {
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
