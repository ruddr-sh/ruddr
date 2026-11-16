import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:markdown/markdown.dart' as md;

import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'launch_reads.dart' show inlineBytes, readApart;
import 'pager.dart' show lastLineEnd;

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
typedef _Found = ({String url, String? words});

/// The links [text], a message, holds where its bubble draws them as links
/// (S103): read with GitHub's flavour of Markdown as the app's bubble reads
/// it, none in code; and, in its words outside them, a local address,
/// which that flavour doesn't link when its host has no dot, as
/// `http://localhost:3000/`, or with no scheme, as `localhost:5173`, read
/// as http. Words that can hold no link aren't parsed.
List<_Found> _linksInMessage(String text) {
  if (!text.contains('://') &&
      !text.contains('www.') &&
      !_localIn.hasMatch(text)) {
    return const [];
  }
  return _linksIn(
    md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ).parseLines(const LineSplitter().convert(text)),
  );
}

/// The links plain [text] holds, as a call's line sums it up (S103): its
/// web addresses, and bare local addresses with their port. Not Markdown:
/// a command quotes an address, which Markdown's links leave out.
List<_Found> _linksInPlain(String text) => [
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

/// What ends a sentence or a Markdown mark after an address.
final _closing = RegExp(r'''[.,;:!?*_~'"]$''');

/// [written] without what ends the sentence after it: its marks, and a
/// bracket it doesn't open itself.
String _trimmed(String written) {
  var address = written;
  while (address.isNotEmpty) {
    final last = address[address.length - 1];
    final opening = switch (last) {
      ')' => '(',
      ']' => '[',
      '}' => '{',
      _ => null,
    };
    if (opening != null &&
        opening.allMatches(address).length < last.allMatches(address).length) {
      address = address.substring(0, address.length - 1);
    } else if (_closing.hasMatch(address)) {
      address = address.substring(0, address.length - 1);
    } else {
      break;
    }
  }
  return address;
}

/// The address [written] links, as [linkKey] has it, trimmed: a web
/// address, or a bare one read as http when it's local; null for none.
String? _addressOf(String written) {
  final address = _trimmed(written);
  if (address.toLowerCase().startsWith(RegExp('https?://'))) {
    return linkKey(address);
  }
  final url = linkKey('http://$address');
  return url != null && isLocalAddress(Uri.parse(url)) ? url : null;
}

/// The links of a message's [nodes], in order: each Markdown link to a web
/// page, with its words, and each local address in the words outside links
/// and code.
List<_Found> _linksIn(List<md.Node> nodes) {
  final found = <_Found>[];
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
  final links = <_Found>[];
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
/// the end of its last whole line then.
final class _Told {
  _Told();

  /// The rule a kept reading was read by: one kept by an earlier rule, as
  /// S103's took links from calls and what commands printed, is read anew
  /// (L142).
  static const rule = 2;

  /// What [json], as [toJson] wrote it, tells; null for anything else, or
  /// for a reading by another [rule].
  static _Told? fromJson(Object? json) {
    if (json case {
      'rule': rule,
      'readTo': final int readTo,
      'links': final Map<String, Object?> links,
      'artifacts': final Map<String, Object?> artifacts,
      'last': final Object? last,
    }) {
      final told = _Told()..readTo = readTo;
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
      switch (last) {
        case null:
          break;
        case {
          'at': final String at,
          'message': final String? message,
          'links': final List<Object?> links,
        }:
          final time = DateTime.tryParse(at);
          if (time == null) return null;
          final words = told._last = _LastWords(time, message);
          for (final link in links) {
            if (link case {'url': final String url, 'words': final String? w}) {
              words.links.add((url: url, words: w));
            } else {
              return null;
            }
          }
        default:
          return null;
      }
      return told;
    }
    return null;
  }

  int readTo = 0;
  final links = <String, _Went>{};
  final artifacts = <String, _Published>{};

  /// The agent's latest words in the turn under way, which go into [links]
  /// once they end it; null for none.
  _LastWords? _last;

  Map<String, Object?> toJson() => {
    'rule': rule,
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
    'last': switch (_last) {
      final last? => {
        'at': last.at.toUtc().toIso8601String(),
        'message': last.message,
        'links': [
          for (final found in last.links)
            {'url': found.url, 'words': found.words},
        ],
      },
      null => null,
    },
  };

  void went(_Found found, DateTime at) {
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
  void _artifactsIn(List<_Found> found, DateTime at) {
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
        final found = _linksInMessage(item.text ?? '');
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
        _artifactsIn(_linksInMessage(item.text ?? ''), item.at);
      // Claude's interrupt stops the turn short, which its words don't end.
      case ChatItemKind.notice when isInterrupt(item):
        turnAborted();
      case ChatItemKind.fromAgent:
        _artifactsIn(_linksInMessage(item.text ?? ''), item.at);
      // A message to a member is a call of the agent's.
      case ChatItemKind.toAgent:
        _last = null;
        _artifactsIn(_linksInMessage(item.text ?? ''), item.at);
      case ChatItemKind.startedAgent ||
          ChatItemKind.madeWorktree ||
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

  /// Takes a turn stopped short, which its agent's words don't end.
  void turnAborted() => _last = null;
}

/// Every chat's artifacts and links, read from their agents' records
/// (S103): each transcript read once, what was added to it read on the
/// next time, so a chat's Pages reads only what went by since. What each
/// chat's transcripts told is kept in [directory], `<chat>.json`, so a
/// server started again reads on from there too: a restart is everyday,
/// and a first listing of a long record reads it whole (10 s for 1.4 GB).
final class ChatLinkReader {
  ChatLinkReader({this.directory, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// Where each chat's readings are kept; none, and they're kept in memory
  /// alone.
  final String? directory;

  final void Function(String message) _log;

  /// What each transcript told, by its path.
  final _told = <String, _Told>{};

  /// The chats whose kept readings were loaded.
  final _loaded = <int>{};

  /// Each chat's listing under way, one at a time.
  final _listings = <int, Future<void>>{};

  /// The artifacts and links of chat [chatId], whose agent, of [kind],
  /// wrote [paths], each once, the newest first; none of the links in
  /// [removed], by address with when you removed it, unless it went by
  /// after that. A chat's listings run one at a time.
  Future<ChatLinks> read(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, DateTime>? removed,
  }) {
    final before = _listings[chatId] ?? Future<void>.value();
    final listing = before.then((_) => _list(chatId, kind, paths, removed));
    final tracked = _listings[chatId] = listing.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_listings[chatId], tracked)) _listings.remove(chatId);
      }),
    );
    return listing;
  }

  Future<ChatLinks> _list(
    int chatId,
    AgentKind kind,
    List<String> paths,
    Map<String, DateTime>? removed,
  ) async {
    if (_loaded.add(chatId)) await _load(chatId);
    var read = false;
    for (final path in paths.toSet()) {
      if (await _readNew(path, kind)) read = true;
    }
    if (read) await _keep(chatId, paths.toSet());
    // The chat's transcripts together, each link and artifact once.
    final all = _Told();
    for (final path in paths.toSet()) {
      final told = _told[path];
      if (told == null) continue;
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

  /// The file chat [chatId]'s readings are kept in, or null for none.
  File? _fileOf(int chatId) =>
      directory == null ? null : File('$directory/$chatId.json');

  /// Takes what chat [chatId]'s kept readings tell, each transcript's
  /// alone that it holds whole; none from a file that can't be read, its
  /// transcripts then read anew.
  Future<void> _load(int chatId) async {
    final file = _fileOf(chatId);
    if (file == null || !await file.exists()) return;
    try {
      final kept = jsonDecode(await file.readAsString());
      if (kept case {'transcripts': final Map<String, Object?> transcripts}) {
        for (final MapEntry(key: path, :value) in transcripts.entries) {
          if (_Told.fromJson(value) case final told?) _told[path] = told;
        }
      } else {
        _log('chat $chatId\'s kept links are no readings: reading anew');
      }
    } on Object catch (error) {
      _log('could not read chat $chatId\'s kept links: $error');
    }
  }

  /// Keeps what chat [chatId]'s transcripts at [paths] told, written whole
  /// to its file and then put in its place, so a stop midway leaves the
  /// last whole one. One that fails is logged: memory keeps them.
  Future<void> _keep(int chatId, Set<String> paths) async {
    final file = _fileOf(chatId);
    if (file == null) return;
    final written = File('${file.path}.new');
    try {
      await file.parent.create(recursive: true);
      await written.writeAsString(
        jsonEncode({
          'transcripts': {
            for (final path in paths)
              if (_told[path] case final told?) path: told.toJson(),
          },
        }),
        flush: true,
      );
      await written.rename(file.path);
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s links: $error');
    }
  }

  /// The longest line read, as the pager's `maxWindow`: one longer is a
  /// page's `tooLarge` stub.
  static const _maxLine = 32 * 1024 * 1024;

  /// Reads what was added to the transcript at [path], of a [kind] agent,
  /// since it was last read, its whole lines alone; all of it again when it
  /// was written anew, shorter than what was read. One that went keeps what
  /// it told. A stretch longer than [inlineBytes] is read apart, as a
  /// record read back whole is (S91, S113), so the server's loop answers
  /// meanwhile. Whether it read any line.
  Future<bool> _readNew(String path, AgentKind kind) async {
    final file = File(path);
    if (!await file.exists()) return false;
    final int end;
    final raf = await file.open();
    try {
      end = await lastLineEnd(raf, await raf.length());
    } finally {
      await raf.close();
    }
    var told = _told[path] ??= _Told();
    if (end < told.readTo) told = _told[path] = _Told();
    if (end == told.readTo) return false;
    _told[path] = end - told.readTo > inlineBytes
        ? await _readApart(path, kind, told, end)
        : await _readOn(path, kind, told, end);
    return true;
  }

  /// [told] once it has read on through [path] up to [end], apart: a copy
  /// goes there, and comes back.
  static Future<_Told> _readApart(
    String path,
    AgentKind kind,
    _Told told,
    int end,
  ) => readApart(() => _readOn(path, kind, told, end));

  /// [told] once it has read on through [path], of a [kind] agent, from
  /// where it was up to [end], each line through the agent's adapter, and
  /// each turn's end.
  static Future<_Told> _readOn(
    String path,
    AgentKind kind,
    _Told told,
    int end,
  ) async {
    // Every address a command printed, past the pages' cut too.
    final adapter = adapterFor(kind, wholeToolText: true);
    final lines = File(path)
        .openRead(told.readTo, end)
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter());
    await for (final line in lines) {
      // One the pages show as too large to read tells nothing here either.
      if (line.length > _maxLine) continue;
      switch (adapter.parse(line)) {
        case ItemEntry(:final item, :final after):
          told.take(item);
          if (after != null) told.take(after);
        case TurnFinished():
          told.turnEnded();
        case TurnAborted():
          told.turnAborted();
        default:
      }
    }
    told.readTo = end;
    return told;
  }
}
