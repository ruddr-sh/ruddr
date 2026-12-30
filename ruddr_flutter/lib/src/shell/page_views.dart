import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import 'decisions_state.dart';
import 'chat_models.dart';
import 'page_edits_kept.dart' show pageEditsKeptProvider;
import 'page_life.dart';
import 'page_texts.dart';
import 'page_web.dart';
import 'pages_state.dart' show agentPageProvider;
import 'warm_chat.dart';

/// How many page views the window keeps while their chats are away, those
/// of the chats left most recently (L192): each costs WebView2 about 30 MB
/// suspended.
const keptPageViews = 3;

/// The window's agents' page views, by the panel each shows in and its
/// page ([PageViews]).
final pageViewsProvider = Provider<PageViews>((ref) {
  final views = PageViews(ref);
  ref
    ..listen(panelOwnerProvider, (was, now) => views._moved(was, now))
    ..listen(warmChatProvider, (_, _) => views._wake())
    ..listen(previewProvider, (was, now) => views._previewed(was, now))
    ..listen(sidePanelsProvider, (_, _) => views._check())
    // After the window's active chats have followed the list.
    ..listen(chatsProvider, (_, _) => Future.microtask(views._check))
    ..onDispose(views._dispose);
  return views;
});

/// Which agents' page views stay alive (pages.md, *A page stays where you
/// left it*; L192), each one's life its own ([AgentPageLife]): each pane's,
/// awake while its panel shows or its chat warms, suspended otherwise, as
/// a site's is; and, while their chats are away, the views of the last
/// [keptPageViews] pages left in the panels of the chats in the list
/// ([chatModelsProvider]), as their panes left them, for the next pane of
/// each to show where you left it, nothing loading. As a chat leaves the
/// screen, each of its views keeps what the window drew of it, to stand in
/// its place until it paints again (L195). A kept view goes once its chat
/// stops being kept, its panel holds another page or none, or a fourth is
/// kept after it, with what the window drew of it; but for one holding
/// your changes to its page, kept until Save or Discard (A268).
///
/// A pane whose panel is kept out of sight under a project's view (A210)
/// stands as it was, and lends its view here meanwhile ([away]), suspended,
/// for the chat's preview to show; back, it takes the view again ([back]),
/// nothing in it built anew (A283). A view lent is its pane's: it goes
/// only as its pane does.
class PageViews {
  PageViews(this._ref);

  final Ref _ref;

  /// The views panes show, by the panel and the page each shows in.
  final _shown = <AgentPageLife, (Object?, PageId)>{};

  /// The views kept while their chats are away, by their chat and page, in
  /// the order they were left, with what their panes had of them besides.
  final _kept = <(ChatId, PageId), (AgentPageLife, Object?)>{};

  /// The views their panes lent while their panels are kept out of sight,
  /// by the panel and the page each shows in ([away]), with what the pane,
  /// or the preview that showed it meanwhile, had of it besides, and
  /// whether the preview shows it now.
  final _lent = <(Object?, PageId), _Lent>{};

  /// Tells as a pane takes a view or lets one go ([shownOf]), once the
  /// frame it did in is built.
  Listenable get panes => _panes;
  final _panes = _Panes();

  /// The view a pane shows of [page] in [owner]'s panel, as the panel's
  /// head reads its title, its version and Note from it (live.md, *Round 2:
  /// the head beside the page*); null while none does.
  AgentPageLife? shownOf(Object? owner, PageId page) {
    AgentPageLife? found = _lent[(owner, page)]?.life;
    for (final MapEntry(key: life, value: shown) in _shown.entries) {
      if (shown == (owner, page)) found = life;
    }
    return found;
  }

  /// A view for [page] in [owner]'s panel: the one kept, with what its pane
  /// had of it besides as it went, or a new one, with nothing.
  (AgentPageLife, Object?) take(Object? owner, PageId page) {
    // The chat's preview, while its pane is away, shows the view it lent.
    if (_lent[(owner, page)] case final lent? when !lent.taken) {
      _lent[(owner, page)] = lent.copy(taken: true);
      _shown[lent.life] = (owner, page);
      _wakeOne(lent.life);
      _panes.moved();
      return (lent.life, lent.left);
    }
    final (life, left) =
        switch (owner) {
          final ChatId chat => _kept.remove((chat, page)),
          _ => null,
        } ??
        (
          AgentPageLife(
            page,
            _ref.read(pageWebProvider),
            texts: AgentPageTexts(_ref.read(backendProvider), page),
            kept: _ref.read(pageEditsKeptProvider).of('page ${page.value}'),
            markdown: _ref.read(agentPageProvider(page))?.markdown ?? false,
          ),
          null,
        );
    _shown[life] = (owner, page);
    _wakeOne(life);
    _panes.moved();
    return (life, left);
  }

  /// Whether it keeps [chat]'s view of [page], as its pane left it, for the
  /// next pane of it to show in its first frame, nothing loading (L194); a
  /// version that came meanwhile loads beside it.
  bool holds(ChatId chat, PageId page) =>
      _kept.containsKey((chat, page)) || _lent.containsKey((chat, page));

  /// [life] as its pane's panel is kept out of sight, the pane standing as
  /// it was, with what the pane has of it besides, [left]: suspended, for
  /// the chat's preview to show meanwhile, until the pane takes it back
  /// ([back]).
  void away(Object? owner, PageId page, AgentPageLife life, Object? left) {
    _shown.remove(life);
    _lent[(owner, page)] = _Lent(life, left);
    life.pause();
  }

  /// [life] back with its pane, as its panel shows again: what the pane,
  /// or the preview that showed it meanwhile, had of it besides as it
  /// went; null while the preview still shows it, which [panes] tells as
  /// it lets it go.
  ({Object? left})? back(Object? owner, PageId page, AgentPageLife life) {
    final lent = _lent[(owner, page)];
    if (lent != null && identical(lent.life, life)) {
      if (lent.taken) return null;
      _lent.remove((owner, page));
    }
    _shown[life] = (owner, page);
    _wakeOne(life);
    return (left: lent?.left);
  }

  /// [life] as its pane goes, with what the pane had of it besides,
  /// [left]: kept while its chat is away, once it shows a version, or let
  /// go. The chat's preview letting go a view a pane lent gives it back to
  /// the pane, away; the pane going while away, [away], leaves it to the
  /// preview that shows it, if one does.
  void release(AgentPageLife life, Object? left, {bool away = false}) {
    final lentAt = [
      for (final MapEntry(:key, :value) in _lent.entries)
        if (identical(value.life, life)) key,
    ].firstOrNull;
    if (lentAt != null) {
      final lent = _lent[lentAt]!;
      if (!away) {
        _shown.remove(life);
        _lent[lentAt] = _Lent(life, left ?? lent.left);
        life.pause();
        _panes.moved();
        return;
      }
      _lent.remove(lentAt);
      if (lent.taken) return;
      _shown[life] = lentAt;
      if (left != null) left = lent.left ?? left;
    }
    final shown = _shown.remove(life);
    _panes.moved();
    if (shown case (final ChatId chat, final page)
        when life.shown != null &&
            (left != null && _keeps(chat, page) || life.editing.holds)) {
      life.pause();
      _let(_kept.remove((chat, page)));
      _kept[(chat, page)] = (life, left);
      // At most [keptPageViews], the least recent going first (pages.md,
      // *One controller for each page view*); one holding your changes to
      // its page stays until Save or Discard, past them when they all do
      // (A268), as a pinned site stays awake.
      while (_kept.length > keptPageViews) {
        final going = _kept.keys
            .where((key) => !_kept[key]!.$1.editing.holds)
            .firstOrNull;
        if (going == null) break;
        _let(_kept.remove(going));
      }
      return;
    }
    life.dispose();
  }

  /// Lets a kept view go, with what the window drew of it.
  void _let((AgentPageLife, Object?)? kept) => kept?.$1.dispose();

  /// Whether [chat]'s view of [page] is kept while it's away: while the
  /// chat is in the list and its panel holds the page.
  bool _keeps(ChatId chat, PageId page) {
    final Object? owner = chat;
    return _ref.read(chatModelsProvider).containsKey(chat) &&
        _ref.read(sidePanelsProvider)[owner]?.agentPage == page;
  }

  /// Lets go the kept views whose chats are no longer kept, or whose panels
  /// hold another page or none.
  void _check() {
    for (final key in [..._kept.keys]) {
      final (chat, page) = key;
      if (!_keeps(chat, page) && !_kept[key]!.$1.editing.holds) {
        _let(_kept.remove(key));
      }
    }
  }

  /// As the panel's owner goes from [was] to [now]: each view of the one
  /// that goes keeps what the window draws of it, while it still stands
  /// there, which stands over one back before its pane went until it paints,
  /// but for one its pane lent, which it builds again as it takes it back;
  /// then each wakes or sleeps.
  void _moved(Object? was, Object? now) {
    final lent = {for (final each in _lent.values) each.life};
    if (was != now) {
      for (final MapEntry(key: life, value: (owner, _)) in _shown.entries) {
        if (owner == was) life.shoot(onShow: true);
      }
    }
    _wake();
    // Awake again, each says once it paints.
    for (final MapEntry(key: life, value: (owner, _)) in _shown.entries) {
      if (owner == now && !lent.contains(life)) life.stays();
    }
  }

  /// As the chat's preview goes, from [was]'s to [now]'s or none: each view
  /// it showed keeps what the window draws of it, while it still stands
  /// there, for the pane that builds it next to show until it paints, as
  /// one that leaves the panel does (L195; A283). One whose chat opens from
  /// it stays on the screen, and keeps nothing.
  void _previewed(Warm? was, Warm? now) {
    final owner = was?.owner;
    if (owner == null ||
        owner == now?.owner ||
        owner == _ref.read(panelOwnerProvider)) {
      return;
    }
    for (final MapEntry(key: life, value: (shownBy, _)) in _shown.entries) {
      if (shownBy == owner) life.shoot();
    }
  }

  /// Wakes each view shown whose panel shows or whose chat warms, and
  /// suspends the others, at once, while they are still built.
  void _wake() {
    for (final life in _shown.keys) {
      _wakeOne(life);
    }
  }

  void _wakeOne(AgentPageLife life) {
    final (owner, _) = _shown[life]!;
    final warmth = _ref.read(warmChatProvider);
    final awake =
        owner == _ref.read(panelOwnerProvider) ||
        owner == warmth.warm?.owner ||
        owner == warmth.held?.owner;
    awake ? life.resume() : life.pause();
  }

  void _dispose() {
    _kept.values.forEach(_let);
    _kept.clear();
    _panes.dispose();
  }
}

/// A view a pane lent as its panel is kept out of sight ([PageViews.away]),
/// with what the pane, or the preview that showed it meanwhile, had of it
/// besides, and whether the preview shows it now.
final class _Lent {
  _Lent(this.life, this.left, {this.taken = false});

  final AgentPageLife life;
  final Object? left;
  final bool taken;

  _Lent copy({required bool taken}) => _Lent(life, left, taken: taken);
}

/// What tells as the panes take their views and let them go: after the
/// build they did it in, which builds nothing more.
class _Panes extends ChangeNotifier {
  var _due = false;
  var _disposed = false;

  void moved() {
    if (_due) return;
    _due = true;
    scheduleMicrotask(() {
      _due = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
