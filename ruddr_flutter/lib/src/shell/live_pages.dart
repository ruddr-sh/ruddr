import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener, Offset;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../model/chat.dart';
import '../model/web_address.dart';
import '../theme/form_factor.dart';
import 'decisions_state.dart';
import 'kept_places.dart' show onceChatsAreStill;
import 'menu_toast.dart';
import 'page_life.dart';
import 'page_web.dart';
import 'pages_elsewhere.dart';
import 'time.dart';
import 'trail.dart';
import 'window_place.dart';

// Live pages (live.md; design page 19; L105): each chat's web pages by
// their address stay as you left them while you're away, within limits,
// and come back across a Reopen and a restart, asleep in their places.

/// A chat's web page by its address (live.md): where it is, its title and
/// the site's icon as it told them, whether it can go back and forward,
/// whether you pinned it, and whether it's asleep.
@immutable
class LivePage {
  const LivePage({
    required this.id,
    required this.chat,
    required this.url,
    this.title = '',
    this.icon,
    this.canBack = false,
    this.canForward = false,
    this.pinned = false,
    this.asleep = false,
    this.sleptAt,
    this.woke,
  });

  /// Which it is, in this window.
  final int id;

  /// The chat it was opened from; null for none, as from a project's view.
  final ChatId? chat;

  final Uri url;

  /// Its title, empty while it told none.
  final String title;

  final Uri? icon;
  final bool canBack;
  final bool canForward;

  /// Whether it stays awake while you're away, past the limits.
  final bool pinned;

  /// Whether it holds no memory, only its place, title and address, and
  /// opens again from its address as it shows.
  final bool asleep;

  /// When it fell asleep, as this window put it to sleep; null for one
  /// that came asleep from the window before, or awake.
  final DateTime? sleptAt;

  /// When it had fallen asleep, as it woke from that: the line saying so
  /// shows over it until you close it, or the page goes (live.md).
  final DateTime? woke;

  /// What its tab and its row say: its title, or its site's.
  String get label => title.isNotEmpty ? title : siteOf(url);

  LivePage copyWith({
    Uri? url,
    String? title,
    Uri? icon,
    bool? canBack,
    bool? canForward,
    bool? pinned,
    bool? asleep,
    DateTime? Function()? sleptAt,
    DateTime? Function()? woke,
  }) => LivePage(
    id: id,
    chat: chat,
    url: url ?? this.url,
    title: title ?? this.title,
    icon: icon ?? this.icon,
    canBack: canBack ?? this.canBack,
    canForward: canForward ?? this.canForward,
    pinned: pinned ?? this.pinned,
    asleep: asleep ?? this.asleep,
    sleptAt: sleptAt == null ? this.sleptAt : sleptAt(),
    woke: woke == null ? this.woke : woke(),
  );

  @override
  bool operator ==(Object other) =>
      other is LivePage &&
      other.id == id &&
      other.chat == chat &&
      other.url == url &&
      other.title == title &&
      other.icon == icon &&
      other.canBack == canBack &&
      other.canForward == canForward &&
      other.pinned == pinned &&
      other.asleep == asleep &&
      other.sleptAt == sleptAt &&
      other.woke == woke;

  @override
  int get hashCode => Object.hash(
    id,
    chat,
    url,
    title,
    icon,
    canBack,
    canForward,
    pinned,
    asleep,
    sleptAt,
    woke,
  );

  @override
  String toString() =>
      'LivePage($id, $url${pinned ? ', pinned' : ''}'
      '${asleep ? ', asleep' : ''})';
}

/// The site [url] is on, as a page's head says it: its host, and its port
/// when it names one, as `localhost:5173`.
String siteOf(Uri url) =>
    url.hasPort && url.host.isNotEmpty ? '${url.host}:${url.port}' : url.host;

/// Every chat's live pages, in the order they were opened; each chat's on
/// screen in its panel; and the one on screen, if one is.
@immutable
class LivePages {
  const LivePages({
    this.pages = const [],
    this.current = const {},
    this.onScreen,
  });

  final List<LivePage> pages;

  /// The page each chat's panel shows, by the chat.
  final Map<ChatId?, int> current;

  /// The page the window shows now.
  final int? onScreen;

  /// Chat [chat]'s pages, as its tabs stand: pinned ones first, then the
  /// rest, each as they were opened.
  List<LivePage> of(ChatId? chat) => [
    for (final page in pages)
      if (page.chat == chat && page.pinned) page,
    for (final page in pages)
      if (page.chat == chat && !page.pinned) page,
  ];

  /// Page [id], or null once it closed.
  LivePage? byId(int? id) => pages.where((each) => each.id == id).firstOrNull;

  /// The page chat [chat]'s panel shows.
  LivePage? currentOf(ChatId? chat) => byId(current[chat]);

  /// How many are awake, across the chats.
  int get awake => pages.where((each) => !each.asleep).length;

  /// How many are pinned, across the chats.
  int get pinned => pages.where((each) => each.pinned).length;

  LivePages copyWith({
    List<LivePage>? pages,
    Map<ChatId?, int>? current,
    int? Function()? onScreen,
  }) => LivePages(
    pages: pages ?? this.pages,
    current: current ?? this.current,
    onScreen: onScreen == null ? this.onScreen : onScreen(),
  );

  @override
  bool operator ==(Object other) =>
      other is LivePages &&
      listEquals(other.pages, pages) &&
      mapEquals(other.current, current) &&
      other.onScreen == onScreen;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(pages),
    Object.hashAll(current.entries.map((e) => (e.key, e.value))),
    onScreen,
  );
}

/// A link Shift+clicked open in a Glance (live.md, *Round 2: the head beside
/// the page*; web-nav/p3 A): its view, by the [id] its tab takes among
/// [chat]'s once it's opened as one; the tab it was asked from ([from]), over
/// which it stands, or the pane ([over]; A808); where its page is now, its
/// title, its site's icon and its history, as it tells them; where it was
/// asked, in the window ([at]); and how it [leaves], once it does.
@immutable
class LiveGlance {
  const LiveGlance({
    required this.id,
    required this.chat,
    this.from,
    this.over,
    required this.url,
    this.title = '',
    this.icon,
    this.canBack = false,
    this.canForward = false,
    this.at,
    this.leaves,
  });

  final int id;
  final ChatId? chat;

  /// The tab it was asked from; null for one asked for anywhere else.
  final int? from;

  /// The pane it was asked in, for one no tab asked for.
  final GlanceGround? over;

  final Uri url;
  final String title;
  final Uri? icon;

  /// Whether its page's own history goes back, or forward, which its tab
  /// keeps once it opens as one.
  final bool canBack;
  final bool canForward;

  final Offset? at;
  final GlanceLeaves? leaves;

  /// What its bar says: its title, or its site's.
  String get label => title.isNotEmpty ? title : siteOf(url);

  LiveGlance copyWith({
    Uri? url,
    String? title,
    Uri? icon,
    bool? canBack,
    bool? canForward,
    GlanceLeaves? leaves,
  }) => LiveGlance(
    id: id,
    chat: chat,
    from: from,
    over: over,
    url: url ?? this.url,
    title: title ?? this.title,
    icon: icon ?? this.icon,
    canBack: canBack ?? this.canBack,
    canForward: canForward ?? this.canForward,
    at: at,
    leaves: leaves ?? this.leaves,
  );

  @override
  bool operator ==(Object other) =>
      other is LiveGlance &&
      other.id == id &&
      other.chat == chat &&
      other.from == from &&
      other.over == over &&
      other.url == url &&
      other.title == title &&
      other.icon == icon &&
      other.canBack == canBack &&
      other.canForward == canForward &&
      other.at == at &&
      other.leaves == leaves;

  @override
  int get hashCode => Object.hash(
    id,
    chat,
    from,
    over,
    url,
    title,
    icon,
    canBack,
    canForward,
    at,
    leaves,
  );
}

/// What a Glance no tab asked for stands over: the [pane] of the window's it
/// was asked in; the [place] its link or its door stands in there, which ‹ goes
/// back to from its tab; and whether its tab opens in that pane, over which it
/// [widens] as it does.
typedef GlanceGround = ({Object pane, Place place, bool widens});

/// How a Glance leaves: it folds back where it was asked, as ✕, Escape or a
/// click outside close it, or it widens to the panel as it opens as a tab.
enum GlanceLeaves { closes, asTab }

/// The Glance open, if one is ([LiveGlance]), as the live pages open it,
/// make it a tab and close it ([LivePagesNotifier.glance]).
final liveGlanceProvider = NotifierProvider<LiveGlances, LiveGlance?>(
  LiveGlances.new,
);

/// Holds the Glance open, which only the live pages change.
class LiveGlances extends Notifier<LiveGlance?> {
  @override
  LiveGlance? build() => null;

  void _set(LiveGlance? glance) => state = glance;
}

/// The limits live pages are held to (live.md, *Awake within limits*;
/// pages/p3 A): how many stay awake across the chats, how many of them
/// you can pin, and how long one out of sight stays awake.
@immutable
final class LiveLimits {
  const LiveLimits._({required this.awake, required this.pinned});

  /// The desktop's: 6 awake, 4 of them pinned.
  static const desktop = LiveLimits._(awake: 6, pinned: 4);

  /// The phone's: 2 awake, 1 of them pinned, so that a page opened beside
  /// a pinned one stays awake as you look at another (live.md; A93).
  static const phone = LiveLimits._(awake: 2, pinned: 1);

  /// How long one out of sight stays awake, on either.
  static const away = Duration(minutes: 30);

  final int awake;
  final int pinned;
}

/// The limits on this device: the phone's on Android, else the desktop's.
final liveLimitsProvider = Provider<LiveLimits>(
  (ref) => ref.watch(onPhoneProvider) ? LiveLimits.phone : LiveLimits.desktop,
);

/// The file the window keeps each chat's live pages in on this machine,
/// beside its other settings ([keptFileHere]): each page's chat, address,
/// title, icon and pin, in its order, and which its chat's panel shows.
class LivePagesFile with KeptWhole<LivePages> {
  LivePagesFile(this.file);

  final File file;

  /// `live_pages.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static LivePagesFile? here() => switch (keptFileHere('live_pages.json')) {
    final file? => LivePagesFile(file),
    null => null,
  };

  /// What's kept, every page asleep in its place; none while nothing is,
  /// or what's kept can't be read as pages.
  @override
  Future<LivePages> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return const LivePages();
    }
  }

  /// Keeps [pages], whole or not at all ([writeWhole]).
  @override
  Future<void> write(LivePages pages) => writeWhole(file, encode(pages));

  /// [kept] as pages, every one asleep in its place; none when it can't be
  /// read as pages.
  static LivePages decode(String kept) {
    try {
      if (jsonDecode(kept) case {'pages': final List<Object?> listed}) {
        final pages = <LivePage>[];
        final current = <ChatId?, int>{};
        for (final each in listed) {
          if (each case {'url': final String address} && final Map map) {
            final url = Uri.tryParse(address);
            if (url == null) continue;
            final chat = switch (map['chat']) {
              final int chat => ChatId(chat),
              _ => null,
            };
            final page = LivePage(
              id: pages.length + 1,
              chat: chat,
              url: url,
              title: switch (map['title']) {
                final String title => title,
                _ => '',
              },
              icon: switch (map['icon']) {
                final String icon => Uri.tryParse(icon),
                _ => null,
              },
              pinned: map['pinned'] == true,
              asleep: true,
            );
            pages.add(page);
            if (map['current'] == true) current[chat] = page.id;
          }
        }
        return LivePages(pages: pages, current: current);
      }
    } on FormatException {
      // Not pages.
    }
    return const LivePages();
  }

  /// [pages] as they're kept: each page's chat, address, title, icon and
  /// pin, in its order, and which its chat's panel shows.
  static String encode(LivePages pages) => jsonEncode({
    'pages': [
      for (final page in pages.pages)
        {
          if (page.chat case final chat?) 'chat': chat.value,
          'url': '${page.url}',
          if (page.title.isNotEmpty) 'title': page.title,
          if (page.icon case final icon?) 'icon': '$icon',
          if (page.pinned) 'pinned': true,
          if (pages.current[page.chat] == page.id) 'current': true,
        },
    ],
  });
}

/// Where the window keeps its live pages, which `main` sets on a desktop;
/// none in tests, unless one gives it.
final livePagesFileProvider = Provider<LivePagesFile?>((ref) => null);

/// The live pages the window starts with, as the window before kept them
/// ([LivePagesFile]), which `main` sets: each asleep in its place.
final livePagesAtStartProvider = Provider<LivePages>(
  (ref) => const LivePages(),
);

/// What the app's door to the web says in place of opening an address,
/// where it opens none: the demo's (A391; A382's map, §4, *The two doors to
/// the web*), "The demo opens no web pages". None where it opens them.
/// Its other door, to the browser, is [launchLinkProvider]'s.
final webShutProvider = Provider<String?>((ref) => null);

/// Opens [url] among [from]'s live pages, as the one it has at that address
/// or a new one after them (live.md, *Tabs*), or, [next], right after the
/// one on screen, as a new page asked for opens (live.md, *Round 2: the
/// head beside the page*), in the side panel under Pages
/// ([SidePanelNotifier.openWeb]), as [read] reads them: as a link or an
/// artifact's line opens it, on the desktop and on the phone, where it has
/// its own screen (A93), going back to the [place] it was opened from
/// ([SidePanelNotifier.openWeb]). It opens where this device does
/// ([addressHere]).
///
/// Where the app opens no web page, as in the demo ([webShutProvider]), it
/// opens nothing and its toast says so; on a Linux that has it draw none, the
/// page opens in your browser too ([openElsewhere]; A485).
void openLivePage(
  T Function<T>(ProviderListenable<T> provider) read,
  Uri url, {
  ChatId? from,
  bool next = false,
  Place? place,
}) {
  if (read(webShutProvider) case final words?) {
    read(menuToastProvider.notifier).show(words);
    return;
  }
  final at = read(
    livePagesProvider.notifier,
  ).open(addressHere(url), chat: from, next: next);
  read(sidePanelProvider.notifier).openWeb(at, from: from, place: place);
  openElsewhere(read, () => at);
}

/// Every chat's live pages ([LivePages]), and each awake one's view's
/// life ([SiteLife]).
final livePagesProvider = NotifierProvider<LivePagesNotifier, LivePages>(
  LivePagesNotifier.new,
);

/// Keeps the live pages within the device's limits ([liveLimitsProvider];
/// live.md, *Awake within limits*): up to its [LiveLimits.awake] stay
/// awake across the chats, each suspended while hidden; past that, the one
/// seen longest ago falls asleep, and so does one out of sight for
/// [LiveLimits.away]; a pinned one stays awake, and so does the one on
/// screen. Asleep, a page holds no view; shown, it wakes from its address,
/// saying so once. Each view's own life is its [SiteLife]'s: made, loaded,
/// heard, suspended with what the window drew of it as it leaves the
/// screen, and let go; this says which are awake. One whose view's renderer went, as Android
/// ends it, falls asleep in its place too (A93). The page on screen is the one the panel that
/// shows holds, as its chat's; each change is kept in the file, for the
/// next window. While the app is in the background, the web's timers stop
/// ([PageWeb.timers]), and run again as it comes back (A93).
class LivePagesNotifier extends Notifier<LivePages> {
  final _lives = <int, SiteLife>{};
  final _away = <int, Timer>{};

  /// When each was last on screen, in the order the window saw them.
  final _seen = <int, int>{};
  var _seenCount = 0;

  var _next = 1;

  /// The panel that shows, as the window heard it last.
  SidePanel _panel = const SidePanel();

  /// What the head's keys ask of each page, as they come from it.
  final _keys = StreamController<(int, SiteKey)>.broadcast();

  /// The window a site's page asked for, by the page it opens in, until
  /// that page's view is made to become it ([SiteLink.window]).
  final _windows = <int, int>{};

  /// How many panes show the Glance now, which folds away in them as it
  /// closes ([glanceShows]).
  var _glanceShown = 0;

  @override
  LivePages build() {
    final background = AppLifecycleListener(
      onHide: () => ref.read(pageWebProvider).timers(running: false),
      onShow: () => ref.read(pageWebProvider).timers(running: true),
    );
    ref.onDispose(() {
      background.dispose();
      for (final id in [..._lives.keys]) {
        _letGo(id);
      }
      for (final timer in _away.values) {
        timer.cancel();
      }
      unawaited(_keys.close());
    });
    final start = ref.read(livePagesAtStartProvider);
    _next = [for (final page in start.pages) page.id].fold(0, _max) + 1;
    ref.listen(sidePanelProvider, (_, panel) => _follow(panel));
    _panel = ref.read(sidePanelProvider);
    final held = _held(start, _panel);
    return _shown(held, _onScreenOf(held, _panel));
  }

  static int _max(int a, int b) => a > b ? a : b;

  /// The head's keys each page's view hears, by the page.
  Stream<(int, SiteKey)> get keys => _keys.stream;

  /// Page [id]'s surface, for what you ask of it now, as its head's Back or its
  /// reload's key do: awake from then on, where its chat is still fading in
  /// ([PageLife.wake]). Null for one asleep or closed.
  SiteSurface? surfaceOf(int id) => lifeOf(id)?.wake();

  /// Page [id]'s view's life, made as it is first shown awake, loading its
  /// address; null for one asleep or closed.
  SiteLife? lifeOf(int id) {
    final page = state.byId(id);
    if (page == null || page.asleep) return null;
    final made = _lives[id];
    if (made != null) return made;
    final web = ref.read(pageWebProvider);
    final window = _windows.remove(id);
    final life = SiteLife(
      window == null ? web.site : () => web.site(window: window),
      onceStill: (what) => onceChatsAreStill(ref, what),
      onAt: (at) => _went(id, at),
      onKey: (key) => _keys.add((id, key)),
      onLink: (link) => _linked(id, link),
      onGone: () => _lost(id),
    );
    _lives[id] = life;
    if (state.onScreen != id) life.pause();
    // A window a page asked for loads in it as that page has it.
    if (window == null) {
      unawaited(life.load(page.url).catchError((Object _) {}));
    }
    return life;
  }

  /// Opens [url] in [chat]'s panel: the page it has at that address
  /// ([sameAddress]), or a new one after its others (live.md, *Tabs*), or,
  /// [next], right after the one on screen ([_nextPlace]; live.md, *Round
  /// 2*). The address that page is at, as its view told it, is what the
  /// panel holds.
  Uri open(Uri url, {ChatId? chat, bool next = false}) {
    final shown = state.currentOf(chat);
    final there = shown != null && sameAddress(shown.url, url)
        ? shown
        : state
              .of(chat)
              .where((page) => sameAddress(page.url, url))
              .firstOrNull;
    if (there != null) {
      _put(state.copyWith(current: {...state.current, chat: there.id}));
      return there.url;
    }
    final (added, id) = _added(
      state,
      chat,
      url,
      at: next ? _nextPlace(chat) : null,
    );
    _put(added.copyWith(current: {...added.current, chat: id}));
    return url;
  }

  /// Where in the pages a new one of [chat]'s goes to stand right after the
  /// one on screen among its tabs: the first after the pinned ones while
  /// the page of Ruddr's beside them shows; else after the chat's current
  /// one, the one its panel shows or would, unless that one is pinned; else
  /// after them all.
  int? _nextPlace(ChatId? chat) {
    final pages = state.pages;
    final firstUnpinned = pages.indexWhere(
      (page) => page.chat == chat && !page.pinned,
    );
    if (_panel.pageShown != null) {
      return firstUnpinned < 0 ? null : firstUnpinned;
    }
    final current = state.currentOf(chat);
    if (current == null) return null;
    if (current.pinned) return firstUnpinned < 0 ? null : firstUnpinned;
    return pages.indexOf(current) + 1;
  }

  /// What page [id]'s view, or the Glance's, asks of [link] (live.md,
  /// *Round 2*): a middle click opens it in a new tab behind the one on
  /// screen, out of sight from the start ([_goneAway]); a window the page
  /// asked for, in a new tab in front, never in place; Shift+click, in a
  /// Glance over the panel, grown from where the pointer last went up on
  /// the view ([PageLife.pointerUp]), or, in the Glance itself, in its
  /// view.
  ///
  /// What stands elsewhere asks by [linked].
  void _linked(int id, SiteLink link) {
    final glance = ref.read(liveGlanceProvider);
    final inGlance = glance != null && glance.id == id;
    final ChatId? chat;
    if (inGlance) {
      chat = glance.chat;
    } else if (state.byId(id) case final page?) {
      chat = page.chat;
    } else {
      return;
    }
    if (inGlance && link.way == LinkWay.glance) {
      unawaited(_lives[id]?.load(link.url).catchError((Object _) {}));
      return;
    }
    _opens(link, chat: chat, from: id, at: _lives[id]?.pointerUp);
  }

  /// Opens [link], which a page of Ruddr's asks for from [place], among
  /// [chat]'s, as from a site ([_linked]; A727). Where the app opens no web
  /// page, as in the demo, its toast says so ([webShutProvider]).
  void linked(SiteLink link, {ChatId? chat, required Place place}) {
    if (_shut()) return;
    _opens(link, chat: chat, place: place);
  }

  /// Opens [url] in a Glance [over] the pane it was asked in, grown from [at],
  /// its tab among [chat]'s once it's opened as one (A808), as from a site
  /// ([_linked]), where the app opens web pages.
  void glance(Uri url, {ChatId? chat, required GlanceGround over, Offset? at}) {
    if (_shut()) return;
    _glances(addressHere(url), chat: chat, over: over, at: at);
  }

  /// Whether the app opens no web page, which its toast says.
  bool _shut() {
    final words = ref.read(webShutProvider);
    if (words == null) return false;
    ref.read(menuToastProvider.notifier).show(words);
    return true;
  }

  /// Opens [link] its way among [chat]'s, asked for by tab [from], a Glance
  /// grown from [at], or by a page of Ruddr's at [place].
  void _opens(
    SiteLink link, {
    required ChatId? chat,
    int? from,
    Place? place,
    Offset? at,
  }) {
    switch (link.way) {
      case LinkWay.behind:
        final (added, opened) = _added(
          state,
          chat,
          link.url,
          at: _nextPlace(chat),
        );
        _put(added);
        _goneAway(opened);
      case LinkWay.front:
        final (added, opened) = _added(
          state,
          chat,
          link.url,
          at: _nextPlace(chat),
        );
        if (link.window case final window?) _windows[opened] = window;
        _put(added.copyWith(current: {...added.current, chat: opened}));
        ref
            .read(sidePanelProvider.notifier)
            .openWeb(link.url, from: chat, place: place);
      case LinkWay.glance:
        _glances(link.url, chat: chat, from: from, at: at);
    }
  }

  /// Opens [url] in the Glance, in place of the one open, if one is, asked for
  /// by tab [from], or [over] a pane, grown from [at].
  void _glances(
    Uri url, {
    required ChatId? chat,
    int? from,
    GlanceGround? over,
    Offset? at,
  }) {
    _endGlance();
    final opened = _next++;
    final life = SiteLife(
      ref.read(pageWebProvider).site,
      onceStill: (what) => onceChatsAreStill(ref, what),
      onAt: (at) => _went(opened, at),
      onKey: (key) => _keys.add((opened, key)),
      onLink: (link) => _linked(opened, link),
      onGone: () => _lost(opened),
    );
    _lives[opened] = life;
    unawaited(life.load(url).catchError((Object _) {}));
    ref
        .read(liveGlanceProvider.notifier)
        ._set(
          LiveGlance(
            id: opened,
            chat: chat,
            from: from,
            over: over,
            url: url,
            at: at,
          ),
        );
  }

  /// The Glance's view's life, while one is open.
  SiteLife? get glanceLife => _lives[ref.read(liveGlanceProvider)?.id];

  /// Closes the Glance, as ✕, Escape or a click outside it do, or as the
  /// tab it was asked from leaves the screen: it folds away where it shows,
  /// then goes ([glanceLeft]); at once where none shows it.
  void closeGlance() => _glanceLeaves(GlanceLeaves.closes);

  /// Opens the Glance as a tab, in front, right after the one on screen,
  /// its page as it is, its history with it, at once: it widens to the
  /// panel, over what it was asked from, then hands its view to its tab
  /// ([glanceLeft]), at once where none shows it, or its tab isn't in its pane.
  void glanceAsTab() {
    final glance = ref.read(liveGlanceProvider);
    if (glance == null || glance.leaves != null) return;
    _glanceLeaves(GlanceLeaves.asTab);
    final chat = glance.chat;
    final page = LivePage(
      id: glance.id,
      chat: chat,
      url: glance.url,
      title: glance.title,
      icon: glance.icon,
      canBack: glance.canBack,
      canForward: glance.canForward,
    );
    _seen[page.id] = ++_seenCount;
    final added = state.copyWith(
      pages: [...state.pages]
        ..insert(_nextPlace(chat) ?? state.pages.length, page),
    );
    _put(added.copyWith(current: {...added.current, chat: page.id}));
    ref
        .read(sidePanelProvider.notifier)
        .openWeb(page.url, from: chat, place: glance.over?.place);
    // Its tab opens in the side panel: over any other pane it has none to widen
    // over, and gives its view up at once.
    if (glance.over?.widens == false) glanceLeft();
  }

  void _glanceLeaves(GlanceLeaves leaves) {
    if (!ref.mounted) return;
    final glance = ref.read(liveGlanceProvider);
    if (glance == null || glance.leaves != null) return;
    final leaving = glance.copyWith(leaves: leaves);
    ref.read(liveGlanceProvider.notifier)._set(leaving);
    if (_glanceShown == 0) glanceLeft();
  }

  /// A pane shows the Glance, or [shows] it no more; one that goes as the
  /// Glance leaves ends it once the window is built ([glanceLeft]).
  void glanceShows({required bool shows}) => _glanceShown += shows ? 1 : -1;

  /// The Glance's motion as it leaves ended: closing, it goes; opened as a
  /// tab, its view goes on in its tab ([glanceAsTab]).
  void glanceLeft() {
    if (!ref.mounted) return;
    switch (ref.read(liveGlanceProvider)?.leaves) {
      case null:
        return;
      case GlanceLeaves.closes:
        _endGlance();
      case GlanceLeaves.asTab:
        ref.read(liveGlanceProvider.notifier)._set(null);
    }
  }

  /// Lets the Glance go, its view with it.
  void _endGlance() {
    final glance = ref.read(liveGlanceProvider);
    if (glance == null) return;
    ref.read(liveGlanceProvider.notifier)._set(null);
    _letGo(glance.id);
  }

  /// Shows page [id] in its chat's panel, waking it if it slept.
  void show(int id) {
    final page = state.byId(id);
    if (page == null) return;
    _put(state.copyWith(current: {...state.current, page.chat: id}));
    if (state.onScreen == id) {
      ref.read(sidePanelProvider.notifier).webAt(page.url);
    }
  }

  /// Closes page [id]: its chat's panel shows the next one, or the one
  /// before at the end; with none left, the page of Ruddr's beside it, or
  /// else the chat's pages, as Back does.
  void close(int id) {
    final page = state.byId(id);
    if (page == null) return;
    final pages = state.of(page.chat);
    final at = pages.indexOf(page);
    final next = at + 1 < pages.length
        ? pages[at + 1]
        : at > 0
        ? pages[at - 1]
        : null;
    _letGo(id);
    _away.remove(id)?.cancel();
    _windows.remove(id);
    final current = {...state.current};
    if (current[page.chat] == id) {
      if (next == null) {
        current.remove(page.chat);
      } else {
        current[page.chat] = next.id;
      }
    }
    final onScreen = state.onScreen == id;
    final panel = ref.read(sidePanelProvider.notifier);
    if (onScreen && next == null) {
      // Its panel goes back first, so that nothing shows it meanwhile.
      if (_panel.agentPage != null) {
        panel.showPage();
      } else {
        panel.leave();
      }
      _panel = ref.read(sidePanelProvider);
    }
    _put(
      state.copyWith(
        pages: [...state.pages.where((each) => each.id != id)],
        current: current,
      ),
    );
    if (onScreen && next != null) panel.webAt(next.url);
  }

  /// Pins page [id], to stay awake while you're away, or lets it sleep
  /// again; no more than the device's [LiveLimits.pinned] are pinned.
  void pin(int id, {required bool pinned}) {
    final page = state.byId(id);
    if (page == null || page.pinned == pinned) return;
    if (pinned && state.pinned >= ref.read(liveLimitsProvider).pinned) return;
    _put(_with(id, (page) => page.copyWith(pinned: pinned)));
    if (pinned) {
      _away.remove(id)?.cancel();
    } else if (state.onScreen != id) {
      _goneAway(id);
    }
  }

  /// Closes the line over page [id] that says it slept.
  void putLineAway(int id) =>
      _put(_with(id, (page) => page.copyWith(woke: () => null)));

  /// Waits for what's changed to be kept, as Reopen does before it starts
  /// the next window.
  Future<void> kept() =>
      ref.read(livePagesFileProvider)?.written ?? Future.value();

  /// [pages] with a new page at [url] after [chat]'s others, or [at] that
  /// place among them all, and its id.
  (LivePages, int) _added(LivePages pages, ChatId? chat, Uri url, {int? at}) {
    final id = _next++;
    _seen[id] = ++_seenCount;
    final page = LivePage(id: id, chat: chat, url: url);
    return (
      pages.copyWith(
        pages: [...pages.pages]..insert(at ?? pages.pages.length, page),
      ),
      id,
    );
  }

  /// Follows the panel that shows: a web page it holds that its chat
  /// hasn't, as one Reopen handed over without its pages, opens.
  void _follow(SidePanel panel) {
    _panel = panel;
    _put(_held(state, panel));
  }

  /// [pages] with the web page [panel] holds among its chat's, as their
  /// current one.
  LivePages _held(LivePages pages, SidePanel panel) {
    final url = panel.webShown;
    if (url == null || pages.current[panel.webFrom] != null) return pages;
    final there = pages
        .of(panel.webFrom)
        .where((page) => sameAddress(page.url, url))
        .firstOrNull;
    final (next, id) = there == null
        ? _added(pages, panel.webFrom, url)
        : (pages, there.id);
    return next.copyWith(current: {...next.current, panel.webFrom: id});
  }

  /// [pages] with the page the panel shows on screen, and the limits kept;
  /// the Glance closing once the tab it was asked from leaves the screen. Over
  /// a pane, it goes as that says ([GlancePane]).
  void _put(LivePages pages) {
    final next = _shown(pages, _onScreenOf(pages, _panel));
    if (next != state) {
      state = next;
      _keep();
    }
    if (ref.read(liveGlanceProvider) case final glance?
        when glance.over == null && glance.from != state.onScreen) {
      closeGlance();
    }
  }

  /// The page on screen: the one the panel that shows holds, as its
  /// chat's current one.
  static int? _onScreenOf(LivePages pages, SidePanel panel) =>
      panel.webShown == null ? null : pages.current[panel.webFrom];

  /// [pages] with page [id] on screen, woken if it slept, the one it
  /// replaces suspended and seen, and the limits kept.
  LivePages _shown(LivePages pages, int? id) {
    var next = pages;
    final was = pages.onScreen;
    if (was != id) {
      if (was != null && next.byId(was) != null) {
        _seen[was] = ++_seenCount;
        _lives[was]?.leave();
        if (!(next.byId(was)?.pinned ?? true)) _goneAway(was);
      }
      if (id != null) {
        _seen[id] = ++_seenCount;
        _away.remove(id)?.cancel();
        _lives[id]
          ?..resume()
          ..stays();
      }
      next = next.copyWith(onScreen: () => id);
    }
    if (next.byId(id) case final page? when page.asleep) {
      next = _withIn(
        next,
        page.id,
        (page) => page.copyWith(
          asleep: false,
          sleptAt: () => null,
          woke: () => page.sleptAt,
        ),
      );
    }
    return _limited(next);
  }

  /// [pages] with no more than the device's [LiveLimits.awake] awake: past
  /// that, the one seen longest ago that isn't pinned or on screen falls
  /// asleep.
  LivePages _limited(LivePages pages) {
    final awake = ref.read(liveLimitsProvider).awake;
    var next = pages;
    while (next.awake > awake) {
      final sleepers = [
        for (final page in next.pages)
          if (!page.asleep && !page.pinned && page.id != next.onScreen) page,
      ];
      if (sleepers.isEmpty) break;
      sleepers.sort((a, b) => (_seen[a.id] ?? 0).compareTo(_seen[b.id] ?? 0));
      next = _asleepIn(next, sleepers.first.id);
    }
    return next;
  }

  /// Page [id] out of sight: it falls asleep once it stays away for
  /// [LiveLimits.away], unless it's pinned or shows again first.
  void _goneAway(int id) {
    _away.remove(id)?.cancel();
    _away[id] = Timer(LiveLimits.away, () {
      _away.remove(id);
      final page = state.byId(id);
      if (page == null || page.asleep || page.pinned) return;
      if (state.onScreen == id) return;
      state = _asleepIn(state, id);
      _keep();
    });
  }

  LivePages _asleepIn(LivePages pages, int id) {
    _letGo(id);
    _windows.remove(id);
    _away.remove(id)?.cancel();
    final now = ref.read(clockProvider).now();
    return _withIn(
      pages,
      id,
      // Its history went with its view: the next one tells its own.
      (page) => page.copyWith(
        asleep: true,
        canBack: false,
        canForward: false,
        sleptAt: () => now,
        woke: () => null,
      ),
    );
  }

  /// Page [id]'s view went with its renderer, as Android ends it under
  /// memory pressure (A93): the page falls asleep in its place, and opens
  /// again from its address as it shows, at once for the one on screen; the
  /// Glance's, before it is a tab, closes.
  void _lost(int id) {
    if (state.byId(id) case final page? when !page.asleep) {
      _put(_asleepIn(state, id));
    } else if (ref.read(liveGlanceProvider)?.id == id) {
      closeGlance();
    }
  }

  void _letGo(int id) => _lives.remove(id)?.dispose();

  void _went(int id, SiteAt at) {
    final page = state.byId(id);
    if (page == null) {
      // The Glance's, which its bar tells.
      if (ref.read(liveGlanceProvider) case final glance?
          when glance.id == id) {
        ref
            .read(liveGlanceProvider.notifier)
            ._set(
              glance.copyWith(
                url: at.url,
                title: at.title,
                icon: at.icon,
                canBack: at.canBack,
                canForward: at.canForward,
              ),
            );
      }
      return;
    }
    _put(
      _with(
        id,
        (page) => page.copyWith(
          url: at.url,
          title: at.title,
          icon: at.icon,
          canBack: at.canBack,
          canForward: at.canForward,
        ),
      ),
    );
    if (state.onScreen == id) {
      ref.read(sidePanelProvider.notifier).webAt(at.url);
    }
  }

  LivePages _with(int id, LivePage Function(LivePage page) change) =>
      _withIn(state, id, change);

  static LivePages _withIn(
    LivePages pages,
    int id,
    LivePage Function(LivePage page) change,
  ) => pages.copyWith(
    pages: [
      for (final page in pages.pages) page.id == id ? change(page) : page,
    ],
  );

  /// Keeps the pages as they are now in the file, after what was kept
  /// before.
  void _keep() {
    ref.read(livePagesFileProvider)?.keep(state);
  }
}
