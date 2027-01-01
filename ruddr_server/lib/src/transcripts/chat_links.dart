import 'dart:io';

import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/message_words.dart' show addressIn, parseMessage;

import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'transcript_readings.dart';

// A chat's artifacts and links, as its Pages lists them (S103; live.md,
// The chat's Pages; SPEC §11): read from its agent's record, each line
// through its agent's adapter, as the chat's pages read them. Its links
// come only from the messages its agent ends a turn with (L142).

/// [address] as a chat's Pages keys a link (S103): a web address, http or
/// https with a host, its scheme and host lowercased, an empty path as `/`,
/// the rest as written; null for any other.
String? linkKey(String address) {
  final url = Uri.tryParse(address.trim());
  if (url == null ||
      !(url.isScheme('http') || url.isScheme('https')) ||
      url.host.isEmpty) {
    return null;
  }
  return (url.path.isEmpty ? url.replace(path: '/') : url).toString();
}

/// Whether [url] is on your own machines (S103; D10): localhost and
/// *.localhost, 127.0.0.0/8, 0.0.0.0, ::1, the private ranges 10/8,
/// 172.16/12 and 192.168/16, *.local, and the tailnet's 100.64.0.0/10 and
/// *.ts.net, as the phone reaches them.
bool isLocalAddress(Uri url) {
  final host = url.host.toLowerCase();
  if (host == 'localhost' ||
      host.endsWith('.localhost') ||
      host.endsWith('.local') ||
      host.endsWith('.ts.net') ||
      host == '::1') {
    return true;
  }
  final address = InternetAddress.tryParse(host);
  if (address == null || address.type != InternetAddressType.IPv4) {
    return false;
  }
  final [a, b, ...] = address.rawAddress;
  return a == 127 ||
      a == 10 ||
      (a == 172 && b >= 16 && b < 32) ||
      (a == 192 && b == 168) ||
      (a == 100 && b >= 64 && b < 128) ||
      address.address == '0.0.0.0';
}

/// An artifact's address (SPEC §11): `https://claude.ai/artifact/<id>` or
/// `https://claude.ai/code/artifact/<id>`.
final _artifact = RegExp(r'^https://claude\.ai/(?:code/)?artifact/[^/?#]+');

/// Whether [item] tells its chat has an artifact (S113), as its Pages reads
/// the record (S103): a publish's result, Claude's link of one, or a
/// message's link to one. A queued message tells nothing until it goes in,
/// as the record's queue tells its Pages nothing.
bool tellsArtifact(ChatItem item) =>
    !item.queued && (_Told()..take(item)).artifacts.isNotEmpty;

/// A link as it went by: its address, as [linkKey] has it, and the words
/// its Markdown link gives it, when they aren't its address.
typedef LinkFound = ({String url, String? words});

/// The links [text], a message, holds where its bubble draws them as links
/// (S103): read as the app's bubble reads it ([parseMessage]), none in code;
/// and, in its words outside them, a local address the bubble leaves as its
/// words, as one with no scheme, `localhost:5173`, read as http. Words that
/// can hold no link aren't parsed.
List<LinkFound> linksInMessage(String text) {
  if (!text.contains('://') &&
      !text.contains('www.') &&
      !_localIn.hasMatch(text)) {
    return const [];
  }
  return _linksIn(parseMessage(text));
}

/// The links plain [text] holds, as a call's line sums it up (S103): its
/// web addresses, and bare local addresses with their port. Not Markdown:
/// a command quotes an address, which Markdown's links leave out.
List<LinkFound> _linksInPlain(String text) => [
  for (final match in _plain.allMatches(text))
    if (_addressOf(match[0]!) case final url?) (url: url, words: null),
];

/// A web address in plain words, up to a space, a quote, a bracket or a
/// backslash a shell or a sentence puts around it.
const _web = r'''https?://[^\s"'<>`\\]+''';

/// A local host as an address names it: localhost, one under it, an IPv4
/// address, or ::1.
const _localHost =
    r'(?:localhost|[a-z0-9-]+\.localhost|\d{1,3}(?:\.\d{1,3}){3}|\[::1\])';

/// A local address standing on its own, not inside an address, a path or a
/// longer name: with its scheme, as `http://localhost:3000/`, or bare with
/// its port, as `localhost:5173/#/uploads`.
const _local =
    r'(?<![A-Za-z0-9_.:/@-])'
    '(?:https?://$_localHost(?::\\d{1,5})?|$_localHost:\\d{1,5})'
    r'(?![A-Za-z0-9_-]|\.[A-Za-z0-9]|:\d)'
    r'''(?:/[^\s<>"'`\\]*)?''';

final _plain = RegExp('$_web|$_local', caseSensitive: false);

final _localIn = RegExp(_local, caseSensitive: false);

/// The address [written] links, as [linkKey] has it, trimmed: a web
/// address, or a bare one read as http when it's local; null for none.
String? _addressOf(String written) {
  final address = addressIn(written);
  if (address.toLowerCase().startsWith(RegExp('https?://'))) {
    return linkKey(address);
  }
  final url = linkKey('http://$address');
  return url != null && isLocalAddress(Uri.parse(url)) ? url : null;
}

/// The links of a message's [nodes], in order: each Markdown link to a web
/// page, with its words, and each local address in the words outside links
/// and code.
List<LinkFound> _linksIn(List<md.Node> nodes) {
  final found = <LinkFound>[];
  void visit(md.Node node) {
    switch (node) {
      case md.Text(:final text):
        for (final match in _localIn.allMatches(text)) {
          if (_addressOf(match[0]!) case final url?) {
            found.add((url: url, words: null));
          }
        }
      case md.Element(tag: 'a', :final attributes):
        final url = linkKey(attributes['href'] ?? '');
        if (url != null) {
          final words = node.textContent.trim();
          found.add((url: url, words: _namesItself(words, url) ? null : words));
        }
      case md.Element(tag: 'code'):
        break;
      case md.Element(:final children):
        children?.forEach(visit);
      default:
    }
  }

  nodes.forEach(visit);
  return found;
}

/// Whether [words] are only [url], the address they link, as written.
bool _namesItself(String words, String url) =>
    words.isEmpty ||
    linkKey(words) == url ||
    linkKey('http://$words') == url ||
    linkKey('https://$words') == url;

/// A link as one transcript told it: when it last went by, and the words
/// of the latest Markdown link to it.
final class _Went {
  _Went(this.at);

  DateTime at;
  String? title;

  /// Takes a later going by, at [at].
  void again(DateTime at, String? words) {
    if (at.isBefore(this.at)) {
      title ??= words;
      return;
    }
    this.at = at;
    title = words ?? title;
  }
}

/// The agent's latest words in a turn, which end it unless a call or more
/// of its words come after them (L142): when they were written, the
/// message they are of, and the links they hold, but an artifact's.
final class _LastWords {
  _LastWords(this.at, this.message);

  final DateTime at;
  final String? message;
  final links = <LinkFound>[];

  Map<String, Object?> toJson() => {
    'at': at.toUtc().toIso8601String(),
    'message': message,
    'links': [
      for (final found in links) {'url': found.url, 'words': found.words},
    ],
  };

  /// What [json] tells, as [toJson] wrote it; null for anything else.
  static _LastWords? fromJson(Object? json) {
    if (json case {
      'at': final String at,
      'message': final String? message,
      'links': final List<Object?> links,
    }) {
      final time = DateTime.tryParse(at);
      if (time == null) return null;
      final words = _LastWords(time, message);
      for (final link in links) {
        if (link case {'url': final String url, 'words': final String? w}) {
          words.links.add((url: url, words: w));
        } else {
          return null;
        }
      }
      return words;
    }
    return null;
  }
}

/// An artifact as one transcript told it.
final class _Published {
  _Published(this.at);

  DateTime at;
  String? title;
  String? path;
  int? version;

  void again(DateTime at, {String? title, String? path, int? version}) {
    final later = !at.isBefore(this.at);
    if (later) this.at = at;
    this.title = later ? title ?? this.title : this.title ?? title;
    this.path = later ? path ?? this.path : this.path ?? path;
    this.version = later ? version ?? this.version : this.version ?? version;
  }
}

/// What one transcript told of links and artifacts, read up to [readTo],
/// the end of its last whole line then, by the rule [readBy].
final class _Told implements TranscriptReading {
  /// A reading of a [kind] agent's transcript, by its agent's rule; of lines
  /// no transcript holds, for none.
  _Told([AgentKind? kind]) : this._(ruleOf(kind), outdated: false);

  _Told._(this.readBy, {required this.outdated});

  /// What takes the lines of a [kind] agent's transcript into [told], each
  /// through the agent's adapter, every address a command printed past the
  /// pages' cut too, and each turn's end.
  static LineTaker takerOf(_Told told, AgentKind kind) {
    final adapter = adapterFor(kind, wholeToolText: true);
    return (line) {
      final entry = adapter.parse(line);
      if (turnStartOf(entry) != null) told.turnBegan();
      switch (entry) {
        case ItemEntry(:final item, :final after):
          told.take(item);
          after.forEach(told.take);
        case TurnAborted():
          told.turnAborted();
        default:
      }
      // Its end after its item, as it reads from the oldest.
      if (turnEndIn(entry) case final end?) {
        told.turnEnded();
        // Every turn before it ended too, told or not. A failure's, as of a
        // login, says nothing of them: one of theirs may come after it.
        if (end.failure == null) told._before.clear();
      }
      // An earlier turn's, read late: that turn's words, not those since.
      if (lateEndIn(entry) case TurnFinished(:final before)) {
        told.endedBefore(before);
      }
    };
  }

  /// The rule a [kind] agent's reading is read by, its agent's own: 2 since
  /// L142, as S103's took links from calls and what commands printed; and
  /// Grok's 3 since S873, whose turns' ends may come late ([_before]). One
  /// kept under rule 2 of its is [outdated].
  static int ruleOf(AgentKind? kind) => switch (kind) {
    AgentKind.grok => 3,
    _ => 2,
  };

  /// What [json], a [kind] agent's reading as [toJson] wrote it, tells; null
  /// for anything else, or for a reading from before L142's rule or under a
  /// later one, read anew.
  static _Told? fromJson(Object? json, AgentKind kind) {
    if (json case {
      'rule': final int kept,
      'readTo': final int readTo,
      'links': final Map<String, Object?> links,
      'artifacts': final Map<String, Object?> artifacts,
      'last': final Object? last,
    } when kept >= 2 && kept <= ruleOf(kind)) {
      final told = _Told._(kept, outdated: kept < ruleOf(kind))
        ..readTo = readTo
        .._keptTo = readTo
        .._news = false;
      for (final MapEntry(key: url, :value) in links.entries) {
        if (value case {'at': final String at, 'title': final String? title}) {
          final time = DateTime.tryParse(at);
          if (time == null) return null;
          told.links[url] = _Went(time)..title = title;
        } else {
          return null;
        }
      }
      for (final MapEntry(key: url, :value) in artifacts.entries) {
        if (value case {
          'at': final String at,
          'title': final String? title,
          'path': final String? path,
          'version': final int? version,
        }) {
          final time = DateTime.tryParse(at);
          if (time == null) return null;
          told.artifacts[url] = _Published(time)
            ..title = title
            ..path = path
            ..version = version;
        } else {
          return null;
        }
      }
      if (last != null) {
        final words = _LastWords.fromJson(last);
        if (words == null) return null;
        told._last = words;
      }
      // None in one kept before S873, by an agent whose ends come in time.
      if (json case {'before': final List<Object?> before}) {
        told._before.addAll(before.map(_LastWords.fromJson));
      }
      return told;
    }
    return null;
  }

  @override
  int readTo = 0;

  /// Where it had read to as its file kept it, and whether it was told
  /// anything since, or was never kept.
  var _keptTo = 0;
  var _news = true;

  /// How far it reads with nothing told before its file is written again,
  /// for where to read on from alone.
  static const _farFromKept = 4 * 1024 * 1024;

  /// Whether its file is written again now (S808): once it was told a link
  /// or an artifact, or has read far past where the file says it had. It's
  /// read at each turn's end, and the lines of one that tells none are
  /// quickly read again after a restart.
  bool keeps() {
    if (!_news && (readTo - _keptTo).abs() < _farFromKept) return false;
    _keptTo = readTo;
    _news = false;
    return true;
  }

  /// The rule it was read by: its agent's ([ruleOf]), or an earlier one of
  /// its agent's for one kept under it, [outdated].
  final int readBy;

  @override
  final bool outdated;

  final links = <String, _Went>{};
  final artifacts = <String, _Published>{};

  /// The agent's latest words in the turn under way, which go into [links]
  /// once they end it; null for none.
  _LastWords? _last;

  /// What [_last] was at each message that started a turn since the last end
  /// but a failure's, oldest first (S873): the turn before one of them may end
  /// late.
  final _before = <_LastWords?>[];

  @override
  Map<String, Object?> toJson() => {
    'rule': readBy,
    'readTo': readTo,
    'links': {
      for (final MapEntry(key: url, value: went) in links.entries)
        url: {'at': went.at.toUtc().toIso8601String(), 'title': went.title},
    },
    'artifacts': {
      for (final MapEntry(key: url, value: made) in artifacts.entries)
        url: {
          'at': made.at.toUtc().toIso8601String(),
          'title': made.title,
          'path': made.path,
          'version': made.version,
        },
    },
    'last': _last?.toJson(),
    'before': [for (final words in _before) words?.toJson()],
  };

  void went(LinkFound found, DateTime at) {
    _news = true;
    if (_artifact.hasMatch(found.url)) {
      published(found.url, at, title: found.words);
      return;
    }
    final kept = links[found.url];
    if (kept == null) {
      links[found.url] = _Went(at)..title = found.words;
    } else {
      kept.again(at, found.words);
    }
  }

  /// Takes [found], the links of words at [at], for their artifacts alone.
  void _artifactsIn(List<LinkFound> found, DateTime at) {
    for (final link in found) {
      if (_artifact.hasMatch(link.url)) went(link, at);
    }
  }

  void published(
    String url,
    DateTime at, {
    String? title,
    String? path,
    int? version,
  }) {
    _news = true;
    final kept = artifacts[url];
    if (kept == null) {
      artifacts[url] = _Published(at)
        ..title = title
        ..path = path
        ..version = version;
    } else {
      kept.again(at, title: title, path: path, version: version);
    }
  }

  /// Takes what [item] holds of links and artifacts (L142): the links of
  /// the agent's words, which go in once they end its turn; the artifacts
  /// of every message and call's line, and those its publishes tell. None
  /// of the links of your messages, another agent's, its words between
  /// its calls, its calls or what they gave back.
  void take(ChatItem item) {
    switch (item.kind) {
      case ChatItemKind.assistantText:
        final found = linksInMessage(item.text ?? '');
        _artifactsIn(found, item.at);
        // A message written in parts goes on; another takes its place.
        final last = _last;
        final words =
            last != null &&
                last.message != null &&
                last.message == item.messageId
            ? last
            : _last = _LastWords(item.at, item.messageId);
        words.links.addAll([
          for (final link in found)
            if (!_artifact.hasMatch(link.url)) link,
        ]);
      // Your next message ends the agent's words before it.
      case ChatItemKind.userText:
        turnEnded();
        _artifactsIn(linksInMessage(item.text ?? ''), item.at);
      // Claude's interrupt stops the turn short, which its words don't end.
      case ChatItemKind.notice when isInterrupt(item):
        turnAborted();
      case ChatItemKind.fromAgent:
        _artifactsIn(linksInMessage(item.text ?? ''), item.at);
      // A progress note is its words between its calls, never its reply
      // (L220): its artifacts, not its links, and the words before it end.
      case ChatItemKind.progressNote:
        _last = null;
        _artifactsIn(linksInMessage(item.text ?? ''), item.at);
      // A message to a member is a call of the agent's.
      case ChatItemKind.toAgent:
        _last = null;
        _artifactsIn(linksInMessage(item.text ?? ''), item.at);
      case ChatItemKind.startedAgent ||
          ChatItemKind.madeWorktree ||
          ChatItemKind.freshAgent ||
          ChatItemKind.stateUpdated ||
          ChatItemKind.stateDropped:
        _last = null;
      case ChatItemKind.toolCall:
        _last = null;
        _artifactsIn(_linksInPlain(item.toolSummary ?? ''), item.at);
      case ChatItemKind.toolResult:
        if (item.artifactUrl case final address?) {
          if (linkKey(address) case final url? when _artifact.hasMatch(url)) {
            published(
              url,
              item.at,
              title: item.artifactTitle,
              path: item.artifactPath,
              version: item.artifactVersion,
            );
          }
        }
      case ChatItemKind.artifact:
        if (linkKey(item.artifactUrl ?? '') case final url?) {
          published(
            url,
            item.at,
            title: item.artifactTitle,
            path: item.artifactPath,
          );
        }
      default:
    }
  }

  /// Takes its turn's end: the links of the agent's last words go in.
  void turnEnded() {
    final last = _last;
    _last = null;
    if (last == null) return;
    for (final found in last.links) {
      went(found, last.at);
    }
  }

  /// Takes a message that starts a turn ([turnStartOf]), before what it
  /// draws: the words before it end the last one, if its end is read late.
  void turnBegan() => _before.add(_last);

  /// Takes the end, read late, of the turn before the [messages] newest that
  /// start one ([lateEndIn]; S873): its last words' links go in, and those of
  /// the turn that goes on wait for its own.
  void endedBefore(int messages) {
    final newer = _before.length - messages;
    if (newer < 0) return;
    final ended = _before[newer];
    _before.removeRange(0, newer + 1);
    if (ended == null) return;
    for (final found in ended.links) {
      went(found, ended.at);
    }
    if (identical(ended, _last)) _last = null;
  }

  /// Takes a turn stopped short, which its agent's words don't end.
  void turnAborted() => _last = null;
}

/// Every chat's artifacts and links, read from their agents' records
/// (S103) as [TranscriptReadings] reads them: each transcript read once,
/// what was added to it read on the next time, so a chat's Pages reads only
/// what went by since, and what each chat's transcripts told kept in
/// [directory], `<chat>.json`, across restarts too.
final class ChatLinkReader {
  ChatLinkReader({
    String? directory,
    Duration? keepAfter,
    void Function(String message)? log,
  }) : _readings = TranscriptReadings(
         what: 'links',
         fresh: _Told.new,
         fromJson: _Told.fromJson,
         takerOf: _Told.takerOf,
         directory: directory,
         keepAfter: keepAfter,
         keeps: (told) => told.keeps(),
         log: log,
       );

  final TranscriptReadings<_Told> _readings;

  /// Where each chat's readings are kept; none, and they're kept in memory
  /// alone.
  String? get directory => _readings.directory;

  /// The artifacts and links of chat [chatId], whose transcripts at
  /// [paths] each the agent [agents] names for it wrote (S648), else its
  /// own, of [kind], and what was said that only its record holds,
  /// [recorded] (S805), each once, the newest first; none of the links in
  /// [removed], by address with when you removed it, unless it went by
  /// after that. A chat's listings run one at a time.
  Future<ChatLinks> read(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, DateTime>? removed,
    Map<String, AgentKind> agents = const {},
    List<ChatItem> recorded = const [],
  }) => _readings.read(
    chatId,
    kind,
    paths,
    (readings) => _listOf(chatId, [...readings, _toldBy(recorded)], removed),
    agents: agents,
  );

  /// What [recorded] tell: messages of yours, and the words an agent ended a
  /// turn with, each on its own.
  static _Told _toldBy(List<ChatItem> recorded) {
    final told = _Told();
    for (final line in recorded) {
      told
        ..take(line)
        ..turnEnded();
    }
    return told;
  }

  /// Forgets what chat [chatId]'s readings kept, its file too (S101;
  /// Delete).
  Future<void> forget(int chatId) => _readings.forget(chatId);

  /// Keeps what waits to be kept ([TranscriptReadings.keepAfter]): a stop's
  /// last.
  Future<void> close() => _readings.close();

  /// Chat [chatId]'s transcripts' [readings] together, each link and
  /// artifact once, the newest first, none of those in [removed] unless it
  /// went by after that.
  static ChatLinks _listOf(
    int chatId,
    List<_Told> readings,
    Map<String, DateTime>? removed,
  ) {
    final all = _Told();
    for (final told in readings) {
      for (final MapEntry(key: url, value: went) in told.links.entries) {
        all.went((url: url, words: went.title), went.at);
      }
      for (final MapEntry(key: url, value: made) in told.artifacts.entries) {
        all.published(
          url,
          made.at,
          title: made.title,
          path: made.path,
          version: made.version,
        );
      }
    }
    final artifacts = [
      for (final MapEntry(key: url, value: made) in all.artifacts.entries)
        ArtifactLink(
          url: url,
          title: made.title,
          at: made.at,
          path: made.path,
          version: made.version,
          chatId: chatId,
        ),
    ]..sort((a, b) => _newestFirst(a.at, a.url, b.at, b.url));
    final links = [
      for (final MapEntry(key: url, value: went) in all.links.entries)
        if (removed?[url] case final gone
            when gone == null || went.at.isAfter(gone))
          ChatLink(
            url: url,
            at: went.at,
            title: went.title,
            local: isLocalAddress(Uri.parse(url)),
          ),
    ]..sort((a, b) => _newestFirst(a.at, a.url, b.at, b.url));
    return ChatLinks(artifacts: artifacts, links: links);
  }

  /// The newer first, the one with the lesser address first of two as new.
  static int _newestFirst(DateTime a, String aUrl, DateTime b, String bUrl) {
    final byTime = b.compareTo(a);
    return byTime != 0 ? byTime : aUrl.compareTo(bUrl);
  }
}
