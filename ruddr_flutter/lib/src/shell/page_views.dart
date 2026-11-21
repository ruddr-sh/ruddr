import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../widgets/window_shots.dart';
import 'decisions_state.dart';
import 'newest_pages.dart';
import 'page_web.dart';
import 'warm_chat.dart';

/// How many page views the window keeps while their chats are away, those
/// of the chats left most recently (L192): each costs WebView2 about 30 MB
/// suspended.
const keptPageViews = 3;

/// The window's page views, by the panel each shows in and its page
/// ([PageViews]).
final pageViewsProvider = Provider<PageViews>((ref) {
  final views = PageViews(ref);
  ref
    ..listen(panelOwnerProvider, (_, _) => views._wake())
    ..listen(warmChatProvider, (_, _) => views._wake())
    ..listen(sidePanelsProvider, (_, _) => views._check())
    // After the window's active chats have followed the list.
    ..listen(chatsProvider, (_, _) => Future.microtask(views._check))
    ..onDispose(views._dispose);
  return views;
});

/// The page views the window holds (pages.md, *A page stays where you left
/// it*; L192): each pane's, awake while its panel shows or its chat warms,
/// suspended otherwise, as a site's is; and, while their chats are away, the
/// views of the last [keptPageViews] pages left in the panels of the chats
/// the window keeps ([NewestPages.keeps]), as their panes left them, for the
/// next pane of each to show where you left it, nothing loading. A kept view
/// goes once its chat stops being kept, its panel holds another page or
/// none, or a fourth is kept after it.
class PageViews {
  PageViews(this._ref);

  final Ref _ref;

  /// The views panes show, by the panel and the page each shows in.
  final _shown = <PageSurface, (Object?, PageId)>{};

  /// The views kept while their chats are away, by their chat and page, in
  /// the order they were left, with what their panes had of them and what
  /// the window last drew of them (L195).
  final _kept = <(ChatId, PageId), (PageSurface, Object?, WindowShot?)>{};

  /// A view for [page] in [owner]'s panel: the one kept, with what its pane
  /// had of it as it went and what the window last drew of it, which is the
  /// pane's to dispose, or a new one, with nothing.
  (PageSurface, Object?, WindowShot?) take(Object? owner, PageId page) {
    final (surface, left, shot) =
        switch (owner) {
          final ChatId chat => _kept.remove((chat, page)),
          _ => null,
        } ??
        (_ref.read(pageWebProvider).surface(), null, null);
    _shown[surface] = (owner, page);
    _wakeOne(surface);
    return (surface, left, shot);
  }

  /// How many bytes the shots of the kept views hold (L195).
  int get shotBytes =>
      _kept.values.fold(0, (bytes, kept) => bytes + (kept.$3?.bytes ?? 0));

  /// Whether it keeps [chat]'s view of [page] showing [version], as its
  /// pane left it, for the next pane of it to take up with nothing to load
  /// (L194).
  bool holds(ChatId chat, PageId page, {required int? version}) =>
      _kept.containsKey((chat, page)) && _versions[(chat, page)] == version;

  /// The version each kept view shows.
  final _versions = <(ChatId, PageId), int?>{};

  /// [surface] as its pane goes, with what the pane had of it, [left], the
  /// [version] it shows and what the window last drew of it, [shot]: kept
  /// while its chat is away, or let go.
  void release(
    PageSurface surface,
    Object? left, {
    int? version,
    WindowShot? shot,
  }) {
    final shown = _shown.remove(surface);
    if (shown case (
      final ChatId chat,
      final page,
    ) when left != null && _keeps(chat, page)) {
      surface.pause();
      _let(_kept.remove((chat, page)));
      _kept[(chat, page)] = (surface, left, shot);
      _versions[(chat, page)] = version;
      while (_kept.length > keptPageViews) {
        final first = _kept.keys.first;
        _versions.remove(first);
        _let(_kept.remove(first));
      }
      return;
    }
    surface.dispose();
    shot?.dispose();
  }

  /// Lets a kept view go, with its shot.
  void _let((PageSurface, Object?, WindowShot?)? kept) {
    if (kept == null) return;
    kept.$1.dispose();
    kept.$3?.dispose();
  }

  /// Whether [chat]'s view of [page] is kept while it's away: while the
  /// window keeps the chat and its panel holds the page.
  bool _keeps(ChatId chat, PageId page) {
    final Object? owner = chat;
    return _ref.read(newestPagesProvider).keeps(chat) &&
        _ref.read(sidePanelsProvider)[owner]?.agentPage == page;
  }

  /// Lets go the kept views whose chats are no longer kept, or whose panels
  /// hold another page or none.
  void _check() {
    for (final key in [..._kept.keys]) {
      final (chat, page) = key;
      if (!_keeps(chat, page)) {
        _versions.remove(key);
        _let(_kept.remove(key));
      }
    }
  }

  /// Wakes each view shown whose panel shows or whose chat warms, and
  /// suspends the others, at once, while they are still built.
  void _wake() {
    for (final surface in _shown.keys) {
      _wakeOne(surface);
    }
  }

  void _wakeOne(PageSurface surface) {
    final (owner, _) = _shown[surface]!;
    final warmth = _ref.read(warmChatProvider);
    final awake =
        owner == _ref.read(panelOwnerProvider) ||
        owner == warmth.warm?.owner ||
        owner == warmth.held?.owner;
    awake ? surface.resume() : surface.pause();
  }

  void _dispose() {
    _kept.values.forEach(_let);
    _kept.clear();
    _versions.clear();
  }
}
