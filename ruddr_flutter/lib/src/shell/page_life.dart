import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/markdown_edits.dart';
import '../model/page.dart';
import '../model/page_typing.dart';
import '../model/quoted_words.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/held_here.dart';
import '../widgets/primary_key.dart';
import '../widgets/reported.dart';
import '../widgets/stays_live.dart';
import '../widgets/window_shots.dart';
import '../widgets/zoom.dart';
import 'decisions_state.dart' show PageSpot;
import 'diagram.dart' show DiagramRead;
import 'on_show.dart';
import 'page_drawn.dart';
import 'page_edit.dart';
import 'page_edits_kept.dart' show KeptEdit, PageEditKept;
import 'page_find.dart';
import 'page_reading.dart';
import 'page_texts.dart';
import 'page_web.dart';
import 'scroll_frames.dart' show PageScrolled;

// A page's view in the side panel, an agent's page's or a site's, as one
// controller owns its life (pages.md, *One controller for each page view*;
// patches/c1, area 3): the panes show what it says, and none decides a
// fade, a picture or a well.

/// A version of a page as its view shows it: its number, and the file it
/// opens with.
typedef PageVersion = ({int version, String file});

/// One page view's life (patches/c1): its view, made with it and let go
/// with it, awake or suspended as it's told; what the window drew of it
/// as it left the screen, standing in its place once it's built again
/// until it paints (L195); and drawn at 100%, as a browser draws it,
/// outside the app's zoom (L189). An agent's page's ([AgentPageLife]) has
/// its version and its place too, and a site's ([SiteLife]) its address.
/// Which views stay alive is a policy beside it: [PageViews] keeps an
/// agent's page's three, and the live pages say which sites are awake.
///
/// It tells its panes, as a listener, only what they show of it, as the
/// version an agent's page shows and whether Note is on; what its view
/// alone draws, as its picture going once it paints, its view alone
/// hears.
abstract class PageLife<S extends WebSurface> extends ChangeNotifier {
  PageLife(this._make, {S? first, this._onceStill})
    : _surface = first ?? _make();

  /// Makes a view, as it's made with its first, unless it's given that, and, for
  /// an agent's page, with each version it loads beside the one shown.
  final S Function() _make;
  S _surface;

  /// Its view now.
  S get surface => _surface;

  var _paused = false;
  var _disposed = false;

  /// Does what it's given once no chat is on its way in over another, which its
  /// views' falling asleep and waking would hold up; null for a page that does
  /// both at once.
  final void Function(VoidCallback what)? _onceStill;

  /// Whether its views have yet to do as [pause] or [resume] last said.
  var _isDue = false;

  /// What the window drew of the view as it left the screen, for when it's
  /// built again, and what stands in its place then, until it paints.
  WindowShot? _leaving;
  WindowShot? _picture;

  /// Where its view is built, the last to be in front: that one alone draws it,
  /// as the chat's preview does while the chat's pane is away, and as it goes,
  /// the one before draws it again.
  final _places = <_LifeViewState>[];
  _LifeViewState? get _shownIn => _places.lastOrNull;

  /// Where the pointer last went up over its view, in the window, as the
  /// app's own pointer saw it: a link Shift+clicked there grows its Glance
  /// from there (live.md, *Round 2*). Null until it has.
  Offset? get pointerUp => _pointerUp;
  Offset? _pointerUp;

  /// What its view draws changed, as it alone hears it.
  final _look = ValueNotifier(0);

  /// Whether it shows its page whole, which what the window draws of it
  /// keeps.
  bool get _whole => true;

  /// Whether its view stands under the panel's well, and so takes neither
  /// the pointer nor a reader's eye.
  bool get _covered => false;

  /// Keeps what the window draws of the view now, as it leaves the screen,
  /// to stand in its place once its view is built again, until it paints;
  /// nothing while it shows its page in part, nor, where only what's [onShow]
  /// counts, while something stands over it, which is what the window draws
  /// there ([OnShow]), or where the view stands as it left by itself, and no
  /// other place is to draw it ([WebSurface.standsAsLeft]).
  void shoot({bool onShow = false}) {
    _leaving?.dispose();
    _leaving = null;
    if (!_whole) return;
    if (onShow && (_surface.standsAsLeft || !(_shownIn?._onShow ?? false))) {
      return;
    }
    // Of the box it stands in once back, inside its view's Unzoomed, so
    // that it's drawn in the space it was taken in: the view's own box,
    // outside it, holds the app's zoom, the desktop's or the phone's, and
    // drew it that much smaller until the view painted (L267).
    if (_shownIn?._stage.currentContext?.findRenderObject()
        case final RenderBox box) {
      _leaving = WindowShots.shoot(box);
    }
    if (_places.length > 1) scheduleMicrotask(_redraw);
  }

  /// Awake again with its view built all along, as the phone keeps a page or
  /// a site under another screen (A521), and a pane its page while its panel is
  /// out of sight (A812): its view slept meanwhile, so what the window drew of
  /// it as it left stands over it until it paints, as over one built again.
  /// Told by its own pane, [byPane], its view draws it in the very frame the
  /// window builds; else it may be told as the window builds others, and draws
  /// it once that's done.
  void stays({bool byPane = false}) {
    if (_leaving == null || _shownIn == null) return;
    _standIn();
    byPane ? _redraw() : scheduleMicrotask(_redraw);
  }

  /// Suspends it while it's out of sight (WebView2's TrySuspend), each of
  /// its views: once the chat that comes in its chat's place has faded in
  /// (motion.md, *Opening a chat*; A815). It lets go of your keys at once.
  void pause() {
    if (_paused) return;
    _paused = true;
    _rests();
    if (!_isDue) return;
    for (final (view, _) in _views) {
      view.leaveKeys();
    }
  }

  /// Wakes it as it shows again, or warms, each of its views: once its chat has
  /// faded in, or as you first reach for it ([wake]).
  void resume() {
    if (!_paused) return;
    _paused = false;
    _rests();
  }

  /// Has its views sleep or wake once the chats are still, once for all it's
  /// told until then: at once for the app's own drawing, which does neither.
  void _rests() {
    if (_isDue) return;
    final onceStill = _onceStill;
    if (onceStill == null || _surface is DrawnSurface) return _restsNow();
    _isDue = true;
    onceStill(() {
      if (_isDue) _restsNow();
    });
  }

  void _restsNow() {
    _isDue = false;
    if (_disposed) return;
    for (final (view, _) in _views) {
      _paused ? view.pause() : view.resume();
    }
    if (_picture case final shot? when !_paused) _standsUntilDrawn(shot);
  }

  /// Its view, for what you do on its page now, by a click, the wheel or a key: one
  /// that still sleeps, its chat fading in, wakes at once, before the page hears of
  /// it (A815). What the app itself asks of it waits for it to wake.
  S wake() {
    if (_isDue && !_paused) _restsNow();
    return _surface;
  }

  /// The window lets go of the view's build, [shown]: one that has yet to sleep
  /// does now, while its view still hears.
  void _unbuilds(_LifeViewState shown) {
    if (_isDue && _paused && identical(shown, _shownIn)) _restsNow();
  }

  /// The scheme its views draw their pages in, the app's theme's, as its
  /// view was last built in it; none before.
  Brightness? _scheme;

  /// Has each of its views draw its page in [brightness]'s scheme, the
  /// app's theme's rather than the system's (navigation.md, *Ctrl+Shift+L
  /// turns the theme*), and each it makes after: told by its view as it's
  /// built, and as the theme turns.
  void _schemed(Brightness brightness) {
    if (brightness == _scheme) return;
    _scheme = brightness;
    for (final (view, _) in _views) {
      unawaited(view.scheme(brightness));
    }
  }

  /// A new view, drawing its page in the app's scheme ([_schemed]).
  S _fresh() {
    final view = _make();
    if (_scheme case final scheme?) unawaited(view.scheme(scheme));
    return view;
  }

  /// Its view, as a pane shows it: at 100%, what the window drew of it over
  /// it until it paints, and [over] over all of it, at 100% too.
  Widget view({Key? key, List<Widget> over = const []}) =>
      _LifeView(key: key, life: this, over: over);

  /// What the window drew of its view as it left the screen, at 100%, where
  /// its view would stand, while another place draws it, as the chat's preview
  /// does until it lets it go (L195; A283); nothing while there's none.
  Widget _still() => _Still(shot: _leaving);

  /// Its views, as the window draws them, one over the one before, each
  /// with whether it's hidden from the pointer and a reader: the one it
  /// shows, the last, over any it loads beside it.
  List<(S, bool)> get _views => [(_surface, _covered)];

  /// What stands over its view in its place.
  List<Widget> _over(BuildContext context) => const [];

  /// Whether [view] fades out over the view that took its place (L260).
  bool _fades(S view) => false;

  /// [view] faded out over the view that took its place.
  void _faded(S view) {}

  /// Its view built again: what the window drew of it as it left stands
  /// over it until it paints, within a second.
  void _built(_LifeViewState shown) {
    _places.add(shown);
    // The one before gives it up, once the window has built.
    if (_places.length > 1) scheduleMicrotask(_redraw);
    _standIn();
  }

  /// What the window drew of it as it left stands over its view until it
  /// paints, within a second, but where the view stands as it left by itself.
  void _standIn() {
    final shot = _leaving;
    _leaving = null;
    if (shot == null) return;
    if (_surface.standsAsLeft) return shot.dispose();
    _picture?.dispose();
    _picture = shot;
    // One that has yet to wake paints nothing before ([_restsNow]).
    if (!_isDue) _standsUntilDrawn(shot);
  }

  void _standsUntilDrawn(WindowShot shot) {
    unawaited(
      _surface.drawn(within: const Duration(seconds: 1)).whenComplete(() {
        if (!identical(_picture, shot)) return;
        _picture = null;
        shot.dispose();
        _redraw();
      }),
    );
  }

  void _unbuilt(_LifeViewState shown) {
    _places.remove(shown);
    // The one before has it back, once the window has built.
    if (_places.isNotEmpty) scheduleMicrotask(_redraw);
  }

  /// Tells its panes what they show of it changed, and its view.
  void _told() {
    if (_disposed) return;
    notifyListeners();
    _redraw();
  }

  /// Tells its view what it draws changed.
  void _redraw() {
    if (!_disposed) _look.value++;
  }

  /// Lets its views go, with what the window drew of them.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final (view, _) in _views) {
      view.dispose();
    }
    _leaving?.dispose();
    _leaving = null;
    _picture?.dispose();
    _picture = null;
    _look.dispose();
    super.dispose();
  }
}

/// An agent's page's view's life (pages.md, *A page stays where you left
/// it*, and *One controller for each page view*): the version it shows,
/// loaded where it opens, and each newer one loaded beside it, where you
/// are, taking its place once painted, with no jump to its top; its place,
/// the state it stands at and how far down; and what it's dressed in, the
/// app's colours, the app's layer, its scrollbar and Note, put on each
/// view it takes. Until it stands where it opens down its page, the
/// panel's well stands in its place (L192). Should its view's renderer go,
/// as Android ends it, it opens again in a new view from the server's
/// copy, where it stood (A93). A Markdown file Files reads takes one too,
/// each of its texts a version (A269; docs.md, *A Markdown file in
/// Files*).
class AgentPageLife extends PageLife<PageSurface> {
  /// Page [page]'s, each of its versions from the server's copy, served to it
  /// alone from now until it goes; [markdown], one known to be a Markdown page.
  AgentPageLife(
    PageId page,
    PageWeb web, {
    PageTexts? texts,
    PageEditKept? kept,
    void Function(VoidCallback what)? onceStill,
    bool markdown = false,
  }) : this.at(
         web,
         web.pageRoot(page),
         texts: texts,
         kept: kept,
         onceStill: onceStill,
         markdown: markdown,
       );

  /// One whose versions load from [_root], which it lets go as it goes, as a
  /// Markdown file of Files', drawn by the server (A269), its notes on the
  /// lines of the block each is on where [onLines], as Files' are (A301).
  /// [stands] says where lines of the version shown stand in another, by
  /// which the block you read keeps its place as that one comes (A625);
  /// [versionOf], which of its versions your kept changes are to (A772).
  AgentPageLife.at(
    this._web,
    this._root, {
    this.onLines = false,
    this._stands,
    this._versionOf,
    this._texts,
    this._kept,
    super.onceStill,
    bool markdown = false,
  }) : _markdown = markdown,
       super(
         _web.surface,
         first: markdown && _texts != null ? DrawnSurface() : null,
       ) {
    reading = switch (_surface) {
      DrawnSurface(:final reading) => reading,
      _ => PageReading(),
    };
    _hear();
    editing
      ..onTyped = _keeps
      ..addListener(_edited);
    _leaveHeld = HeldHere.join(() => editing.holds || editing.saving);
    _leaveKept = _kept?.hears(_came);
  }

  /// Your edit of the page where you read it, a Markdown page's (A268), in the view
  /// it shows ([_types]); while it holds words of yours, a newer version waits
  /// beside the one you edit, as while you write a note ([hold]), and its view is
  /// kept (page_views.dart).
  final editing = PageEditing();
  var _holdsEdits = false;

  /// Leaves [HeldHere], which it joins for your changes to its page.
  late final VoidCallback _leaveHeld;

  /// Your changes to its page as this device keeps them, which it opens with; null
  /// where it keeps none. And the text of the version they're to.
  final PageEditKept? _kept;
  late final VoidCallback? _leaveKept;
  var _editedText = '';

  /// Which of its versions those kept are to, where they don't say it by its number,
  /// as a file's don't.
  final int Function(KeptEdit kept)? _versionOf;

  /// The version those kept are to; null with none.
  int? get _keptTo => switch (_kept?.edit) {
    final kept? => _versionOf?.call(kept) ?? kept.version,
    null => null,
  };

  /// The page has [edits], as you typed; or none, as a save wrote them.
  void _keeps(MarkdownEdits? edits) {
    if (_takes) return;
    edits == null ? _kept?.saved() : _kept?.keeps(edits, _editedText);
  }

  /// The text you edit is [text], of the version shown.
  void _edits(String text) {
    _editedText = text;
    editing.staysHere = _kept?.staysHere(text) ?? false;
  }

  /// Whether it's taking your changes as another device left them, which types none
  /// here.
  var _takes = false;

  /// Your changes came from another device, or went as they were saved or dropped there:
  /// the page is as they leave it (docs.md, *Your changes follow you*; A772). Those to
  /// another version than it shows have it show that one first.
  void _came() {
    if (_disposed) return;
    final typing = editing.typing;
    _takes = true;
    try {
      switch (_kept!.edit) {
        case null:
          editing.drops();
        case final kept when typing != null && typing.edits.version == _keptTo:
          if (kept.on(typing.edits.version, _editedText) case final edits?) {
            editing.comes(edits);
          }
        default:
          editing.typing = null;
      }
      _types();
    } finally {
      _takes = false;
    }
    unawaited(_follow());
  }

  void _edited() {
    _types();
    if (editing.holds != _holdsEdits) {
      _holdsEdits = editing.holds;
      if (!_holds) _goOn();
    }
  }

  /// Has the view shown draw the page as you type in it, from Edit or Markdown on:
  /// the version it shows, or, with no words of yours to hold another, the next one
  /// once that's shown, the caret where it stood in what's the same. A save that
  /// wrote all your words leaves them there until what it wrote shows.
  void _types() {
    final shown = this.shown;
    final view = _surface;
    if (_disposed || _aside || shown == null || view is! DrawnSurface) return;
    final typing = editing.typing;
    if (typing == null) {
      final to = _keptTo;
      final kept = to == shown ? _kept?.edit?.on(shown, view.text) : null;
      // Those to another version have that one shown first, where it can be.
      final waits = to != null && to != shown && to != _failed;
      if (waits || editing.mode == PageMode.read && kept == null) {
        return view.types(on: false);
      }
      _edits(view.text);
      final begun = PageTyping(
        MarkdownEdits.of(shown, view.text),
        mdx: view.mdx,
        draws: DiagramRead.draws,
      );
      if (kept != null) begun.edits = kept;
      // It tells, and comes back here.
      editing.typing = begun;
      return;
    }
    if (typing.edits.version != shown && !editing.holds) {
      _edits(view.text);
      typing.edits = MarkdownEdits.of(shown, view.text);
    }
    view.types(
      typing: typing,
      changes: editing.showsChanges,
      takesAll: editing.takesAll,
      on: editing.mode == PageMode.edit,
      waits: editing.saving,
    );
  }

  /// Has the page take what you type, from your click on Edit on.
  void typesNow() {
    if (_surface case final DrawnSurface view) view.takesKeys();
  }

  /// Puts away the phone's keyboard, as you look at your changes.
  void restsKeys() {
    if (_surface case final DrawnSurface view) view.typedKeys.putAway();
  }

  /// What the versions of a Markdown page say, for the app to draw them itself
  /// ([DrawnSurface]; A756); none for one whose pages its server draws.
  final PageTexts? _texts;

  /// What you set of its page as you read it, the same in each view the app draws
  /// of it: how large its words are, and its Find.
  late final PageReading reading;

  /// Whether the app draws its page, and no web view: a Markdown one.
  bool get byApp => _texts != null && _markdown;

  /// Shows the version it shows in a view of the other kind, once its row says it's
  /// to be drawn by the other: loaded beside the one shown, and in its place once
  /// it has painted where you read, as a newer one is.
  void _changesHands() {
    if (_disposed || _shown == null || _aside) return;
    if (byApp == (_surface is DrawnSurface)) return;
    _again = true;
    unawaited(_follow());
  }

  final PageWeb _web;

  /// What serves its versions to its views.
  final PageRoot _root;

  /// Whether a note on its page is on the lines of the block it's on, as
  /// Files' notes on a Markdown file are (A301), each view dressed so.
  final bool onLines;

  /// Where lines of the version shown stand in another; none for a page
  /// that's as far down in each.
  final BlockLines Function(BlockLines lines, int version)? _stands;

  bool _markdown;

  /// Tells each view whether the page is written, once its row is known.
  set markdown(bool value) {
    if (value == _markdown) return;
    _markdown = value;
    for (final (view, _) in _views) {
      view.markdown = value;
    }
    // Where its row came after its first view was made, another is, before the
    // window has built one of the web's.
    if (_shown == null && _loadingIn == null) {
      if (byApp != (_surface is DrawnSurface)) {
        final was = _surface;
        _surface = _fresh();
        if (_paused) _surface.pause();
        _hear();
        was.dispose();
        _redraw();
      }
    } else {
      _changesHands();
    }
  }

  @override
  PageSurface _fresh() =>
      byApp ? DrawnSurface(reading) : (super._fresh()..markdown = _markdown);

  /// Loads version [view] in [surface], at [address], unless its life has gone on
  /// meanwhile, as [stale] says: in the web's from the server's drawing of it, and
  /// in the app's own as it reads.
  Future<void> _load(
    PageSurface surface,
    PageVersion view, {
    String address = '',
    required bool Function() stale,
  }) async {
    if (surface is! DrawnSurface) {
      final url = await _root.urlOf(view.version, view.file, address: address);
      if (stale()) return;
      return surface.load(url);
    }
    final texts = _texts!;
    final text = await texts.read(view);
    if (stale()) return;
    await surface.shows(
      text,
      mdx: isMdx(markdownDrawnAs(view.file) ?? view.file),
      address: address,
      pictures: texts.picturesOf(view),
    );
  }

  /// What its view tells, whichever view it is: the one shown.
  Stream<PageEvent> get events => _events.stream;
  final _events = StreamController<PageEvent>.broadcast();
  final _heard = <StreamSubscription<Object?>>[];

  /// The version it shows, once loaded.
  int? get shown => _shown?.version;
  PageVersion? _shown;

  /// Whether its page is on its way into its view: it shows none yet, and
  /// none failed to open (L308). A newer version loading beside the one
  /// shown isn't, as the one shown stays.
  bool get opening => _shown == null && _failure == null;

  /// The page as it's to show it, and where the first view opens.
  PageVersion? _wanted;
  String _opensAt = '';

  /// Where it opens, as it was handed over, until it first shows.
  PageSpot? get handed => _handed;
  PageSpot? _handed;

  /// The version a load failed at, which it asks for again only once
  /// another is wanted, or you try again ([again]).
  int? _failed;

  /// Why its page couldn't open, while it shows none (L256; loading.md,
  /// *Out of reach*): in what the server said when it said why ([PageWeb.
  /// whyFailed]), else as its view's main frame failed ([LoadFailed]);
  /// null while it opens or shows its page. A newer version that fails to
  /// load beside the one shown leaves that one showing.
  Object? get failure => _failure;
  Object? _failure;

  /// Opens its page again, as you try again where it couldn't.
  void again() {
    if (_disposed || _failure == null) return;
    // Another file's, in its page's place, couldn't: the page opens (A727).
    if (_aside) return _reopen();
    _failure = null;
    _failed = null;
    _told();
    unawaited(_follow());
  }

  /// How many views it opened anew, its renderers gone, and the one a load
  /// is on its way in: a load in a view that went holds nothing up.
  var _opened = 0;
  int? _loadingIn;

  /// Its page's own title, as the view shown tells it once its page has
  /// loaded (pages.md, *A page stays where you left it*; L259): empty while
  /// it has told none, as before it loads, and once it couldn't open.
  String get title => _surface.title;

  /// Where its page is, as it last told.
  String get address => _address;
  String _address = '';

  /// How far down its page is, as it last told as it scrolled, or as far
  /// as it was last taken.
  double get y => _y;
  double _y = 0;

  @override
  bool get _covered => _well;
  var _well = false;

  @override
  bool get _whole => _shown != null && !_well;

  /// What it's dressed in: the app's colours, whether Note is on, whether
  /// the page shows its own scrollbar, whether its view takes Ctrl+Enter,
  /// and the layer put on it.
  Map<String, String>? _colors;
  bool get noting => _noting;
  var _noting = false;
  bool get ownBar => _ownBar;
  var _ownBar = true;

  /// Whether its view takes Ctrl+Enter from the page, for Send notes, while
  /// your notes wait on it (L355).
  var _sendKey = false;

  /// Whether its view was last told the primary key, Ctrl or ⌘ on a Mac,
  /// is held alone: a new view, its renderer gone, isn't held in.
  var _ctrl = false;

  /// Hears [event] for its view, which may not hear it itself, under the
  /// window's keys (decisions.md, *Ctrl to note*): the primary key held
  /// alone while the pane showing it [shows], or let go; another key with
  /// it makes it a shortcut's, which notes nothing. What it tells its view,
  /// as its page's pane and Files' each hear the window's keys for theirs
  /// (A301); null for nothing.
  Future<void>? heardKey(KeyEvent event, {required bool shows}) {
    final bool held;
    if (isPrimary(event.logicalKey)) {
      if (event is KeyRepeatEvent) return null;
      held = shows && primaryHeld();
    } else if (event is KeyDownEvent) {
      held = false;
    } else {
      return null;
    }
    return holdCtrl(held);
  }

  /// Tells its view Ctrl is [held] alone, or let go, once that's news, as
  /// its pane hides; null for nothing.
  Future<void>? holdCtrl(bool held) {
    if (held == _ctrl) return null;
    _ctrl = held;
    return surface.ctrl(held);
  }

  PageLayer? get put => _put;
  PageLayer? _put;

  /// The layer its page is to show with, as its pane wants it while it shows
  /// none yet: what follows where its notes are has that from the frame that
  /// shows it (A742).
  void opensWith(PageLayer layer) => _opensWith = layer;
  PageLayer? _opensWith;

  /// The layer the view shown took before it showed, until its pane puts its
  /// own, which has it answered from here where it's the same ([layer]): the
  /// page is asked once (A742).
  _LaidFirst? _laid;

  void _setLaid(_LaidFirst? laid) {
    _laid?.drop();
    _laid = laid;
  }

  /// The layer its page wears, whether its pane put it or it came with it.
  PageLayer? get _worn => _put ?? _laid?.layer;

  /// The view a newer version loads in, beside the one shown, until it
  /// takes its place.
  PageSurface? _beside;

  /// Whether the version loading in [_beside] came while you were away,
  /// as it came or before it took the shown one's place: it fades in over
  /// the one shown, as it loads (pages.md, *A page stays where you left
  /// it*; L260).
  var _besideAway = false;

  /// The view of the version shown before, fading out over the one that
  /// took its place, until it's let go once the fade ends (L260).
  PageSurface? _going;

  /// Whether it was away, out of sight, since its pane last wanted a
  /// version of it awake, and the newer version wanted first after that,
  /// which so came while you were away (L260).
  var _away = false;
  int? _awayVersion;

  /// Suspends it while it's out of sight; a newer version loading beside
  /// the one shown came while you were away.
  @override
  void pause() {
    _away = true;
    if (_beside != null) _besideAway = true;
    super.pause();
  }

  @override
  bool _fades(PageSurface view) => identical(view, _going);

  @override
  void _faded(PageSurface view) {
    if (!identical(view, _going)) return;
    _going = null;
    view.dispose();
    _redraw();
  }

  /// Whether its view shows another file of its page's version, which a link
  /// in the page took it to, in the page's place (A727), or went to one that
  /// didn't load: what it tells meanwhile is that file's, and none of the
  /// page's, until [comesBack].
  bool get aside => _aside;
  var _aside = false;

  /// Brings its page back from the other file its view shows, where you left
  /// it, as a view whose renderer went opens again ([_reopen]).
  void comesBack() {
    if (_aside) _reopen();
  }

  /// Whether a newer version waits beside the one shown, painted or not,
  /// rather than take its place, as while you write a note on an element
  /// of the one shown ([hold]), or read a file beside it ([aside]); and what
  /// lets it go.
  bool get _holds => _holdsNote || _holdsEdits || _aside;
  var _holdsNote = false;
  Completer<void>? _letGo;

  /// Holds a newer version beside the one shown from taking its place
  /// while [holds], as while you write a note on the one shown, whose
  /// element and version it's on; let go, it takes it once it has painted
  /// where the one shown stands then.
  void hold(bool holds) {
    _holdsNote = holds;
    if (!_holds) _goOn();
  }

  /// Lets a newer version held beside the one shown go on.
  void _goOn() {
    _letGo?.complete();
    _letGo = null;
  }

  void _hear() {
    for (final heard in _heard) {
      unawaited(heard.cancel());
    }
    _heard
      ..clear()
      ..add(
        _surface.events.listen((event) {
          if (event case PageAside() || PageReady(aside: true)) {
            _aside = true;
            return _told();
          }
          if (_aside) {
            switch (event) {
              // The page came back by itself, as WebView2's own Back brings
              // it, with nothing of the app's on it.
              case PageReady():
                return _reopen();
              case PageKey() ||
                  PageLink() ||
                  PageLacks() ||
                  PageTitled() ||
                  PageFailed():
                break;
              // The other file's, not the page's.
              default:
                return;
            }
          }
          switch (event) {
            case PageReady(:final address) || PageAt(:final address):
              _address = address;
            // Loaded anew, it finds no note until its layer is on it: each
            // stands where it stood till then.
            case PagePlaces() || PageFound() when _bare:
              return;
            case PagePlaces(:final y) || PageDepth(:final y):
              _y = y;
            // As its view tells it, after its script was ready too, as on
            // what WebView2 shows for an error (L256).
            case PageFailed(:final failed):
              _fail(failed);
            case PageTitled():
              _told();
            // The page's own view tells what it names, whether or not its version
            // has it.
            case PageLacks(:final file) when _surface is DrawnSurface:
              unawaited(_openBeside(file));
              return;
            // The app counts it where its view shows (A746), and no pane does.
            case PageDrew():
              if (_shownIn case final shown? when shown.mounted) {
                PageScrolled(shown.context, event).dispatch(shown.context);
              }
              return;
            default:
          }
          if (!_events.isClosed) _events.add(event);
        }),
      )
      ..add(_surface.gone.listen((_) => _reopen()));
  }

  /// Opens where [spot] stands, as Reopen handed it over (A54), its first
  /// view under the well while it goes down there: at its state, as far
  /// down.
  void handOver(PageSpot? spot) {
    if (_shown != null || spot == null) return;
    _handed = spot;
    _well = spot.y > 0;
  }

  /// Its page's [latest] version, as its pane comes back to it: one newer than
  /// the one shown came while you were away, however late it's wanted (L260).
  void cameAway(int latest) {
    if (_shown case final shown? when latest > shown.version) {
      _awayVersion = latest;
    }
  }

  /// Shows [view] once it is a version it doesn't show yet: the first where
  /// it was handed over, else at [at]; a newer one where you are, loaded
  /// beside the one shown.
  void want(AgentPageView view, {String at = ''}) =>
      show((version: view.version, file: view.file), at: at);

  /// Shows [view] once it is a version it doesn't show yet, as [want] does.
  void show(PageVersion view, {String at = ''}) {
    if (_wanted?.version != view.version) {
      _failed = null;
      // A newer one wanted first since it was away came meanwhile (L260).
      if (_shown != null && view.version != _awayVersion) {
        _awayVersion = _away ? view.version : null;
      }
    }
    if (!_paused) _away = false;
    _wanted = view;
    if (_shown == null) _opensAt = at;
    unawaited(_follow());
  }

  /// Whether the version shown loads again ([_changesHands]).
  var _again = false;

  /// The version it's to show now: the one wanted, or, before it, the one your kept
  /// changes are to, beside which a newer waits as while you type.
  PageVersion? get _next {
    final view = _wanted;
    if (view == null || !byApp || editing.typing != null) return view;
    return switch (_keptTo) {
      // One it couldn't load beside the version shown has a newer go on.
      final to? when _shown == null || to != _failed => (
        version: to,
        file: view.file,
      ),
      _ => view,
    };
  }

  /// Loads what's wanted, and then what came meanwhile.
  Future<void> _follow() async {
    final view = _next;
    final opened = _opened;
    if (_disposed ||
        _loadingIn == opened ||
        view == null ||
        view.version == shown && !_again ||
        view.version == _failed) {
      return;
    }
    _again = false;
    _loadingIn = opened;
    try {
      _shown == null ? await _open(view) : await _loadBeside(view);
    } catch (error, stack) {
      if (opened == _opened && !_disposed) {
        _failed = view.version;
        if (_shown == null) {
          // It shows why, in its view's place (L256).
          _fail(error);
        } else {
          // One whose text moved on as it was read has another on its way.
          if (view.version == _wanted?.version || view.version == _keptTo) {
            reportError(error, stack, 'while loading a page');
          }
        }
        // What it shows of it shows, where it stands.
        if (_well) {
          _well = false;
          _redraw();
        }
      }
    } finally {
      if (_loadingIn == opened) _loadingIn = null;
    }
    if (opened == _opened) await _follow();
  }

  /// Its page couldn't open, as [error] says: it shows none, and says why,
  /// in what the app's server heard from the server when that's why
  /// (L256).
  void _fail(Object error) {
    if (_disposed) return;
    final why = switch (error) {
      LoadFailed(:final url) => _web.whyFailed(url) ?? error,
      _ => error,
    };
    if (shown case final shown?) _failed = shown;
    _shown = null;
    _ctrl = false;
    _failure = why;
    _told();
  }

  /// Whether [surface] is no longer its view, its renderer having gone.
  bool _stale(PageSurface surface) =>
      _disposed || !identical(surface, _surface);

  /// Loads [view] in its first view, where it was handed over or at its
  /// state for what the panel shows, as far down, under the well while it
  /// goes down there.
  Future<void> _open(PageVersion view) async {
    final surface = _surface;
    final address = _handed?.address ?? _opensAt;
    final y = _handed?.y;
    await _load(surface, view, address: address, stale: () => _stale(surface));
    if (_stale(surface)) return;
    // One the app draws has no states.
    _address = surface is DrawnSurface ? '' : address;
    // A page loaded anew shows its own scrollbar, until the margin's hides
    // it, and the layer goes on it anew.
    _ownBar = true;
    _put = null;
    _setLaid(null);
    await _dressView(surface);
    if (_stale(surface)) return;
    if (y != null) {
      await surface.scrollTo(y);
      _y = y;
    }
    PageLayer? opens;
    do {
      opens = _opensWith;
      if (opens != null && opens.follows) {
        final laid = await _layFirst(surface, opens);
        if (_stale(surface)) return laid.drop();
        _setLaid(laid);
      }
      // Under the well, it shows once its view draws it there.
      if (_well) await surface.drawn();
      if (_stale(surface)) return;
    } while (_opensWith != opens);
    _shown = view;
    _well = false;
    _types();
    _told();
    _changesHands();
  }

  /// Opens the file that a link to [address] leads to, on a page the app draws:
  /// one its version keeps in the page's place, in a web view, as a page of the
  /// web's opens it (A727); of any other, its name is told.
  Future<void> _openBeside(String address) async {
    final surface = _surface;
    final view = _shown;
    if (view == null) return;
    String? file;
    try {
      file = await _texts!.besideIt(view, address);
    } catch (error, stack) {
      reportError(error, stack, 'while looking for a file beside a page');
    }
    if (_stale(surface)) return;
    if (file == null) {
      final name = Uri.decodeFull(address.split(RegExp('[?#]')).first);
      return _events.add(PageLacks(name.split('/').last));
    }
    final at = address.indexOf(RegExp('[?#]'));
    final url = await _root.urlOf(
      view.version,
      file,
      address: at < 0 ? '' : address.substring(at),
    );
    final page = await _root.urlOf(view.version, view.file);
    if (_stale(surface)) return;
    final beside = super._fresh();
    _surface = beside;
    if (_paused) beside.pause();
    _hear();
    _aside = true;
    surface.dispose();
    _told();
    try {
      await beside.load(url, beside: page);
    } catch (error) {
      if (!_stale(beside)) _fail(error);
    }
  }

  /// Takes its page to its state at [address], as the page's own links do,
  /// then to what [path] and the rest name there, as [PageSurface.go] does.
  /// Its own start, at no address, is the page as it loads: from another state
  /// it's loaded anew with no `#`, as what a page draws at an empty one is its
  /// script's to say, and the kit's draws nothing at it (A704). What stands in
  /// that state already ([there]), as in a drawing of its own while the page
  /// went on to another's, or in none, takes the page nowhere (A734).
  Future<void> go(
    String address, {
    bool there = false,
    String? path,
    String? text,
    QuotedWords? words,
    double covered = 0,
  }) async {
    if (address.isEmpty && !there && _address.isNotEmpty && _shown != null) {
      _starting ??= _start().whenComplete(() => _starting = null);
    }
    await _starting;
    if (_disposed || _shown == null) return;
    await _surface.go(
      address.isEmpty || there && address != _address ? null : address,
      path: path,
      text: text,
      words: words,
      covered: covered,
    );
  }

  /// Its page on its way back to its own start ([go]), which answers nothing
  /// meanwhile; null once it's there.
  Future<void>? get starting => _starting;
  Future<void>? _starting;

  /// Whether the page it loads anew at its start has no layer yet.
  var _bare = false;

  /// Loads the version it shows anew in its view, at its own start, dressed as
  /// it was.
  Future<void> _start() async {
    final (surface, shown) = (_surface, _shown!);
    // A newer version on its way beside it goes there too.
    _address = '';
    try {
      // What it was asked before answers first: Android's view never answers
      // what a load finds waiting.
      await surface.scrollY();
      if (_stale(surface)) return;
      _bare = true;
      await _load(surface, shown, stale: () => _stale(surface));
      if (_stale(surface)) return;
      await _dressView(surface);
      final worn = _worn;
      _setLaid(null);
      _bare = false;
      if (_stale(surface)) return;
      if (worn != null) await surface.layer(worn);
      if (_follows case (:final path, :final text, :final words)) {
        await surface.anchor(path, text: text, words: words);
      }
    } catch (error) {
      if (!_stale(surface)) _fail(error);
    } finally {
      _bare = false;
    }
    _told();
  }

  /// What its page follows ([anchor]); null for nothing.
  ({String path, String? text, QuotedWords? words})? _follows;

  /// Has its page follow the element a note is written on, or its [words] in
  /// it, and say where it is as it moves; none stops ([PageSurface.anchor]).
  Future<void> anchor(String? path, {String? text, QuotedWords? words}) {
    _follows = path == null ? null : (path: path, text: text, words: words);
    return _surface.anchor(path, text: text, words: words);
  }

  /// Loads [view] beside the view shown, where it stands, dressed as it
  /// is, and once its view has painted where the one shown stands then, at
  /// its state and as far down, has it take that one's place. Should you
  /// take the one shown to another state, or scroll it, before then, the
  /// new one goes there too and paints again, until it has painted where
  /// the one shown still stands; and while it's held ([hold]), it waits,
  /// then goes there.
  Future<void> _loadBeside(PageVersion view) async {
    final shown = _surface;
    final beside = _fresh();
    _LaidFirst? laid;
    _beside = beside;
    _besideAway = _paused || view.version == _awayVersion;
    if (_paused) beside.pause();
    _redraw();
    try {
      String? at;
      PageLayer? worn;
      double y, stood;
      while (true) {
        // The one shown says where it stands once it's there.
        await _starting;
        if (_stale(shown)) return;
        if (_address != at) {
          // Its first load, or the page's own start, from another state (A704).
          final loads = at == null || _address.isEmpty;
          at = _address;
          if (loads) {
            await _load(beside, view, address: at, stale: () => _stale(shown));
            if (_stale(shown)) return;
            await _dressView(beside);
            // Loaded anew, it wears none.
            worn = null;
          } else {
            await beside.go(at);
          }
          if (_stale(shown)) return;
        }
        y = await shown.scrollY();
        if (_stale(shown)) return;
        stood = await _standAs(shown, beside, view.version, y);
        if (_stale(shown)) return;
        // Once, where nothing moved meanwhile: what follows where its notes
        // are has them as it stands now.
        final last = worn;
        worn = _worn;
        if (worn != null && (worn.follows || worn != last)) {
          laid?.drop();
          laid = await _layFirst(beside, _layerIn(worn, view.version));
          if (_stale(shown)) return;
        }
        await beside.drawn();
        if (_stale(shown)) return;
        if (_address == at && _worn == worn && await shown.scrollY() == y) {
          if (!_holds) break;
          await (_letGo ??= Completer<void>()).future;
        }
      }
      if (_stale(shown)) return;
      _beside = null;
      _surface = beside;
      // The keys go on in it, as you scroll or find by them.
      final hadKeys = shown is DrawnSurface && shown.keys.hasFocus;
      _hear();
      _shown = view;
      _y = stood;
      // Its pane puts its layer anew, for the places it finds in this version.
      _put = null;
      _setLaid(laid);
      _types();
      if (hadKeys && beside is DrawnSurface) beside.takesKeys();
      // A version that came while you were away fades in over the one
      // shown, while its view stands in the window (L260).
      if (_besideAway && _shownIn != null) {
        _going?.dispose();
        _going = shown;
      } else {
        shown.dispose();
      }
      _told();
      // What follows where its notes are has that in the frame that shows it.
      if (laid?.places case final places?) _events.add(places);
      _changesHands();
    } finally {
      if (!identical(laid, _laid)) laid?.drop();
      if (identical(_beside, beside)) {
        _beside = null;
        beside.dispose();
        _redraw();
      }
    }
  }

  /// Scrolls [beside], version [version], to where [shown] stands, [y] down:
  /// as far down, or, a file's page ([_stands]), so that the block you read
  /// stands where it stands, wherever that version has it (A625). How far down
  /// it is then.
  Future<double> _standAs(
    PageSurface shown,
    PageSurface beside,
    int version,
    double y,
  ) async {
    // Two views of other kinds draw one page as tall as each has it.
    final stands = version != this.shown
        ? _stands
        : (shown is DrawnSurface) == (beside is DrawnSurface)
        ? null
        : (BlockLines lines, int _) => lines;
    if (stands != null) {
      if (await shown.blockRead() case (:final lines, :final at)) {
        return beside.standBlock(stands(lines, version), at: at);
      }
    }
    await beside.scrollTo(y);
    return y;
  }

  /// Puts [layer] on [surface], which shows none of its page yet, and waits
  /// for it to tell where its notes are, where something follows them.
  static Future<_LaidFirst> _layFirst(
    PageSurface surface,
    PageLayer layer,
  ) async {
    final laid = _LaidFirst(layer, surface);
    try {
      laid.found = await surface.layer(layer);
      if (layer.follows) await laid.told;
      return laid;
    } catch (_) {
      laid.drop();
      rethrow;
    }
  }

  /// [layer] as version [version] has it: a file's notes on their lines there
  /// ([_stands]).
  PageLayer _layerIn(PageLayer layer, int version) =>
      switch (version == shown ? null : _stands) {
        final stands? => layer.movedAs((lines) => stands(lines, version)),
        null => layer,
      };

  /// Puts what it's dressed in on [surface]: the app's colours, Note, notes
  /// on lines, its scrollbar and Ctrl+Enter.
  Future<void> _dressView(PageSurface surface) async {
    if (_colors case final colors?) await surface.theme(colors);
    await surface.noting(_noting);
    if (onLines) await surface.onLines(true);
    if (!_ownBar) await surface.ownBar(false);
    if (_sendKey) await surface.sendKey(true);
  }

  /// Gives its page the app's [colors], once they changed.
  Future<void> theme(Map<String, String> colors) async {
    if (mapEquals(colors, _colors)) return;
    _colors = colors;
    await _putOnEach((view) => view.theme(colors));
  }

  /// Turns Note on or off.
  Future<void> setNoting(bool on) async {
    wake();
    _noting = on;
    if (!_disposed) notifyListeners();
    await _putOnEach((view) => view.noting(on));
  }

  /// Shows its page's own scrollbar, or hides it while the app draws one
  /// beside the margin (L95).
  Future<void> showOwnBar(bool shows) async {
    _ownBar = shows;
    await _putOnEach((view) => view.ownBar(shows), unloaded: true);
  }

  /// Has its views take Ctrl+Enter from the page while [takes], your notes
  /// waiting on it, or leave it to the page (L355; navigation.md, *Keys for
  /// what's used most*).
  Future<void> takeSendKey(bool takes) async {
    if (takes == _sendKey) return;
    _sendKey = takes;
    await _putOnEach((view) => view.sendKey(takes), unloaded: true);
  }

  /// Puts a change of what it's dressed in on each of its views at once:
  /// the one shown, once loaded, or with [unloaded] before, and one loading
  /// beside it, whose dress puts on what it's in by then, so that the one
  /// taking the shown one's place is dressed as it was.
  Future<void> _putOnEach(
    Future<void> Function(PageSurface view) put, {
    bool unloaded = false,
  }) => Future.wait([
    for (final (view, _) in _views)
      if (!identical(view, _surface) || unloaded || _shown != null) put(view),
  ]);

  /// Puts [layer] on its page, in place of the one before, and what the
  /// layer found there: what it found already, where its view took the same
  /// one before it showed, telling again where that is, as its pane may not
  /// have heard.
  Future<LayerFound> layer(PageLayer layer) async {
    _put = layer;
    final laid = _laid;
    _setLaid(null);
    if (laid == null || laid.layer != layer) return _surface.layer(layer);
    if (laid.places case final places?) _events.add(places);
    return laid.found;
  }

  /// Its view's renderer went, as Android ends it under memory pressure
  /// (A93), or shows another file ([comesBack]): its page opens again in a
  /// new view from the server's copy, where it stood, at its state and as far
  /// down as it last told, under the well until it stands there.
  void _reopen() {
    if (_disposed) return;
    final gone = _surface;
    final beside = _beside;
    _beside = null;
    beside?.dispose();
    _going?.dispose();
    _going = null;
    _goOn();
    _surface = _fresh();
    if (_paused) _surface.pause();
    _hear();
    _aside = false;
    _handed = PageSpot(
      address: _address,
      y: _y,
      listOpen: _handed?.listOpen ?? false,
    );
    _shown = null;
    _starting = null;
    _bare = false;
    _ctrl = false;
    _put = null;
    _setLaid(null);
    _failed = null;
    _failure = null;
    _well = _y > 0;
    _picture?.dispose();
    _picture = null;
    _leaving?.dispose();
    _leaving = null;
    _opened++;
    gone.dispose();
    _told();
    unawaited(_follow());
  }

  /// The one a newer version loads in, under the one shown, which hides
  /// it, painting as it loads; and the one shown before, over the one that
  /// took its place, fading out, taking neither the pointer nor a reader's
  /// eye.
  @override
  List<(PageSurface, bool)> get _views => [
    if (_beside case final beside?) (beside, true),
    (_surface, _covered),
    if (_going case final going?) (going, true),
  ];

  @override
  List<Widget> _over(BuildContext context) => [
    if (_surface case final DrawnSurface drawn)
      PageFindOver(
        key: const ValueKey('find'),
        page: drawn,
        zoom: Zoom.factorOf(context),
      ),
    if (_well)
      ColoredBox(key: const ValueKey('well'), color: Palette.of(context).well),
  ];

  @override
  void dispose() {
    if (_disposed) return;
    for (final heard in _heard) {
      unawaited(heard.cancel());
    }
    unawaited(_events.close());
    unawaited(_root.drop());
    _setLaid(null);
    _leaveHeld();
    _leaveKept?.call();
    editing
      ..removeListener(_edited)
      ..dispose();
    super.dispose();
    reading.dispose();
    _beside = null;
    _goOn();
  }
}

/// A layer a view took before it showed its page ([AgentPageLife._laid]): what
/// it found there and where, each as the page told it last.
class _LaidFirst {
  _LaidFirst(this.layer, PageSurface surface) {
    _hears = surface.events.listen((event) {
      switch (event) {
        case PagePlaces():
          places = event;
          _tells();
        case PageFound(:final found):
          this.found = found;
        default:
      }
    }, onDone: _tells);
  }

  final PageLayer layer;
  var found = const LayerFound();
  PagePlaces? places;

  /// Once its page has told where its notes are, or its view has gone.
  Future<void> get told => _told.future;
  final _told = Completer<void>();
  void _tells() => _told.isCompleted ? null : _told.complete();

  late final StreamSubscription<PageEvent> _hears;

  void drop() => unawaited(_hears.cancel());
}

/// A site's view's life, a web page by its address (live.md): made as its
/// page wakes, loading its address, what it tells told on to [onAt],
/// [onKey], [onLink] and [onGone]; and as it leaves the screen, what the
/// window drew of it kept for when it shows again, and suspended.
class SiteLife extends PageLife<SiteSurface> {
  SiteLife(
    super.make, {
    super.onceStill,
    required void Function(SiteAt at) onAt,
    required void Function(SiteKey key) onKey,
    required void Function(SiteLink link) onLink,
    required VoidCallback onGone,
  }) {
    _heard.addAll([
      surface.events.listen(onAt),
      surface.keys.listen(onKey),
      surface.links.listen(onLink),
      surface.gone.listen((_) => onGone()),
      surface.failures.listen((failed) {
        if (failed == _failure) return;
        _failure = failed;
        _told();
      }),
    ]);
  }

  final _heard = <StreamSubscription<Object?>>[];

  /// Why its page didn't load, as its view couldn't reach its address,
  /// until the next one starts (L256).
  LoadFailed? get failure => _failure;
  LoadFailed? _failure;

  /// Loads [url] in its view.
  Future<void> load(Uri url) => surface.load(url);

  /// Loads the address its page couldn't reach again, as you try again.
  void again() {
    if (_failure case LoadFailed(:final url)) {
      unawaited(wake().load(url).catchError((Object _) {}));
    }
  }

  /// Leaves the screen: what the window draws of it now stands in its
  /// place once it shows again, until it paints, and it's suspended.
  void leave() {
    shoot();
    pause();
  }

  @override
  void dispose() {
    if (_disposed) return;
    for (final heard in _heard) {
      unawaited(heard.cancel());
    }
    super.dispose();
  }
}

/// Whether the page views under it are away, their panel kept out of
/// sight under a project's view (A210): their panes stand as they were,
/// and their views go, an agent's page's to its keeper and a site's to the
/// live pages, for the chat's preview to show meanwhile; the panel back,
/// each pane takes its view again, nothing in it built anew (A283). It
/// tells them as they go and come back, building none of them ([of]).
class PageAway extends StatefulWidget {
  const PageAway({super.key, required this.away, required this.child});

  final bool away;
  final Widget child;

  /// Whether the page views over [context] are away, which tells as they
  /// go and come back: never, outside a panel kept out of sight.
  static ValueListenable<bool> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PageAwayScope>()?.away ??
      const _Never();

  @override
  State<PageAway> createState() => _PageAwayState();
}

class _PageAwayState extends State<PageAway> {
  late final _away = ValueNotifier(widget.away);

  @override
  void didUpdateWidget(PageAway oldWidget) {
    super.didUpdateWidget(oldWidget);
    _away.value = widget.away;
  }

  @override
  void dispose() {
    _away.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PageAwayScope(away: _away, child: widget.child);
}

class _PageAwayScope extends InheritedWidget {
  const _PageAwayScope({required this.away, required super.child});

  final ValueListenable<bool> away;

  @override
  bool updateShouldNotify(_PageAwayScope oldWidget) =>
      !identical(away, oldWidget.away);
}

/// Views never away, outside a panel kept out of sight.
class _Never implements ValueListenable<bool> {
  const _Never();

  @override
  bool get value => false;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

class _LifeView extends StatefulWidget {
  const _LifeView({super.key, required this.life, required this.over});

  final PageLife life;
  final List<Widget> over;

  @override
  State<_LifeView> createState() => _LifeViewState();
}

class _LifeViewState extends State<_LifeView> {
  /// The box its views, and what the window drew of them, stand in, at
  /// 100%.
  final _stage = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.life
      .._look.addListener(_changed)
      .._built(this);
  }

  @override
  void didUpdateWidget(_LifeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.life, widget.life)) return;
    final was = oldWidget.life;
    if (!was._disposed) was._look.removeListener(_changed);
    was._unbuilt(this);
    widget.life
      .._look.addListener(_changed)
      .._built(this)
      .._schemed(Theme.of(context).brightness);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Whether it's on show now, nothing standing over it.
  bool get _onShow => mounted && OnShow.now(context);

  /// Whether its panel is kept out of sight, as [PageAway] tells it.
  ValueListenable<bool>? _awayOf;

  /// Its panel shows again, in the frame the window builds: it draws what
  /// stands over its view since ([PageLife.stays]) in that very frame (A812).
  void _awayMoved() {
    if (!_awayOf!.value) _changed();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final away = PageAway.of(context);
    if (!identical(away, _awayOf)) {
      _awayOf?.removeListener(_awayMoved);
      _awayOf = away..addListener(_awayMoved);
    }
    // Its page draws in the app's theme, as it turns (navigation.md,
    // *Ctrl+Shift+L turns the theme*).
    widget.life._schemed(Theme.of(context).brightness);
  }

  @override
  void deactivate() {
    widget.life._unbuilds(this);
    super.deactivate();
  }

  @override
  void dispose() {
    final life = widget.life;
    _awayOf?.removeListener(_awayMoved);
    if (!life._disposed) life._look.removeListener(_changed);
    life._unbuilt(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final life = widget.life;
    if (!identical(life._shownIn, this)) return life._still();
    return Unzoomed(
      child: Stack(
        key: _stage,
        fit: StackFit.expand,
        children: [
          // Its page's own ground, which shows where the panel grew and its
          // view hasn't drawn yet (motion.md, *Side panel*; L765); the
          // pane's, behind it, for a page with none.
          IgnorePointer(
            child: ValueListenableBuilder(
              valueListenable: life._surface.ground,
              builder: (_, ground, _) => switch (ground) {
                final ground? => ColoredBox(color: ground),
                null => const SizedBox.expand(),
              },
            ),
          ),
          // Each by its view, wrapped alike, so that a view loading beside
          // the one shown, and then taking its place, keeps its build, and
          // the window its platform view (patches/c1).
          for (final (view, hidden) in life._views)
            KeyedSubtree(
              key: ObjectKey(view),
              child: _Fade(
                out: life._fades(view),
                onEnd: () => life._faded(view),
                child: ExcludeSemantics(
                  excluding: hidden,
                  child: IgnorePointer(
                    ignoring: hidden,
                    child: Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerUp: (event) => life._pointerUp = event.position,
                      child: switch (view) {
                        // The app's own drawing, which a picture holds.
                        DrawnSurface() => view.build(context),
                        _ => StaysLive(child: view.build(context)),
                      },
                    ),
                  ),
                ),
              ),
            ),
          if (life._picture case final shot?)
            KeyedSubtree(
              key: ObjectKey(shot),
              child: IgnorePointer(child: WindowShotView(shot: shot)),
            ),
          ...life._over(context),
          KeyedSubtree(
            key: const ValueKey('over'),
            child: Stack(fit: StackFit.expand, children: widget.over),
          ),
          // Over all of it, so that a page still asleep wakes before its view
          // hears of the press, or of the wheel ([PageLife.wake]).
          Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => life.wake(),
            onPointerPanZoomStart: (_) => life.wake(),
            onPointerSignal: (_) => life.wake(),
          ),
        ],
      ),
    );
  }
}

/// What the window drew of a view as it left the screen, [shot], at 100%,
/// where the view stands: its own handle on it, so that it draws it until
/// it's built again, whatever its life does with it meanwhile.
class _Still extends StatefulWidget {
  const _Still({required this.shot});

  final WindowShot? shot;

  @override
  State<_Still> createState() => _StillState();
}

class _StillState extends State<_Still> {
  late WindowShot? _shot = widget.shot?.clone();

  @override
  void didUpdateWidget(_Still oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.shot, oldWidget.shot)) return;
    _shot?.dispose();
    _shot = widget.shot?.clone();
  }

  @override
  void dispose() {
    _shot?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Unzoomed(
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (_shot case final shot?)
          IgnorePointer(child: WindowShotView(shot: shot)),
      ],
    ),
  );
}

/// A page's view at full until [out], then fading out over the view that
/// took its place, which so fades in over it, as a view does (motion.md),
/// and telling [onEnd] once gone (L260). Each view stands in one, so that
/// one fading keeps its build, and the window its platform view; at full,
/// it adds nothing to what it draws.
class _Fade extends StatefulWidget {
  const _Fade({required this.out, required this.onEnd, required this.child});

  final bool out;
  final VoidCallback onEnd;
  final Widget child;

  @override
  State<_Fade> createState() => _FadeState();
}

class _FadeState extends State<_Fade> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  late final _opacity = Tween<double>(
    begin: 1,
    end: 0,
  ).animate(CurvedAnimation(parent: _controller, curve: Motion.curve));
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.out) _start();
  }

  @override
  void didUpdateWidget(_Fade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.out) _start();
  }

  void _start() {
    if (_started) return;
    _started = true;
    _controller.duration = Motion.of(context).medium;
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted && _controller.isCompleted) widget.onEnd();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _opacity,
    builder: (context, child) => Opacity(opacity: _opacity.value, child: child),
    child: widget.child,
  );
}
