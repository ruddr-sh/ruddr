import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import 'transcript_readings.dart';

// A chat's requests, as its agent's record tells them (S357; SPEC §20,
// `ruddr team report`): each request's tokens and when, which the report
// gives each unit's round by member. Numbers and times alone are kept,
// never a line's text.

/// What a line of an agent's transcript tells of its requests (S357), as
/// its program reads it.
sealed class LineTokens {
  const LineTokens();
}

/// A request's tokens, input, cache and output together, made [at], when
/// its line was written; with the [key] its request's later lines repeat,
/// as Claude's message id on each of its blocks' lines, so a request
/// counts once; null for a line no later one repeats.
final class RequestRead extends LineTokens {
  const RequestRead({required this.at, required this.tokens, this.key});

  final DateTime at;
  final int tokens;
  final String? key;
}

/// A turn's requests summed on one line its record writes at the turn's
/// end, as Grok's mirror does, [at] that end, by its [key]: they go by
/// when the turn began, the first going in ([MessageIn]) of the messages
/// it took, by their times, whatever order their lines came in; or by
/// [at] with none. A turn that hands its unit in ends after it.
final class TurnRead extends LineTokens {
  const TurnRead({
    required this.at,
    required this.tokens,
    this.key,
    this.sent,
  });

  final DateTime at;
  final int tokens;
  final String? key;

  /// How many messages went in before its end, those of the turns before
  /// it included, as its line counts them: its own are those past the
  /// turn before's; null for a line that doesn't count them, whose turn
  /// took one.
  final int? sent;
}

/// A message going in [at], which a turn's sum takes ([TurnRead]).
final class MessageIn extends LineTokens {
  const MessageIn(this.at);

  final DateTime at;
}

/// What [line], a whole line of a [kind] agent's transcript, tells of a
/// request, as its program reads it; null for nothing, as for a kind the
/// server doesn't know.
LineTokens? tokensOf(AgentKind kind, String line) =>
    programOf(kind)?.tokensOf(line);

/// One request of a chat's agent (S357): when it was made, and its tokens.
typedef RequestTokens = ({DateTime at, int tokens});

/// What one transcript told of its requests, read up to [readTo]: each
/// request's time, in milliseconds since the epoch, and its tokens, in the
/// order they came; the keys of the newest [_keyed] of them, each a number
/// made of its line's key ([_numberOf]), for a later line of one of them;
/// and the messages no turn's sum took yet ([messages]), for the sums to
/// come.
final class _Requests implements TranscriptReading {
  _Requests();

  /// What takes the lines of a [kind] agent's transcript into [requests].
  static LineTaker takerOf(_Requests requests, AgentKind kind) => (line) {
    if (tokensOf(kind, line) case final told?) requests.take(told);
  };

  @override
  var readTo = 0;

  /// Never: one kept under another [rule] is read anew.
  @override
  bool get outdated => false;

  final ats = <int>[];
  final tokens = <int>[];

  /// The keys of the newest requests, the last request's last; null for
  /// one whose line has none.
  final keys = <int?>[];

  /// The times the messages no turn's sum took yet went in, in
  /// milliseconds since the epoch, the oldest first; and how many the sums
  /// took so far.
  final messages = <int>[];
  var sent = 0;

  /// The reading's rule: one kept under another is read anew.
  static const rule = 1;

  /// How many of the newest requests keep their key: a request's lines
  /// come together, with at most a call's result between them.
  static const _keyed = 32;

  static _Requests? fromJson(Object? json) {
    if (json case {
      'rule': rule,
      'readTo': final int readTo,
      'requests': final List<Object?> requests,
      'keys': final List<Object?> keys,
    }) {
      final read = _Requests()..readTo = readTo;
      if (json['sent'] case final int sent) read.sent = sent;
      if (json['messages'] case final List<Object?> messages) {
        for (final at in messages) {
          if (at is! int) return null;
          read.messages.add(at);
        }
      }
      for (final request in requests) {
        if (request case [final int at, final int count]) {
          read.ats.add(at);
          read.tokens.add(count);
        } else {
          return null;
        }
      }
      for (final key in keys) {
        if (key is! int?) return null;
        read.keys.add(key);
      }
      return read;
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'rule': rule,
    'readTo': readTo,
    'requests': [
      for (var i = 0; i < ats.length; i++) [ats[i], tokens[i]],
    ],
    'keys': keys,
    if (messages.isNotEmpty) 'messages': messages,
    if (sent != 0) 'sent': sent,
  };

  /// Takes [told]: a later line of one of the newest requests, by its key,
  /// is that request's, whose tokens it gives now; else a request of its
  /// own; a turn's sum one dated when its turn began, the oldest of the
  /// messages it took; and a message one a sum takes.
  void take(LineTokens told) {
    switch (told) {
      case RequestRead(:final key, :final at, :final tokens):
        _request(key, at.millisecondsSinceEpoch, tokens);
      case TurnRead(:final key, :final at, :final tokens, sent: final count):
        final began = messages.firstOrNull;
        final took = count == null ? 1 : count - sent;
        messages.removeRange(0, took.clamp(0, messages.length));
        sent = count ?? sent + 1;
        if (tokens > 0) {
          _request(key, began ?? at.millisecondsSinceEpoch, tokens);
        }
      case MessageIn(:final at):
        final ms = at.millisecondsSinceEpoch;
        var i = messages.length;
        while (i > 0 && messages[i - 1] > ms) {
          i--;
        }
        messages.insert(i, ms);
    }
  }

  void _request(String? told, int at, int count) {
    final key = switch (told) {
      final key? => _numberOf(key),
      null => null,
    };
    if (key != null) {
      final from = ats.length - keys.length;
      for (var i = keys.length - 1; i >= 0; i--) {
        if (keys[i] == key) {
          tokens[from + i] = count;
          return;
        }
      }
    }
    ats.add(at);
    tokens.add(count);
    keys.add(key);
    if (keys.length > _keyed) keys.removeAt(0);
  }

  /// [key] as a number, its 64-bit FNV-1a hash, so no text is kept.
  static int _numberOf(String key) {
    var hash = 0xcbf29ce484222325;
    for (final unit in key.codeUnits) {
      hash = (hash ^ unit) * 0x100000001b3;
    }
    return hash;
  }
}

/// Every chat's requests, read from its agent's records (S357) as its links
/// and its work are, through [TranscriptReadings]: each transcript read
/// once, what was added to it read the next time, and what each chat's
/// transcripts told kept in [directory], `<chat>.json`, across restarts
/// too.
final class ChatTokensReader {
  ChatTokensReader({
    String? directory,
    Duration? keepAfter,
    void Function(String message)? log,
  }) : _readings = TranscriptReadings(
         what: 'tokens',
         fresh: (_) => _Requests(),
         fromJson: (json, _) => _Requests.fromJson(json),
         takerOf: _Requests.takerOf,
         directory: directory,
         keepAfter: keepAfter,
         log: log,
       );

  final TranscriptReadings<_Requests> _readings;

  /// The requests of chat [chatId], whose transcripts at [paths] each the
  /// agent [agents] names for it wrote (S648), else its own, of [kind]:
  /// its transcripts' together, the oldest first. A chat's readings run one
  /// at a time.
  Future<List<RequestTokens>> read(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, AgentKind> agents = const {},
  }) => _readings.read(chatId, kind, paths, agents: agents, (readings) {
    return [
      for (final read in readings)
        for (var i = 0; i < read.ats.length; i++)
          (
            at: DateTime.fromMillisecondsSinceEpoch(read.ats[i], isUtc: true),
            tokens: read.tokens[i],
          ),
    ]..sort((a, b) => a.at.compareTo(b.at));
  });

  /// Forgets what chat [chatId]'s readings kept, its file too (S101;
  /// Delete).
  Future<void> forget(int chatId) => _readings.forget(chatId);

  /// Keeps what waits to be kept ([TranscriptReadings.keepAfter]): a stop's
  /// last.
  Future<void> close() => _readings.close();
}
