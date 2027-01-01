import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../github/github_thing.dart';
import 'adapter.dart';
import 'chat_links.dart' show linksInMessage;
import 'entry.dart';
import 'launch_reads.dart' show LineFinder, ScanNeedles;
import 'transcript_readings.dart';

// The pull requests and issues a chat's own words name by their addresses
// (S1027; review.md, *What a chat is on*): yours, and what a call of its agent's
// with `gh issue create` or `gh pr create` printed, which may be what it opened. An
// address in its agent's words names nothing here, nor does a number in anyone's.

/// What a line of an agent's transcript says of a shell command it ran (S1027):
/// the [command], whole, or what it [printed], or both, for an agent that
/// writes the two in one. [call] is the id that the record names it by, at its start
/// and at its end, which alone pairs the two; null where it names none. A line with
/// neither the command nor what it printed is a call's answer, which says that it
/// [goesOnAs] another id, its end's, or doesn't.
typedef ShellSaid = ({
  String? call,
  String? command,
  String? printed,
  String? goesOnAs,
});

/// A pull request or an issue you linked in a chat: when its address first came
/// in a message of yours, and when it last did.
typedef LinkedByYou = ({GitHubThing thing, DateTime first, DateTime last});

/// A pull request or an issue whose address a call of a chat's agent that opens
/// some printed first, and [since] when that call ran, or its turn, where the record
/// doesn't say which start is that call's: one opened before it is another's, as one
/// it read, or that its own failed for. Nothing in the words tells the two apart.
typedef PrintedByAgent = ({GitHubThing thing, DateTime since});

/// What a chat's own words name, each once, by its [gitHubKey].
typedef ChatAddresses = ({
  Map<String, LinkedByYou> linked,
  Map<String, PrintedByAgent> printed,
});

/// What a chat with no such words names.
const ChatAddresses namesNothing = (linked: {}, printed: {});

/// Whether [item], as a chat's tail tells it, may name one: a cheap test, before
/// its transcript is read on.
bool mayName(ChatItem item) => item.text?.contains('github.com/') ?? false;

/// The commands that open a pull request or an issue, and print its address on a
/// line of its own.
final _opens = RegExp(r'\bgh\s+(?:issue|pr)\s+create\b');

/// What one transcript named, read up to [readTo].
final class _Named implements TranscriptReading {
  _Named();

  /// What takes the lines of a [kind] agent's transcript into [named]. Few
  /// lines hold an address of GitHub's or may open one: the others aren't
  /// parsed, nor made text in a long read ([finderOf]).
  static LineTaker takerOf(_Named named, AgentKind kind) {
    final adapter = adapterFor(kind, wholeToolText: true);
    final program = programOf(kind);
    return (line) {
      if (program?.turnStartOn(line) case final at?) {
        named._turnAt = at;
        return;
      }
      if (!line.contains('github.com/')) {
        // Its command's words are apart from one another by what a shell takes
        // for a space, which its line may write otherwise.
        final mayOpen = line.contains('create') && line.contains('gh');
        // Codex's answer to a call under way may name what that goes on as.
        final mayGoOn = named._calls.isNotEmpty && line.contains('call_output');
        if (!mayOpen && !mayGoOn) return;
      }
      named._at = null;
      if (adapter.parse(line) case ItemEntry(:final item, :final after)) {
        named.take(item);
        after.forEach(named.take);
      }
      program?.shellSaidOn(line).forEach(named.ran);
    };
  }

  /// What finds the lines that [takerOf]'s may take anything from, by their bytes
  /// (S1050): the start of a turn, an answer to a call under way, and those with an
  /// address of a pull request or an issue, or with the words that open one. Those
  /// two are looked at more closely than that taker does, as most lines with
  /// `github.com/` or `create` in them are parsed for nothing.
  static LineFinder finderOf(_Named named, AgentKind kind) {
    final marks = [_site, _create, ?programOf(kind)?.turnStartMark];
    final needles = ScanNeedles(marks);
    final orAnswer = ScanNeedles([...marks, 'call_output']);
    return (bytes, from, to) {
      final looksFor = named._calls.isEmpty ? needles : orAnswer;
      var at = looksFor.firstIn(bytes, from, to);
      while (at >= 0 &&
          (_isAt(bytes, at, _site) && !_mayNameOne(bytes, at, to) ||
              _isAt(bytes, at, _create) && !_mayOpenOne(bytes, at))) {
        at = looksFor.firstIn(bytes, at + 1, to);
      }
      return at;
    };
  }

  static const _site = 'github.com/';
  static const _create = 'create';

  /// Whether [bytes] holds [text], ASCII in lower case, at [at], in either case.
  static bool _isAt(Uint8List bytes, int at, String text) {
    if (at < 0 || at + text.length > bytes.length) return false;
    for (var i = 0; i < text.length; i++) {
      if (bytes[at + i] | 0x20 != text.codeUnitAt(i)) return false;
    }
    return true;
  }

  /// Whether the address with [_site] at [at] of [bytes] may be a pull request's or
  /// an issue's ([gitHubThingAt]): it says so before a space or a quote ends it, past
  /// its owner's name and its repository's, of 39 letters and of 100 at most. A line
  /// may be megabytes of addresses with neither.
  static bool _mayNameOne(Uint8List bytes, int at, int to) {
    final end = min(to, at + 1024);
    for (var i = at + _site.length; i < end; i++) {
      final byte = bytes[i];
      if (byte <= 0x20 || byte == 0x22) return false;
      if (byte == 0x2f &&
          (_isAt(bytes, i, '/pull/') || _isAt(bytes, i, '/issues/'))) {
        return true;
      }
    }
    return false;
  }

  /// Whether the [_create] at [at] of [bytes] may be a command's that opens one
  /// ([_opens]): its two words before it are those.
  static bool _mayOpenOne(Uint8List bytes, int at) {
    final noun = _apartBefore(bytes, at);
    if (noun == at) return false;
    final from = _isAt(bytes, noun - 5, 'issue')
        ? noun - 5
        : _isAt(bytes, noun - 2, 'pr')
        ? noun - 2
        : null;
    if (from == null) return false;
    final gh = _apartBefore(bytes, from);
    return gh < from && _isAt(bytes, gh - 2, 'gh');
  }

  /// Where what stands before [at] in [bytes] that no word holds starts, as a line
  /// may write what a shell takes for a space: itself, any other sign, or an escape,
  /// as `\n`, `\\n` or `\u00a0`. [at] where a word comes right before it.
  static int _apartBefore(Uint8List bytes, int at) {
    bool isEscaped(int letter) => letter > 0 && bytes[letter - 1] == 0x5c;
    var start = at;
    while (start > 0) {
      final byte = bytes[start - 1];
      final letter = byte | 0x20;
      if (!(byte >= 0x30 && byte <= 0x39 || letter >= 0x61 && letter <= 0x7a)) {
        start--;
      } else if (isEscaped(start - 1)) {
        start -= 2;
      } else if (start > 5 &&
          bytes[start - 5] == 0x75 &&
          isEscaped(start - 5)) {
        start -= 6;
      } else {
        break;
      }
    }
    return start;
  }

  /// The rule it's read by: one kept under another is read anew.
  static const _rule = 1;

  static _Named? fromJson(Object? json, AgentKind _) {
    if (json case {
      'rule': _rule,
      'readTo': final int readTo,
      'linked': final Map<String, Object?> linked,
      'printed': final Map<String, Object?> printed,
      'calls': final Map<String, Object?> calls,
    }) {
      final named = _Named()
        ..readTo = readTo
        .._keptTo = readTo
        .._news = false;
      for (final MapEntry(key: address, :value) in linked.entries) {
        final thing = gitHubThingAt(address);
        final times = switch (value) {
          [final String first, final String last] => (
            DateTime.tryParse(first),
            DateTime.tryParse(last),
          ),
          _ => (null, null),
        };
        if ((thing, times) case (final thing?, (final first?, final last?))) {
          named._link((thing: thing, first: first, last: last));
        } else {
          return null;
        }
      }
      for (final MapEntry(key: address, :value) in printed.entries) {
        final since = value is String ? DateTime.tryParse(value) : null;
        if ((gitHubThingAt(address), since) case (final thing?, final since?)) {
          named._print((thing: thing, since: since));
        } else {
          return null;
        }
      }
      for (final MapEntry(key: call, :value) in calls.entries) {
        final since = value is String ? DateTime.tryParse(value) : null;
        if (since != null) {
          named._calls[call] = since;
        } else {
          return null;
        }
      }
      if (json['turn'] case final String turn) {
        named._turnAt = DateTime.tryParse(turn);
      }
      return named;
    }
    return null;
  }

  @override
  int readTo = 0;

  @override
  bool get outdated => false;

  final _linked = <String, LinkedByYou>{};
  final _printed = <String, PrintedByAgent>{};

  /// The calls that open any and printed nothing yet, each since when it runs, by
  /// the id its end will have.
  final _calls = <String, DateTime>{};

  /// When the turn under way began, for an agent whose record may not say which
  /// start is a call's ([AgentProgram.turnStartOn]).
  DateTime? _turnAt;

  /// When the line under way was written, as its item says; null for one with
  /// none.
  DateTime? _at;

  /// Where it had read to as its file kept it, and whether it named anything
  /// since, or was never kept.
  var _keptTo = 0;
  var _news = true;

  /// How far it reads with nothing named before its file is written again, for
  /// where to read on from alone.
  static const _farFromKept = 4 * 1024 * 1024;

  bool keeps() {
    if (!_news && (readTo - _keptTo).abs() < _farFromKept) return false;
    _keptTo = readTo;
    _news = false;
    return true;
  }

  @override
  Map<String, Object?> toJson() => {
    'rule': _rule,
    'readTo': readTo,
    'linked': {
      for (final (:thing, :first, :last) in _linked.values)
        _addressOf(thing): [
          first.toUtc().toIso8601String(),
          last.toUtc().toIso8601String(),
        ],
    },
    'printed': {
      for (final (:thing, :since) in _printed.values)
        _addressOf(thing): since.toUtc().toIso8601String(),
    },
    'calls': {
      for (final MapEntry(key: call, value: since) in _calls.entries)
        call: since.toUtc().toIso8601String(),
    },
    'turn': ?_turnAt?.toUtc().toIso8601String(),
  };

  static String _addressOf(GitHubThing thing) =>
      'https://github.com/${thing.repository}/'
      '${thing.isPull ? 'pull' : 'issues'}/${thing.number}';

  static String _keyOf(GitHubThing thing) =>
      gitHubKey(thing.repository, thing.number);

  /// Takes the addresses in a message of yours, [item], as its bubble draws them
  /// as links: none in code, and none of what Ruddr wrote with it, as an issue's
  /// post that Start gives ([messageItem]).
  void take(ChatItem item) {
    _at = item.at;
    if (item.kind != ChatItemKind.userText || item.queued) return;
    for (final link in linksInMessage(item.text ?? '')) {
      if (gitHubThingAt(link.url) case final thing?) {
        _link((thing: thing, first: item.at, last: item.at));
      }
    }
  }

  /// Takes a shell command the agent ran, or what it printed: every address that one
  /// which opens some printed on a line of its own. Its start is its own by the id its
  /// end has too, never by which came first, as several run at once: else it's its
  /// turn's.
  void ran(ShellSaid said) {
    final (:call, :command, :printed, :goesOnAs) = said;
    final at = _at;
    final opens = command != null && _opens.hasMatch(command);
    if (printed == null) {
      if (command == null) {
        final since = _calls.remove(call);
        if (since == null) return;
        _news = true;
        if (goesOnAs != null) _calls[goesOnAs] = since;
      } else if (opens && call != null && at != null) {
        _news = true;
        _calls[call] = at;
      }
      return;
    }
    final own = _calls.remove(call);
    if (command == null ? own == null : !opens) return;
    final since = own ?? _turnAt ?? at;
    if (since == null) return;
    _news = true;
    for (final line in const LineSplitter().convert(printed)) {
      if (gitHubThingAt(line.trim()) case final thing?) {
        _print((thing: thing, since: since));
      }
    }
  }

  void _link(LinkedByYou link) {
    _news = true;
    _linked.update(
      _keyOf(link.thing),
      (held) => _together(held, link),
      ifAbsent: () => link,
    );
  }

  void _print(PrintedByAgent printed) {
    _news = true;
    _printed.update(
      _keyOf(printed.thing),
      (held) => printed.since.isBefore(held.since) ? printed : held,
      ifAbsent: () => printed,
    );
  }

  static LinkedByYou _together(LinkedByYou a, LinkedByYou b) => (
    thing: a.thing,
    first: a.first.isBefore(b.first) ? a.first : b.first,
    last: a.last.isAfter(b.last) ? a.last : b.last,
  );

  /// What [readings] name together.
  static ChatAddresses sumOf(Iterable<_Named> readings) {
    final all = _Named();
    for (final named in readings) {
      named._linked.values.forEach(all._link);
      named._printed.values.forEach(all._print);
    }
    return (linked: all._linked, printed: all._printed);
  }
}

/// Every chat's addresses of GitHub (S1027), read from its agents' records as
/// its links are ([ChatLinkReader]), through [TranscriptReadings]: each
/// transcript read once, what was added to it read on the next time, and what
/// each told kept in [directory], `<chat>.json`, across restarts too.
///
/// Apart from [ChatLinkReader], which each turn's end reads for every chat: one
/// kept by its rule before S1027 would be read anew, every transcript whole.
/// These are read for a chat a device has in front alone.
final class ChatAddressReader {
  ChatAddressReader({
    String? directory,
    int part = TranscriptReadings.aPart,
    Duration? keepAfter,
    void Function(String message)? log,
  }) : _readings = TranscriptReadings(
         what: 'addresses',
         fresh: (_) => _Named(),
         fromJson: _Named.fromJson,
         takerOf: _Named.takerOf,
         finderOf: _Named.finderOf,
         part: part,
         directory: directory,
         keepAfter: keepAfter,
         keeps: (named) => named.keeps(),
         log: log,
       );

  final TranscriptReadings<_Named> _readings;

  /// What the words of chat [chatId] name: of its transcripts at [paths], each
  /// by the agent [agents] names for it, else its own, of [kind]; and of what was
  /// said that only its record holds, [recorded].
  Future<ChatAddresses> read(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, AgentKind> agents = const {},
    List<ChatItem> recorded = const [],
  }) => _readings.read(
    chatId,
    kind,
    paths,
    (readings) {
      final said = _Named();
      recorded.forEach(said.take);
      return _Named.sumOf([...readings, said]);
    },
    agents: agents,
  );

  /// Forgets what chat [chatId]'s readings kept, its file too (S101; Delete).
  Future<void> forget(int chatId) => _readings.forget(chatId);

  /// Keeps what waits to be kept: a stop's last.
  Future<void> close() => _readings.close();
}
