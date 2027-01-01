import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show
        MethodChannel,
        PhysicalKeyboardKey,
        ServicesBinding,
        kWebToPhysicalKey,
        rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview_android/flutter_inappwebview_android.dart'
    show AndroidInAppWebViewController, AndroidInAppWebViewPlatform;
import 'package:flutter_inappwebview_ios/flutter_inappwebview_ios.dart'
    show IOSInAppWebViewController, IOSInAppWebViewPlatform;
import 'package:flutter_inappwebview_linux/flutter_inappwebview_linux.dart'
    show LinuxInAppWebViewController;
import 'package:flutter_inappwebview_macos/flutter_inappwebview_macos.dart'
    show MacOSInAppWebViewController, MacOSInAppWebViewPlatform;
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_inappwebview_windows/flutter_inappwebview_windows.dart'
    show
        WebViewFrames,
        WebViewKeys,
        WebViewSendKey,
        WebViewWheel,
        WindowsInAppWebViewPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/content_types.dart';
import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_client/page_kit.dart';

import '../backend/backend.dart';
import '../backend/server_address.dart' show LocalServer;
import '../model/phone_pairing.dart' show PairedPc;
import '../model/phone_platform.dart';
import '../backend/keyed_reads.dart';
import '../model/page.dart';
import '../model/page_changes.dart';
import '../model/project.dart' show ProjectId;
import '../model/quoted_words.dart';
import '../theme/tokens.dart' show FontSizes;
import 'linux_web_kit.dart';
import 'live_pages.dart' show webShutProvider;
import 'mac_send_key.dart';
import 'machine_state.dart' show machineProvider;
import 'out_of_reach.dart' show onTailscale, serverAddressProvider;
import 'page_script.dart';
import 'secret_word.dart';
import 'windows_package.dart';
import '../widgets/key_layout.dart';
import '../widgets/primary_key.dart';

// The web side of a page in the app (decisions.md, *A page in the app*;
// pages.md, *K4's results*): the app serves each version over 127.0.0.1
// from the server's copy, shows it in WebView2 with its script in the
// page's world, and renders versions off the window to compare them. Behind
// one seam, so that the window's tests run on a stand-in.

/// What a page tells the app, through its script.
@immutable
sealed class PageEvent {
  const PageEvent();
}

/// The page loaded and its script is ready, at [address], its state named
/// [name] by its tab, when it has one; or, [aside], another file its version
/// keeps did, in the page's place ([PageAside]; A727).
final class PageReady extends PageEvent {
  const PageReady({required this.address, this.name, this.aside = false});

  final String address;
  final String? name;
  final bool aside;
}

/// You clicked an element to note it, with note mode on or Ctrl held: its
/// path, tag and text, where it is in the page's window, which is
/// [viewport] big, and the page's address and state's name then. Its note
/// is the page's, on a question's element too (decisions.md, A note on any
/// element starts its own thread). A note on [words] you selected in it, by
/// its chip or a click to note inside them (docs.md, *A note on words*),
/// has them, and [rect] is theirs. With notes on a file's lines, as Files
/// reads a Markdown file ([PageSurface.onLines]; A301), the element is the
/// block it's on, and [lines] are that block's, or those of each block the
/// words you selected touch, with no words.
final class PageNoteClick extends PageEvent {
  const PageNoteClick({
    required this.path,
    required this.tag,
    required this.text,
    required this.rect,
    required this.viewport,
    required this.address,
    this.name,
    this.words,
    this.lines,
    this.takesIn = const [],
  });

  /// The note as the page's script tells it (`ruddrNote`): the element's
  /// place and words, and the words you selected in it, when it's on some.
  factory PageNoteClick.fromJson(Map<String, dynamic> json) => PageNoteClick(
    path: json['path'] as String? ?? '',
    tag: json['tag'] as String? ?? '',
    text: json['text'] as String? ?? '',
    rect: _WebSurface._rectOf(json['rect']) ?? Rect.zero,
    viewport: _WebSurface._sizeOf(json['viewport']),
    address: json['address'] as String? ?? '',
    name: json['name'] as String?,
    words: QuotedWords.fromJson(json['words']),
    lines: blockLinesOf(json['lines']),
    takesIn: [
      if (json['takesIn'] case final List<Object?> ids)
        ...ids.whereType<String>(),
    ],
  );

  /// What a note begun on is on, as its box kept it beside its words
  /// ([toKept]), where it stands told by the page once it follows it; null
  /// for none.
  static PageNoteClick? ofKept(Object? kept) => switch (kept) {
    {'path': final String path} && final Map<String, Object?> on =>
      PageNoteClick(
        path: path,
        tag: on['tag'] as String? ?? '',
        text: on['text'] as String? ?? '',
        rect: Rect.zero,
        viewport: Size.zero,
        address: on['address'] as String? ?? '',
        name: on['name'] as String?,
        words: QuotedWords.fromJson(on['words']),
      ),
    _ => null,
  };

  /// Whether a note [other] says is on what this one is: the same element, or
  /// the same words in it, in the same state of the page, which another may
  /// draw too (A704). A state is its address alone, never what its tab is
  /// called: two of a page's drawings may call one of theirs the same.
  bool onSameAs(PageNoteClick other) =>
      other.path == path &&
      other.text == text &&
      other.words == words &&
      other.address == address;

  /// It where the page says it stands now, at [rect] in its [viewport].
  PageNoteClick standingAt(Rect rect, Size viewport) => PageNoteClick(
    path: path,
    tag: tag,
    text: text,
    rect: rect,
    viewport: viewport,
    address: address,
    name: name,
    words: words,
    lines: lines,
  );

  Map<String, Object?> toKept() => {
    'path': path,
    'tag': tag,
    'text': text,
    'address': address,
    'name': ?name,
    'words': ?words?.toJson(),
  };

  final String path;
  final String tag;
  final String text;
  final Rect rect;
  final Size viewport;
  final String address;
  final String? name;
  final QuotedWords? words;
  final BlockLines? lines;

  /// The layer's notes ([LayerNote.id]) whose element, or words, it takes in
  /// whole, as the page says it when you note it: what you'd begun there comes
  /// along (A704).
  final List<String> takesIn;
}

/// One of the window's keys was pressed in the page, which hands it on, as
/// Ctrl+T, which asks for a new page as anywhere in its chat (live.md, *A
/// new page*; A109), or Escape the page left ([handedKeys]).
final class PageKey extends PageEvent {
  const PageKey(this.key);

  final SiteKey key;
}

/// The page asks for [link], which the app opens beside it, never in its
/// view (live.md, *A link on a page*; A727): a click on a link of its own, a
/// middle click or Shift+click, a window it asks for, or a move of its own
/// that a press of yours began.
final class PageLink extends PageEvent {
  const PageLink(this.link);

  final SiteLink link;
}

/// A link to a file of its repository, on a Markdown file's page in Files,
/// clicked in any way (docs.md, *A Markdown file in Files*; A731): its [address]
/// as the file has it, or, of a window or a script of its page's, by the file's
/// path from the repository's top. Its view stays where it is.
final class PageFileLink extends PageEvent {
  const PageFileLink(this.address);

  final String address;
}

/// A press of yours on the page takes its view to another file its version
/// keeps, in the page's place, told as it starts, whether or not it loads
/// (A727).
final class PageAside extends PageEvent {
  const PageAside();
}

/// A press of yours on the page would take its view to [file], one beside it
/// that its version doesn't keep: the view stays where it is (A727).
final class PageLacks extends PageEvent {
  const PageLacks(this.file);

  /// The file's own name, as `other.html`.
  final String file;
}

/// Ctrl+Enter, ⌘+Enter on a Mac, was pressed inside the page's own view
/// while it takes the key ([PageSurface.sendKey]): the app's Send notes for
/// the page (navigation.md, *Keys for what's used most*; L355, L356). Read
/// from the key itself, as the view's host or the app's runner has it,
/// never from the page's script, which could send your notes without you,
/// so no script can tell it.
final class PageSendKey extends PageEvent {
  const PageSendKey();
}

/// A block's lines in its file, from 1 (S408's `data-lines`): its first
/// and its last.
typedef BlockLines = ({int first, int last});

/// Lines as the page's script names them, `3-4`; null for none.
BlockLines? blockLinesOf(Object? named) => switch (_linesOf(named)) {
  [final first, final last] => (first: first, last: last),
  _ => null,
};

/// Lines as the page's script names them, `3-4`: first and last; null for
/// none.
List<int>? _linesOf(Object? named) {
  final match = RegExp(r'^(\d+)-(\d+)$').firstMatch('${named ?? ''}');
  if (match == null) return null;
  return [int.parse(match[1]!), int.parse(match[2]!)];
}

/// Ctrl+S, ⌘+S on a Mac, in a Markdown page you type in: the app's Save.
final class PageSaveKey extends PageEvent {
  const PageSaveKey();
}

/// You opened the note or the question [id] of its layer, from where a screen
/// reader says it's on the page ([LayerNote.called]).
final class PageDoor extends PageEvent {
  const PageDoor(this.id);

  final String id;
}

/// The page went to [address], as its own links and tabs take it.
final class PageAt extends PageEvent {
  const PageAt({required this.address, this.name});

  final String address;
  final String? name;
}

/// The page's own title changed, as its document holds it: its `<title>`,
/// as the page's script tells it ([PageSurface.title]; L259, L286).
final class PageTitled extends PageEvent {
  const PageTitled(this.title);

  final String title;
}

/// Where the element the app floats something over is now, in the page's
/// window, which is [viewport] big; null while it doesn't show.
final class PageRect extends PageEvent {
  const PageRect({required this.rect, required this.viewport});

  final Rect? rect;
  final Size viewport;
}

/// What the layer finds changed as the page did, as a state its script
/// builds anew, or an element it took away: each note's place and each
/// question's, as the layer finds them now.
final class PageFound extends PageEvent {
  const PageFound(this.found);

  final LayerFound found;
}

/// How far down the page is, [y], for the panel the chat area leaves to keep
/// (A60): told alone as the page comes to rest, while nothing in the app
/// follows where its notes stand ([PageLayer.follows]; A742).
final class PageDepth extends PageEvent {
  const PageDepth(this.y);

  final double y;
}

/// What a scroll of yours drew on the page, told once it came to rest (A746):
/// how many of its frames [stood] how long until the next, in milliseconds, and
/// how long it [took], the last of them too. Its script's frames, which its web
/// view may scroll ahead of.
final class PageDrew extends PageEvent {
  const PageDrew({required this.stood, required this.took});

  final Map<int, int> stood;
  final Duration took;
}

/// Where each note's element and each question's is now, in the page's
/// window, which is [viewport] big, as the page scrolls, resizes and
/// changes, while something in the app follows them ([PageLayer.follows]):
/// null for one that doesn't show at the state the page is at.
/// The app sets each one's card level with it (L47). And how far down the
/// page is, [y], for the panel the chat area leaves to keep (A60), and how
/// tall it is, [height], for the scrollbar beside its margin (L95).
final class PagePlaces extends PageEvent {
  const PagePlaces({
    this.notes = const {},
    this.states = const {},
    this.questions = const {},
    required this.viewport,
    this.y = 0,
    this.height = 0,
    this.scale = 1,
  });

  /// It with a pixel of the page taking [scale] of the app's points.
  PagePlaces scaledBy(double scale) => PagePlaces(
    notes: notes,
    states: states,
    questions: questions,
    viewport: viewport,
    y: y,
    height: height,
    scale: scale,
  );

  /// By the note's number, as `n3`.
  final Map<String, Rect?> notes;

  /// The address of the state each one's element stands in now, by the note's
  /// number or the question's decision's id: its own drawing's on a page made
  /// from the kit, whatever tab was picked last, empty in no drawing; else the
  /// page's (A734).
  final Map<String, String> states;

  /// By the question's decision's id.
  final Map<String, Rect?> questions;

  final Size viewport;
  final double y;

  /// How tall the page is, scrolled whole, in its own pixels.
  final double height;

  /// How many of the app's points a pixel of the page takes, as its host works it
  /// out ([PageHost.scaleOf]); one, for places in the app's own points.
  final double scale;
}

/// The page didn't load (L256): its view's main frame failed, as [failed]
/// says, whether before its script was ready or after.
final class PageFailed extends PageEvent {
  const PageFailed(this.failed);

  final LoadFailed failed;
}

/// Why a view's page didn't load (L256; loading.md, *Out of reach*): its
/// main frame's, at [url], never a picture's or a script's inside it. The
/// server that served it answered [status], as a 404; or the web view
/// couldn't reach it, as [type] says, [reason] in words, as "its address
/// wasn't found".
@immutable
final class LoadFailed implements Exception {
  const LoadFailed(
    this.url, {
    this.status,
    this.type,
    this.reason,
    this.lasting = false,
  });

  /// The main frame's failure in [request]'s answer, [status], as a view
  /// tells it.
  LoadFailed.answered(WebResourceRequest request, int? status)
    : this(request.url.uriValue, status: status);

  /// The main frame's failure to reach [request]'s address, as a view tells
  /// it in [error].
  LoadFailed.unreached(WebResourceRequest request, WebResourceError error)
    : this(
        request.url.uriValue,
        type: error.type,
        reason: reasonOf(error.type, error.description),
      );

  final Uri url;
  final int? status;
  final WebResourceErrorType? type;
  final String? reason;

  /// Whether trying again can't change it, as an iPhone below iOS 17
  /// reaching the PC's localhost ([beforeIOS17]).
  final bool lasting;

  @override
  bool operator ==(Object other) =>
      other is LoadFailed &&
      other.url == url &&
      other.status == status &&
      other.type == type &&
      other.reason == reason &&
      other.lasting == lasting;

  @override
  int get hashCode => Object.hash(url, status, type, reason, lasting);

  @override
  String toString() => 'LoadFailed: $url, ${status ?? reason}';
}

/// Why an iPhone below iOS 17 opens none of the PC's localhost links
/// (S552), after the site's name, as "Couldn't open localhost · this
/// iPhone needs iOS 17 or later to open localhost links": iOS takes a proxy for a web
/// view from 17 on, so its load would reach the phone's own.
const beforeIOS17 = 'this iPhone needs iOS 17 or later to open localhost links';

/// Whether the app's web views are Android's.
bool get _onAndroid =>
    InAppWebViewPlatform.instance is AndroidInAppWebViewPlatform;

/// Whether the app's web views are an iPhone's, WebKit's (S548).
bool get _onIOS => InAppWebViewPlatform.instance is IOSInAppWebViewPlatform;

/// Whether the app's web views are the phone's, Android's or an iPhone's.
bool get _onPhone => _onAndroid || _onIOS;

/// Whether [host] is loopback's, as Chromium's own rule reads it: a name
/// ([_isLocalhost]) or an address.
bool isLoopback(String host) =>
    _isLocalhost(host) || (InternetAddress.tryParse(host)?.isLoopback ?? false);

/// Whether [host] is `localhost`, or a name under it.
bool _isLocalhost(String host) =>
    host == 'localhost' || host.endsWith('.localhost');

/// Whether [url] is a page of the PC's own on this device, a phone's: one at
/// its `localhost`, which the phone's views reach through the server's proxy
/// alone (S375), so that no browser of the phone's can.
bool onPcAlone(Uri url, {required bool phone}) => phone && isLoopback(url.host);

/// Where this device opens a web page at [url]: on an iPhone, whose proxy
/// takes names alone, a loopback address's, 127.0.0.1's or [::1]'s, at
/// `localhost`, at the same port and path, which reaches the PC's dev
/// server whichever loopback it binds (S552); else [url] itself. A link
/// opens there from the start, so that its page's address is one, the one
/// its view tells, and the same link finds it again.
Uri addressHere(Uri url) =>
    _onIOS && isLoopback(url.host) && !_isLocalhost(url.host)
    ? url.replace(host: 'localhost')
    : url;

/// Why a web view couldn't reach an address, [type], in words, after the
/// site's name (L256), as "Couldn't open example.com · its address wasn't
/// found"; the view's own [description] for a failure with none of its
/// own.
String reasonOf(WebResourceErrorType type, String description) {
  for (final (types, words) in _reasons) {
    if (types.contains(type)) return words;
  }
  return description.trim().isEmpty ? "it didn't load" : description.trim();
}

final _reasons = [
  ({WebResourceErrorType.HOST_LOOKUP}, "its address wasn't found"),
  (
    {
      WebResourceErrorType.CANNOT_CONNECT_TO_HOST,
      WebResourceErrorType.SERVER_UNREACHABLE,
    },
    'it refused the connection',
  ),
  ({WebResourceErrorType.TIMEOUT}, "it didn't answer in time"),
  ({WebResourceErrorType.NOT_CONNECTED_TO_INTERNET}, "you're not online"),
  (
    {
      WebResourceErrorType.CONNECTION_ABORTED,
      WebResourceErrorType.RESET,
      WebResourceErrorType.NETWORK_CONNECTION_LOST,
    },
    'its connection was lost',
  ),
  (
    {
      WebResourceErrorType.FAILED_SSL_HANDSHAKE,
      WebResourceErrorType.SECURE_CONNECTION_FAILED,
      WebResourceErrorType.SERVER_CERTIFICATE_HAS_BAD_DATE,
      WebResourceErrorType.SERVER_CERTIFICATE_HAS_UNKNOWN_ROOT,
      WebResourceErrorType.SERVER_CERTIFICATE_NOT_YET_VALID,
      WebResourceErrorType.SERVER_CERTIFICATE_UNTRUSTED,
    },
    "its certificate isn't trusted",
  ),
  ({WebResourceErrorType.TOO_MANY_REDIRECTS}, 'it keeps redirecting'),
];

/// What a note says of what it's on, by which a page finds that ([LayerNote]).
typedef NoteSays = ({
  String path,
  String text,
  QuotedWords? words,
  BlockLines? lines,
});

/// A note as the layer follows it: its element, found again by its text
/// first, then its path; a note on [words] in it, by the words first, its
/// place theirs (docs.md, *A note on words*). A note on a file's [lines],
/// as Files' are (A301), is on the block that holds them, found by them
/// alone ([LayerNote.onLines]).
@immutable
class LayerNote {
  const LayerNote({
    required this.id,
    required this.path,
    required this.text,
    this.words,
    this.lines,
    this.called,
  });

  /// [id]'s on a file's [lines].
  const LayerNote.onLines(this.id, BlockLines this.lines, {this.called})
    : path = '',
      text = '',
      words = null;

  final String id;

  /// What a screen reader calls it, after the block it's on, on a page the app
  /// draws, where a tap opens its thread ([PageDoor]; A761); null for one with no
  /// thread to open, as one being written.
  final String? called;
  final String path;
  final String text;
  final QuotedWords? words;
  final BlockLines? lines;

  NoteSays get says => (path: path, text: text, words: words, lines: lines);

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'text': text,
    if (words case final words?) 'words': words.toJson(),
    if (lines case (:final first, :final last)) 'lines': [first, last],
  };

  @override
  bool operator ==(Object other) =>
      other is LayerNote &&
      other.id == id &&
      other.path == path &&
      other.text == text &&
      other.words == words &&
      other.lines == lines &&
      other.called == called;

  @override
  int get hashCode => Object.hash(id, path, text, words, lines, called);
}

/// A question as the layer follows it: the element it decides.
@immutable
class LayerQuestion {
  const LayerQuestion({required this.id, this.on, this.called});

  /// Its decision's id.
  final String id;

  /// As a note's ([LayerNote.called]).
  final String? called;

  /// The element it decides, by its selector.
  final String? on;

  Map<String, Object?> toJson() => {'id': id, 'on': on};

  @override
  bool operator ==(Object other) =>
      other is LayerQuestion &&
      other.id == id &&
      other.on == on &&
      other.called == called;

  @override
  int get hashCode => Object.hash(id, on, called);
}

/// The app's layer on a page as it puts it: each note's element and each
/// question's, whose places it tells, the outlines of what changed since
/// you last looked, by their paths as rendered, and the ring on the element
/// of what you have open, by its path and text: one that comes and goes at
/// once, or, in its [ringMoment], a moment's, which fades in and out
/// (asks/p1 n3); on [ringWords], the words in it marked in its place; on
/// [ringLines], the block that holds them, found by them alone (A301);
/// and, while a sheet stands over the page's foot, room under its end
/// ([under]).
@immutable
class PageLayer {
  const PageLayer({
    this.notes = const [],
    this.questions = const [],
    this.changes = const [],
    this.ring,
    this.ringMoment,
    this.ringWords,
    this.ringLines,
    this.under = 0,
    this.follows = false,
  });

  final List<LayerNote> notes;
  final List<LayerQuestion> questions;
  final List<String> changes;
  final ({String path, String text})? ring;

  /// The moment [ring] stands for, as an option's state rings its
  /// question's element (asks/p1 n3): it fades in and out over motion.md's
  /// short time, each new moment coming in anew, from nothing, whatever
  /// ring stood there before. Null for a ring that comes and goes at once.
  final int? ringMoment;

  /// The words in [ring]'s element that what you have open is on (docs.md,
  /// *A note on words*): they stay marked in the ring's place while it's
  /// open, found again by the words first; null for a whole element.
  final QuotedWords? ringWords;

  /// The lines of a file what you have open is on, as a note of Files' is
  /// (A301): its ring is on the block that holds them, [ring] naming no
  /// element.
  final BlockLines? ringLines;

  /// What [ring] is on, as a note says it; null for none.
  NoteSays? get ringSays => switch (ring) {
    (:final path, :final text) => (
      path: path,
      text: text,
      words: ringWords,
      lines: ringLines,
    ),
    null => null,
  };

  /// The share of the window a sheet stands over at its foot, as the
  /// phone's Files' threads come up in, 0 for none: the page keeps room
  /// as tall under its end, so its end can come above the sheet, as a go
  /// takes a block there (A340).
  final double under;

  /// Whether something in the app follows where [notes] and [questions] are,
  /// as the margin's cards and the line to one do: the page tells that only
  /// meanwhile, all of them at once to begin with ([PagePlaces]; A742).
  final bool follows;

  Map<String, Object?> toJson() => {
    'notes': [for (final note in notes) note.toJson()],
    'questions': [for (final question in questions) question.toJson()],
    'changes': changes,
    'ring': switch (ring) {
      (:final path, :final text) => {
        'path': path,
        'text': text,
        'moment': ringMoment,
        if (ringWords case final words?) 'words': words.toJson(),
        if (ringLines case (:final first, :final last)) 'lines': [first, last],
      },
      null => null,
    },
    if (under > 0) 'under': under,
    if (follows) 'follows': true,
  };

  /// It with something in the app following where [notes] and [questions] are
  /// ([follows]).
  PageLayer followed() => PageLayer(
    notes: notes,
    questions: questions,
    changes: changes,
    ring: ring,
    ringMoment: ringMoment,
    ringWords: ringWords,
    ringLines: ringLines,
    under: under,
    follows: true,
  );

  /// It as another version of a file has it, its notes and its ring on the
  /// lines where [stands] says that theirs are there.
  PageLayer movedAs(BlockLines Function(BlockLines lines) stands) => PageLayer(
    notes: [
      for (final note in notes)
        switch (note.lines) {
          final lines? => LayerNote.onLines(note.id, stands(lines)),
          null => note,
        },
    ],
    questions: questions,
    changes: changes,
    ring: ring,
    ringMoment: ringMoment,
    ringWords: ringWords,
    ringLines: switch (ringLines) {
      final lines? => stands(lines),
      null => null,
    },
    under: under,
    follows: follows,
  );

  @override
  bool operator ==(Object other) =>
      other is PageLayer &&
      listEquals(other.notes, notes) &&
      listEquals(other.questions, questions) &&
      listEquals(other.changes, changes) &&
      other.ring == ring &&
      other.ringMoment == ringMoment &&
      other.ringWords == ringWords &&
      other.ringLines == ringLines &&
      other.under == under &&
      other.follows == follows;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(notes),
    Object.hashAll(questions),
    Object.hashAll(changes),
    ring,
    ringMoment,
    ringWords,
    ringLines,
    under,
    follows,
  );
}

/// What the layer found on the page: each note's place in it by its number,
/// null for one whose element is gone; each question's, null for one whose
/// element the page hasn't, and what that element is called, as a note
/// calls its own; and how many changes it outlined.
@immutable
class LayerFound {
  const LayerFound({
    this.notes = const {},
    this.questions = const {},
    this.questionsOn = const {},
    this.changes = 0,
  });

  /// [json], as the script's `layer` gives it.
  factory LayerFound.fromJson(Map<String, dynamic> json) {
    int? place(Object? value) => switch (value) {
      {'order': final num order} => order.toInt(),
      _ => null,
    };
    final questions = (json['questions'] as Map?) ?? const {};
    return LayerFound(
      notes: {
        for (final MapEntry(:key, :value)
            in ((json['notes'] as Map?) ?? const {}).entries)
          key as String: place(value),
      },
      questions: {
        for (final MapEntry(:key, :value) in questions.entries)
          key as String: place(value),
      },
      questionsOn: {
        for (final MapEntry(:key, :value) in questions.entries)
          if (value case {'tag': final String tag})
            key as String: elementNameOf(
              value['text'] is String ? value['text'] as String : '',
              tag,
            ),
      },
      changes: (json['changes'] as num?)?.toInt() ?? 0,
    );
  }

  final Map<String, int?> notes;
  final Map<String, int?> questions;

  /// What each question's element is called, by its decision's id, for
  /// one the page has.
  final Map<String, String> questionsOn;

  final int changes;
}

/// What every page's view in the panel is, an agent's page's or a site's,
/// whose life its page's life owns (`page_life.dart`): built in the panel, the same view each time
/// it's built again, as it was left; suspended while it's hidden; telling
/// once its renderer went, and once it has painted.
abstract class WebSurface {
  /// The surface itself.
  Widget build(BuildContext context);

  /// Tells once its view's renderer went, as Android ends it under memory
  /// pressure (A93), or as WebKit ends its content process on a Mac (A123).
  Stream<void> get gone;

  /// Completes once the view shows what the page draws now, as after a
  /// scroll, or as a kept view built again paints (L195), each platform by
  /// its own signal ([drawnIn]; L260): on WebView2, once its next frame
  /// lands, or [within] when none comes, as for a page that didn't move;
  /// on Android, once its visual state callback tells; on a Mac, once
  /// WebKit's snapshot after its screen updates comes.
  Future<void> drawn({Duration within = const Duration(milliseconds: 250)});

  /// Whether its view, woken or built again, stands with what it last drew
  /// until it paints, so that no picture of it stands in its place meanwhile
  /// (L195; A812): on WebView2, whose texture stands as the plugin has it, and
  /// on a Mac and an iPhone, which keep what the view drew themselves, and
  /// whose window's own picture holds nothing of it.
  bool get standsAsLeft;

  /// Suspends the page while it is hidden: it runs nothing, and gives back
  /// what memory it can (WebView2's TrySuspend).
  void pause();

  /// Wakes the page as it shows again, or warms, from where [pause] left
  /// it.
  void resume();

  /// Gives the app back the keys its page has, as its chat goes while the page is
  /// still awake: on WebView2, whose window has them apart from the app's own.
  /// Asleep, it has none (A562).
  void leaveKeys();

  /// Has its page draw in [brightness]'s scheme, the app's theme's, as its
  /// `prefers-color-scheme` reads it, rather than the system's
  /// (navigation.md, *Ctrl+Shift+L turns the theme*): on WebView2 through
  /// DevTools' emulated media ([colorSchemeMedia]), which holds through
  /// each page it loads after, a load waiting for it; on Linux, every view's
  /// at once (A485). A Mac's views take
  /// their window's appearance instead, which the window takes from the
  /// app's theme as a whole (`MacAppearance`; A374), and Android's keep the
  /// system's. Once its view is made, for one asked before.
  Future<void> scheme(Brightness brightness);

  /// The one colour its page's document paints behind all it holds, as the
  /// page tells it once it's in, and again as it changes theme ([pageGround]):
  /// what stands behind the view where a panel that grew is wider than the
  /// view has drawn (motion.md, *Side panel*; L765). Null for a page that
  /// paints none, or more than one, and before it tells.
  ValueListenable<Color?> get ground;

  void dispose();
}

/// The colour [told] names, a page's ground as [pageGround] gives it: its
/// red, green and blue; null for none.
Color? _groundOf(Object? told) => switch (told) {
  [final num red, final num green, final num blue] => Color.fromARGB(
    255,
    red.toInt(),
    green.toInt(),
    blue.toInt(),
  ),
  _ => null,
};

/// What DevTools' `Emulation.setEmulatedMedia` takes for a view to draw
/// its pages in [brightness]'s scheme ([WebSurface.scheme]).
Map<String, Object> colorSchemeMedia(Brightness brightness) => {
  'features': [
    {
      'name': 'prefers-color-scheme',
      'value': switch (brightness) {
        Brightness.light => 'light',
        Brightness.dark => 'dark',
      },
    },
  ],
};

/// Has [view] draw its pages in [brightness]'s scheme ([WebSurface.scheme]):
/// on WebView2 and on Linux alone; nothing on a view gone meanwhile.
Future<void> _schemeIn(
  PlatformInAppWebViewController view,
  Brightness brightness,
) async {
  try {
    if (view is LinuxInAppWebViewController) {
      await view.setDarkMode(brightness == Brightness.dark);
    } else if (InAppWebViewPlatform.instance is WindowsInAppWebViewPlatform) {
      await view.callDevToolsProtocolMethod(
        methodName: 'Emulation.setEmulatedMedia',
        parameters: colorSchemeMedia(brightness),
      );
    }
  } on Object {
    // Its view went.
  }
}

/// What shows a page's version and the app's layer on it, in the panel.
abstract class PageSurface implements WebSurface {
  /// The surface itself.
  @override
  Widget build(BuildContext context);

  /// What the page tells, as it comes.
  Stream<PageEvent> get events;

  /// The page's own title, its `<title>`, as its document holds it and the
  /// page's script told it last, never as its view tells it (L286): empty
  /// while it has told none. Each change is told as [PageTitled] (L259).
  String get title;

  /// Tells once its view's renderer went, as Android ends it under memory
  /// pressure (A93), or as WebKit ends its content process on a Mac (A123):
  /// the view shows nothing more, and the page opens again from the
  /// server's copy in another surface.
  @override
  Stream<void> get gone;

  /// Loads [url], and completes once the page's script is ready. Where [url] is
  /// another file that the version of its page keeps, [beside] is the page's own
  /// address: it's shown in the page's place ([PageReady.aside]), and what leads
  /// from it back to the page is told as the page's.
  Future<void> load(Uri url, {Uri? beside});

  /// Whether this page's file is written in Markdown and takes the phone's
  /// text size. Its row can arrive after the document has loaded.
  set markdown(bool value);

  /// Turns note mode on or off: on, a click pins a note.
  Future<void> noting(bool on);

  /// Has a note be on the lines of the block it's on, as Files' notes on a
  /// Markdown file are (A301; [PageNoteClick.lines]), or on its element, as
  /// a page's are.
  Future<void> onLines(bool on);

  /// Tells the page Ctrl is held alone in the window, or not, let go or
  /// gone with another key as a shortcut: held, a click pins a note, as it
  /// does with note mode on.
  Future<void> ctrl(bool held);

  /// The layer's colours, by their names in the script: the app's own.
  Future<void> theme(Map<String, String> colors);

  /// Puts [layer] on the page, in place of the one before.
  Future<LayerFound> layer(PageLayer layer);

  /// Takes the page to [address], as its own links do, then the element at
  /// [path] with [text], or its [words] in it, or the block that holds a
  /// file's [lines] (A301), to the window's middle, or, with the share
  /// [covered] of the window under a sheet at its foot, to the middle of
  /// the room above it. Whether it found it.
  Future<bool> go(
    String? address, {
    String? path,
    String? text,
    QuotedWords? words,
    BlockLines? lines,
    double covered = 0,
  });

  /// Brings the first change outlined to the window's middle.
  Future<void> firstChange();

  /// Follows the element at [path] with [text], or its [words] in it,
  /// telling where it is as it moves ([PageRect]); none stops.
  Future<void> anchor(String? path, {String? text, QuotedWords? words});

  /// The names of the states at [addresses], by the page's tabs for them.
  Future<Map<String, String?>> names(List<String> addresses);

  /// How far down the page is scrolled.
  Future<double> scrollY();

  /// Scrolls the page to [y].
  Future<void> scrollTo(double y);

  /// The block of a file's lines you read, the first in sight, by those lines,
  /// and how far down the window it stands (A625); null for none, and at the
  /// page's very top.
  Future<({BlockLines lines, double at})?> blockRead();

  /// Scrolls the page so that the block that holds a file's [lines], or the
  /// nearest before them, stands [at] down the window; how far down it is then.
  Future<double> standBlock(BlockLines lines, {required double at});

  /// Completes once the view shows what the page draws now, as after
  /// [scrollTo], or as a kept view built again paints (L195).
  @override
  Future<void> drawn({Duration within = const Duration(milliseconds: 250)});

  /// Suspends the page while its chat is away, its view kept: it runs
  /// nothing, and gives back what memory it can (WebView2's TrySuspend), as
  /// a site's does (L192).
  @override
  void pause();

  /// Wakes the page as its chat shows again, or warms, from where [pause]
  /// left it.
  @override
  void resume();

  /// Scrolls the page itself [by] its pixels down, whatever is under the
  /// pointer: easing it in as Edge eases a wheel's notch when it [glides],
  /// or at once, as fingers on a touchpad move it (L95).
  Future<void> scrollDown(double by, {required bool glides});

  /// Flies the page on [by] its pixels down, [speed] a second as it begins,
  /// slowing as the app's own scrolls do, as a drag over the app's margin that
  /// moved it is let go (A694): until [land], another scroll of the app's, or
  /// the page's own next touch, wheel or key.
  Future<void> flyOn(double by, {required double speed});

  /// Stands the page where [flyOn] has taken it, as a finger comes down.
  Future<void> land();

  /// Turns the page's wheel by [scrollDelta], as Flutter's embedder made it
  /// of a notch in a window at [ratio] pixels a point, from over the app's
  /// margin beside the page: its view is handed the turn at [at], the
  /// page's own place nearest the pointer, in the view's points, and
  /// scrolls and eases it as it does the page's own wheel, as far and over
  /// the same time (L371). A view with no host for it, away from Windows,
  /// eases it in as [scrollDown] does.
  Future<void> wheel(
    Offset scrollDelta, {
    required Offset at,
    required double ratio,
  });

  /// Shows the page's own scrollbar, or hides it while the app draws one
  /// beside its margin (L95).
  Future<void> ownBar(bool shows);

  /// Has its view take Ctrl+Enter from the page, while your notes wait on
  /// it, or leave it to the page (navigation.md, *Keys for what's used
  /// most*; L355): taken, the page never sees it, and each press is told as
  /// [PageSendKey], read from the key itself. Even with [takes], it leaves
  /// it to the page while one of the page's fields has the cursor, as the
  /// page's script tells, since a box keeps Ctrl+Enter. On WebView2 and a
  /// Mac's WKWebView, as its [sendKeyHost] reads the key, ⌘+Enter there
  /// (L356): another view leaves it to the page.
  Future<void> sendKey(bool takes);

  @override
  void dispose();
}

/// Where a web page by its address is, as its own links take it, and
/// whether its view can go back and forward from there (L52); its title
/// and the site's icon, once it tells them, for its head (L105).
@immutable
final class SiteAt {
  const SiteAt({
    required this.url,
    this.canBack = false,
    this.canForward = false,
    this.title = '',
    this.icon,
  });

  final Uri url;
  final bool canBack;
  final bool canForward;

  /// The page's title, empty while it has told none.
  final String title;

  /// Where the site's icon is, null while the page hasn't said.
  final Uri? icon;

  @override
  bool operator ==(Object other) =>
      other is SiteAt &&
      other.url == url &&
      other.canBack == canBack &&
      other.canForward == canForward &&
      other.title == title &&
      other.icon == icon;

  @override
  int get hashCode => Object.hash(url, canBack, canForward, title, icon);
}

/// How a site's page, or a page of Ruddr's, asks the app to open a link
/// elsewhere than in its own view (live.md, *Round 2: the head beside the
/// page*).
enum LinkWay {
  /// A middle click on it: a new tab behind the one on screen.
  behind,

  /// A window the page asked for, as a link to `_blank` or `window.open`
  /// ask: a new tab in front, never in place; or, with no window, a click on
  /// a link of a page of Ruddr's, whose view never leaves it (A727): the tab
  /// at that address, else a new one, in front.
  front,

  /// Shift+click on it: a Glance over the panel.
  glance,
}

/// A link a page asks the app to open [way], at [url]: of a click on it,
/// told by the keys' lines once the page left the click
/// ([handedKeys]); of a window the page asked for, the [window] its view
/// stands ready to become ([PageWeb.site]).
@immutable
final class SiteLink {
  const SiteLink(this.url, this.way, {this.window});

  final Uri url;
  final LinkWay way;

  /// The window the page asked for, which a new view becomes; null for a
  /// click.
  final int? window;

  @override
  bool operator ==(Object other) =>
      other is SiteLink &&
      other.url == url &&
      other.way == way &&
      other.window == window;

  @override
  int get hashCode => Object.hash(url, way, window);

  @override
  String toString() => 'SiteLink($url, ${way.name})';
}

/// A key the window answers, pressed while a page's own view has the focus,
/// which hands it on ([handedKeys]): a live page's head's (live.md, *Its
/// head*), Ctrl+L for its address and Ctrl+W to close it; and those that
/// reach the app from inside any page's view (navigation.md, *Doors, menus
/// and keys*, rule 5): Ctrl+T for a new page (L119, A109), Escape once the
/// page leaves it, Ctrl+Shift+N for a note, Ctrl+N for a new chat, Ctrl+K to
/// find a chat, once a site leaves it (small-r7/p2), F2 to rename, Ctrl+1 to
/// 3 for the chat's doors, Ctrl+Shift+L for the theme's next (navigation.md,
/// *Ctrl+Shift+L turns the theme*), and Ctrl+/ for Keys (navigation.md,
/// *Ctrl+/ opens Keys*). The site's own view takes Alt+←, Alt+→ and Ctrl+R
/// itself, and a page keeps Ctrl+F, and Ctrl+Enter: none of these is Send notes, which no page's
/// script may raise (A205), and which the view reads from the key itself
/// ([PageSendKey]; L355).
enum SiteKey {
  address('l'),
  close('w'),
  newPage('t'),
  escape('escape'),
  newNote('note'),
  newChat('n'),
  findChat('k'),
  terminal('terminal'),
  newTerminal('new terminal'),
  rename('f2'),
  pages('1'),
  decisions('2'),
  threads('3'),
  codeDoor('4'),
  theme('theme'),
  olderChat('ctrl tab'),
  newerChat('ctrl shift tab'),
  keys('/'),

  /// Ctrl pressed anew in the page, handed before the first Tab it holds
  /// ([handedKeys]): a walk through the chats opened whose Ctrl the window
  /// never heard let go ends (A370).
  ctrlDown('ctrl down');

  const SiteKey(this.code);

  /// What the page's script hands the app for it.
  final String code;

  /// The key the page's script handed the app as [code]; null for none.
  static SiteKey? of(Object? code) =>
      values.where((key) => key.code == code).firstOrNull;
}

/// What shows a web page by its address in the panel (decisions.md, *Any
/// page by its address*): the site's own page, its own ways working, its
/// links going on in it, with none of the app's layer; a browser's back,
/// forward and reload. It lasts while it is hidden, its view kept for the
/// next time it shows, suspended (live.md, *Awake within limits*; L105).
abstract class SiteSurface implements WebSurface {
  /// The surface itself: the same view each time it is built again, as it
  /// was left.
  @override
  Widget build(BuildContext context);

  /// Where the page is, whether it can go back and forward, and its title
  /// and icon, each time any of them changes.
  Stream<SiteAt> get events;

  /// The head's keys, as they are pressed in the page.
  Stream<SiteKey> get keys;

  /// The links the page asks to open elsewhere than in its view, as they
  /// come: a middle click, Shift+click, or a window it asks for (live.md,
  /// *Round 2*).
  Stream<SiteLink> get links;

  /// Why its page didn't load, as its main frame failed to reach its
  /// address, each time one does; null as its next page starts loading
  /// (L256). A page the site answers with an error of its own, as its 404,
  /// is its own page, and shows.
  Stream<LoadFailed?> get failures;

  /// Tells once its view's renderer went, as Android ends it under memory
  /// pressure (A93), or as WebKit ends its content process on a Mac (A123):
  /// the view shows nothing more, and the page falls asleep in its place.
  @override
  Stream<void> get gone;

  /// Suspends the page while it is hidden: it runs nothing, and gives back
  /// what memory it can (WebView2's TrySuspend).
  @override
  void pause();

  /// Wakes the page as it shows again, from where [pause] left it.
  @override
  void resume();

  /// Loads [url].
  Future<void> load(Uri url);

  /// Goes back to the page before, as a browser's Back does.
  Future<void> back();

  /// Goes forward to the page Back left, as a browser's Forward does.
  Future<void> forward();

  /// Loads the page again.
  Future<void> reload();

  @override
  void dispose();
}

/// The web side of pages: where each version is served, a surface to show
/// one, a surface to show a web page by its address, and a version
/// rendered off the window.
abstract class PageWeb {
  /// Serves page [page] as one place opens it, until that lets it go
  /// ([PageRoot.drop]): each version of it, as the server keeps it. Opened in
  /// two places, it's served to each apart.
  PageRoot pageRoot(PageId page);

  /// Serves the Markdown file at [path] of [worktree] of [project] as
  /// Files reads it, as its page (A269; docs.md, *A Markdown file in
  /// Files*), until its root is let go ([PageRoot.drop]): each version
  /// of it, `<path>.html`, as [drawn] gives that version's drawing, the
  /// server's of the text Files read as it (S433), the same at each load;
  /// beside it, the files it loads by a relative address, read from the
  /// worktree.
  PageRoot fileRoot(
    ProjectId project,
    String worktree,
    String path, {
    required String? Function(int version) drawn,
  });

  /// Why the app's server couldn't serve the file at [url] the last time it
  /// was asked, in what the server said, as [Refused] or a timeout; null
  /// once it served it, or for none it failed (L256).
  Object? whyFailed(Uri url);

  /// A new surface, which the panel shows while it holds a page.
  PageSurface surface();

  /// A new surface for a web page by its address, kept while the page is
  /// awake, which the panel shows while it holds it (L105); or, with
  /// [window], the window a site's page asked for ([SiteLink.window]),
  /// which its view becomes as it's first built, the page that asked
  /// loading it, so that it takes no [SiteSurface.load].
  SiteSurface site({int? window});

  /// The page at [url] as rendered, its own script run, off the window.
  Future<List<RenderedElement>> render(Uri url);

  /// Stops the timers of every web page the app holds, as while it is in
  /// the background, or, [running], lets them run again (A93): on Android,
  /// where a hidden page's script runs on, and its timers stop only as one
  /// with every other view's. WebView2 suspends each hidden page whole.
  void timers({required bool running});

  /// Makes ready, as the app starts, what its first page would otherwise
  /// wait for (chat/p1 B): WebView2's environment on Windows, so that a
  /// run's first page opens as fast as the next, and WebKit on Linux
  /// (A485); nothing elsewhere.
  void warm();

  /// Has every web view of the phone's reach localhost through [proxy],
  /// the server's (S375; SPEC §14), so that a desktop's localhost link
  /// opens the desktop's page, at its own address; or, with none, the
  /// phone's own localhost again. Told once the server's readings say
  /// which, and at each change: a site's load of a loopback address waits
  /// until then, and until Android took it, never reaching the phone's own
  /// localhost by its timing. On Android and on an iPhone (S552); nothing
  /// on a desktop, whose localhost is its own.
  void localhost(LocalhostProxy? proxy);

  void dispose();
}

/// Where the server's proxy for the phone's localhost links listens (S375;
/// SPEC §14): the server's own host, at the port its readings name.
typedef LocalhostProxy = ({String host, int port});

/// The server's proxy the phone's web views reach localhost through
/// (S375): at its host ([localhostHostProvider]) and the port its readings
/// name; none while they name none, and for a window whose server is this
/// machine's, whose localhost the server shares. Loading until the
/// server's first reading says which.
final localhostProxyProvider = Provider<AsyncValue<LocalhostProxy?>>((ref) {
  final host = ref.watch(localhostHostProvider);
  if (host == null) return const AsyncData(null);
  final (:read, :port) = ref.watch(
    machineProvider.select(
      (machine) => (read: machine.hasValue, port: machine.value?.proxyPort),
    ),
  );
  if (!read) return const AsyncLoading();
  return AsyncData(port == null ? null : (host: host, port: port));
});

/// The host of the server's proxy for the phone's localhost links, which
/// listens on the tailnet alone (SPEC §14): the build's server's, as it
/// names it ([serverAddressProvider]), unless the app says otherwise
/// ([localhostHostOf]); none where the window doesn't know it.
final localhostHostProvider = Provider<String?>(
  (ref) => ref.watch(serverAddressProvider)?.host,
);

/// Where the phone's web views send localhost when the PC it keeps has no
/// way in on the tailnet: a name that never resolves (RFC 6761's
/// `.invalid`), so that a localhost link is out of reach, as when the
/// tailnet is down (the coordinator's ruling on A314, round 4).
const noTailnetHost = 'no-tailnet.invalid';

/// The host of the server's proxy for [localhostHostProvider] (the
/// coordinator's ruling on A314, round 4): none for this machine's [local]
/// server, whose localhost the window shares; for a phone that keeps its
/// PC, the PC's way in on the tailnet, read again as a pairing or the
/// machine's info changes the PC [kept], or [noTailnetHost] for a PC with
/// none; else, as for a phone paired before A314, the host the build
/// names, [built]'s. Never where the phone's calls go now: the Wi-Fi's has
/// no proxy.
String? localhostHostOf(
  Ref ref, {
  LocalServer? local,
  ValueListenable<PairedPc?>? kept,
  Uri? built,
}) {
  if (local != null) return null;
  if (kept != null) {
    void changed() => ref.invalidateSelf();
    kept.addListener(changed);
    ref.onDispose(() => kept.removeListener(changed));
  }
  return switch (kept?.value) {
    final pc? =>
      pc.addresses
              .where((address) => onTailscale(Uri(host: address)))
              .firstOrNull ??
          noTailnetHost,
    null => built?.host,
  };
}

/// The web side of pages the window uses: WebView2 on Windows, and each
/// version served from the server's copy.
final pageWebProvider = Provider<PageWeb>((ref) {
  final web = WebPageWeb(
    ref.watch(backendProvider),
    linux: ref.watch(linuxWebKitProvider),
    opensWindows: ref.watch(webShutProvider) == null,
  );
  ref.onDispose(web.dispose);
  return web;
});

/// The realm the server's proxy names as it asks a web view for its key
/// (S375; its LocalProxy.realm).
const _proxyRealm = 'Ruddr';

/// Pages on WebView2 through flutter_inappwebview (SPEC D9): served over
/// 127.0.0.1, from the server's copy of each version, with WebView2's data in
/// the app's own folder, its environment made once, as the app starts ([warm]).
///
/// What it serves is its own views' alone (A740): each page as it opens, and
/// each Markdown file of Files', is served at a port of its own ([_Root]), so
/// that to its browser each is a site apart, whose storage, caches and workers
/// no other reaches; and under a word of its own, so that nobody finds it who
/// wasn't given its address, as another account of the computer, or who asks
/// at another name, as a site whose own name leads here.
class WebPageWeb implements PageWeb {
  WebPageWeb(
    this.backend, {
    bool? windows,
    this.linux,
    this.opensWindows = true,
  }) : windows = windows ?? Platform.isWindows;

  final Backend backend;

  /// Whether a window a page asks for has a view to become: not where the app
  /// opens no web page, as in the demo.
  final bool opensWindows;

  /// Whether it runs on Windows, where its pages take WebView2's
  /// environment: as the app runs, unless a test says.
  final bool windows;

  /// The WebKit its pages draw with on Linux (A485); null on every other
  /// system.
  final LinuxWebKit? linux;

  /// How many times WebView2 is asked for the environment before it stands
  /// refused, and how long apart (S415): about 20 seconds in all.
  static const environmentTries = 40;
  static const environmentAgain = Duration(milliseconds: 500);

  Future<PlatformWebViewEnvironment?>? _environment;

  /// One render at a time, as each takes its own renderer.
  Future<void> _rendering = Future.value();

  /// Why each address it failed to serve last failed, by its path.
  final _whys = <String, Object>{};

  @override
  Object? whyFailed(Uri url) => _whys[url.path];

  /// What it serves now, each at a port of its own, until it's let go.
  final _roots = <_Root>{};

  /// The number of the next Markdown file it serves, as its addresses carry.
  var _nextFile = 0;

  /// The ports it served at in this run. None is taken twice: its browser would
  /// take the page there for the one before, with all that one kept.
  final _ports = <int>{};

  @override
  PageRoot pageRoot(PageId page) => _opens(_AgentPageRoot(this, page));

  @override
  PageRoot fileRoot(
    ProjectId project,
    String worktree,
    String path, {
    required String? Function(int version) drawn,
  }) => _opens(_FileRoot(this, _nextFile++, project, worktree, path, drawn));

  _Root _opens(_Root root) {
    _roots.add(root);
    return root;
  }

  /// [file]'s path, each of its parts encoded for an address.
  static String _encoded(String file) => [
    for (final part in file.split('/'))
      if (part.isNotEmpty) Uri.encodeComponent(part),
  ].join('/');

  /// A server of 127.0.0.1's at a free port, one it didn't serve at before.
  Future<HttpServer> _bind() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    if (_ports.add(server.port)) return server;
    try {
      // While it holds that one, the next is another.
      return await _bind();
    } finally {
      await server.close(force: true);
    }
  }

  /// One of [_roots] serves at its port from now on, or no more: its page stays
  /// the phone's own, off the server's proxy, before it first loads (S375;
  /// [localhost]). An iPhone's proxy takes no address, so it has nothing to be
  /// told.
  Future<void> _portsMoved() async {
    if (_onAndroid && _proxy != null && !_disposed) await _overrideProxy();
  }

  /// Answers [request], asked at [root]'s port, for `<name>/v<version>/<path>`
  /// under its word: with the file of that version, as [root] has it
  /// ([_Root.answers]), and with the kit the server serves (S208) and the app's
  /// own letters ([answerKit]; A633), which each finds under its own word; or
  /// 404, as anything at no address it gave, by its host or its word.
  Future<void> _answer(HttpRequest request, _Root root) async {
    final response = request.response;
    try {
      final under = '/${root.word}';
      if (request.headers.value(HttpHeaders.hostHeader) != root.host ||
          !request.uri.path.startsWith('$under/')) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      if (await answerKit(
        request,
        root: under,
        kit: backend.pageKit,
        letters: _letters,
      )) {
        return;
      }
      final segments = request.uri.pathSegments.sublist(1);
      final version = segments.length > 1 && segments[1].startsWith('v')
          ? int.tryParse(segments[1].substring(1))
          : null;
      final path = segments.length > 2 ? segments.skip(2).join('/') : '';
      if (request.method != 'GET' ||
          segments.first != root.name ||
          version == null ||
          path.isEmpty ||
          segments.contains('..')) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      await root.answers(request, version, path, under: under);
      _whys.remove(request.uri.path);
    } on Refused catch (refused) {
      _whys[request.uri.path] = refused;
      response.statusCode = refused.passes
          ? HttpStatus.serviceUnavailable
          : HttpStatus.notFound;
    } catch (error) {
      _whys[request.uri.path] = error;
      response.statusCode = HttpStatus.badGateway;
    } finally {
      await response.close();
    }
  }

  /// The app's letters in [file], under its `assets/fonts/`.
  static Future<List<int>> _letters(String file) async =>
      Uint8List.sublistView(await rootBundle.load('assets/fonts/$file'));

  /// WebView2's environment, its data in the app's own folder
  /// ([windowsKeepsIn]), made once and taken by every page after; on Linux,
  /// WebKit's, which comes once its sandbox holds ([LinuxWebKit.environment]);
  /// none away from both.
  ///
  /// It checks spelling in English, the app's own language, which its own
  /// menus and what it tells sites take too, at every start, a profile made
  /// in another language's included (pages/p6 A). WebView2 checks in one
  /// language alone, the first it tells sites, whatever Windows lists: its
  /// environment's language, else Windows' display language (S415's probe,
  /// WebView2 158).
  ///
  /// WebView2 refuses an environment while another run's holds the same
  /// folder with other settings, as the run before an update does as
  /// Reopen starts this one, until it quits: so it's asked again,
  /// [environmentTries] times, [environmentAgain] apart. One it refused each
  /// time isn't kept, and the next page asks again.
  Future<PlatformWebViewEnvironment?> environment() => _environment ??=
      linux?.environment ?? (windows ? _made() : Future.value());

  Future<PlatformWebViewEnvironment?> _made() async {
    for (var tried = 1; ; tried++) {
      try {
        return await PlatformWebViewEnvironment.static().create(
          settings: WebViewEnvironmentSettings(
            userDataFolder: [
              windowsKeepsIn(
                    Platform.environment['LOCALAPPDATA'],
                    WindowsPackage.here,
                  ) ??
                  Directory.systemTemp.path,
              'ruddr',
              'webview2',
            ].join(r'\'),
            language: 'en-US',
          ),
        );
      } on Object {
        if (tried == environmentTries) {
          _environment = null;
          rethrow;
        }
      }
      await Future<void>.delayed(environmentAgain);
    }
  }

  /// Makes WebView2's environment now, on Windows: its 321 to 439 ms and
  /// its 185 MB come as the app starts rather than with its first page
  /// (chat/p1 B). One that can't be made fails each page as it would have.
  /// On Linux, tries a page's sandbox, and starts WebKit where it holds
  /// ([LinuxWebKit.tried]; A485).
  @override
  void warm() {
    if (linux case final linux?) {
      unawaited(linux.tried());
      return;
    }
    unawaited(environment().then<void>((_) {}, onError: (Object _) {}));
  }

  @override
  PageSurface surface() =>
      _WebSurface(environment(), _keyFor, _keeps, opensWindows: opensWindows);

  /// Whether the file the app would serve at [url] is there to serve: one a
  /// page's version keeps, as it keeps what its page loads and none it only
  /// links to; false once the server says it isn't. A file beside one of
  /// Files' is read as its view loads it.
  Future<bool> _keeps(Uri url) async {
    if (url.pathSegments case [
      _,
      final page,
      final version,
      ...final path,
    ] when page.startsWith('p') && version.startsWith('v')) {
      final id = int.tryParse(page.substring(1));
      final number = int.tryParse(version.substring(1));
      if (id == null || number == null || path.isEmpty) return false;
      try {
        await backend.agentPageFile(PageId(id), number, path.join('/'));
      } on Refused catch (refused) {
        return refused.passes;
      } on Object {
        // Its view says why it couldn't, as of any load.
      }
    }
    return true;
  }

  /// On WebView2 too, with its data in the same folder, so that a site's
  /// sign-in stays for the next time.
  @override
  SiteSurface site({int? window}) =>
      _WebSite(environment(), _keyFor, _routed, window);

  @override
  Future<List<RenderedElement>> render(Uri url) {
    final rendered = _rendering.then((_) => _render(url));
    _rendering = rendered.then<void>((_) {}, onError: (_) {});
    return rendered;
  }

  Future<List<RenderedElement>> _render(Uri url) async {
    final ready = Completer<void>();
    // Its renderer gone, as Android ends it or WebKit on a Mac, the render
    // fails, and the app runs on (A93, A123).
    final gone = Completer<void>();
    final headless = PlatformHeadlessInAppWebView(
      PlatformHeadlessInAppWebViewCreationParams(
        webViewEnvironment: await environment(),
        initialSize: const Size(1280, 800),
        initialUrlRequest: URLRequest(url: WebUri.uri(url)),
        initialUserScripts: UnmodifiableListView([
          UserScript(
            source: pageScript,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          ),
        ]),
        onWebViewCreated: (controller) {
          final handlers = renderHandlers(() {
            if (!ready.isCompleted) ready.complete();
          });
          for (final MapEntry(:key, :value) in handlers.entries) {
            (controller as PlatformInAppWebViewController).addJavaScriptHandler(
              handlerName: key,
              callback: value,
            );
          }
        },
        onRenderProcessGone: (_, _) {
          if (!gone.isCompleted) gone.complete();
        },
        onWebContentProcessDidTerminate: (_) {
          if (!gone.isCompleted) gone.complete();
        },
      ),
    );
    try {
      await headless.run();
      await Future.any([
        ready.future,
        gone.future,
      ]).timeout(const Duration(seconds: 30));
      if (gone.isCompleted) throw StateError('its renderer went');
      final json = await headless.webViewController!.evaluateJavascript(
        source: 'JSON.stringify(__ruddr.rendered())',
      );
      return [
        for (final element in jsonDecode(json as String) as List)
          RenderedElement.fromJson(element as List<dynamic>),
      ];
    } finally {
      await headless.dispose();
    }
  }

  /// The server's proxy the phone's web views reach localhost through, as
  /// last set ([localhost]); none while they reach their own.
  LocalhostProxy? _proxy;

  /// Each change of the proxy the web views go through, in turn: one set
  /// after another never lands before it.
  Future<void> _proxying = Future.value();

  /// Completes once the app told whether the server has a proxy
  /// ([localhost]).
  final _told = Completer<void>();

  /// The paired token an iPhone's views give [_proxy] as it asks for a
  /// key, as last set with it (S552): iOS keeps it beside the proxy, where
  /// Android's views answer each ask ([_keyFor]).
  String? _proxyToken;

  /// Whether an iPhone's views took [_proxy] as last set: false below iOS
  /// 17, which takes none, as when the runner couldn't set it; null for
  /// none set (S552).
  bool? _proxyTaken;

  /// Through the plugin's proxy override on Android, as the app forks it,
  /// and the runner's own channel on an iPhone (S552), which every web view
  /// of the app takes ([_overrideProxy]); nothing on a desktop.
  @override
  void localhost(LocalhostProxy? proxy) {
    if (!_onPhone) return;
    _goThrough(proxy);
    if (!_told.isCompleted) _told.complete();
  }

  /// Has every web view go through [proxy], and an iPhone's give it the
  /// paired token as it stands, once for each change of either.
  void _goThrough(LocalhostProxy? proxy) {
    final token = _onIOS && proxy != null ? backend.pairedToken : null;
    if (proxy == _proxy && token == _proxyToken) return;
    _proxy = proxy;
    _proxyToken = token;
    unawaited(_overrideProxy());
  }

  /// Where a site's load of [url] goes, once it goes where it should: at
  /// once [url] itself, for any host but loopback's, and on a desktop; for
  /// loopback's on the phone, once the app told whether the server has a
  /// proxy ([localhost]) and the phone took what it told, as Android routes
  /// by a new override only once it says it took it (AndroidX's
  /// ProxyController).
  ///
  /// An iPhone's load of a loopback address goes to `localhost`
  /// ([addressHere]; S552), as one you type does; but the app's own pages,
  /// on the phone's 127.0.0.1, stay where they are. Below iOS 17, which
  /// takes no proxy, a loopback load goes nowhere, null, rather than to the
  /// phone's own localhost. With no proxy, the phone's own localhost it is.
  /// So does every move an iPhone's page makes by itself ([_WebView.onMove]).
  Future<Uri?> _routed(Uri url) async {
    if (!_onPhone || !isLoopback(url.host)) return url;
    if (_onIOS && _isOwnPage(url)) return url;
    await _told.future;
    // Paired again at the same address, the PC tells no new proxy, and
    // takes the new token alone.
    if (_onIOS) _goThrough(_proxy);
    await _proxying;
    if (!_onIOS || _proxy == null) return url;
    return _proxyTaken == true ? addressHere(url) : null;
  }

  /// Whether [url] is one of the app's own pages, which it serves on the
  /// phone's own 127.0.0.1 ([_roots]).
  bool _isOwnPage(Uri url) =>
      url.host == InternetAddress.loopbackIPv4.address &&
      _roots.any((root) => root.port == url.port);

  /// The runner's own channel on an iPhone, through which every web view
  /// of the app takes the server's proxy (S552;
  /// ios/Runner/LocalhostProxy.swift).
  static const _iPhoneProxy = MethodChannel('ruddr/localhost_proxy');

  /// Has every web view go through [_proxy] as it stands now, after the
  /// change before it: only loopback's hosts, as `localhost` and
  /// `127.0.0.1`, go to the server's proxy, and every other host goes
  /// direct, as before, and so do the app's own pages, each while it serves it
  /// on the phone's own 127.0.0.1 ([_roots]). The bypass rules are
  /// Chromium's, the last that matches deciding: every host, `*`, but
  /// loopback's, but the pages' ports. With no proxy, it takes the
  /// override off. A web view that can't take one keeps its own localhost.
  Future<void> _overrideProxy() => _proxying = _proxying
      .then((_) async {
        if (_onIOS) return _overrideIPhoneProxy();
        final proxy = _proxy;
        final override = PlatformProxyController(
          const PlatformProxyControllerCreationParams(),
        );
        if (proxy == null) return override.clearProxyOverride();
        await override.setProxyOverride(
          settings: ProxySettings(
            proxyRules: [ProxyRule(url: 'http://${proxy.host}:${proxy.port}')],
            bypassRules: [
              '*',
              '<-loopback>',
              for (final root in _roots)
                if (root.port case final port?) '127.0.0.1:$port',
            ],
          ),
        );
      })
      .catchError((Object _) {});

  /// Has every web view of an iPhone go through [_proxy] as it stands now,
  /// for `localhost` and the names under it, with [_proxyToken] for its ask
  /// (S552), or reach the phone's own localhost again with none; and keeps
  /// whether iOS took it ([_proxyTaken]), false for one the runner
  /// couldn't set.
  Future<void> _overrideIPhoneProxy() async {
    final proxy = _proxy;
    try {
      if (proxy == null) {
        _proxyTaken = null;
        await _iPhoneProxy.invokeMethod<bool>('clear');
        return;
      }
      _proxyTaken = await _iPhoneProxy.invokeMethod<bool>('set', {
        'host': proxy.host,
        'port': proxy.port,
        'token': _proxyToken,
      });
    } on Object {
      if (proxy != null) _proxyTaken = false;
    }
  }

  /// The paired token, as the key the server's proxy asks a phone's web
  /// view for (S375): only for the proxy's own ask, at its host and in its
  /// realm, once in a row, as the plugin counts the asks since the view's
  /// page last loaded or failed, so that a token it refused isn't sent
  /// again and again; none to give without one. Null for another's ask, as
  /// a site's own sign-in, which the view answers as it did.
  HttpAuthResponse? _keyFor(HttpAuthenticationChallenge challenge) {
    final proxy = _proxy;
    final space = challenge.protectionSpace;
    if (proxy == null ||
        space.host != proxy.host ||
        space.realm != _proxyRealm) {
      return null;
    }
    final token = backend.pairedToken;
    if (token == null || challenge.previousFailureCount > 1) {
      return HttpAuthResponse(action: HttpAuthResponseAction.CANCEL);
    }
    return HttpAuthResponse(
      username: 'ruddr',
      password: token,
      action: HttpAuthResponseAction.PROCEED,
    );
  }

  /// Through the plugin on Android, as the app forks it; nothing
  /// elsewhere.
  @override
  void timers({required bool running}) {
    if (!_onAndroid) return;
    final web = AndroidInAppWebViewController.static();
    unawaited(
      (running ? web.resumeAllTimers() : web.pauseAllTimers()).catchError(
        (Object _) {},
      ),
    );
  }

  var _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    for (final root in [..._roots]) {
      unawaited(root.drop());
    }
  }
}

/// The handlers a render off the window gives the page: [ready] on its
/// script's `ruddrReady`, and one that does nothing for every other
/// message the script sends, read from the script itself, so that each has
/// one that answers it (L41's runs).
Map<String, JavaScriptHandlerCallback> renderHandlers(void Function() ready) =>
    {
      for (final name in pageScriptSends) name: (_) => null,
      'ruddrReady': (_) {
        ready();
        return null;
      },
    };

/// Where the page's notes and questions stand, told on as the frame that
/// shows them lands, not ahead of it (L177): the page tells its places at
/// each of its own frames, and WebView2 hands the app the frame that shows
/// them later, every other frame of the page at times, more often beside a
/// heavy drawing, so that the margin's cards, following the places, ran
/// ahead of the page as it shows. Each frame that lands tells on the
/// latest places held; places held [longest] with no frame, which nothing
/// the page shows changed with, are told on then.
class PlacesOnFrames {
  PlacesOnFrames(this._tell);

  /// How long places wait for their frame: three of a 60 Hz screen's.
  static const longest = Duration(milliseconds: 50);

  final void Function(PagePlaces places) _tell;
  PagePlaces? _held;
  Timer? _waiting;

  /// The page told [places]: they wait for the next frame.
  void place(PagePlaces places) {
    _held = places;
    _waiting ??= Timer(longest, _release);
  }

  /// A frame of the page landed: the latest places held go with it.
  void frame() => _release();

  void _release() {
    _waiting?.cancel();
    _waiting = null;
    final held = _held;
    _held = null;
    if (held != null) _tell(held);
  }

  /// Drops what it holds, as what tells later than it goes on at once, or as
  /// the page goes.
  void drop() {
    _waiting?.cancel();
    _waiting = null;
    _held = null;
  }
}

/// A load's wait for its page's script to say it's ready, which fails once
/// it took too long. Its time runs only while the page has a build in the
/// window: a page away is suspended, so the wait stands still there, and
/// goes on from where it was (A436).
class _ReadyWait {
  static const _longest = Duration(seconds: 30);

  final _done = Completer<void>();
  final _passed = clock.stopwatch();
  Timer? _rest;

  /// Completes once its script is ready, or fails as its load did.
  Future<void> get done => _done.future;

  /// Runs its time while the page is [inWindow], else has it stand still.
  void run({required bool inWindow}) {
    if (_done.isCompleted || inWindow == _passed.isRunning) return;
    if (inWindow) {
      _passed.start();
      _rest = Timer(
        _longest - _passed.elapsed,
        () => fail(TimeoutException('no word from its script', _longest)),
      );
    } else {
      _passed.stop();
      _rest?.cancel();
    }
  }

  /// Its script is ready.
  void ready() {
    _rest?.cancel();
    if (!_done.isCompleted) _done.complete();
  }

  /// Its load failed, as [error] says, whether or not it waits here yet.
  void fail(Object error) {
    _rest?.cancel();
    if (_done.isCompleted) return;
    _done
      ..future.ignore()
      ..completeError(error);
  }
}

/// WebView2's environment as a view waits for it: once it came, what's built in
/// it is in the first frame of each build (A812), where a [FutureBuilder] draws
/// one without, however long its future is done.
class _InEnvironment {
  _InEnvironment(this._comes) {
    unawaited(
      _comes.then(
        (environment) => _comes = SynchronousFuture(environment),
        onError: (Object _) => null,
      ),
    );
  }

  Future<PlatformWebViewEnvironment?> _comes;

  /// [view] in it. None at all while it comes, nor once it was refused: a view
  /// of no environment would take WebView2's own, outside the app's folder and
  /// its sign-ins (S415).
  Widget build(Widget Function(PlatformWebViewEnvironment? environment) view) =>
      FutureBuilder(
        future: _comes,
        builder: (_, environment) =>
            environment.connectionState != ConnectionState.done ||
                environment.hasError
            ? const SizedBox.expand()
            : view(environment.data),
      );
}

/// A page on WebView2, its script in the page's world. Its view is kept
/// alive from one build to the next, as a site's is, through the plugin's
/// InAppWebViewKeepAlive, so that a pane that takes it after another shows
/// the page as that one left it, and goes as the surface does (L192).
class _WebSurface implements PageSurface {
  _WebSurface(
    Future<PlatformWebViewEnvironment?> environment,
    this._proxyKey,
    this._keeps, {
    required this.opensWindows,
  }) : _environment = _InEnvironment(environment);

  final _InEnvironment _environment;

  /// What its view answers the server's proxy with ([WebPageWeb._keyFor]).
  final ProxyKey _proxyKey;

  /// Whether a file beside its page is one to go to ([WebPageWeb._keeps]).
  final Future<bool> Function(Uri url) _keeps;

  /// Whether a window its page asks for has a view to become
  /// ([WebPageWeb.opensWindows]).
  final bool opensWindows;

  final _events = StreamController<PageEvent>.broadcast();
  final _gone = StreamController<void>.broadcast();
  final _keepAlive = InAppWebViewKeepAlive();

  /// The view's controller as it was last built, and once a build with one
  /// is in the window, which each thing the app asks of its page waits for
  /// ([_controller]). A controller speaks no more once its build goes, while
  /// the page of a view kept alive still tells the app what has it ask for
  /// more, as that its script is ready (A422).
  PlatformInAppWebViewController? _view;
  var _standing = Completer<void>();

  /// How many of its builds are in the window, which its view goes with
  /// once it is disposed.
  var _built = 0;
  var _paused = false;
  var _disposed = false;

  /// The last load's wait for its page's script.
  _ReadyWait? _ready;

  /// The phone document's own address, without its fragment. Links
  /// followed in the view can lead to a different page.
  Uri? _document;
  bool _markdown = false;
  double _textScale = 1;

  @override
  set markdown(bool value) {
    if (value == _markdown) return;
    _markdown = value;
    _scaleMarkdown(clear: !value).ignore();
  }

  void _textScaleChanged(double scale) {
    if (scale == _textScale) return;
    _textScale = scale;
    _scaleMarkdown().ignore();
  }

  Future<void> _scaleMarkdown({bool clear = false}) async {
    if (_document case final page? when _markdown || clear) {
      await _call('textScale(page, scale)', {
        'page': page.toString(),
        'scale': clear ? null : _textScale,
      });
    }
  }

  /// The controller of its build in the window, now or once it's built next.
  Future<PlatformInAppWebViewController> get _controller async {
    do {
      await _standing.future;
    } while (!_standing.isCompleted);
    return _view!;
  }

  @override
  final ValueNotifier<Color?> ground = ValueNotifier(null);

  @override
  String get title => _title;
  var _title = '';

  /// How many loads it began.
  var _loads = 0;

  /// The load whose page didn't load, whose view shows its error's page in
  /// its place, which titles nothing; null for none.
  int? _failedIn;

  /// Tells the page's own [title], once it changed: the document's, as its
  /// script tells it, never its view's, which WebView2 and Android give as
  /// the page's address until the document has a title of its own (L286).
  void _titled(String title) {
    if (_failedIn == _loads) return;
    final trimmed = title.trim();
    if (trimmed == _title || _events.isClosed) return;
    _title = trimmed;
    _events.add(PageTitled(trimmed));
  }

  /// On WebView2, the page's places, told on with the frame that shows
  /// them (L177).
  late final _placing = PlacesOnFrames((places) {
    if (!_events.isClosed) _events.add(places);
  });
  StreamSubscription<void>? _frames;

  /// Ctrl+Enter's presses in its view while it takes them, as its
  /// [sendKeyHost] reads them from the key itself (L355, L356).
  StreamSubscription<void>? _sendKeys;

  /// Whether the app has its view take Ctrl+Enter ([sendKey]), whether one
  /// of the page's fields has the cursor, as its script tells, and whether
  /// its view's host was last told to take it, as a view is made not
  /// taking it (L355); null once it's built again, with a host that was told
  /// nothing yet (A422).
  var _takesSendKey = false;
  var _boxHasCursor = false;
  bool? _hostTakes = false;

  /// Tells its view's host to take Ctrl+Enter while the app has it take
  /// the key and no field of the page's has the cursor, else to leave it to
  /// the page, once that changed.
  Future<void> _putSendKey() async {
    final host = sendKeyHost;
    if (host == null) return;
    final controller = await _controller;
    final takes = _takesSendKey && !_boxHasCursor && !_disposed;
    if (takes == _hostTakes) return;
    _hostTakes = takes;
    await host.take(controller.getViewId(), takes);
  }

  @override
  Stream<PageEvent> get events => _events.stream;

  @override
  Stream<void> get gone => _gone.stream;

  @override
  Widget build(BuildContext context) => _environment.build(
    (environment) => _WebView(
      environment: environment,
      keepAlive: _keepAlive,
      onCreated: _createdAgain,
      onLeft: _left,
      onBuilt: _builtNow,
      // The page hears no fingers that only rest on it.
      onPanStart: () => _WebSite._quietly(land),
      onPan: _pans.add,
      onGone: _lost,
      onFailed: _failedNow,
      onTextScale: _onPhone ? _textScaleChanged : null,
      proxyKey: _proxyKey,
      onMove: _moves,
      onWindow: _windowAsked,
    ),
  );

  void _createdAgain(PlatformInAppWebViewController controller) {
    final again = _view != null;
    _view = controller;
    if (_disposed) return _stoodLate();
    _listen(controller);
    if (!_standing.isCompleted) _standing.complete();
    if (!again) return;
    // Built again, awake: it wakes from where it was left.
    if (!_paused) _WebSite._quietly(controller.resume);
    _hostTakes = null;
    unawaited(_putSendKey());
  }

  /// Its build with [controller] went: what the app asks of its page from
  /// now on waits for the next one, unless another stands already.
  void _left(PlatformInAppWebViewController controller) {
    if (identical(controller, _view)) _standing = Completer<void>();
  }

  void _builtNow(bool built) {
    _built += built ? 1 : -1;
    _ready?.run(inWindow: _built > 0);
    if (_disposed && _built == 0) _letGo();
  }

  @override
  bool get standsAsLeft => _standsAsLeft;

  /// At once, while its view is still built, as a site's ([_WebSite.pause]).
  @override
  void pause() {
    if (_paused) return;
    _paused = true;
    if (_view case final view? when _built > 0) _WebSite._quietly(view.pause);
  }

  @override
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (_view case final view? when _built > 0) _WebSite._quietly(view.resume);
  }

  @override
  void leaveKeys() {
    if (_view case final view? when _built > 0) _leaveKeys(view);
  }

  void _letGo() {
    if (_view case final view?) {
      _WebSite._quietly(() => view.disposeKeepAlive(_keepAlive));
    }
  }

  /// Its view stands once its page is gone: it loads nothing, nobody hears it, and
  /// it goes, or as its build does, where the window has yet to take that away
  /// ([_builtNow]; A816).
  void _stoodLate() {
    if (_built == 0) _letGo();
  }

  /// Its page didn't load: a load waiting for its script fails, and it
  /// tells, as it does after one, whose script was ready on what the view
  /// showed for its error (L256).
  void _failedNow(LoadFailed failed) {
    _ready?.fail(failed);
    // What its view shows instead is no page of its own.
    _titled('');
    _failedIn = _loads;
    if (!_events.isClosed) _events.add(PageFailed(failed));
  }

  /// Its page's own address, where the app had it load last or beside which it
  /// did, by which it knows the page's own addresses ([_isOwn]).
  Uri? _loaded;

  /// The file beside its page its view goes to now, as the app lets it
  /// ([_beside]).
  Uri? _going;

  /// The window its page asked for last that the app didn't take, whose
  /// address the plugin then has the view load in its place: it goes nowhere.
  Uri? _refused;

  /// Whether [url] is its page's own: a part of it, or another file of the
  /// version it shows, beside it ([PageRoot.urlOf]).
  bool _isOwn(Uri url) {
    final loaded = _loaded;
    return loaded != null &&
        url.scheme == loaded.scheme &&
        url.authority == loaded.authority &&
        listEquals(
          url.pathSegments.take(3).toList(),
          loaded.pathSegments.take(3).toList(),
        );
  }

  /// Whether [path], as an address has it, is its page's own file, rather
  /// than another beside it.
  bool _isItsFile(String? path) =>
      path == null ||
      _loaded == null ||
      listEquals(Uri.tryParse(path)?.pathSegments, _loaded!.pathSegments);

  /// The address of the file of its repository that a link to [url] leads to, on
  /// a Markdown file's page in Files: as the file has it, [written], or else its
  /// path from the repository's top. Null for any other, and on an agent's page.
  String? _fileLinked(Uri url, {String? written}) {
    final loaded = _loaded;
    if (loaded == null ||
        !_FileRoot.serves(loaded) ||
        url.scheme != loaded.scheme ||
        url.authority != loaded.authority) {
      return null;
    }
    if (written != null) return written;
    if (_isItsFile(url.path)) return '#${url.fragment}';
    return '/${'$url'.split('/').skip(_isOwn(url) ? 6 : 3).join('/')}';
  }

  /// A link on its page, clicked: another file of an agent's page opens in its
  /// place ([_beside]); a file of a Markdown file's repository in Files, whose
  /// address is as the file has [written] it; and any other beside it, as the
  /// app hears.
  void _linked(SiteLink link, {String? written}) {
    if (_fileLinked(link.url, written: written) case final address?) {
      return _tells(PageFileLink(address));
    }
    if (!_isOwn(link.url)) return _tells(PageLink(link));
    unawaited(_goes(link.url));
  }

  /// Has its view go to [url], a file of its page's, if it can ([_beside]).
  Future<void> _goes(Uri url) async {
    if (!await _beside(url)) return;
    if (_view case final view? when _built > 0) {
      _WebSite._quietly(
        () => view.loadUrl(urlRequest: URLRequest(url: WebUri.uri(url))),
      );
    }
  }

  /// Whether its view may go to [url], a file of its page's, as a press of
  /// yours asks: not to one its version doesn't keep, which it tells
  /// ([PageLacks]). Of another than the page, it tells before the view goes
  /// ([PageAside]), so that you can come back however its load ends.
  Future<bool> _beside(Uri url) async {
    if (!_isItsFile(url.path)) {
      if (!await _keeps(url)) {
        _tells(PageLacks(url.pathSegments.last));
        return false;
      }
      _going = url;
      _tells(const PageAside());
    }
    return true;
  }

  /// Its page moves to [url], by a script, a form or a redirect, or as the
  /// app has it load: whether its view goes there. It never leaves its page
  /// (A727): the page itself goes on, and so does a file beside it once the
  /// app lets it ([_beside]). One a press of yours began, [pressed] as the
  /// platform names it, does as a click on a link does ([_linked]), unless it
  /// [posts] what only the page has; and any other goes nowhere.
  Future<bool> _moves(
    Uri url, {
    required bool posts,
    required bool pressed,
  }) async {
    final (going, refused) = (_going, _refused);
    _refused = null;
    if (url == refused) return false;
    if (_isOwn(url) && _isItsFile(url.path)) return true;
    if (url == going) {
      _going = null;
      return true;
    }
    if (pressed && !posts && _onTheWeb(url)) {
      _linked(SiteLink(url, LinkWay.front));
    }
    return false;
  }

  /// Its page asks for a [window] at [url], [pressed] as a press of yours
  /// began it: whether it takes it, to become a tab in front, as a site's
  /// does. One no press began goes nowhere, and one of its page's own files
  /// opens in its place ([_beside]), as the plugin loads one the app doesn't
  /// take in the view itself.
  Future<bool> _windowAsked(
    Uri url,
    int window, {
    required bool pressed,
  }) async {
    if (_fileLinked(url) case final address? when pressed) {
      _tells(PageFileLink(address));
      _refused = url;
      return false;
    }
    if (pressed && _isOwn(url)) {
      if (!await _beside(url)) _refused = url;
      return false;
    }
    if (pressed) {
      // Its tab is at the address its page loads at ([_WebSite._moves]).
      final at = addressHere(url);
      if (opensWindows) {
        _tells(PageLink(SiteLink(at, LinkWay.front, window: window)));
        return true;
      }
      _tells(PageLink(SiteLink(at, LinkWay.front)));
    }
    _refused = url;
    return false;
  }

  /// Tells [event], unless it has gone.
  void _tells(PageEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  /// Its renderer went: a page loading waits no more, and it tells.
  void _lost() {
    _ready?.fail(StateError('its renderer went'));
    if (!_gone.isClosed) _gone.add(null);
  }

  /// Scrolls the page as a touchpad's fingers move, by its script.
  late final _pans = _Pans(
    // The page follows the fingers: it scrolls against their move.
    (at, by) => _call('pan(x, y, dx, dy)', {
      'x': at.dx,
      'y': at.dy,
      'dx': -by.dx,
      'dy': -by.dy,
    }),
  );

  void _listen(PlatformInAppWebViewController controller) {
    Map<String, dynamic> first(List<dynamic> args) =>
        args.isNotEmpty && args.first is Map
        ? Map<String, dynamic>.from(args.first as Map)
        : const {};
    void on(String name, PageEvent? Function(Map<String, dynamic>) event) =>
        controller.addJavaScriptHandler(
          handlerName: name,
          callback: (args) {
            final told = event(first(args));
            if (told != null && !_events.isClosed) _events.add(told);
            return null;
          },
        );
    on('ruddrReady', (json) {
      final ready = _ready;
      if (!_markdown || _document == null) {
        ready?.ready();
      } else {
        _scaleMarkdown().whenComplete(() => ready?.ready()).ignore();
      }
      return PageReady(
        address: json['address'] as String? ?? '',
        name: json['name'] as String?,
        aside: !_isItsFile(json['path'] as String?),
      );
    });
    on('ruddrTitle', (json) {
      _titled(json['title'] as String? ?? '');
      return null;
    });
    on('ruddrGround', (json) {
      if (!_disposed) ground.value = _groundOf(json['ground']);
      return null;
    });
    on('ruddrNote', PageNoteClick.fromJson);
    on(
      'ruddrAddress',
      (json) => PageAt(
        address: json['address'] as String? ?? '',
        name: json['name'] as String?,
      ),
    );
    on(
      'ruddrRect',
      (json) => PageRect(
        rect: _rectOf(json['rect']),
        viewport: _sizeOf(json['viewport']),
      ),
    );
    on('ruddrFound', (json) => PageFound(LayerFound.fromJson(json)));
    // A field of the page's has the cursor, or none: it keeps Ctrl+Enter
    // (L355).
    on('ruddrBox', (json) {
      _boxHasCursor = json['box'] == true;
      unawaited(_putSendKey());
      return null;
    });
    // The window's keys, which the script hands the app as a site's page
    // does, but a live page's head's own.
    controller.addJavaScriptHandler(
      handlerName: siteKeysHandler,
      callback: (args) {
        final key = SiteKey.of(args.firstOrNull);
        if (key != null &&
            key != SiteKey.address &&
            key != SiteKey.close &&
            !_events.isClosed) {
          _events.add(PageKey(key));
        }
        return null;
      },
    );
    // Its links' clicks, which the script leaves to the app (A727).
    controller.addJavaScriptHandler(
      handlerName: siteLinksHandler,
      callback: (args) {
        if (_linkOf(args) case final link?) {
          _linked(
            link,
            written: switch (args) {
              [_, _, final String written] => written,
              _ => null,
            },
          );
        }
        return null;
      },
    );
    // On WebView2, as the frame that shows them lands (L177).
    final framed = InAppWebViewPlatform.instance is WindowsInAppWebViewPlatform;
    if (framed) {
      unawaited(_frames?.cancel());
      _frames = WebViewFrames.of(
        controller.getViewId(),
      ).listen((_) => _placing.frame());
    }
    if (sendKeyHost case final host?) {
      unawaited(_sendKeys?.cancel());
      _sendKeys = host.of(controller.getViewId()).listen((_) {
        if (!_events.isClosed) _events.add(const PageSendKey());
      });
    }
    on(
      'ruddrDrew',
      (json) => PageDrew(
        stood: {
          if (json['stood'] case final Map<Object?, Object?> stood)
            for (final MapEntry(:key, :value) in stood.entries)
              if ((int.tryParse('$key'), value) case (
                final long?,
                final num frames,
              ))
                long: frames.toInt(),
        },
        took: Duration(milliseconds: (json['took'] as num?)?.round() ?? 0),
      ),
    );
    on('ruddrPlaces', (json) {
      Map<String, Rect?> rects(Object? json) => {
        if (json is Map)
          for (final MapEntry(:key, :value) in json.entries)
            '$key': _rectOf(value),
      };
      final places = PagePlaces(
        notes: rects(json['notes']),
        states: {
          if (json['states'] case final Map<Object?, Object?> states)
            for (final MapEntry(:key, :value) in states.entries)
              '$key': '$value',
        },
        questions: rects(json['questions']),
        viewport: _sizeOf(json['viewport']),
        y: (json['y'] as num?)?.toDouble() ?? 0,
        height: (json['height'] as num?)?.toDouble() ?? 0,
      );
      if (!framed) return places;
      _placing.place(places);
      return null;
    });
    on('ruddrDepth', (json) {
      // Nothing follows its places any more.
      _placing.drop();
      return PageDepth((json['y'] as num?)?.toDouble() ?? 0);
    });
  }

  static Rect? _rectOf(Object? json) => switch (json) {
    [final num x, final num y, final num w, final num h] => Rect.fromLTWH(
      x.toDouble(),
      y.toDouble(),
      w.toDouble(),
      h.toDouble(),
    ),
    _ => null,
  };

  static Size _sizeOf(Object? json) => switch (json) {
    [final num w, final num h] => Size(w.toDouble(), h.toDouble()),
    _ => Size.zero,
  };

  /// Calls `__ruddr.<body>` with [arguments], once the page has its script.
  Future<Object?> _call(
    String body, [
    Map<String, Object?> arguments = const {},
  ]) async {
    final controller = await _controller;
    final result = await controller.callAsyncJavaScript(
      functionBody: 'return window.__ruddr ? await __ruddr.$body : null;',
      arguments: arguments,
    );
    if (result?.error case final error?) throw StateError('page: $error');
    return result?.value;
  }

  @override
  Future<void> load(Uri url, {Uri? beside}) async {
    await _controller;
    // In the app's scheme from its first frame.
    await _schemed;
    // Its build may have gone meanwhile.
    final controller = await _controller;
    final ready = _ready = _ReadyWait();
    _loaded = beside ?? url;
    if (beside != null) _going = url;
    _document = _onPhone ? url.removeFragment() : null;
    // A failure of the load before holds no title back.
    _loads++;
    await controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(url)));
    ready.run(inWindow: _built > 0);
    await ready.done;
  }

  @override
  Future<void> noting(bool on) => _call('noting(on)', {'on': on});

  @override
  Future<void> onLines(bool on) => _call('onLines(on)', {'on': on});

  @override
  Future<void> ctrl(bool held) => _call('ctrl(held)', {'held': held});

  @override
  Future<void> theme(Map<String, String> colors) =>
      _call('theme(colors)', {'colors': colors});

  /// Its scheme as it was last asked, on its way to its view, which a load
  /// waits for, so that a page reads the app's scheme as it starts.
  Future<void> _schemed = Future.value();

  @override
  Future<void> scheme(Brightness brightness) =>
      _schemed = _controller.then((view) => _schemeIn(view, brightness));

  @override
  Future<LayerFound> layer(PageLayer layer) async {
    final found = await _call('layer(spec)', {'spec': layer.toJson()});
    return found is Map
        ? LayerFound.fromJson(Map<String, dynamic>.from(found))
        : const LayerFound();
  }

  @override
  Future<bool> go(
    String? address, {
    String? path,
    String? text,
    QuotedWords? words,
    BlockLines? lines,
    double covered = 0,
  }) async {
    final went = await _call('go(address, path, text, covered, words, lines)', {
      'address': address,
      'path': path,
      'text': text,
      'covered': covered,
      'words': words?.toJson(),
      'lines': switch (lines) {
        (:final first, :final last) => [first, last],
        null => null,
      },
    });
    return went is Map && went['found'] == true;
  }

  @override
  Future<void> firstChange() => _call('firstChange()');

  @override
  Future<void> anchor(String? path, {String? text, QuotedWords? words}) =>
      _call('anchor(path, text, words)', {
        'path': path,
        'text': text,
        'words': words?.toJson(),
      });

  @override
  Future<Map<String, String?>> names(List<String> addresses) async {
    final names = await _call('names(addresses)', {'addresses': addresses});
    return names is Map
        ? {
            for (final MapEntry(:key, :value) in names.entries)
              key as String: value as String?,
          }
        : const {};
  }

  @override
  Future<double> scrollY() async =>
      ((await _call('scrollY()')) as num?)?.toDouble() ?? 0;

  @override
  Future<void> scrollTo(double y) => _call('scrollTo(y)', {'y': y});

  @override
  Future<({BlockLines lines, double at})?> blockRead() async =>
      switch (await _call('blockRead()')) {
        {'lines': [final num first, final num last], 'at': final num at} => (
          lines: (first: first.toInt(), last: last.toInt()),
          at: at.toDouble(),
        ),
        _ => null,
      };

  @override
  Future<double> standBlock(BlockLines lines, {required double at}) async =>
      ((await _call('standBlock(lines, at)', {
                'lines': [lines.first, lines.last],
                'at': at,
              }))
              as num?)
          ?.toDouble() ??
      0;

  @override
  Future<void> drawn({
    Duration within = const Duration(milliseconds: 250),
  }) async => drawnIn(await _controller, within: within);

  @override
  Future<void> scrollDown(double by, {required bool glides}) =>
      _call('scrollDown(by, glides)', {'by': by, 'glides': glides});

  /// Whether the page was flown on since a finger last came down.
  bool _flown = false;

  @override
  Future<void> flyOn(double by, {required double speed}) {
    _flown = true;
    return _call('flyOn(by, speed)', {'by': by, 'speed': speed});
  }

  @override
  Future<void> land() async {
    if (!_flown) return;
    _flown = false;
    await _call('land()');
  }

  @override
  Future<void> wheel(
    Offset scrollDelta, {
    required Offset at,
    required double ratio,
  }) async {
    if (wheelHost case final turn?) {
      await turn(
        (await _controller).getViewId(),
        scrollDelta,
        at: at,
        ratio: ratio,
      );
    } else {
      await scrollDown(scrollDelta.dy * ratio, glides: true);
    }
  }

  @override
  Future<void> ownBar(bool shows) => _call('bar(shows)', {'shows': shows});

  @override
  Future<void> sendKey(bool takes) {
    _takesSendKey = takes;
    return _putSendKey();
  }

  /// Its view goes once no build of it is in the window, and a page loading
  /// waits no more: away, no time would end its wait.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _ready?.fail(StateError('its view was let go'));
    unawaited(_frames?.cancel());
    unawaited(_sendKeys?.cancel());
    // Its view's host forgets it took the key, in the window or not.
    final view = _view;
    if (view != null && (_hostTakes ?? false)) {
      _hostTakes = false;
      _WebSite._quietly(
        () async => await sendKeyHost?.take(view.getViewId(), false),
      );
    }
    _placing.drop();
    unawaited(_events.close());
    unawaited(_gone.close());
    if (_built == 0) _letGo();
  }
}

/// What reads Ctrl+Enter in a page's view from the key itself, as the
/// plugin's platform runs (navigation.md, *Keys for what's used most*):
/// WebView2's host on Windows, as the app forks the plugin (L355), and the
/// app's own runner on a Mac, ⌘+Enter there, the plugin as pub has it
/// (L356); nothing elsewhere, where the page keeps the key. [of] tells each
/// press in the view a controller's `getViewId()` names, while it takes the
/// key, and [take] has that view take it or leave it to the page.
({
  Stream<void> Function(Object? view) of,
  Future<void> Function(Object? view, bool takes) take,
})?
get sendKeyHost => switch (InAppWebViewPlatform.instance) {
  WindowsInAppWebViewPlatform() => (
    of: WebViewSendKey.of,
    take: WebViewSendKey.take,
  ),
  MacOSInAppWebViewPlatform() => (of: MacSendKey.of, take: MacSendKey.take),
  _ => null,
};

/// What hands a view a wheel's turn from beside it, at a place of the
/// view's where the pointer isn't, as WebView2 scrolls and eases its own
/// wheel (L371): the app's fork of the Windows plugin; nothing elsewhere,
/// where the page's script eases a turn in ([PageSurface.wheel]).
Future<bool> Function(
  Object? view,
  Offset scrollDelta, {
  required Offset at,
  required double ratio,
})?
get wheelHost => switch (InAppWebViewPlatform.instance) {
  WindowsInAppWebViewPlatform() => WebViewWheel.turn,
  _ => null,
};

/// Completes once [frames] tells its next, as a view's next frame lands on
/// WebView2, or once [within] passes with none, and stops listening to
/// them either way: a view that draws no frame leaves nothing listening
/// behind it. Each view's wait for its next frame is this one.
Future<void> nextOf(Stream<void> frames, {required Duration within}) {
  final next = Completer<void>();
  late final StreamSubscription<void> heard;
  final timer = Timer(within, () {
    unawaited(heard.cancel());
    if (!next.isCompleted) next.complete();
  });
  heard = frames.listen((_) {
    timer.cancel();
    unawaited(heard.cancel());
    if (!next.isCompleted) next.complete();
  });
  return next.future;
}

/// Has [view] give the app back the keys its page has ([WebSurface.leaveKeys]).
void _leaveKeys(PlatformInAppWebViewController view) {
  if (InAppWebViewPlatform.instance is! WindowsInAppWebViewPlatform) return;
  _WebSite._quietly(() => WebViewKeys.leave(view.getViewId()));
}

/// Whether the platform's views stand as they left ([WebSurface.standsAsLeft]).
bool get _standsAsLeft => switch (InAppWebViewPlatform.instance) {
  WindowsInAppWebViewPlatform() ||
  MacOSInAppWebViewPlatform() ||
  IOSInAppWebViewPlatform() => true,
  _ => false,
};

/// How long a view waits at most for Android or WebKit to tell it shows
/// what its page draws now: each tells it as the view draws, which a view
/// out of the window doesn't (L260).
const _drawsWithin = Duration(seconds: 2);

/// Completes once [controller]'s view shows what its page draws now, each
/// platform by its own signal (L260): WebView2's, once the view's next
/// frame lands, or [within] when none comes, as for a page that didn't
/// move, since WebView2 draws a frame only for a change; Android's, once
/// its visual state callback tells that what the page draws now is in the
/// view's next draw; WebKit's on a Mac and an iPhone, once a snapshot of a
/// point of it, taken after its screen updates, comes. Android and WebKit
/// answer as the view draws, [_drawsWithin] at most. A view that went has
/// nothing more to show.
Future<void> drawnIn(
  PlatformInAppWebViewController controller, {
  required Duration within,
}) async {
  try {
    switch (controller) {
      case AndroidInAppWebViewController():
        await controller.postVisualStateCallback().timeout(
          _drawsWithin,
          onTimeout: () => false,
        );
      case MacOSInAppWebViewController() || IOSInAppWebViewController():
        await controller
            .takeScreenshot(
              screenshotConfiguration: ScreenshotConfiguration(
                rect: InAppWebViewRect(x: 0, y: 0, width: 1, height: 1),
                snapshotWidth: 1,
                afterScreenUpdates: true,
              ),
            )
            .timeout(_drawsWithin, onTimeout: () => null);
      case _ when InAppWebViewPlatform.instance is WindowsInAppWebViewPlatform:
        await nextOf(WebViewFrames.of(controller.getViewId()), within: within);
      case _:
    }
  } catch (_) {
    // A view that went shows nothing more.
  }
}

/// What a read of a web page's view is for, or a move the app asks of it
/// ([_WebSite._reads]).
enum _SiteRead { address, title, icon, ground, pan, go }

/// A web page by its address on WebView2, with no script of the app's in
/// it but the head's keys ([siteKeys]): what it tells is its view's, its
/// address, title and icon as they change, and the links it asks to open
/// elsewhere ([links]): a middle click or Shift+click on one, as the head's
/// keys' lines tell it, and a window it asks for, which the plugin holds
/// for a new view to become ([PageWeb.site]'s window), never loading it in
/// place. Its view is kept alive between one build and the next, through
/// the plugin's InAppWebViewKeepAlive, and goes as the surface does (L105).
class _WebSite implements SiteSurface {
  _WebSite(
    Future<PlatformWebViewEnvironment?> environment,
    this._proxyKey,
    this._routed, [
    this._window,
  ]) : _environment = _InEnvironment(environment);

  final _InEnvironment _environment;

  /// What its view answers the server's proxy with ([WebPageWeb._keyFor]).
  final ProxyKey _proxyKey;

  /// Where a load goes, once it goes where it should, none for one that
  /// can't ([WebPageWeb._routed]).
  final Future<Uri?> Function(Uri url) _routed;

  /// The window a page asked for, which its view becomes as it's first
  /// made.
  final int? _window;
  final _events = StreamController<SiteAt>.broadcast();
  final _keys = StreamController<SiteKey>.broadcast();
  final _links = StreamController<SiteLink>.broadcast();
  final _gone = StreamController<void>.broadcast();
  final _failures = StreamController<LoadFailed?>.broadcast();
  final _keepAlive = InAppWebViewKeepAlive();

  /// The view's controller as it was last built, and once it first was.
  PlatformInAppWebViewController? _view;
  final _created = Completer<void>();

  /// How many of its builds are in the window, which its view goes with
  /// once it is disposed.
  var _built = 0;
  var _paused = false;
  var _disposed = false;

  /// What it told last.
  SiteAt? _at;

  /// The page's title, as its view told it last or as it was read once the
  /// page loaded, kept for the address it tells after, which comes only
  /// once the view says whether it can go back, its read of that landing
  /// ([_went]): a title can come before it, as a page opens or wakes
  /// (L124).
  var _title = '';

  /// Its reads of its view, by what each is for (SPEC §12.5): where it
  /// went and whether it can go back from there, its title once its page
  /// loaded, its icon, and its ground, each landing only as its kind's newest,
  /// so that an older page's never takes a newer one's place, the title, the
  /// icon and the ground only while the view still shows the page they were read on
  /// ([_visits]); where a pan's scrollers are, only while the gesture it
  /// was for goes on; and a load waiting for its route ([load]), only while
  /// it's still the last move the app asked of the view.
  late final _reads = KeyedReads<_SiteRead>(
    (read) => switch (read) {
      _SiteRead.address || _SiteRead.go => null,
      _SiteRead.title || _SiteRead.icon || _SiteRead.ground => _visits,
      _SiteRead.pan => _gesture,
    },
  );

  /// Where its view went last, as it tells it, before its read of whether
  /// it can go back from there lands ([_went]); and how many pages it went
  /// to so far, a move within one, to an anchor, not counted, and one back
  /// to a page it left counted anew.
  Uri? _going;
  var _visits = 0;

  /// The site's icon, as the page it was read on names it, by that site:
  /// it goes with the site's address once that's told, never with
  /// another's.
  ({String host, Uri icon})? _icon;

  Future<PlatformInAppWebViewController> get _controller async {
    await _created.future;
    return _view!;
  }

  @override
  Stream<SiteAt> get events => _events.stream;

  @override
  Stream<SiteKey> get keys => _keys.stream;

  @override
  Stream<SiteLink> get links => _links.stream;

  @override
  Stream<LoadFailed?> get failures => _failures.stream;

  @override
  Stream<void> get gone => _gone.stream;

  /// Tells of [link], unless it has gone.
  void _link(SiteLink link) {
    if (!_links.isClosed) _links.add(link);
  }

  @override
  Widget build(BuildContext context) => _environment.build(
    (environment) => _WebView(
      environment: environment,
      script: false,
      keepAlive: _keepAlive,
      window: _window,
      onCreated: _createdAgain,
      onBuilt: _builtNow,
      onPanStart: _panStart,
      onPan: _pans.add,
      onAddress: (url) => unawaited(_went(url)),
      onTitle: (title) => _tell(title: title),
      onLoaded: () {
        unawaited(_readTitle());
        unawaited(_findIcon());
        unawaited(_readGround());
      },
      onGone: () {
        if (!_gone.isClosed) _gone.add(null);
      },
      // A window the page asks for opens in a new tab, in front: the
      // plugin holds it for the view made with its id, rather than
      // loading it here (live.md, *Round 2*).
      onWindow: (url, window, {required pressed}) {
        // Its tab is at the address its page loads at ([_moves]).
        _link(SiteLink(addressHere(url), LinkWay.front, window: window));
        return true;
      },
      onMove: _moves,
      answers: false,
      onStarted: () {
        if (!_failures.isClosed) _failures.add(null);
      },
      onFailed: (failed) {
        if (!_failures.isClosed) _failures.add(failed);
      },
      proxyKey: _proxyKey,
    ),
  );

  void _createdAgain(PlatformInAppWebViewController controller) {
    final again = _created.isCompleted;
    _view = controller;
    if (_disposed) return _stoodLate();
    controller.addJavaScriptHandler(
      handlerName: siteKeysHandler,
      callback: (arguments) {
        final key = SiteKey.of(arguments.firstOrNull);
        if (key != null && !_keys.isClosed) _keys.add(key);
        return null;
      },
    );
    controller.addJavaScriptHandler(
      handlerName: siteLinksHandler,
      callback: (arguments) {
        if (_linkOf(arguments) case final link?) _link(link);
        return null;
      },
    );
    if (!again) {
      _created.complete();
    } else if (!_paused) {
      // Shown again: it wakes from where it was left.
      _quietly(() => controller.resume());
    }
  }

  void _builtNow(bool built) {
    _built += built ? 1 : -1;
    if (_disposed && _built == 0) _letGo();
  }

  /// Tells what changed of where the page is, its title or its icon. A
  /// title or an icon while where its view went is still being read is the
  /// page's it went to, and waits for that address, which tells it (SPEC
  /// §12.5).
  void _tell({Uri? url, bool? canBack, bool? canForward, String? title}) {
    if (title != null) _title = title;
    if (url == null && _reads.reading(_SiteRead.address)) return;
    final last = _at;
    final at = url ?? last?.url;
    if (at == null || _events.isClosed) return;
    final next = SiteAt(
      url: at,
      canBack: canBack ?? last?.canBack ?? false,
      canForward: canForward ?? last?.canForward ?? false,
      title: _title,
      // A site's icon is its own: the one read on it, else, while the view
      // stays at that site, the one told before; another site's is its own
      // to find.
      icon: switch (_icon) {
        (:final host, :final icon) when host == at.host => icon,
        _ => at.host == last?.url.host ? last?.icon : null,
      },
    );
    if (next == last) return;
    _at = next;
    _events.add(next);
  }

  /// Reads the page's title as it has loaded, as its document holds it,
  /// whether or not its view told it on its own.
  Future<void> _readTitle() async {
    final read = _reads.begin(_SiteRead.title);
    try {
      final controller = await _controller;
      final title = await controller.getTitle();
      if (title != null && read.lands) _tell(title: title);
    } catch (_) {
      // A page that went has no title to tell.
    }
  }

  /// Finds the site's icon as the page names it, or the one sites keep at
  /// their root.
  Future<void> _findIcon() async {
    final read = _reads.begin(_SiteRead.icon);
    try {
      final controller = await _controller;
      final found = await controller.evaluateJavascript(source: siteIcon);
      if (found case final String icon when read.lands) {
        if ((_going, Uri.tryParse(icon)) case (final page?, final named?)) {
          _icon = (host: page.host, icon: named);
          _tell();
        }
      }
    } catch (_) {
      // A page that went has no icon to tell.
    }
  }

  @override
  final ValueNotifier<Color?> ground = ValueNotifier(null);

  /// Reads its page's ground, as it has loaded, or, [turned], once it has
  /// changed to the scheme it was told: read by the app, so that nothing of
  /// the app's stays in the site.
  Future<void> _readGround({bool turned = false}) async {
    final read = _reads.begin(_SiteRead.ground);
    try {
      final controller = await _controller;
      final told = await controller.callAsyncJavaScript(
        functionBody: siteGround,
        arguments: {'turned': turned},
      );
      if (read.lands && !_disposed) ground.value = _groundOf(told?.value);
    } catch (_) {
      // A page that went has no ground to tell.
    }
  }

  /// Scrolls what is under the fingers as a touchpad's move.
  late final _pans = _Pans(_pan);

  /// Where the scrollers the gesture's pans moved are, across (`x`) and
  /// down (`y`), as the page told them: a gesture keeps its scroller until
  /// the fingers lift, as Edge's does, and the page finds it again by its
  /// place, with no search under the fingers.
  Map<String, Object?> _latched = const {};

  /// The gestures so far, so that what a gesture's last pan tells after
  /// the fingers lift keeps nothing for the next.
  int _gesture = 0;

  void _panStart() {
    _gesture++;
    _latched = const {};
  }

  /// Tells where the page went, as its view's history has it, and whether
  /// it can go back and forward from there.
  Future<void> _went(Uri url) async {
    if (url.removeFragment() != _going?.removeFragment()) _visits++;
    _going = url;
    final read = _reads.begin(_SiteRead.address);
    try {
      final controller = await _controller;
      final canBack = await controller.canGoBack();
      final canForward = await controller.canGoForward();
      if (!read.lands) return;
      _tell(url: url, canBack: canBack, canForward: canForward);
    } catch (_) {
      // A view that went tells nothing more.
    } finally {
      read.end();
    }
  }

  /// Scrolls what is under the pointer by a touchpad's pan, [by] at [at],
  /// as a page's script does (L45), from a function of its own each time,
  /// which leaves nothing in the site: where the scroller is comes back to
  /// the app, for the gesture's next pan.
  Future<void> _pan(Offset at, Offset by) async {
    final read = _reads.begin(_SiteRead.pan);
    try {
      final controller = await _controller;
      final told = await controller.callAsyncJavaScript(
        functionBody: sitePan,
        arguments: {
          'x': at.dx,
          'y': at.dy,
          'dx': -by.dx,
          'dy': -by.dy,
          'latched': _latched,
        },
      );
      if (told?.value case final Map<Object?, Object?> place when read.lands) {
        _latched = {
          ..._latched,
          for (final e in place.entries) '${e.key}': e.value,
        };
      }
    } catch (_) {
      // A page that went scrolls by none.
    }
  }

  /// On the phone, a loopback address once the phone routes it through
  /// the server's proxy, as it stands, an iPhone's at `localhost`
  /// ([WebPageWeb._routed]); and none once the app asked the view for
  /// another move meanwhile, a load, Back or Forward, as you entered
  /// another address while it waited, which an older load never takes the
  /// place of. Reload keeps it ([reload]). One that can't go, as on an
  /// iPhone below iOS 17, fails at once, saying why ([beforeIOS17]).
  @override
  Future<void> load(Uri url) async {
    final asked = _reads.begin(_SiteRead.go);
    final controller = await _controller;
    final to = await _routed(url);
    // In the app's scheme from its first frame.
    await _schemed;
    if (!asked.lands) return;
    asked.end();
    if (to == null) {
      if (!_failures.isClosed) {
        _failures.add(LoadFailed(url, reason: beforeIOS17, lasting: true));
      }
      return;
    }
    await controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(to)));
  }

  /// Its page moves to [url] by itself, as by a link, a redirect, or as a
  /// window it asked for loads first: whether it goes on. One that should go
  /// elsewhere loads there instead, as your own does ([load]).
  ///
  /// A form's POST goes on as it is: WebKit gives none of what it sends, and
  /// [formsByName] sent it by its name.
  Future<bool> _moves(
    Uri url, {
    required bool posts,
    required bool pressed,
  }) async {
    if (posts || await _routed(url) == url) return true;
    unawaited(load(url).catchError((Object _) {}));
    return false;
  }

  /// A move the app asks of the view now, Back or Forward: a load still
  /// waiting for its route no longer goes ([load]).
  void _moved() => _reads.begin(_SiteRead.go).end();

  /// Once its view shows what the page draws now, each platform by its own
  /// signal, as a page's ([_WebSurface], [drawnIn]).
  @override
  Future<void> drawn({
    Duration within = const Duration(milliseconds: 250),
  }) async => drawnIn(await _controller, within: within);

  @override
  Future<void> back() async {
    _moved();
    await (await _controller).goBack();
  }

  @override
  Future<void> forward() async {
    _moved();
    await (await _controller).goForward();
  }

  /// While a load waits for its route ([load]), that load is the reload:
  /// what it brings has yet to show, and it goes once routed.
  @override
  Future<void> reload() async {
    if (_reads.reading(_SiteRead.go)) return;
    await (await _controller).reload();
  }

  @override
  bool get standsAsLeft => _standsAsLeft;

  /// At once, while the view it hides is still built: once its build
  /// goes, its controller speaks no more, and the next one's creation
  /// resumes it ([_createdAgain]).
  @override
  void pause() {
    if (_paused) return;
    _paused = true;
    if (_view case final view? when _built > 0) _quietly(view.pause);
  }

  @override
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (_view case final view? when _built > 0) _quietly(view.resume);
  }

  @override
  void leaveKeys() {
    if (_view case final view? when _built > 0) _leaveKeys(view);
  }

  /// Its scheme as it was last asked, on its way to its view, which a load
  /// waits for, so that a site reads the app's scheme as it starts.
  Future<void> _schemed = Future.value();

  @override
  Future<void> scheme(Brightness brightness) {
    final schemed = _schemed = _controller.then(
      (view) => _schemeIn(view, brightness),
    );
    // One with no page yet tells its ground as it loads.
    if (_at != null) {
      unawaited(schemed.then((_) => _readGround(turned: true)));
    }
    return schemed;
  }

  /// Its view goes once no build of it is in the window, and one still being
  /// made as soon as it stands ([_createdAgain]; A816).
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_events.close());
    unawaited(_keys.close());
    unawaited(_links.close());
    unawaited(_gone.close());
    unawaited(_failures.close());
    if (_built == 0) _letGo();
  }

  void _letGo() {
    if (_view case final view?) {
      _quietly(() => view.disposeKeepAlive(_keepAlive));
    }
  }

  /// Its view stands once its site is closed, as a page's does
  /// ([_WebSurface._stoodLate]).
  void _stoodLate() {
    if (_built == 0) _letGo();
  }

  /// Runs [call] on the view, which may have gone meanwhile.
  static void _quietly(Future<void> Function() call) {
    try {
      unawaited(call().catchError((Object _) {}));
    } catch (_) {
      // A view whose build went speaks no more.
    }
  }
}

/// The handler the head's keys come to, from [siteKeys].
const siteKeysHandler = 'ruddrKey';

/// The handler a page's links come to, a site's from [siteKeys] and a page of
/// Ruddr's from its script: the way each asks to open, `behind`, `glance` or,
/// from a page of Ruddr's, `front`, and its address, then, from a Markdown
/// file's in Files, that address as the file has it.
const siteLinksHandler = 'ruddrLink';

/// Whether [url] is one on the web.
bool _onTheWeb(Uri url) => url.isScheme('http') || url.isScheme('https');

/// The link a page's lines handed the app as [arguments], its way
/// and its address; null for what isn't one, or a link off the web.
SiteLink? _linkOf(List<Object?> arguments) {
  if (arguments case [final String way, final String address, ...]) {
    final url = Uri.tryParse(address);
    final kind = switch (way) {
      'behind' => LinkWay.behind,
      'front' => LinkWay.front,
      'glance' => LinkWay.glance,
      _ => null,
    };
    if (url == null || kind == null || !_onTheWeb(url)) return null;
    return SiteLink(url, kind);
  }
  return null;
}

/// What a site's page runs on the desktop for the window's keys
/// ([handedKeys]), the head's Ctrl+L and Ctrl+W among them (live.md, *Its
/// head*), and for its links' middle clicks and Shift+clicks, and nothing
/// else of the page's changes. The phone's runs the keys alone: it keeps
/// its own screen for a site (live.md, *Round 2*).
String get siteKeys => handedKeys(head: true, links: true);

/// What an iPhone's view runs in every page and site so that it lays the
/// page out at the view's own width, as Android's view does with no wide
/// viewport, never at a desktop's width zoomed out to fit (design page 9
/// v3, *Phone*, rule 1; L56; S548): the viewport WebKit lays out by, at
/// the device's width, from the document's start, and every viewport the
/// page names made it, once the page is parsed, as Android reads none of
/// them. A pinch still zooms it. It stands in the page's head once there is
/// one: before it, it would count among the elements a note's path counts,
/// and a note on a drawing from an iPhone would lead nowhere on a PC (A582).
const phoneViewport = '''
(() => {
  const content = 'width=device-width, initial-scale=1';
  const meta = document.createElement('meta');
  meta.name = 'viewport';
  meta.content = content;
  document.documentElement.appendChild(meta);
  addEventListener('DOMContentLoaded', () => {
    document.head.append(meta);
    for (const each of document.querySelectorAll('meta[name="viewport"]')) {
      each.content = content;
    }
  });
})();
''';

/// What an iPhone's view runs in every page and site so that a form the page
/// posts to a loopback address, 127.0.0.1's or [::1]'s, goes to `localhost`,
/// as [addressHere] has every other move (S552; L696): WebKit gives the app
/// none of what a form posts, so the app can't load it there itself. The
/// form names its address as it did once it's sent. One that posts to its own
/// page's address stays there, as the app's own pages do.
const formsByName = r'''
(() => {
  const named = (address) => {
    let url;
    try { url = new URL(address, document.baseURI); } catch (_) { return null; }
    if (url.protocol !== 'http:' && url.protocol !== 'https:') return null;
    if (!/^(127(\.\d+){3}|\[::1\])$/.test(url.hostname)) return null;
    if (url.origin === location.origin) return null;
    url.hostname = 'localhost';
    return url.href;
  };
  const send = (form, by) => {
    const [node, name] = by && by.hasAttribute('formaction')
      ? [by, 'formaction'] : [form, 'action'];
    const was = node.getAttribute(name);
    const to = was && named(was);
    if (!to) return;
    node.setAttribute(name, to);
    setTimeout(() => node.setAttribute(name, was));
  };
  addEventListener('submit', (e) => {
    if (!e.defaultPrevented) send(e.target, e.submitter);
  });
  const submit = HTMLFormElement.prototype.submit;
  HTMLFormElement.prototype.submit = function () {
    send(this);
    return submit.call(this);
  };
})();
''';

/// What an iPhone's view loads over plain HTTP, as Android's network
/// security config has it (SPEC §13; S548): the tailnet's *.ts.net hosts,
/// 127.0.0.1 and localhost, at any port, and no other host. WebKit's
/// content rules hold every load to it, each rule that matches a load's
/// address, in turn, blocking it or lifting the ones before: one blocks
/// every plain HTTP load, and one for each host lifts it. App Transport
/// Security holds to the same hosts from iOS 17 on, but lets every local
/// host through on iOS 15 and 16 (Info.plist), which these hold too. The
/// rules' patterns are within WebKit's own regular expressions: no
/// alternation, and a host's name is all before the address's first `/`,
/// with no `@` of a user's in it.
final plainHttpOnIPhone = [
  ContentBlocker(
    trigger: ContentBlockerTrigger(urlFilter: '^http:'),
    action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
  ),
  for (final host in [r'[^/@]*\.ts\.net', r'127\.0\.0\.1', 'localhost'])
    ContentBlocker(
      trigger: ContentBlockerTrigger(urlFilter: '^http://$host(:[0-9]+)?/'),
      action: ContentBlockerAction(
        type: ContentBlockerActionType.IGNORE_PREVIOUS_RULES,
      ),
    ),
];

/// What a page's view runs to hand the window its keys (navigation.md,
/// *Doors, menus and keys*, rule 5), each as its [SiteKey.code], to
/// [siteKeysHandler]: Ctrl+T, Ctrl+N, Ctrl+1 to 4, Ctrl+Shift+N,
/// Ctrl+Shift+L and Ctrl+/ but on the phone's app, whose theme is the
/// system's and which has no Keys, and F2,
/// which WebView2 leaves to the page, and with the live page's [head] its
/// Ctrl+L and Ctrl+W, go to the app instead, and the page never sees them;
/// each with ⌘ for Ctrl where ⌘ is the primary key, on macOS (A123).
/// Ctrl+` goes too, the agent's terminal's, and Ctrl+Shift+`, a new
/// terminal's, Ctrl on every desktop, macOS's included, as the window binds
/// them (terminal/p5 D): by the key that types ` or ~, or the one left of 1,
/// whatever it types (L636). Ctrl+Tab and Ctrl+Shift+Tab go too on the desktop,
/// back and forth through the chats opened, Ctrl on every desktop, the
/// first Tab since Ctrl went down in the page after that Ctrl's own, so
/// that a walk whose Ctrl the window never heard let go ends (A370); on the
/// phone's app, the page keeps them.
/// Ctrl+K goes too; from a site, which has the [head], only once it leaves
/// it: one that does something of its own with it, as GitHub does, keeps it
/// (A550).
/// Escape goes to the app only once the page leaves it: no handler of the
/// page's prevented its keydown, and no dialog of the page's closed on it,
/// so that a site's own dialog still closes on Escape, and only that.
///
/// With [links], a site's, a click on a link with the middle button, or
/// with Shift alone, goes to [siteLinksHandler] with the link's address,
/// as `behind` or `glance` (live.md, *Round 2*), once the page leaves the
/// click to the window: the lines hear it last, after every handler of the
/// page's, and take it only when none of them prevented it, preventing it
/// then themselves, so that the view opens nothing of its own. A click the
/// page stops short of the window is the browser's, which opens it as its
/// own default does, every way the page has of cancelling it honoured: on
/// Windows as a window it asks for, a tab in front. They read nothing of
/// the page but the link's address.
///
/// With [stays], a page of Ruddr's, whose view never leaves it (A727), a
/// plain click on a link goes too, as `front`, but on one that asks for a
/// window, the browser's to ask for where the app gives windows; and a link
/// to a part of the page is the page's, whichever way it's clicked, as its
/// script says (`__ruddr.part`). One a script clicks is no press of yours
/// (`isTrusted`): it goes on as the page's own move, which the browser asks
/// the app of, but on WebKit, which can't say whether a press began it, where
/// it goes nowhere.
String handedKeys({
  required bool head,
  bool links = false,
  bool stays = false,
}) {
  // The primary key as a key event names it held, and the other one.
  final (primary, other) = primaryIsCommand
      ? ('metaKey', 'ctrlKey')
      : ('ctrlKey', 'metaKey');
  // Ctrl+Tab's walk is the desktop's: on the phone's app, Android's or
  // iOS's (`onPhoneProvider`), the page keeps both keys.
  final phone = isPhone(defaultTargetPlatform);
  final chats = !phone;
  // The phone keeps the system's theme, and leaves Ctrl+Shift+L to the page.
  final theme = phone ? '' : " : key === 'l' ? '${SiteKey.theme.code}'";
  // The terminals' key, as [BackquoteKey] has it, and Keys' below, as
  // [SlashKey]: a page's events tell what a key types with Ctrl held too.
  final backquote = [
    "e.key === '`'",
    "e.key === '~'",
    "e.code === 'Backquote'",
    if (defaultTargetPlatform == TargetPlatform.macOS)
      "e.code === 'IntlBackslash'",
    // The key that types ` on your keyboard, which with Shift may type
    // neither, as £ on a French Mac.
    for (final MapEntry(key: code, value: key) in kWebToPhysicalKey.entries)
      if (key == KeyLayout.now.value.typing('`') &&
          key != PhysicalKeyboardKey.backquote)
        "e.code === '$code'",
  ].join(' || ');
  return '''
(() => {
  if (window.__ruddrKeys) return;
  window.__ruddrKeys = true;
  const hand = (key) => {
    try { window.flutter_inappwebview.callHandler('$siteKeysHandler', key); } catch (_) {}
  };
  const ctrl = ${jsonEncode([
    'n',
    't',
    '1',
    '2',
    '3',
    '4',
    if (head) ...['l', 'w'] else SiteKey.findChat.code,
  ])};
  const keyOf = (e) => {
    if (e.ctrlKey && !e.altKey && !e.metaKey && ($backquote)) {
      return e.shiftKey ? '${SiteKey.newTerminal.code}' : '${SiteKey.terminal.code}';
    }
${chats ? '''    if (e.ctrlKey && !e.altKey && !e.metaKey && e.key === 'Tab') {
      return e.shiftKey ? '${SiteKey.newerChat.code}' : '${SiteKey.olderChat.code}';
    }
''' : ''}    if (e.altKey || e.$other) return null;
${phone ? '' : '''    if (e.$primary && (e.key === '/' || e.key === '?')) return '${SiteKey.keys.code}';
'''}    const key = e.key.length === 1 ? e.key.toLowerCase() : e.key;
    if (e.$primary && e.shiftKey) {
      return key === 'n' ? '${SiteKey.newNote.code}'$theme : null;
    }
    if (e.$primary) return ctrl.includes(key) ? key : null;
    if (e.shiftKey) return null;
    return key === 'F2' ? '${SiteKey.rename.code}' : null;
  };
  // Does [take] with [e] once every handler of the page's had it, heard last,
  // unless one of them prevented it or stopped it short of the window: then
  // it's the page's, and the browser's.
  const ifLeft = (e, take) => {
    const last = (event) => {
      if (event !== e) return;
      removeEventListener(e.type, last);
      if (e.defaultPrevented) return;
      e.preventDefault();
      take();
    };
    addEventListener(e.type, last);
    // Gone by the next event, should the page have stopped this one first.
    setTimeout(() => removeEventListener(e.type, last));
  };
  // Whether a Tab went to the app since Ctrl went down in the page.
  let tabbed = false;
  addEventListener('keydown', (e) => {
    if (e.key === 'Control' && !e.repeat) tabbed = false;
    const key = keyOf(e);
    if (key === null) return;
    e.preventDefault();
    e.stopImmediatePropagation();
    if (key === '${SiteKey.olderChat.code}' || key === '${SiteKey.newerChat.code}') {
      if (!tabbed) hand('${SiteKey.ctrlDown.code}');
      tabbed = true;
    }
    hand(key);
  }, true);
${head ? '''  addEventListener('keydown', (e) => {
    if (e.key?.toLowerCase() !== '${SiteKey.findChat.code}' || !e.$primary || e.$other || e.altKey || e.shiftKey) return;
    ifLeft(e, () => hand('${SiteKey.findChat.code}'));
  }, true);
''' : ''}  addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || e.ctrlKey || e.altKey || e.shiftKey || e.metaKey) return;
    let closed = false;
    const cancel = () => { closed = true; };
    addEventListener('cancel', cancel, true);
    // Once every handler of the page's had it, and its dialog's close ran.
    setTimeout(() => {
      removeEventListener('cancel', cancel, true);
      if (!e.defaultPrevented && !closed) hand('${SiteKey.escape.code}');
    });
  }, true);
${links ? _handedLinks(stays: stays, windows: !phone, namesPress: _namesPress) : ''}})();
''';
}

/// Whether the platform's view says, of a move it asks the app of, whether a
/// press of yours began it: WebView2 and Android's do, and WebKit doesn't.
bool get _namesPress => switch (defaultTargetPlatform) {
  TargetPlatform.windows || TargetPlatform.android => true,
  _ => false,
};

/// The lines of [handedKeys] that hand the app a page's links' middle
/// clicks and Shift+clicks, and, where it [stays], its plain ones, but on a
/// link to a window of its own where the app gives [windows], and on one a
/// script clicks, stopped unless the browser [namesPress]; each with its
/// address, and, where it stays, as its Markdown file has it in Files.
String _handedLinks({
  required bool stays,
  required bool windows,
  required bool namesPress,
}) =>
    '''
  // The web address of the link clicked, if one was: in the page or in a
  // shadow root of it, and not a download.
  const linkIn = (e) => {
    for (const node of e.composedPath()) {
      if ((node instanceof HTMLAnchorElement || node instanceof HTMLAreaElement)
          && node.hasAttribute('href') && !node.hasAttribute('download')
          && (node.protocol === 'http:' || node.protocol === 'https:')) {
        return ${stays ? 'window.__ruddr?.part(node.href) ? null : [node.href, ...(window.__ruddr?.written(node) ?? [])]' : '[node.href]'};
      }
    }
    return null;
  };
  const handLinks = (type, wayOf) => addEventListener(type, (e) => {
    const way = wayOf(e);
    const link = way === null ? null : linkIn(e);
    if (link === null) return;
${stays ? '''    if (!e.isTrusted) ${namesPress ? 'return' : 'return ifLeft(e, () => {})'};
''' : ''}    ifLeft(e, () => {
      try { window.flutter_inappwebview.callHandler('$siteLinksHandler', way, ...link); } catch (_) {}
    });
  }, true);
  handLinks('auxclick', (e) => e.button === 1 ? 'behind' : null);
  handLinks('click', (e) => e.button === 0 && e.shiftKey && !e.ctrlKey
      && !e.altKey && !e.metaKey ? 'glance' : null);
${stays ? '''
  // Whether the link clicked asks for a window, which the browser asks for; but
  // one to a file of its Markdown file's repository, in Files, opens there.
  const asksWindow = (e) => e.composedPath().some((node) =>
      node.target && !/^_(self|top|parent)\$/i.test(node.target) && node.href)
      && !toFile(linkIn(e));
  const toFile = (link) => link?.length > 1 && link[0].startsWith(location.origin + '/');
  handLinks('click', (e) => e.button === 0 && !e.shiftKey && !e.ctrlKey
      && !e.altKey && !e.metaKey${windows ? ' && !asksWindow(e)' : ''} ? 'front' : null);
''' : ''}''';

/// The colour a page's document paints behind all it holds, its red, green and
/// blue, as a browser takes it: its root's own background, else its body's.
/// Null where neither paints one, or it's a picture, a gradient or one that
/// shows what's behind it. With `turned`, once the page has drawn what changed,
/// and the background's own transition has ended. Drawn on a canvas, which gives
/// a colour's bytes however the page writes it.
const pageGround = r'''
(async (turned) => {
  const holds = () => [document.documentElement, document.body].filter(Boolean);
  if (turned) {
    const frame = () => new Promise((drawn) => requestAnimationFrame(drawn));
    await frame();
    await frame();
    await Promise.allSettled(holds()
      .flatMap((each) => each.getAnimations())
      .filter((each) => (each.transitionProperty || '').startsWith('background'))
      .map((each) => each.finished));
  }
  const canvas = document.createElementNS('http://www.w3.org/1999/xhtml', 'canvas');
  canvas.width = canvas.height = 1;
  const dot = canvas.getContext('2d', { willReadFrequently: true });
  for (const each of holds()) {
    const { backgroundColor, backgroundImage } = getComputedStyle(each);
    if (backgroundImage !== 'none') return null;
    dot.clearRect(0, 0, 1, 1);
    dot.fillStyle = backgroundColor;
    dot.fillRect(0, 0, 1, 1);
    const [red, green, blue, alpha] = dot.getImageData(0, 0, 1, 1).data;
    if (alpha === 255) return [red, green, blue];
    if (alpha > 0) return null;
  }
  return null;
})
''';

/// What reads a site's [pageGround], which leaves nothing in it.
const siteGround = 'return await ($pageGround)(turned);';

/// Where the site's icon is: the one the page names, or the one sites keep
/// at their root.
const siteIcon = r'''
(() => {
  const named = document.querySelector('link[rel~="icon" i]');
  return named ? named.href : new URL('/favicon.ico', location.href).href;
})()
''';

/// A touchpad's pans for one view's page, [by] the fingers moved at [at] in
/// the page's points, sent by [_send] one at a time as they come (L45):
/// what comes while the page takes the last goes with the next, summed,
/// where the fingers are by then. A page's and a site's alike (L106).
class _Pans {
  _Pans(this._send);

  final Future<void> Function(Offset at, Offset by) _send;

  /// A pan not yet sent to the page, and where it is.
  Offset _panning = Offset.zero;
  Offset _at = Offset.zero;
  bool _sending = false;

  void add(Offset at, Offset by) {
    _panning += by;
    _at = at;
    if (!_sending) unawaited(_sendAll());
  }

  Future<void> _sendAll() async {
    _sending = true;
    try {
      while (_panning != Offset.zero) {
        final by = _panning;
        _panning = Offset.zero;
        await _send(_at, by);
      }
    } catch (_) {
      // A page that went or has no script scrolls by none.
      _panning = Offset.zero;
    } finally {
      _sending = false;
    }
  }
}

/// The body of a function that scrolls by a touchpad's pan, `dx` and `dy`,
/// the innermost element under `x` and `y` that can still scroll that way,
/// or the page, at once, as Edge follows the fingers: the page script's
/// `pan`, for a site, which keeps none of what a pan leaves of a pixel.
/// A scroller the gesture's pans moved, in `latched` by its place as the
/// last one told it, is the one it moves that way again, as Edge keeps a
/// gesture's scroller until the fingers lift; it tells where each one it
/// moved is: `page` for the page, or its place among its parents'
/// children from the document's root, which keeps nothing in the site.
const sitePan = r'''
const placeOf = (el) => {
  if (el === document.scrollingElement) return 'page';
  const place = [];
  for (; el !== document.documentElement; el = el.parentElement) {
    if (!el.parentElement) return null;
    place.unshift(Array.prototype.indexOf.call(el.parentElement.children, el));
  }
  return place;
};
const at = (place) => {
  if (place === 'page') return document.scrollingElement;
  let el = document.documentElement;
  for (const i of place) el = el && el.children[i];
  return el || null;
};
const can = (el, across, d) => {
  const style = getComputedStyle(el);
  if (!/(auto|scroll|overlay)/.test(across ? style.overflowX : style.overflowY)) return false;
  if (across) return d < 0 ? el.scrollLeft > 0 : el.scrollLeft + el.clientWidth < el.scrollWidth - 1;
  return d < 0 ? el.scrollTop > 0 : el.scrollTop + el.clientHeight < el.scrollHeight - 1;
};
const scroller = (across, d) => {
  for (let el = document.elementFromPoint(x, y); el && el !== document.body
      && el !== document.documentElement; el = el.parentElement) {
    if (can(el, across, d)) return el;
  }
  return document.scrollingElement;
};
const by = (el, left, top) => el.scrollTo({
  left: el.scrollLeft + left, top: el.scrollTop + top, behavior: 'instant',
});
const kept = (key, across, d) => {
  if (!d) return null;
  const place = latched[key];
  return (place && at(place)) || scroller(across, d);
};
const sx = kept('x', true, dx);
const sy = kept('y', false, dy);
if (sx && sx === sy) {
  by(sx, dx, dy);
} else {
  if (sx) by(sx, dx, 0);
  if (sy) by(sy, 0, dy);
}
const told = {};
if (sx) told.x = placeOf(sx);
if (sy) told.y = placeOf(sy);
return told;
''';

/// WebView2 in the window, made once for as long as it shows and disposed
/// with it, with the page's [script] in the page's world, or none for a
/// site. It draws the page at its own pixels under the app's zoom,
/// unstretched as it resizes, and a wheel's notch scrolls it as far as
/// Edge's (the plugin as the app forks it, L45); a touchpad's gesture's
/// start goes to [onPanStart] and its pans to [onPan], in the page's
/// points, and where it goes to [onAddress], its title to [onTitle], and
/// each page it loads to [onLoaded]. One [keepAlive] keeps its view from
/// one build to the next, a site's with the head's keys in it
/// ([siteKeys]), the window a page asked for when [window] names one, and
/// each window it asks for going to [onWindow]; [onBuilt] tells as each
/// build comes into the window and goes. Its renderer going, as Android
/// ends it under memory pressure or WebKit its content process on a Mac,
/// goes to [onGone], which every view of the app hears: one that didn't
/// would take the app down with it (A93, A123).
class _WebView extends StatefulWidget {
  const _WebView({
    required this.environment,
    required this.onCreated,
    required this.onPan,
    required this.onGone,
    this.onPanStart,
    this.script = true,
    this.keepAlive,
    this.onLeft,
    this.onBuilt,
    this.onAddress,
    this.onTitle,
    this.onLoaded,
    this.onStarted,
    this.onFailed,
    this.answers = true,
    this.window,
    this.onWindow,
    this.proxyKey,
    this.onMove,
    this.onTextScale,
  });

  final PlatformWebViewEnvironment? environment;
  final void Function(PlatformInAppWebViewController controller) onCreated;
  final void Function(Offset at, Offset by) onPan;
  final void Function() onGone;
  final void Function()? onPanStart;
  final bool script;
  final InAppWebViewKeepAlive? keepAlive;

  /// It goes from the window, and the controller it was given last speaks no
  /// more.
  final void Function(PlatformInAppWebViewController controller)? onLeft;
  final void Function(bool built)? onBuilt;
  final void Function(Uri url)? onAddress;
  final void Function(String title)? onTitle;
  final void Function()? onLoaded;

  /// Its main frame starts loading a page.
  final void Function()? onStarted;

  /// Its main frame's page didn't load (L256): it couldn't reach its
  /// address, or, with [answers], its server answered with an error. A
  /// load it was taken from, as by the next, failed nowhere.
  final void Function(LoadFailed failed)? onFailed;

  /// Whether a server's error answer fails its page, as the app's own
  /// server's does, rather than show it, as a site's own 404 page shows.
  final bool answers;

  /// The window a page asked for, which its view becomes as it's made
  /// ([PageWeb.site]); null for a view of its own.
  final int? window;

  /// A window its page asks for, at its address and by the id the plugin
  /// holds it under: whether the app takes it, for a view made with that
  /// id ([window]), rather than have the plugin load it in place; [pressed]
  /// as its platform says that a press of yours began it. WebKit says of none
  /// but asks for those alone, but on a link a script clicks, which the page's
  /// lines stop ([handedKeys]).
  final FutureOr<bool> Function(Uri url, int window, {required bool pressed})?
  onWindow;

  /// What it answers the server's proxy with as it asks for a key, on the
  /// phone, whose localhost the proxy reaches (S375); null for none.
  final ProxyKey? proxyKey;

  /// Its page moves to an address by itself, [posts] as a form's POST does,
  /// [pressed] where its platform says that a press of yours began it, which
  /// WebKit never does: whether it goes on, or the app takes it from there. A
  /// page of Ruddr's asks on every system, as it never leaves its view (A727);
  /// a site on an iPhone alone, whose proxy takes names alone (S552), where
  /// Android's takes loopback's addresses too, and asks for none.
  final Future<bool> Function(
    Uri url, {
    required bool posts,
    required bool pressed,
  })?
  onMove;

  final ValueChanged<double>? onTextScale;

  @override
  State<_WebView> createState() => _WebViewState();
}

/// The answer to a web view asked for a key ([HttpAuthResponse]): null for
/// the view's own, as with no answer of the app's.
typedef ProxyKey =
    HttpAuthResponse? Function(HttpAuthenticationChallenge challenge);

class _WebViewState extends State<_WebView> {
  PlatformInAppWebViewController? _controller;

  /// Where its page last moved that the app took from there
  /// ([_WebView.onMove]): WebKit may tell that move, as it's stopped, as a load
  /// that failed, and WebView2 a page of Ruddr's as its own page's, until its
  /// next load starts.
  Uri? _sentOn;

  /// Has a popup's view on an iPhone lose nothing it says before it's heard.
  /// The plugin asks of its first move, and says what it does, as it makes
  /// the view, before the app hears that view's channel, which keeps one word
  /// meanwhile, the last: a move whose ask was lost so went on to its
  /// address (L696).
  void _hearsAll() {
    final keepAlive = widget.keepAlive;
    if (!_onIOS || widget.window == null || keepAlive == null) return;
    ServicesBinding.instance.channelBuffers.resize(
      'com.pichillilorenzo/flutter_inappwebview_${keepAlive.id}',
      _wordsHeld,
    );
  }

  /// How many of a view's words wait for the app to hear them, far more than
  /// it says as it's made.
  static const _wordsHeld = 100;

  /// Whether the page's own [action] goes on.
  Future<NavigationActionPolicy> _moves(NavigationAction action) async {
    final url = action.request.url?.uriValue;
    if (url == null ||
        !action.isForMainFrame ||
        await widget.onMove!(
          url,
          posts: (action.request.method ?? 'GET').toUpperCase() != 'GET',
          pressed: action.hasGesture ?? false,
        )) {
      return NavigationActionPolicy.ALLOW;
    }
    _sentOn = url;
    return NavigationActionPolicy.CANCEL;
  }

  late final PlatformInAppWebViewWidget _view = PlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams(
      webViewEnvironment: widget.environment,
      keepAlive: widget.keepAlive,
      initialUserScripts: UnmodifiableListView([
        if (widget.script)
          UserScript(
            source: pageScript,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          )
        else if (widget.keepAlive != null)
          UserScript(
            // The phone keeps its own screen for a site, its links' clicks
            // the view's (live.md, *Round 2*).
            source: _onPhone ? handedKeys(head: true) : siteKeys,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          ),
        // An iPhone's view lays the page out at its own width, as
        // Android's does without its wide viewport, below.
        if (_onIOS)
          UserScript(
            source: phoneViewport,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          ),
        if (_onIOS && widget.onMove != null)
          UserScript(
            source: formsByName,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          ),
      ]),
      windowId: widget.window,
      initialSettings: InAppWebViewSettings(
        isInspectable: kDebugMode,
        // On the phone, the page is laid out at the view's own width, as
        // WebView2 lays it out docked, never at a desktop's width zoomed
        // out to fit, which drew its words a few pixels high; a pinch still
        // zooms it (design page 9 v3, *Phone*, rule 1; L56). WebView2 has
        // neither setting, nor has WebKit, whose iPhone view takes
        // [phoneViewport] instead.
        useWideViewPort: false,
        loadWithOverviewMode: false,
        // On Android, the view draws into a texture in the app's own
        // frames, never as hybrid composition's views over them, which
        // took twice the raster a frame under a sheet on the phone and
        // most of its frames over budget (A178). Elsewhere it's the
        // plugin's default, which only Android reads.
        useHybridComposition: !_onAndroid,
        // A load that fails paints no error page of WebView2's own before
        // the app's draws over the view, on the failure's news (L352;
        // loading.md, *Out of reach*). A Mac's view draws none. Android's
        // plugin would load a blank page after the failure instead, so the
        // phone keeps its own.
        disableDefaultErrorPage: !_onAndroid,
        // Words selected in a page on the phone offer no other app's text
        // action, as Translate's or an assistant's, which Android's view
        // would add to its menu (docs.md, *In a chat*). Only Android reads
        // it.
        disabledActionModeMenuItems: ActionModeMenuItem.MENU_ITEM_PROCESS_TEXT,
        // An iPhone's view loads plain HTTP from the same hosts alone as
        // Android's, whatever iOS's version ([plainHttpOnIPhone]).
        contentBlockers: _onIOS ? plainHttpOnIPhone : const [],
      ),
      onWebViewCreated: (controller) => widget.onCreated(
        _controller = controller as PlatformInAppWebViewController,
      ),
      onUpdateVisitedHistory: (_, url, _) {
        if (url != null) widget.onAddress?.call(url.uriValue);
      },
      onTitleChanged: widget.onTitle == null
          ? null
          : (_, title) => widget.onTitle!(title ?? ''),
      onLoadStop: widget.onLoaded == null ? null : (_, _) => widget.onLoaded!(),
      onLoadStart: (_, _) {
        if (widget.script) _sentOn = null;
        widget.onStarted?.call();
      },
      // Only the main frame's: one the view doesn't say a frame of, as a
      // Mac's failed navigation, is its page's (L256).
      onReceivedError: widget.onFailed == null
          ? null
          : (_, request, error) {
              if (!(request.isForMainFrame ?? true) ||
                  error.type == WebResourceErrorType.CANCELLED ||
                  _sentOn != null &&
                      (widget.script || request.url.uriValue == _sentOn)) {
                return;
              }
              widget.onFailed!(LoadFailed.unreached(request, error));
            },
      onReceivedHttpError: widget.onFailed == null || !widget.answers
          ? null
          : (_, request, response) {
              if (!(request.isForMainFrame ?? true)) return;
              widget.onFailed!(
                LoadFailed.answered(request, response.statusCode),
              );
            },
      // Only the phone's views reach localhost through the server's proxy,
      // which asks them for the paired token (S375): a desktop's view answers
      // a sign-in as it did.
      onReceivedHttpAuthRequest: _onAndroid && widget.proxyKey != null
          ? (_, challenge) async => widget.proxyKey!(challenge)
          : null,
      shouldOverrideUrlLoading:
          (_onIOS || widget.script) && widget.onMove != null
          ? (_, action) => _moves(action)
          : null,
      onRenderProcessGone: (_, _) => widget.onGone(),
      onWebContentProcessDidTerminate: (_) => widget.onGone(),
      // Android asks for none without `supportMultipleWindows`, left off:
      // the phone's links to a window load in place, as they did.
      onCreateWindow: widget.onWindow == null
          ? null
          : (_, action) async => widget.onWindow!(
              action.request.url?.uriValue ?? Uri.parse('about:blank'),
              action.windowId,
              pressed: action.hasGesture ?? true,
            ),
    ),
  );

  @override
  void initState() {
    super.initState();
    _hearsAll();
    widget.onBuilt?.call(true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.onTextScale?.call(
      MediaQuery.textScalerOf(context).scale(FontSizes.m) / FontSizes.m,
    );
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerPanZoomStart: (_) => widget.onPanStart?.call(),
    onPointerPanZoomUpdate: (event) =>
        widget.onPan(event.localPosition, event.localPanDelta),
    child: _view.build(context),
  );

  @override
  void dispose() {
    _view.dispose();
    if (_controller case final controller?) widget.onLeft?.call(controller);
    widget.onBuilt?.call(false);
    super.dispose();
  }
}

/// A page the app serves as one place opens it: an agent's page
/// ([PageWeb.pageRoot]), or a Markdown file of Files' ([PageWeb.fileRoot];
/// A269).
abstract interface class PageRoot {
  /// Where version [version] of it is served, its file [file] at [address].
  Future<Uri> urlOf(int version, String file, {String address});

  /// Lets it go: its addresses are served no more, and once this completes,
  /// nothing listens where they were.
  Future<void> drop();
}

/// What [WebPageWeb] serves as one place opens it (A740): at a port of its own,
/// so that its browser takes it for a site apart from every other's, and under
/// a word of its own, which its page reads in its address and nobody else is
/// given. Both are made as it opens, and kept nowhere.
sealed class _Root implements PageRoot {
  _Root(this._web, this.name);

  final WebPageWeb _web;

  /// What it goes by in its addresses, as `p1` for page 1, and `f0` for the
  /// first Markdown file of Files'.
  final String name;
  final word = newSecretWord();

  /// Its server, from the first of its addresses asked for on, its port, and
  /// once it serves there.
  Future<HttpServer>? _server;
  int? port;
  Future<void>? _serving;
  var _dropped = false;

  /// The host its addresses name: this computer, by number, and its port.
  String get host => '${InternetAddress.loopbackIPv4.address}:$port';

  @override
  Future<Uri> urlOf(int version, String file, {String address = ''}) async {
    await (_serving ??= _serves());
    final path = '$word/$name/v$version/${WebPageWeb._encoded(file)}';
    return Uri.parse('http://$host/$path$address');
  }

  Future<void> _serves() async {
    final server = await (_server = _web._bind());
    port = server.port;
    if (_dropped) return server.close(force: true);
    server.listen((request) => unawaited(_web._answer(request, this)));
    await _web._portsMoved();
  }

  @override
  Future<void> drop() async {
    if (_dropped) return;
    _dropped = true;
    _web._roots.remove(this);
    if (_server case final server?) {
      await (await server).close(force: true);
      await _web._portsMoved();
    }
  }

  /// Answers [request] with the file at [path] of its version [version], what
  /// that loads from the root [under] its word.
  Future<void> answers(
    HttpRequest request,
    int version,
    String path, {
    required String under,
  });
}

/// An agent's page, each file as the server keeps it.
final class _AgentPageRoot extends _Root {
  _AgentPageRoot(WebPageWeb web, this.page) : super(web, 'p${page.value}');

  final PageId page;

  @override
  Future<void> answers(
    HttpRequest request,
    int version,
    String path, {
    required String under,
  }) {
    final backend = _web.backend;
    return answerPageFile(
      request,
      path,
      root: under,
      whole: () async =>
          Stream.value(await backend.agentPageFile(page, version, path)),
      part: (range) => backend.agentPageFilePart(page, version, path, range),
    );
  }
}

/// A Markdown file of Files' (A269): its page, `<its path>.html`, that
/// version's drawing, the same at each load ([PageWeb.fileRoot]), none for a
/// version it keeps no drawing of; and any other file, as a page loads one
/// beside it, read from the worktree.
final class _FileRoot extends _Root {
  _FileRoot(
    WebPageWeb web,
    int number,
    this.project,
    this.worktree,
    this.path,
    this.drawn,
  ) : super(web, 'f$number');

  final ProjectId project;
  final String worktree;
  final String path;
  final String? Function(int version) drawn;

  /// Whether [url] is one of these, as [urlOf] makes them.
  static bool serves(Uri url) =>
      url.pathSegments.elementAtOrNull(1)?.startsWith('f') ?? false;

  @override
  Future<void> answers(
    HttpRequest request,
    int version,
    String path, {
    required String under,
  }) async {
    final backend = _web.backend;
    if (path != '${this.path}.html') {
      return answerPageFile(
        request,
        path,
        root: under,
        whole: () async =>
            Stream.value(await backend.filesPageFile(project, worktree, path)),
        part: (range) =>
            backend.filesPageFilePart(project, worktree, path, range),
      );
    }
    final response = request.response;
    final html = drawn(version);
    if (html == null) {
      response.statusCode = HttpStatus.notFound;
      return;
    }
    response.headers.contentType = contentTypeOf(path);
    response.add(utf8.encode(withOwnLetters(html, isPage: true, root: under)));
  }
}
