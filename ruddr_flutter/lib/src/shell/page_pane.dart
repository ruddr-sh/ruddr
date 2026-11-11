import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, clampDouble, listEquals, mapEquals, setEquals;
import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/page_changes.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/whole_pixels.dart';
import 'decision_field.dart';
import 'decision_seen.dart';
import 'decision_thread.dart';
import 'decision_text.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'message_text.dart';
import 'page_web.dart';
import 'pages_state.dart';
import 'queue_link.dart';
import 'side_panel.dart';
import 'team.dart';
import 'time.dart';
import 'window_bar.dart';

/// How wide the page's margin is beside it, once the panel has the window
/// (design page 9's `.margin`).
const pageColumnWidth = 376.0;

/// A page its agent draws, in the side panel's Artifacts tab (decisions.md,
/// *A page in the app*; the decisions page's group 4): its bar, with its
/// topic, its version, what changed since you looked and Seen, Threads and
/// Note, and back to its chat's list once picked from it (design page 9,
/// *The chat's pages*); and the page itself, its latest version, with the
/// app's layer on it. Docked beside the chat, the page is laid out at the
/// panel's own width (L46), and Threads opens its questions and threads as
/// a list over it, where a note's thread or a question opens too, as what's
/// picked for it to show does. Given the window, a margin stands beside the
/// page, coming in from the panel's end as it grows (design page 9, L47):
/// each open question and note whose element shows at the page's state a
/// card level with it, in page order, pushed down rather than overlapping,
/// and moving with the page as it scrolls; the list over the page names
/// them all. A note's card is its thread, one whole at a time: the focused
/// one, else the newest open one. A click focuses a card, which draws a
/// light line to its element, as the element takes the ring; a question's
/// card opens the question in the margin.
///
/// With Note on, a click on the page pins a note to what it clicks; with it
/// off, a click works the page, and Alt+click still notes, the element under
/// the pointer outlined while Alt is held. A note's composer floats over the
/// page, over its element, docked, and is a focused card in the margin,
/// level with it, given the window. A new version reloads where you were,
/// at your state and as far down, once a note you're writing is sent or
/// closed, and outlines what changed since the version you saw, until Seen;
/// the first you see outlines nothing, and is seen as it shows.
class PagePane extends ConsumerStatefulWidget {
  const PagePane({
    super.key,
    required this.page,
    required this.expanded,
    required this.shows,
    required this.goes,
    this.active = true,
    this.onBack,
    this.spot,
  });

  final PageId page;

  /// Whether it has the whole window, the page beside its column.
  final bool expanded;

  /// What its column shows.
  final PageShows shows;

  /// How many times you picked where the page goes: each pick takes the
  /// page to what [shows] names again.
  final int goes;

  /// Whether it shows: its tab, in a panel that isn't on its way out. Only
  /// then is what it shows seen, and Alt heard.
  final bool active;

  /// Back to the list it was picked from, in its bar's first place; null
  /// for a page opened from anywhere else, whose bar has the page's icon
  /// there.
  final VoidCallback? onBack;

  /// Where it opens, as the window Reopen replaced left it (A54): at its
  /// state, as far down, its list over it or not; null to open at what
  /// [shows] names.
  final PageSpot? spot;

  @override
  ConsumerState<PagePane> createState() => _PagePaneState();
}

class _PagePaneState extends ConsumerState<PagePane> {
  /// How narrow the page is laid out at the least, as the panel grows.
  static const _narrowest = 640.0;

  late final PageSurface _surface;
  late final StreamSubscription<PageEvent> _heard;
  late final PageSpots _spots;

  /// The version the page shows, once loaded, and the one loading.
  int? _shown;
  int? _loading;

  /// Where it opens, as it was handed over ([PagePane.spot]).
  PageSpot? _handed;

  /// Where the page is, as it last told.
  String _address = '';

  /// The [PagePane.goes] it went for last.
  int _wentFor = -1;

  /// The layer it wants on the page, as it last built, and the one it put.
  PageLayer _wanted = const PageLayer();
  PageLayer? _put;
  bool _putting = false;
  bool _syncing = false;

  /// What changed since the version you saw, once compared.
  PageChanges? _changes;

  bool _noting = false;
  bool _alt = false;

  /// The colours the page's layer was last given.
  Map<String, String>? _themed;

  /// The version it told the server you saw, and whether it told you saw
  /// a reply.
  int? _sawVersion;
  bool _sawReply = false;

  /// The click the composer notes, kept as it folds away, and whether it
  /// is open.
  PageNoteClick? _note;
  bool _composing = false;

  /// Where the clicked element is now, in the page's window, which is
  /// [_viewport] big.
  Rect? _at;
  Size _viewport = Size.zero;
  bool _sending = false;
  String? _refusal;
  final _words = TextEditingController();
  final _focus = FocusNode();

  /// Where each note's and question's element is, as the page last told,
  /// and which of them show at its state, each one's card in the margin.
  final _places = ValueNotifier<PagePlaces?>(null);
  Set<String> _showingNotes = const {};
  Set<String> _showingQuestions = const {};

  /// Where the margin last laid its cards out, by their keys.
  final _cards = ValueNotifier<Map<String, Rect>>(const {});

  /// Whether the page's questions and notes show as a list over it: once
  /// Threads opens it, or, docked, a note or a question is picked to show,
  /// or as it was handed over.
  late bool _listOpen =
      _handed?.listOpen ?? (!widget.expanded && widget.shows is! PageList);

  @override
  void initState() {
    super.initState();
    // Handed over where it stood, it opens there, not at what it shows.
    _handed = widget.spot;
    if (_handed != null) _wentFor = widget.goes;
    _surface = ref.read(pageWebProvider).surface();
    _heard = _surface.events.listen(_hear);
    _spots = ref.read(pageSpotsProvider)..tell(widget.page, _spotNow);
    HardwareKeyboard.instance.addHandler(_key);
    ref.listenManual(pageViewProvider(widget.page), (_, next) {
      if (next.value case final view?) _loadIfNew(view);
    }, fireImmediately: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The layer follows the app's theme, as it changes.
    if (_shown != null) unawaited(_theme());
  }

  /// Gives the page's layer the app's colours, once they changed.
  Future<void> _theme() async {
    final colors = _colorsOf(Palette.of(context));
    if (mapEquals(colors, _themed)) return;
    _themed = colors;
    await _quietly(
      _surface.theme(colors),
      "while giving a page the app's colours",
    );
  }

  @override
  void didUpdateWidget(PagePane oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Alt let go while the page hid stays let go.
    if (oldWidget.active && !widget.active && _alt) {
      _alt = false;
      unawaited(_quietly(_surface.alt(false), 'while letting Alt go'));
    }
    // What's picked for it to show opens over the page, docked; given the
    // window, the margin shows it, and the list gives way to it.
    if (widget.goes != oldWidget.goes) {
      _listOpen = !widget.expanded && widget.shows is! PageList;
    } else if (widget.expanded && !oldWidget.expanded) {
      _listOpen = false;
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _spots.forget(widget.page, _spotNow);
    unawaited(_heard.cancel());
    _surface.dispose();
    _words.dispose();
    _focus.dispose();
    _places.dispose();
    _cards.dispose();
    super.dispose();
  }

  /// Loads [view] once it is a version the page doesn't show yet, but while
  /// you write a note, which it waits for.
  void _loadIfNew(AgentPageView view) {
    if (view.version == _shown || view.version == _loading) return;
    if (_composing && _shown != null) return;
    unawaited(_load(view));
  }

  Future<void> _load(AgentPageView view) async {
    final first = _shown == null;
    _loading = view.version;
    try {
      final web = ref.read(pageWebProvider);
      // The first opens where the panel was opened for, or where it was
      // handed over; a new version where you were, as far down.
      final address = first
          ? _handed?.address ?? _addressFor(widget.shows, view)
          : _address;
      final y = first ? _handed?.y : await _surface.scrollY();
      final url = await web.urlOf(
        widget.page,
        view.version,
        view.file,
        address: address,
      );
      await _surface.load(url);
      if (!mounted) return;
      _address = address;
      // A page loaded anew takes the app's colours as they are now.
      _themed = null;
      await _theme();
      if (!mounted) return;
      await _surface.noting(_noting);
      if (y != null) await _surface.scrollTo(y);
      if (!mounted) return;
      setState(() {
        _shown = view.version;
        _put = null;
      });
    } catch (error, stack) {
      _report(error, stack, 'while loading a page');
    } finally {
      if (_loading == view.version) _loading = null;
    }
    // One that came meanwhile loads next.
    if (!mounted) return;
    if (ref.read(pageViewProvider(widget.page)).value case final latest?) {
      _loadIfNew(latest);
    }
  }

  /// Where the page stands now, for Reopen to hand over: its state, as far
  /// down, and its list over it or not; until it loads, where it was handed
  /// over, or nothing.
  Future<PageSpot?> _spotNow() async {
    if (_shown == null) return _handed;
    return PageSpot(
      address: _address,
      y: await _surface.scrollY(),
      listOpen: _listOpen,
    );
  }

  /// Where the page opens for [shows]: a note's state or a question's, else
  /// its own start.
  String _addressFor(PageShows shows, AgentPageView view) => switch (shows) {
    PageNoteShows(:final note) =>
      view.notes.where((each) => each.id == note).firstOrNull?.address ?? '',
    PageQuestionShows(:final question) => _decision(question)?.pageAt ?? '',
    PageList() => '',
  };

  Decision? _decision(DecisionId id) => ref
      .read(decisionsProvider)
      .value
      ?.where((each) => each.id == id)
      .firstOrNull;

  /// The layer's colours, the app's own in its theme, as CSS: a
  /// translucent one, as the lines are, keeps its alpha.
  static Map<String, String> _colorsOf(Palette palette) {
    String css(Color color) {
      final argb = color.toARGB32();
      final alpha = argb >>> 24;
      if (alpha == 0xFF) {
        return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      }
      final rgb = [(argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF];
      return 'rgba(${rgb.join(', ')}, ${(alpha / 255).toStringAsFixed(2)})';
    }

    return {
      'accent': css(palette.accent),
      'ink': css(palette.ink),
      'ink2': css(palette.ink2),
      'ink3': css(palette.ink3),
      'surface': css(palette.surface),
      'line2': css(palette.line2),
    };
  }

  void _hear(PageEvent event) {
    if (!mounted) return;
    final reading = ref.read(pageReadingProvider(widget.page).notifier);
    switch (event) {
      case PageReady(:final address, :final name) ||
          PageAt(:final address, :final name):
        _address = address;
        reading.named({address: name});
      case PageNoteClick():
        _compose(event);
      case PageRect(:final rect, :final viewport):
        setState(() {
          if (rect != null) _at = rect;
          _viewport = viewport;
        });
      case PageFound(:final found):
        _placed(found);
      case PagePlaces(:final notes, :final questions):
        _places.value = event;
        Set<String> showing(Map<String, Rect?> places) => {
          for (final MapEntry(:key, :value) in places.entries)
            if (value != null) key,
        };
        final showingNotes = showing(notes);
        final showingQuestions = showing(questions);
        // The cards follow the page in layout alone, but for one that
        // comes or goes.
        if (!setEquals(showingNotes, _showingNotes) ||
            !setEquals(showingQuestions, _showingQuestions)) {
          setState(() {
            _showingNotes = showingNotes;
            _showingQuestions = showingQuestions;
          });
        }
    }
  }

  /// Keeps where the layer found each note and question, as the list and
  /// the questions' order read them, and what each question's element is
  /// called.
  void _placed(LayerFound found) {
    DecisionId? idOf(String key) => switch (int.tryParse(key)) {
      final id? => DecisionId(id),
      null => null,
    };
    ref
        .read(pageReadingProvider(widget.page).notifier)
        .placed(
          notes: found.notes,
          questions: {
            for (final MapEntry(:key, :value) in found.questions.entries)
              ?idOf(key): value,
          },
          questionsOn: {
            for (final MapEntry(:key, :value) in found.questionsOn.entries)
              ?idOf(key): value,
          },
        );
  }

  /// Tells the page Alt is held, or let go, while it shows: the page itself
  /// may not hear it, under the window's keys. Escape closes the list over
  /// the page, or else lets the focused card go, wherever the focus is,
  /// while no note is being written.
  bool _key(KeyEvent event) {
    if (!mounted) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is! KeyDownEvent || !widget.active || _composing) return false;
      if (_listOpen) {
        setState(() => _listOpen = false);
        return true;
      }
      return _unfocus();
    }
    final alt =
        event.logicalKey == LogicalKeyboardKey.altLeft ||
        event.logicalKey == LogicalKeyboardKey.altRight ||
        event.logicalKey == LogicalKeyboardKey.alt;
    if (!alt) return false;
    final held = widget.active && HardwareKeyboard.instance.isAltPressed;
    if (held != _alt) {
      _alt = held;
      unawaited(_quietly(_surface.alt(held), 'while telling the page Alt'));
    }
    return false;
  }

  /// Lets the focused card go, given the window: none is focused, and the
  /// newest open note shows whole again. Whether one was.
  bool _unfocus() {
    if (!widget.expanded || widget.shows is! PageNoteShows) return false;
    ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    return true;
  }

  /// A click on the page lets the focused card go.
  void _pageDown(PointerDownEvent _) {
    if (!_composing) _unfocus();
  }

  void _toggleList() => setState(() => _listOpen = !_listOpen);

  void _toggleNoting() {
    setState(() => _noting = !_noting);
    if (_shown != null) {
      unawaited(_quietly(_surface.noting(_noting), 'while turning Note'));
    }
  }

  // ---- The page as the app has it: its layer, where it goes, what's seen.

  void _scheduleSync() {
    if (_syncing) return;
    _syncing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncing = false;
      unawaited(_sync());
    });
  }

  Future<void> _sync() async {
    if (!mounted || _shown == null || _putting) return;
    final wanted = _wanted;
    if (wanted != _put) {
      _putting = true;
      _put = wanted;
      try {
        final found = await _surface.layer(wanted);
        if (!mounted) return;
        _placed(found);
        await _readNames();
      } catch (error, stack) {
        _report(error, stack, "while putting the app's layer on a page");
      } finally {
        _putting = false;
      }
      if (!mounted) return;
      // What came meanwhile goes on now; where to go waits for the ring.
      return _sync();
    }
    if (widget.goes != _wentFor) {
      _wentFor = widget.goes;
      await _quietly(_go(widget.shows), 'while taking a page to an element');
    }
    _see();
  }

  /// Reads the names of the states the page's notes and questions stand
  /// at, and where it is.
  Future<void> _readNames() async {
    final view = ref.read(pageViewProvider(widget.page)).value;
    final addresses = {
      _address,
      for (final note in view?.notes ?? const <PageNote>[]) note.address,
      for (final question in ref.read(pageQuestionsProvider(widget.page)))
        question.pageAt ?? '',
    }..remove('');
    if (addresses.isEmpty) return;
    final names = await _surface.names(addresses.toList());
    if (!mounted) return;
    ref.read(pageReadingProvider(widget.page).notifier).named(names);
  }

  /// Takes the page to what [shows] names: its state, then its element in
  /// the window's middle.
  Future<void> _go(PageShows shows) async {
    // The page's own start, from another state.
    String? to(String address) =>
        address.isNotEmpty ? address : (_address.isEmpty ? null : '#');
    switch (shows) {
      case PageNoteShows(:final note):
        final view = ref.read(pageViewProvider(widget.page)).value;
        final found = view?.notes.where((each) => each.id == note).firstOrNull;
        if (found == null) return;
        await _surface.go(
          to(found.address),
          path: found.path,
          text: found.text,
        );
      case PageQuestionShows(:final question):
        final decision = _decision(question);
        if (decision == null) return;
        await _surface.go(to(decision.pageAt ?? ''), path: decision.pageOn);
      case PageList():
        return;
    }
  }

  /// Tells the server you saw what the page shows: the first version you
  /// see as it shows, one that changed nothing you can see as well, and a
  /// reply.
  void _see() {
    final page = ref.read(agentPageProvider(widget.page));
    final shown = _shown;
    if (!widget.active || page == null || shown == null) return;
    final unseen = page.seenVersion < shown;
    final alike = _changes != null && _changes!.count == 0;
    if (unseen && (page.seenVersion == 0 || alike) && _sawVersion != shown) {
      _sawVersion = shown;
      unawaited(_seeIn(version: shown));
    }
    if (!page.replyUnseen) {
      _sawReply = false;
    } else if (!_sawReply) {
      _sawReply = true;
      unawaited(_seeIn());
    }
  }

  Future<void> _seeIn({int? version}) => _quietly(
    ref.read(backendProvider).seeAgentPage(widget.page, version: version),
    'while marking a page seen',
  );

  // ---- The composer.

  void _compose(PageNoteClick click) {
    setState(() {
      _note = click;
      _composing = true;
      _at = click.rect;
      _viewport = click.viewport;
      _refusal = null;
    });
    _words.clear();
    unawaited(
      _quietly(
        _surface.anchor(click.path, text: click.text),
        'while following a note',
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _composing) _focus.requestFocus();
    });
  }

  void _closeComposer() {
    if (!_composing) return;
    setState(() {
      _composing = false;
      _refusal = null;
    });
    unawaited(_quietly(_surface.anchor(null), 'while following a note'));
    if (ref.read(pageViewProvider(widget.page)).value case final latest?) {
      _loadIfNew(latest);
    }
  }

  /// The open question [click] notes on, its element holding the one
  /// clicked.
  Decision? _questionOf(PageNoteClick click) => switch (click.question) {
    final id? => switch (int.tryParse(id)) {
      final id? => _decision(DecisionId(id)),
      null => null,
    },
    null => null,
  };

  Future<void> _send() async {
    final click = _note;
    final shown = _shown;
    final words = _words.text.trim();
    if (!_composing || click == null || shown == null || words.isEmpty) return;
    if (_sending) return;
    setState(() {
      _sending = true;
      _refusal = null;
    });
    final backend = ref.read(backendProvider);
    final panel = ref.read(sidePanelProvider.notifier);
    try {
      // A note on a question's element goes to that question (pages.md,
      // *S52's rule review*).
      if (_questionOf(click) case final question?) {
        await backend.noteDecision(
          question.id,
          version: question.latestVersion,
          pin: 'q',
          text: words,
        );
        if (!mounted) return;
        _closeComposer();
        panel.showOnPage(PageQuestionShows(question.id));
      } else {
        final entry = await backend.noteOnPage(
          widget.page,
          version: shown,
          path: click.path,
          text: click.text,
          address: click.address,
          words: words,
        );
        if (!mounted) return;
        _closeComposer();
        if (entry.note case final note?) panel.showOnPage(PageNoteShows(note));
      }
    } on Refused catch (refused) {
      if (mounted) setState(() => _refusal = refused.reason);
    } catch (error, stack) {
      if (mounted) setState(() => _refusal = "the server didn't take it");
      _report(error, stack, 'while sending a note on a page');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ----

  Future<void> _quietly(Future<void> future, String doing) async {
    try {
      await future;
    } catch (error, stack) {
      _report(error, stack, doing);
    }
  }

  void _report(Object error, StackTrace stack, String doing) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = ref.watch(agentPageProvider(widget.page));
    final view = ref.watch(pageViewProvider(widget.page)).value;
    final questions = ref.watch(pageQuestionsProvider(widget.page));
    final reading = ref.watch(pageReadingProvider(widget.page));
    final shown = _shown;
    final seen = page?.seenVersion ?? 0;
    final changes = shown != null && seen > 0 && seen < shown
        ? ref.watch(pageChangesProvider((widget.page, seen, shown))).value
        : null;
    _changes = changes;
    final notes = view?.notes ?? const <PageNote>[];
    final expanded = widget.expanded;
    final click = _note;
    _wanted = PageLayer(
      notes: [
        for (final note in notes)
          LayerNote(id: note.id, path: note.path, text: note.text),
      ],
      questions: [
        for (final question in questions)
          if (question.pageOn != null)
            LayerQuestion(id: '${question.id.value}', on: question.pageOn),
      ],
      changes: changes?.outline ?? const [],
      // Given the window, the element a new note is on takes the ring as
      // its card is focused in the margin.
      ring: switch (widget.shows) {
        _ when expanded && _composing && click != null => (
          path: click.path,
          text: click.text,
        ),
        PageNoteShows(:final note) => switch (notes
            .where((each) => each.id == note)
            .firstOrNull) {
          final note? => (path: note.path, text: note.text),
          null => null,
        },
        PageQuestionShows(:final question) => switch (_decision(
          question,
        )?.pageOn) {
          final on? => (path: on, text: ''),
          null => null,
        },
        PageList() => null,
      },
    );
    _scheduleSync();

    final motion = Motion.of(context);
    void showVersion() =>
        unawaited(_quietly(_surface.firstChange(), 'while showing a change'));
    final threads = questions.length + notes.where((note) => note.open).length;
    return ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PageBar(
            page: page,
            shown: shown,
            expanded: expanded,
            changes: changes?.count ?? 0,
            canSee: shown != null && seen > 0 && seen < shown,
            noting: _noting,
            threads: threads,
            listOpen: _listOpen,
            onSeen: shown == null
                ? null
                : () => unawaited(_seeIn(version: shown)),
            onNoting: _toggleNoting,
            onList: _toggleList,
            onBack: widget.onBack,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, room) {
                // The page is laid out at the width it has once the panel
                // rests, docked or given the window, from the start of the
                // panel's motion, and shows as much of it as the room lets:
                // it lays out once as the panel moves, not at each of its
                // widths, and the motion uncovers it (L45). Docked, that is
                // the panel's own width, as a drag on its line leaves it
                // (L46).
                final widths = PanelWidths.of(context);
                final whole = widths?.whole ?? room.maxWidth;
                final docked = widths?.docked ?? room.maxWidth;
                final pageWidth = expanded
                    ? math.max(whole - pageColumnWidth, _narrowest)
                    : docked;
                // Given the window, the margin comes in from the panel's
                // end as the panel grows to it.
                final grown = !expanded
                    ? 0.0
                    : whole - docked > 1
                    ? clampDouble(
                        (room.maxWidth - docked) / (whole - docked),
                        0,
                        1,
                      )
                    : 1.0;
                final marginLeft = room.maxWidth - pageColumnWidth * grown;
                // The page's own pixels to the window's.
                final scale = _viewport.width > 0
                    ? pageWidth / _viewport.width
                    : 1.0;
                final at = _at;
                final element = click == null || at == null
                    ? null
                    : Rect.fromLTWH(
                        at.left * scale,
                        at.top * scale,
                        at.width * scale,
                        at.height * scale,
                      );
                final pageView = ColoredBox(
                  color: palette.well,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Listener(
                        onPointerDown: _pageDown,
                        child: _surface.build(context),
                      ),
                      if (!expanded && click != null && element != null)
                        CustomSingleChildLayout(
                          delegate: _NextToElement(element),
                          child: _Grow(
                            open: _composing,
                            onGone: _composerGone,
                            child: _Composer(
                              page: page,
                              click: click,
                              name: click.name ?? reading.nameOf(click.address),
                              onQuestion: _questionOf(click),
                              controller: _words,
                              focus: _focus,
                              sending: _sending,
                              refusal: _refusal,
                              onSend: () => unawaited(_send()),
                              onClose: _closeComposer,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: math.max(0, marginLeft),
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: pageWidth,
                          maxWidth: pageWidth,
                          child: pageView,
                        ),
                      ),
                    ),
                    if (expanded)
                      Positioned(
                        left: marginLeft,
                        top: 0,
                        bottom: 0,
                        width: pageColumnWidth,
                        child: _Margin(
                          page: widget.page,
                          shows: widget.shows,
                          active: widget.active,
                          places: _places,
                          showingNotes: _showingNotes,
                          showingQuestions: _showingQuestions,
                          pageWidth: pageWidth,
                          cards: _cards,
                          onShowVersion: showVersion,
                          composer: click == null || element == null
                              ? null
                              : (
                                  top: element.top,
                                  child: _Grow(
                                    open: _composing,
                                    inPlace: true,
                                    onGone: _composerGone,
                                    child: _NewNoteCard(
                                      click: click,
                                      name:
                                          click.name ??
                                          reading.nameOf(click.address),
                                      onQuestion: _questionOf(click),
                                      controller: _words,
                                      focus: _focus,
                                      sending: _sending,
                                      refusal: _refusal,
                                      onSend: () => unawaited(_send()),
                                      onClose: _closeComposer,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    if (expanded)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: PageThreadLine(
                            card: _focusedCard(element),
                            cards: _cards,
                            places: _places,
                            element: element,
                            pageWidth: pageWidth,
                            marginLeft: marginLeft,
                          ),
                        ),
                      ),
                    // The list over the page, from Threads at the bar's end
                    // (design page 9, *Its threads*): docked, a note's
                    // thread or a question opens in it too; given the
                    // window, what's picked shows in the margin.
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: math.max(0, marginLeft),
                      child: AnimatedSwitcher(
                        duration: motion.medium,
                        switchInCurve: Motion.curve,
                        switchOutCurve: Motion.reverseCurve,
                        layoutBuilder: (current, previous) => Stack(
                          fit: StackFit.expand,
                          children: [...previous, ?current],
                        ),
                        transitionBuilder: (child, shows) => FadeTransition(
                          opacity: shows,
                          child: ScaleTransition(
                            scale: Tween(begin: .96, end: 1.0).animate(shows),
                            alignment: Alignment.topRight,
                            child: child,
                          ),
                        ),
                        child: _listOpen
                            ? _ListOver(
                                key: const ValueKey('list'),
                                child: expanded
                                    ? _PageList(page: widget.page)
                                    : _PageColumn(
                                        page: widget.page,
                                        shows: widget.shows,
                                        active: widget.active,
                                        onShowVersion: showVersion,
                                      ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _composerGone() {
    if (mounted && !_composing) setState(() => _note = null);
  }

  /// The card the light line goes from, given the window: the composer's
  /// while you write a note, else the focused note's while its element
  /// shows.
  String? _focusedCard(Rect? element) {
    if (_composing) return element == null ? null : _composerKey;
    return switch (widget.shows) {
      PageNoteShows(:final note) when _showingNotes.contains(note) =>
        '$_noteKey$note',
      _ => null,
    };
  }
}

/// The margin's keys for a note's card, as `n:n3`, a question's, as `q:9`,
/// and the composer's.
const _noteKey = 'n:';
const _questionKey = 'q:';
const _composerKey = 'composer';

/// The page's bar (design page 9's `.pbar`): its topic, given the window
/// its file, and the version it shows, cut at its end in a narrow panel;
/// once a version came since the one you saw, how many changes it outlines
/// and Seen; then Threads, which counts the page's open questions and
/// threads and opens them as a list over it, and closes it, its icon alone
/// docked (`#d-docked`), and Note, which turns note mode on and off.
class _PageBar extends StatelessWidget {
  const _PageBar({
    required this.page,
    required this.shown,
    required this.expanded,
    required this.changes,
    required this.canSee,
    required this.noting,
    required this.threads,
    required this.listOpen,
    required this.onSeen,
    required this.onNoting,
    required this.onList,
    required this.onBack,
  });

  final AgentPage? page;
  final int? shown;

  /// Whether the page has the window, its file named in its bar.
  final bool expanded;

  final int changes;
  final bool canSee;
  final bool noting;

  /// How many of the page's questions and threads are open.
  final int threads;

  /// Whether the list shows over the page.
  final bool listOpen;

  final VoidCallback? onSeen;
  final VoidCallback onNoting;
  final VoidCallback onList;

  /// Back to the chat's list; null for none.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = this.page;
    final shown = this.shown;
    final onBack = this.onBack;
    return Container(
      height: 44,
      // The back arrow's icon stands about where the page's would.
      padding: EdgeInsets.fromLTRB(
        onBack != null
            ? 6
            : expanded
            ? 18
            : 14,
        0,
        12,
        0,
      ),
      decoration: BoxDecoration(
        color: palette.page,
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: CustomMultiChildLayout(
          delegate: _BarLayout(gap: expanded ? 10 : 8),
          children: [
            // What the page is takes the room the rest leaves, its file
            // cut short first, then its end.
            LayoutId(
              id: _BarPart.title,
              child: CutRow(
                spacing: expanded ? 10 : 8,
                children: [
                  if (onBack != null)
                    BackButtonGhost(
                      label: "The chat's pages",
                      onPressed: onBack,
                    )
                  else
                    Glyph(Glyphs.web, size: 14, color: palette.ink3),
                  if (page != null) ...[
                    Text(
                      page.topicLabel,
                      style: TextStyle(
                        fontSize: FontSizes.m,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                    if (expanded)
                      Flexible(
                        child: Text(
                          page.file,
                          style: const TextStyle(
                            fontFamily: Fonts.mono,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                  ],
                  if (shown != null) Text('v$shown'),
                ],
              ),
            ),
            if (canSee && changes > 0)
              LayoutId(
                id: _BarPart.changes,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    WholePixelBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.accent,
                      ),
                      child: const SizedBox.square(dimension: 7),
                    ),
                    Flexible(
                      child: Text(
                        '$changes ${changes == 1 ? 'change' : 'changes'} '
                        'since you looked',
                        style: TextStyle(color: palette.ink2),
                      ),
                    ),
                  ],
                ),
              ),
            LayoutId(
              id: _BarPart.buttons,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  if (canSee)
                    Button(label: 'Seen', small: true, onPressed: onSeen),
                  _BarButton(
                    glyph: Glyphs.thread,
                    label: 'Threads',
                    // Docked, its icon and its count alone.
                    shows: expanded,
                    count: threads,
                    on: listOpen,
                    ghost: true,
                    onPressed: onList,
                  ),
                  _BarButton(
                    glyph: Glyphs.notePlus,
                    label: 'Note',
                    on: noting,
                    onPressed: onNoting,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A button of the page's bar (design page 9's `.tbtn`): its icon, its
/// words while it [shows] them, with its tip while it doesn't, and its
/// [count], when it has one; on the raised ground, or on none until
/// hovered as a [ghost] one, and in the ink while [on], as a toggle.
class _BarButton extends StatefulWidget {
  const _BarButton({
    required this.glyph,
    required this.label,
    required this.on,
    required this.onPressed,
    this.shows = true,
    this.count,
    this.ghost = false,
  });

  final GlyphData glyph;
  final String label;
  final bool shows;
  final int? count;
  final bool on;
  final bool ghost;
  final VoidCallback onPressed;

  @override
  State<_BarButton> createState() => _BarButtonState();
}

class _BarButtonState extends State<_BarButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (ground, hover, ink) = switch (widget) {
      _BarButton(on: true) => (
        palette.ink,
        Color.lerp(palette.ink, palette.page, .12)!,
        palette.page,
      ),
      _BarButton(ghost: true) => (
        palette.hoverRaised.withValues(alpha: 0),
        palette.hoverRaised,
        palette.ink2,
      ),
      _ => (palette.hoverRaised, palette.accentSoft, palette.ink),
    };
    final count = widget.count;
    final button = TouchTarget(
      child: Semantics(
        button: true,
        toggled: widget.on,
        label: widget.shows ? null : widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            child: StateFade(
              on: _hovered,
              builder: (context, t, row) => Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Color.lerp(ground, hover, t),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: row,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Glyph(widget.glyph, size: 14, color: ink),
                  if (widget.shows)
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        fontWeight: FontWeight.w500,
                        height: 1,
                        color: ink,
                      ),
                    ),
                  if (count != null)
                    Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      height: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: widget.on ? palette.page : palette.hoverRaised,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          height: 1,
                          color: palette.ink,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return widget.shows
        ? button
        : Tooltip(message: widget.label, child: button);
  }
}

/// The bar's parts, as [_BarLayout] places them.
enum _BarPart { title, changes, buttons }

/// Lays the bar out as a row [gap] apart: the buttons at its end, whole;
/// what changed before them, whole while it fits, cut short once the panel
/// is too narrow for it; and what the page is in the room left, cut first.
class _BarLayout extends MultiChildLayoutDelegate {
  _BarLayout({required this.gap});

  final double gap;

  @override
  void performLayout(Size size) {
    Offset centred(Size child, double left) =>
        Offset(left, (size.height - child.height) / 2);
    final loose = BoxConstraints(maxHeight: size.height);
    final buttons = layoutChild(
      _BarPart.buttons,
      loose.copyWith(maxWidth: size.width),
    );
    var end = math.max(0.0, size.width - buttons.width);
    positionChild(_BarPart.buttons, centred(buttons, end));
    if (hasChild(_BarPart.changes)) {
      final changes = layoutChild(
        _BarPart.changes,
        loose.copyWith(maxWidth: math.max(0.0, end - gap)),
      );
      end = math.max(0.0, end - gap - changes.width);
      positionChild(_BarPart.changes, centred(changes, end));
    }
    final title = layoutChild(
      _BarPart.title,
      BoxConstraints.tightFor(
        width: math.max(0.0, end - gap),
      ).copyWith(maxHeight: size.height),
    );
    positionChild(_BarPart.title, centred(title, 0));
  }

  @override
  bool shouldRelayout(_BarLayout oldDelegate) => oldDelegate.gap != gap;
}

/// Lays the composer over the element it notes, [element] in the page's
/// room, a little in from its left and about as wide, or under it when the
/// room over it is too little; always inside the page.
class _NextToElement extends SingleChildLayoutDelegate {
  const _NextToElement(this.element);

  final Rect element;

  static const _gap = 8.0;
  static const _side = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = math.max(0.0, constraints.maxWidth - 2 * _side);
    final width = math.min(room, (element.width - 4).clamp(320.0, 440.0));
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(0, constraints.maxHeight - 2 * _side),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = (element.left + 20)
        .clamp(_side, math.max(_side, size.width - childSize.width - _side))
        .toDouble();
    final above = element.top - _gap - childSize.height;
    final top = above >= _side
        ? above
        : math.min(element.bottom + _gap, size.height - childSize.height);
    return Offset(left, math.max(0.0, top));
  }

  @override
  bool shouldRelayout(_NextToElement oldDelegate) =>
      oldDelegate.element != element;
}

/// [child], grown from its foot's left as it comes, and folded back there
/// once not [open], then [onGone] (motion.md, *Sheets, menus and
/// popovers*); or, [inPlace], opening down in its place as it comes, what's
/// below gliding down, and folding away there (motion.md, *The rule*), as a
/// new note's card in the margin does.
class _Grow extends StatefulWidget {
  const _Grow({
    required this.open,
    required this.onGone,
    required this.child,
    this.inPlace = false,
  });

  final bool open;
  final VoidCallback onGone;
  final Widget child;
  final bool inPlace;

  @override
  State<_Grow> createState() => _GrowState();
}

class _GrowState extends State<_Grow> with SingleTickerProviderStateMixin {
  late final AnimationController _growth = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status.isDismissed) widget.onGone();
    });
  late final CurvedAnimation _growing = Motion.curved(_growth);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _growth.duration = Motion.of(context).medium;
    if (widget.open && _growth.status.isDismissed) unawaited(_growth.forward());
  }

  @override
  void didUpdateWidget(_Grow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open == oldWidget.open) return;
    if (widget.open) {
      unawaited(_growth.forward());
      return;
    }
    unawaited(_growth.reverse());
    // A reverse that takes no time doesn't report it ended.
    if (_growth.isDismissed) widget.onGone();
  }

  @override
  void dispose() {
    _growing.dispose();
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.open,
    child: FadeTransition(
      opacity: _growing,
      child: widget.inPlace
          ? FoldTransition(
              sizeFactor: _growing,
              alignment: Alignment.topLeft,
              child: widget.child,
            )
          : ScaleTransition(
              scale: _growing,
              alignment: Alignment.bottomLeft,
              child: widget.child,
            ),
    ),
  );
}

/// A note's composer, over its element (the decisions page's `.pg-pop`):
/// what it notes and at which state, the field, and who it goes to, with
/// Send; why the last didn't go, when it didn't. Enter sends on the
/// desktop, as the decision's field does, and Escape closes it.
class _Composer extends ConsumerWidget {
  const _Composer({
    required this.page,
    required this.click,
    required this.name,
    required this.onQuestion,
    required this.controller,
    required this.focus,
    required this.sending,
    required this.refusal,
    required this.onSend,
    required this.onClose,
  });

  final AgentPage? page;
  final PageNoteClick click;

  /// The name of the state it notes at.
  final String name;

  /// The question its note goes to, its element holding the one clicked.
  final Decision? onQuestion;

  final TextEditingController controller;
  final FocusNode focus;
  final bool sending;
  final String? refusal;
  final VoidCallback onSend;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final chat = chats.where((each) => each.id == page?.chat).firstOrNull;
    final meta = TextStyle(
      fontSize: FontSizes.xs,
      height: 1.35,
      color: palette.ink3,
    );
    final question = onQuestion;
    final title = elementTitleOf(click.text, click.path);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(Radii.float),
          border: PixelBorder.allOf(context, color: palette.line),
          boxShadow: palette.shadow2,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 6,
              children: [
                Glyph(Glyphs.pin, size: 12, color: palette.ink3),
                // What it notes is cut short first, its state kept after it,
                // as the note's thread heads it.
                Flexible(
                  child: Text(
                    question == null
                        ? 'Note on $title'
                        : 'Note on ${question.codeLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: meta,
                  ),
                ),
                Text('· $name', maxLines: 1, style: meta),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.page,
                borderRadius: BorderRadius.circular(8),
                border: PixelBorder.allOf(context, color: palette.line2),
              ),
              child: DecisionWords(
                controller: controller,
                focus: focus,
                hint: 'Write a note',
                fontSize: FontSizes.s,
                onEnter: sending ? null : onSend,
              ),
            ),
            Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Text(
                    switch (refusal) {
                      final reason? => 'Not sent: $reason',
                      null when question != null =>
                        'To ${question.codeLabel}, as a note on it',
                      null => toWhomOf(chat, chats),
                    },
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: meta,
                  ),
                ),
                Button(
                  label: 'Send',
                  look: ButtonLook.primary,
                  small: true,
                  onPressed: sending ? null : onSend,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Who a page's note goes to, as its composer says it: its chat's
/// coordinator, as `To Design pages' coordinator`, or a member by its name.
String toWhomOf(Chat? chat, List<Chat> chats) {
  if (chat == null) return "To the page's agent";
  if (chat.memberName case final member?) return 'To $member';
  final name = listedChatOf(chat, chats).name;
  return "To ${name.endsWith('s') ? "$name'" : "$name's"} coordinator";
}

/// What the element at [path] is called, as a note on it says it: as
/// [elementNameOf] says it, from its [text] and the tag its path ends on.
String elementTitleOf(String text, String path) =>
    elementNameOf(text, tagOfPath(path));

/// The page's column (the decisions page's `.pg-side`), as the list over
/// it holds it docked: its open questions and threads, a note's thread, or
/// a question, each cross-fading in.
class _PageColumn extends StatelessWidget {
  const _PageColumn({
    required this.page,
    required this.shows,
    required this.active,
    required this.onShowVersion,
  });

  final PageId page;
  final PageShows shows;
  final bool active;
  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch (shows) {
        PageList() => _PageList(key: ValueKey(shows), page: page),
        PageNoteShows(:final note) => _NoteThread(
          key: ValueKey(shows),
          page: page,
          note: note,
          active: active,
          onShowVersion: onShowVersion,
        ),
        PageQuestionShows(:final question) => _PageQuestion(
          key: ValueKey(shows),
          page: page,
          id: question,
          active: active,
        ),
      },
    );
  }
}

/// What lies over the page from the bar's Threads (design page 9's
/// `.dlist`): the page's whole room, raised over it, holding the list or,
/// docked, what's picked from it.
class _ListOver extends StatelessWidget {
  const _ListOver({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.page,
        boxShadow: palette.shadow2,
      ),
      // Over the page, it takes every tap.
      child: GestureDetector(behavior: HitTestBehavior.opaque, child: child),
    );
  }
}

/// The column's head (the decisions page's `.pg-sh`).
class _ColumnHead extends StatelessWidget {
  const _ColumnHead({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: Row(spacing: 8, children: children),
      ),
    );
  }
}

/// What's on the page, as the list over it (design page 9, *Its threads*):
/// its open questions first, each with its code and its question, where it
/// stands, and what it's on at which state; then its threads in page order,
/// each with its first line, its replies, a dot before them while one is a
/// reply you haven't read, and what it's on at which state, those whose
/// element is gone last; then Resolved, folded to how many,
/// which a click opens. Picking one shows it, and takes the page to it.
/// With no threads, it says how to pin one.
class _PageList extends HookConsumerWidget {
  const _PageList({super.key, required this.page});

  final PageId page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final reading = ref.watch(pageReadingProvider(page));
    final view = ref.watch(pageViewProvider(page)).value;
    final resolvedOpen = useState(false);
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      reading,
    );
    final notes = notesInPageOrder(view?.notes ?? const [], reading);
    final threads = [
      for (final note in notes)
        if (note.open) note,
    ];
    final resolved = [
      for (final note in notes)
        if (!note.open) note,
    ];
    Widget rowOf(PageNote note) => _ListRow(
      key: ValueKey(note.id),
      glyph: Glyphs.thread,
      text: note.words.split('\n').first,
      stands: repliesOf(note),
      unread: note.unread,
      on: onLineOf(
        elementTitleOf(note.text, note.path),
        reading.gone(note.id) ? 'Gone' : reading.nameOf(note.address),
      ),
      faded: !note.open || reading.gone(note.id),
      onTap: () => panel.showOnPage(PageNoteShows(note.id)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      children: [
        if (questions.isNotEmpty) ...[
          _Section(label: 'Questions', count: '${questions.length}'),
          for (final question in questions)
            _ListRow(
              key: ValueKey(question.id),
              glyph: Glyphs.decide,
              accent: true,
              text:
                  '${question.codeLabel} · '
                  '${listed[question.id] ?? question.topicLabel}',
              stands: standsOf(question).$1,
              on: onLineOf(
                reading.questionsOn[question.id],
                reading.nameOf(question.pageAt ?? ''),
              ),
              onTap: () => panel.showOnPage(PageQuestionShows(question.id)),
            ),
        ],
        _Section(
          label: 'Threads',
          count: threads.isEmpty ? '0' : '${threads.length}, in page order',
        ),
        if (threads.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              'Turn Note on and click anything on the page to pin a note to '
              'it, or Alt+click it.',
              style: TextStyle(
                fontSize: FontSizes.xs,
                height: 1.4,
                color: palette.ink3,
              ),
            ),
          ),
        for (final note in threads) rowOf(note),
        if (resolved.isNotEmpty) ...[
          _ResolvedRow(
            count: resolved.length,
            open: resolvedOpen.value,
            onTap: () => resolvedOpen.value = !resolvedOpen.value,
          ),
          Fold(
            child: resolvedOpen.value
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final note in resolved) rowOf(note)],
                  )
                : null,
          ),
        ],
      ],
    );
  }
}

/// How many replies [note]'s agent wrote in it, as a list's row and a
/// folded card say it: none for none.
String repliesOf(PageNote note) {
  final replies = note.thread
      .where((entry) => entry.kind == PageEntryKind.reply)
      .length;
  return switch (replies) {
    0 => '',
    1 => '1 reply',
    _ => '$replies replies',
  };
}

/// [replies], how many a thread has, as its row and its folded card say
/// it, led by a dot while one is a reply you haven't read (design page 9's
/// `.c .new`).
class _Replies extends StatelessWidget {
  const _Replies(this.replies, {required this.unread, required this.style});

  final String replies;
  final bool unread;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = Text(replies, style: style);
    if (!unread) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const UnreadDot(),
        const SizedBox(width: UnreadDot.gap),
        text,
      ],
    );
  }
}

/// Reads [note]'s replies while what calls it [shows] them whole and one
/// is a reply you haven't read, one that comes meanwhile too, as long as
/// the pane is [active] (design page 9, *At rest*, How it behaves 2; L51):
/// their dot goes on every device. Returns the replies it marks as ones
/// you hadn't read: each that was while it showed them whole, until it
/// no longer does.
Set<String> _useReplies(
  WidgetRef ref,
  PageId page,
  PageNote? note, {
  required bool shows,
  required bool active,
}) {
  final marked = useRef(const <String>{});
  if (!shows || note == null) {
    marked.value = const {};
  } else if (note.unread) {
    marked.value = {...marked.value, ...note.unreadReplies};
  }
  final id = note?.id;
  final reads = shows && active && (note?.unread ?? false);
  useEffect(() {
    if (reads && id != null) unawaited(_readIn(ref, page, id));
    return null;
  }, [page, id, reads]);
  return marked.value;
}

/// Tells the server you read note [note]'s replies on [page]: a call it
/// doesn't take leaves the mark, and is reported.
Future<void> _readIn(WidgetRef ref, PageId page, String note) async {
  try {
    await ref.read(backendProvider).readPageNote(page, note);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while marking a note's replies read"),
      ),
    );
  }
}

/// What a thread or a question is on, at [state], as its row and its card
/// say it: `On “Mark all read” · Coming back`, or its state alone for an
/// element with no name.
String onLineOf(String? element, String state) => switch (element) {
  final element? when element.isNotEmpty => 'On “$element” · $state',
  _ => state,
};

/// A part's heading in the list (design page 9's `.dl-h`), with how many
/// it holds.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.count});

  final String label;
  final String count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(
      fontSize: FontSizes.xs,
      height: 1.3,
      color: palette.ink3,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        spacing: 6,
        children: [
          Text(
            label.toUpperCase(),
            style: style.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: .08 * FontSizes.xs,
            ),
          ),
          Text(count, style: style),
        ],
      ),
    );
  }
}

/// A row of the list (design page 9's `.dl-r`): its icon, its words and
/// where it stands, a thread's led by a dot while a reply in it is one you
/// haven't read, and under them what it's on at which state.
class _ListRow extends HookWidget {
  const _ListRow({
    super.key,
    required this.glyph,
    required this.text,
    required this.stands,
    required this.on,
    required this.onTap,
    this.unread = false,
    this.accent = false,
    this.faded = false,
  });

  final GlyphData glyph;
  final String text;
  final String stands;
  final String on;
  final VoidCallback onTap;

  /// Whether a reply in its thread is one you haven't read.
  final bool unread;

  /// Whether its icon is in the accent, as a question's.
  final bool accent;

  /// Whether it is done with, resolved or gone: its words muted.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, row) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: palette.hover.withValues(alpha: palette.hover.a * t),
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: row,
            ),
            child: DefaultTextStyle.merge(
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 16,
                    height: 18,
                    child: Center(
                      child: Glyph(
                        glyph,
                        size: 13,
                        color: accent ? palette.accent : palette.ink3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 1,
                      children: [
                        Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child: Text(
                                text,
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  height: 1.45,
                                  color: faded ? palette.ink3 : palette.ink,
                                ),
                              ),
                            ),
                            if (stands.isNotEmpty)
                              _Replies(stands, unread: unread, style: small),
                          ],
                        ),
                        Text(on, style: small),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The list's foot (design page 9's `.dl-f`): Resolved and how many, folded
/// until a click opens them under it.
class _ResolvedRow extends StatelessWidget {
  const _ResolvedRow({
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        expanded: open,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                spacing: 8,
                children: [
                  AnimatedRotation(
                    turns: open ? .25 : 0,
                    duration: Motion.of(context).short,
                    curve: Motion.curve,
                    child: Glyph(
                      Glyphs.chevronRight,
                      size: 13,
                      color: palette.ink4,
                    ),
                  ),
                  Text(
                    'Resolved · $count',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A note's thread (the decisions page's *Its thread*): Back to the list,
/// what it notes and at which state, where it stands; then your note and
/// what you wrote since, its agent's replies, a dot before each you hadn't
/// read as it showed, and each version that answered it, with what changed
/// and, for the latest, Show; and a field, whose words open it again once
/// resolved. Showing, its replies are read.
class _NoteThread extends HookConsumerWidget {
  const _NoteThread({
    super.key,
    required this.page,
    required this.note,
    required this.active,
    required this.onShowVersion,
  });

  final PageId page;
  final String note;

  /// Whether the pane shows: only then are its replies read.
  final bool active;

  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final row = ref.watch(agentPageProvider(page));
    final view = ref.watch(pageViewProvider(page)).value;
    final reading = ref.watch(pageReadingProvider(page));
    final found = view?.notes.where((each) => each.id == note).firstOrNull;
    final entries = found?.thread ?? const <PageEntry>[];
    final unread = _useReplies(ref, page, found, shows: true, active: active);
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final entry in entries) {
        final next = stampLabelChanges(entry.at, now);
        if (next != null && (soonest == null || next.isBefore(soonest))) {
          soonest = next;
        }
      }
      return soonest;
    });
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == row?.chat).firstOrNull,
      ),
    );
    final back = BackButtonGhost(
      label: "The page's questions and notes",
      onPressed: () => panel.showOnPage(const PageList()),
    );
    if (found == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ColumnHead(children: [back]),
        ],
      );
    }
    final title = elementTitleOf(found.text, found.path);
    final gone = reading.gone(found.id);
    final pill = switch (found.resolvedIn) {
      _ when gone => const DecisionPill(
        words: 'Gone',
        look: DecisionStands.goes,
      ),
      null => null,
      0 => const DecisionPill(words: 'Resolved', look: DecisionStands.done),
      final version => DecisionPill(
        words: 'Resolved in v$version',
        look: DecisionStands.done,
      ),
    };
    final latest = row?.latestVersion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ColumnHead(
          children: [
            back,
            // What it notes is cut short first, its state kept after it.
            Expanded(
              child: Row(
                spacing: 8,
                children: [
                  Flexible(
                    child: Text(
                      'Note on $title',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  Text(reading.nameOf(found.address)),
                ],
              ),
            ),
            ?pill,
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            children: [
              for (final (index, entry) in entries.indexed)
                Padding(
                  key: ValueKey('${entry.kind.name}:$index'),
                  padding: EdgeInsets.only(top: index == 0 ? 0 : 12),
                  child: switch (entry.kind) {
                    PageEntryKind.note => ThreadTalk(
                      who: const YouDisc(),
                      name: 'you',
                      at: stampLabel(entry.at, now),
                      chip: PinChip(label: _short(title), pinned: true),
                      words: entry.words,
                      yours: true,
                    ),
                    PageEntryKind.write => ThreadTalk(
                      who: const YouDisc(),
                      name: 'you',
                      at: stampLabel(entry.at, now),
                      words: entry.words,
                      yours: true,
                    ),
                    PageEntryKind.reply => ThreadTalk(
                      who: AgentDisc(chat: chat),
                      name: switch (chat) {
                        final chat? => chat.memberName ?? chat.name,
                        null => '',
                      },
                      at: stampLabel(entry.at, now),
                      words: entry.words,
                      unread: unread.contains(entry.id),
                    ),
                    PageEntryKind.resolve => const Padding(
                      padding: EdgeInsets.only(left: 2),
                      child: InfoLineRow(glyph: Glyphs.check, what: 'Resolved'),
                    ),
                    // Your reads join no thread.
                    PageEntryKind.read => const SizedBox.shrink(),
                    PageEntryKind.version => _VersionEntry(
                      page: page,
                      entry: entry,
                      latest: entry.version == latest,
                      onShow: () {
                        final opened = _firstOpened(ref, row, entry);
                        if (opened != null) {
                          panel.showOnPage(PageQuestionShows(opened));
                        } else {
                          onShowVersion();
                        }
                      },
                    ),
                  },
                ),
            ],
          ),
        ),
        _NoteField(page: page, note: found.id, open: found.open),
      ],
    );
  }

  /// [title] cut to what a chip holds.
  static String _short(String title) =>
      title.length <= 28 ? title : '${title.substring(0, 27)}…';

  /// The first question [entry]'s version opened on [page], when the
  /// window has it.
  static DecisionId? _firstOpened(
    WidgetRef ref,
    AgentPage? page,
    PageEntry entry,
  ) {
    if (page == null || entry.opened.isEmpty) return null;
    final code = entry.opened.first.toLowerCase();
    return ref
        .read(decisionsProvider)
        .value
        ?.where(
          (each) =>
              each.project == page.project &&
              each.topic == page.topic &&
              each.code.toLowerCase() == code,
        )
        .firstOrNull
        ?.id;
  }
}

/// A version's entry in a note's thread (the decisions page's *Its thread*,
/// How it behaves 3): the version, how many changes it made from the one
/// before, as rendered, once compared, and the questions it opened; the
/// latest's with Show, which takes the page to what it changed.
class _VersionEntry extends ConsumerWidget {
  const _VersionEntry({
    required this.page,
    required this.entry,
    required this.latest,
    required this.onShow,
  });

  final PageId page;
  final PageEntry entry;
  final bool latest;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = entry.version ?? 0;
    final changes = version > 1
        ? ref.watch(pageChangesProvider((page, version - 1, version))).value
        : null;
    final parts = [
      if (changes != null && changes.count > 0)
        '${changes.count} ${changes.count == 1 ? 'change' : 'changes'}',
      if (entry.opened.isNotEmpty)
        '${entry.opened.map((code) => code.toUpperCase()).join(', ')} opened',
    ];
    final style = TextStyle(
      fontSize: FontSizes.s,
      height: InfoLineRow.height,
      color: Palette.of(context).ink2,
    );
    // The latest's Show follows its line's words.
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: InfoLineRow(
        glyph: Glyphs.history,
        what: 'v$version',
        detail: parts.isEmpty ? null : InfoDetail.plain(parts.join(' · ')),
        trailing: latest
            ? QueueLink(label: 'Show v$version', style: style, onTap: onShow)
            : null,
      ),
    );
  }
}

/// A note's field, at its thread's foot (the decisions page's `.dbar`), or
/// [inCard], at its card's in the margin (design page 9's `.fld`): your
/// words in it, which open it again once resolved; Enter sends on the
/// desktop. Under it, why the last didn't go, when it didn't.
class _NoteField extends HookConsumerWidget {
  const _NoteField({
    required this.page,
    required this.note,
    required this.open,
    this.inCard = false,
  });

  final PageId page;
  final String note;
  final bool open;
  final bool inCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final controller = useTextEditingController();
    final focus = useFocusNode();
    final sending = useState(false);
    final refusal = useState<String?>(null);
    useListenable(controller);
    final words = controller.text.trim();
    Future<void> send() async {
      if (words.isEmpty || sending.value) return;
      sending.value = true;
      refusal.value = null;
      try {
        await ref.read(backendProvider).writeInPageNote(page, note, words);
        if (!context.mounted) return;
        controller.clear();
      } on Refused catch (refused) {
        if (context.mounted) refusal.value = refused.reason;
      } catch (error, stack) {
        if (context.mounted) refusal.value = "the server didn't take it";
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription("while writing in a page's note"),
          ),
        );
      } finally {
        if (context.mounted) sending.value = false;
      }
    }

    final canSend = words.isNotEmpty && !sending.value;
    final refused = switch (refusal.value) {
      final reason? => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'Not sent: $reason',
          style: TextStyle(
            fontSize: FontSizes.xs,
            height: 1.35,
            color: palette.ink3,
          ),
        ),
      ),
      null => null,
    };
    if (inCard) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardWords(
            controller: controller,
            focus: focus,
            hint: open ? 'Reply…' : 'Write here and the note opens again',
            onSend: canSend ? () => unawaited(send()) : null,
          ),
          ?refused,
        ],
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: palette.page,
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
            decoration: BoxDecoration(
              color: palette.well,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: DecisionWords(
                      controller: controller,
                      focus: focus,
                      hint: open
                          ? 'Write in this note'
                          : 'Write here and the note opens again',
                      onEnter: canSend ? () => unawaited(send()) : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Button(
                    label: 'Send',
                    look: ButtonLook.primary,
                    small: true,
                    onPressed: canSend ? () => unawaited(send()) : null,
                  ),
                ),
              ],
            ),
          ),
          ?refused,
        ],
      ),
    );
  }
}

/// A page's question beside the drawing (the decisions page's next version
/// state): the decision, with Back to the page's list, its replies seen
/// while it shows, as in the panel.
class _PageQuestion extends HookConsumerWidget {
  const _PageQuestion({
    super.key,
    required this.page,
    required this.id,
    required this.active,
  });

  final PageId page;
  final DecisionId id;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useDecisionSeen(ref, id, versions: true, showing: active);
    final fromNote = ref.watch(
      decisionsProvider.select(
        (decisions) => decisions.value
            ?.where((each) => each.id == id)
            .firstOrNull
            ?.fromNote,
      ),
    );
    final view = ref.watch(pageViewProvider(page)).value;
    final reading = ref.watch(pageReadingProvider(page));
    final note = fromNote == null
        ? null
        : view?.notes.where((each) => each.id == fromNote).firstOrNull;
    return DecisionPane(
      id: id,
      onPage: true,
      threadFrom: note == null
          ? null
          : _FromNote(note: note, name: reading.nameOf(note.address)),
    );
  }
}

/// The line a page's question's thread starts with: the note it came from,
/// at its state, and what resolved it (the decisions page's next version
/// state, "From your note on rule 7"). An info line, whose note is cut
/// short before its state and resolve, as the composer's head keeps its
/// state.
class _FromNote extends StatelessWidget {
  const _FromNote({required this.note, required this.name});

  final PageNote note;

  /// The name of the state it was written at.
  final String name;

  @override
  Widget build(BuildContext context) {
    final resolved = switch (note.resolvedIn) {
      null => '',
      0 => ' · resolved',
      final version => ' · resolved in v$version',
    };
    final palette = Palette.of(context);
    return DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: FontSizes.s,
        height: InfoLineRow.height,
        color: palette.ink3,
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: LineBox(
        fontSize: FontSizes.s,
        height: InfoLineRow.height,
        child: Row(
          spacing: 8,
          children: [
            Glyph(Glyphs.message, size: 14, color: palette.ink4),
            Flexible(
              child: Text(
                'From your note on ${elementTitleOf(note.text, note.path)}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            Text('$name$resolved'),
          ],
        ),
      ),
    );
  }
}

/// The page's margin, given the window (design page 9's `.margin`; L47):
/// the cards of what shows at the page's state, or the question one of
/// them opened, cross-fading in.
class _Margin extends StatelessWidget {
  const _Margin({
    required this.page,
    required this.shows,
    required this.active,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.pageWidth,
    required this.cards,
    required this.onShowVersion,
    this.composer,
  });

  final PageId page;
  final PageShows shows;
  final bool active;
  final ValueListenable<PagePlaces?> places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;

  /// How wide the page is laid out, in the window's points.
  final double pageWidth;

  /// Where the cards were laid out last, by their keys.
  final ValueNotifier<Map<String, Rect>> cards;

  final VoidCallback onShowVersion;

  /// A new note's card, level with what you clicked, [top] down the page's
  /// room.
  final ({double top, Widget child})? composer;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(context, left: BorderSide(color: palette.line)),
      ),
      child: AnimatedSwitcher(
        duration: motion.medium,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: switch (shows) {
          PageQuestionShows(:final question) => ColoredBox(
            key: ValueKey(shows),
            color: palette.page,
            child: _PageQuestion(page: page, id: question, active: active),
          ),
          _ => _MarginCards(
            key: const ValueKey(PageList),
            page: page,
            shows: shows,
            active: active,
            places: places,
            showingNotes: showingNotes,
            showingQuestions: showingQuestions,
            pageWidth: pageWidth,
            cards: cards,
            onShowVersion: onShowVersion,
            composer: composer,
          ),
        },
      ),
    );
  }
}

/// The margin's cards (design page 9, *At rest*, How it behaves 1 to 3):
/// each open question and note whose element shows at the page's state, a
/// card level with it, pushed down past the one above rather than over it,
/// moving with the page as it scrolls; the focused note's, kept at the top
/// while its element doesn't show; and a new note's card, level with what
/// you clicked. One card shows whole at a time: the focused one, else the
/// newest open note's, while no new note is being written. A click on the
/// margin around them lets the focused one go. With none, it says how to
/// pin a note.
class _MarginCards extends ConsumerWidget {
  const _MarginCards({
    super.key,
    required this.page,
    required this.shows,
    required this.active,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.pageWidth,
    required this.cards,
    required this.onShowVersion,
    this.composer,
  });

  final PageId page;
  final PageShows shows;

  /// Whether the pane shows: only then are the replies of the card that
  /// shows whole read.
  final bool active;

  final ValueListenable<PagePlaces?> places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;
  final double pageWidth;
  final ValueNotifier<Map<String, Rect>> cards;
  final VoidCallback onShowVersion;
  final ({double top, Widget child})? composer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final view = ref.watch(pageViewProvider(page)).value;
    final reading = ref.watch(pageReadingProvider(page));
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final written = view?.notes ?? const <PageNote>[];
    final focused = switch (shows) {
      PageNoteShows(:final note) => note,
      _ => null,
    };
    final notes = [
      for (final note in notesInPageOrder(written, reading))
        if (note.id == focused || (note.open && showingNotes.contains(note.id)))
          note,
    ];
    final questions = [
      for (final question in questionsInPageOrder(
        ref.watch(pageQuestionsProvider(page)),
        reading,
      ))
        if (showingQuestions.contains('${question.id.value}')) question,
    ];
    final carded = {for (final note in notes) note.id};
    String? newest;
    for (final note in written) {
      if (note.open && carded.contains(note.id)) newest = note.id;
    }
    final composer = this.composer;
    final whole = composer != null
        ? null
        : focused != null && carded.contains(focused)
        ? focused
        : newest;
    final keys = [
      for (final question in questions) '$_questionKey${question.id.value}',
      for (final note in notes) '$_noteKey${note.id}',
      if (composer != null) _composerKey,
    ];
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: focused == null
                ? null
                : () => panel.focusOnPage(const PageList()),
          ),
          if (keys.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text(
                'Turn Note on and click anything on the page to pin a note '
                'to it, or Alt+click it.',
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  height: 1.4,
                  color: palette.ink3,
                ),
              ),
            ),
          CustomMultiChildLayout(
            delegate: _MarginLayout(
              places: places,
              pageWidth: pageWidth,
              keys: keys,
              pinned: {
                for (final note in notes)
                  if (!showingNotes.contains(note.id)) '$_noteKey${note.id}',
              },
              composerTop: composer?.top,
              cards: cards,
            ),
            children: [
              for (final question in questions)
                LayoutId(
                  id: '$_questionKey${question.id.value}',
                  child: _QuestionCard(
                    question: question,
                    text: listed[question.id] ?? question.topicLabel,
                    on: onLineOf(
                      reading.questionsOn[question.id],
                      reading.nameOf(question.pageAt ?? ''),
                    ),
                    onOpen: () =>
                        panel.showOnPage(PageQuestionShows(question.id)),
                  ),
                ),
              for (final note in notes)
                LayoutId(
                  id: '$_noteKey${note.id}',
                  child: _NoteCard(
                    page: page,
                    note: note,
                    whole: note.id == whole,
                    active: active,
                    focused: composer == null && note.id == focused,
                    onFocus: () {
                      if (note.id != focused) {
                        panel.focusOnPage(PageNoteShows(note.id));
                      }
                    },
                    onShowVersion: onShowVersion,
                  ),
                ),
              if (composer != null)
                LayoutId(id: _composerKey, child: composer.child),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lays the margin's cards out by [keys], each level with its element as
/// [places] has it, the page laid out [pageWidth] wide; a card [pinned] at
/// the top; the new note's at [composerTop]: in the order they stand, each
/// pushed down past the one above, [cards] told where each went.
class _MarginLayout extends MultiChildLayoutDelegate {
  _MarginLayout({
    required this.places,
    required this.pageWidth,
    required this.keys,
    required this.pinned,
    required this.composerTop,
    required this.cards,
  }) : super(relayout: places);

  final ValueListenable<PagePlaces?> places;
  final double pageWidth;
  final List<String> keys;
  final Set<String> pinned;
  final double? composerTop;
  final ValueNotifier<Map<String, Rect>> cards;

  /// How far in from the margin's sides the cards stand (page 9's `.card`),
  /// and apart.
  static const _side = 14.0;
  static const _gap = 8.0;

  @override
  void performLayout(Size size) {
    final placed = places.value;
    final scale = placed != null && placed.viewport.width > 0
        ? pageWidth / placed.viewport.width
        : 1.0;
    double levelOf(String key) {
      if (key == _composerKey) return composerTop ?? _side;
      if (pinned.contains(key)) return _side;
      final rect = key.startsWith(_questionKey)
          ? placed?.questions[key.substring(_questionKey.length)]
          : placed?.notes[key.substring(_noteKey.length)];
      return rect == null ? _side : rect.top * scale;
    }

    final order = [for (final (index, key) in keys.indexed) (index, key)]
      ..sort((a, b) {
        final byLevel = levelOf(a.$2).compareTo(levelOf(b.$2));
        return byLevel != 0 ? byLevel : a.$1.compareTo(b.$1);
      });
    final width = math.max(0.0, size.width - 2 * _side);
    final laid = <String, Rect>{};
    var floor = double.negativeInfinity;
    for (final (_, key) in order) {
      if (!hasChild(key)) continue;
      final card = layoutChild(
        key,
        BoxConstraints(
          minWidth: width,
          maxWidth: width,
          maxHeight: math.max(0, size.height - 2 * _side),
        ),
      );
      final top = math.max(levelOf(key), floor);
      positionChild(key, Offset(_side, top));
      laid[key] = Offset(_side, top) & card;
      floor = top + card.height + _gap;
    }
    // Read as the line paints, after this layout.
    if (!mapEquals(laid, cards.value)) cards.value = laid;
  }

  @override
  bool shouldRelayout(_MarginLayout oldDelegate) =>
      oldDelegate.places != places ||
      oldDelegate.pageWidth != pageWidth ||
      !listEquals(oldDelegate.keys, keys) ||
      !setEquals(oldDelegate.pinned, pinned) ||
      oldDelegate.composerTop != composerTop ||
      oldDelegate.cards != cards;
}

/// A card's ground in the margin (page 9's `.card`): the page's, in its
/// line; focused, in the stronger line and raised (`.card.focus`), the one
/// fading into the other.
class _CardGround extends StatelessWidget {
  const _CardGround({required this.focused, required this.child});

  final bool focused;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return StateFade(
      on: focused,
      builder: (context, t, child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.page,
          borderRadius: BorderRadius.circular(Radii.card),
          border: PixelBorder.allOf(
            context,
            color: Color.lerp(palette.line, palette.line2, t)!,
          ),
          boxShadow: BoxShadow.lerpList(const [], palette.shadow2, t),
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// What a card is on, at which state, and when (page 9's `.card .on`): `On
/// “Mark all read” · Coming back · 22:38`, the element's words stronger.
class _CardOn extends StatelessWidget {
  const _CardOn({required this.element, required this.rest});

  final String element;

  /// The state, and the time, after it.
  final String rest;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'On '),
          TextSpan(
            text: '“$element”',
            style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink2),
          ),
          TextSpan(text: ' · $rest'),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: FontSizes.xs,
        height: 1.35,
        color: palette.ink3,
      ),
    );
  }
}

/// A note's card in the margin (design page 9's `.card`): folded, the first
/// line of your note and its replies, a dot before them while one is a
/// reply you haven't read; whole, its thread: what it's on at which state,
/// your words, the agent's replies, a dot before each you hadn't read as it
/// came whole, each version that answered it, and a field to answer.
/// Showing whole, its replies are read. Focused, it stands out; a click
/// anywhere on it focuses it. Folding and opening, it glides to its new
/// height as what it shows cross-fades.
class _NoteCard extends HookConsumerWidget {
  const _NoteCard({
    required this.page,
    required this.note,
    required this.whole,
    required this.active,
    required this.focused,
    required this.onFocus,
    required this.onShowVersion,
  });

  final PageId page;
  final PageNote note;
  final bool whole;

  /// Whether the pane shows: only then are its replies read.
  final bool active;

  final bool focused;
  final VoidCallback onFocus;
  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final reading = ref.watch(pageReadingProvider(page));
    final faded = !note.open || reading.gone(note.id);
    final replies = repliesOf(note);
    final unread = _useReplies(ref, page, note, shows: whole, active: active);
    final Widget shown = whole
        ? Column(
            key: const ValueKey('whole'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
                  child: _CardThread(
                    page: page,
                    note: note,
                    unread: unread,
                    onShowVersion: onShowVersion,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
                child: _NoteField(
                  page: page,
                  note: note.id,
                  open: note.open,
                  inCard: true,
                ),
              ),
            ],
          )
        : Padding(
            key: const ValueKey('folded'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(
                    note.words.split('\n').first,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      height: 1.45,
                      color: faded ? palette.ink3 : palette.ink,
                    ),
                  ),
                ),
                if (replies.isNotEmpty)
                  _Replies(
                    replies,
                    unread: note.unread,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          );
    final content = AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [
          for (final each in previous)
            Positioned(left: 0, top: 0, right: 0, child: each),
          ?current,
        ],
      ),
      child: shown,
    );
    return Semantics(
      container: true,
      label: 'Your note on ${elementTitleOf(note.text, note.path)}',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onFocus(),
        child: MouseRegion(
          cursor: whole ? MouseCursor.defer : SystemMouseCursors.click,
          child: _CardGround(
            focused: focused,
            // Reduced motion folds it at once: an AnimatedSize given no
            // time lays itself out again as it lays out.
            child: motion.medium == Duration.zero
                ? content
                : AnimatedSize(
                    duration: motion.medium,
                    curve: Motion.curve,
                    alignment: Alignment.topCenter,
                    child: content,
                  ),
          ),
        ),
      ),
    );
  }
}

/// A note's thread in its card (design page 9, *A thread focused*, How it
/// behaves 2): what it's on at which state, and when; your note and what
/// you wrote since; its agent's replies, each with its face, its name and
/// when, and a dot before each [unread] names; and each version that
/// answered it, and what resolved it.
class _CardThread extends HookConsumerWidget {
  const _CardThread({
    required this.page,
    required this.note,
    required this.unread,
    required this.onShowVersion,
  });

  final PageId page;
  final PageNote note;

  /// The replies a dot marks, as ones you hadn't read as it came whole.
  final Set<String> unread;

  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final row = ref.watch(agentPageProvider(page));
    final reading = ref.watch(pageReadingProvider(page));
    final entries = note.thread;
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final entry in entries) {
        final next = stampLabelChanges(entry.at, now);
        if (next != null && (soonest == null || next.isBefore(soonest))) {
          soonest = next;
        }
      }
      return soonest;
    });
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == row?.chat).firstOrNull,
      ),
    );
    final latest = row?.latestVersion;
    final yours = TextStyle(fontSize: 13, height: 1.5, color: palette.ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _CardOn(
          element: elementTitleOf(note.text, note.path),
          rest: [
            if (reading.gone(note.id)) 'Gone' else reading.nameOf(note.address),
            stampLabel(note.first.at, now),
          ].join(' · '),
        ),
        for (final (index, entry) in entries.indexed)
          KeyedSubtree(
            key: ValueKey('${entry.kind.name}:$index'),
            child: switch (entry.kind) {
              PageEntryKind.note ||
              PageEntryKind.write => DefaultTextStyle.merge(
                style: yours,
                child: MessageText(entry.words ?? ''),
              ),
              PageEntryKind.reply => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: switch (chat) {
                      final chat? => Avatar(
                        seed: chat.avatarSeed,
                        colors: AvatarPalettes.of(chat.palette),
                        size: 16,
                        ring: palette.page,
                      ),
                      null => const SizedBox.square(dimension: 16),
                    },
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          '${chat?.memberName ?? 'coordinator'} · '
                          '${stampLabel(entry.at, now)}',
                          style: TextStyle(
                            fontSize: FontSizes.xs,
                            color: palette.ink3,
                          ),
                        ),
                        DefaultTextStyle.merge(
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: palette.ink2,
                          ),
                          child: UnreadLead(
                            unread: unread.contains(entry.id),
                            child: DecisionText(entry.words ?? ''),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              PageEntryKind.resolve => const InfoLineRow(
                glyph: Glyphs.check,
                what: 'Resolved',
              ),
              // Your reads join no thread.
              PageEntryKind.read => const SizedBox.shrink(),
              PageEntryKind.version => _VersionEntry(
                page: page,
                entry: entry,
                latest: entry.version == latest,
                onShow: () {
                  final opened = _NoteThread._firstOpened(ref, row, entry);
                  if (opened != null) {
                    panel.showOnPage(PageQuestionShows(opened));
                  } else {
                    onShowVersion();
                  }
                },
              ),
            },
          ),
      ],
    );
  }
}

/// The words of a card's field (design page 9's `.fld`): on the well, with
/// [hint] until you write; as you write, in its line, with Send, a round
/// arrow, at its end.
class _CardWords extends StatelessWidget {
  const _CardWords({
    required this.controller,
    required this.focus,
    required this.hint,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String hint;

  /// What Send and Enter do, or null while they do nothing.
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, field) {
        final typing = controller.text.isNotEmpty;
        return StateFade(
          on: typing,
          builder: (context, t, field) => Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
            decoration: BoxDecoration(
              color: palette.well,
              borderRadius: BorderRadius.circular(8),
              border: PixelBorder.allOf(
                context,
                color: palette.line2.withValues(alpha: palette.line2.a * t),
              ),
            ),
            child: field,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: field,
                ),
              ),
              if (typing)
                Semantics(
                  button: true,
                  label: 'Send',
                  child: MouseRegion(
                    cursor: onSend == null
                        ? MouseCursor.defer
                        : SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onSend,
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.ink.withValues(
                            alpha: onSend == null ? .45 : 1,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Glyph(
                          Glyphs.sendUp,
                          size: 12,
                          color: palette.page,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: DecisionWords(
        controller: controller,
        focus: focus,
        hint: hint,
        fontSize: 13,
        onEnter: onSend,
      ),
    );
  }
}

/// A new note's card in the margin, focused, level with what you clicked
/// (design page 9, *A new note*): what it's on at which state, and the
/// field, with Send; what the note goes to, when it goes to a question,
/// and why the last didn't go, when it didn't. Enter sends on the desktop,
/// as the decision's field does, and Escape closes it.
class _NewNoteCard extends StatelessWidget {
  const _NewNoteCard({
    required this.click,
    required this.name,
    required this.onQuestion,
    required this.controller,
    required this.focus,
    required this.sending,
    required this.refusal,
    required this.onSend,
    required this.onClose,
  });

  final PageNoteClick click;

  /// The name of the state it notes at.
  final String name;

  /// The question its note goes to, its element holding the one clicked.
  final Decision? onQuestion;

  final TextEditingController controller;
  final FocusNode focus;
  final bool sending;
  final String? refusal;
  final VoidCallback onSend;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final question = onQuestion;
    final meta = switch (refusal) {
      final reason? => 'Not sent: $reason',
      null when question != null => 'To ${question.codeLabel}, as a note on it',
      null => null,
    };
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: Semantics(
        container: true,
        label: 'A new note',
        child: _CardGround(
          focused: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                _CardOn(
                  element: elementTitleOf(click.text, click.path),
                  rest: name,
                ),
                ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => _CardWords(
                    controller: controller,
                    focus: focus,
                    hint: 'Write a note',
                    onSend: sending || controller.text.trim().isEmpty
                        ? null
                        : onSend,
                  ),
                ),
                if (meta != null)
                  Text(
                    meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      height: 1.35,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A question's card in the margin (design page 9's `.card.q`): its code
/// and its question, where it stands, and what it's on at which state; a
/// click opens it in the margin, as the list does.
class _QuestionCard extends HookWidget {
  const _QuestionCard({
    required this.question,
    required this.text,
    required this.on,
    required this.onOpen,
  });

  final Decision question;
  final String text;
  final String on;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final card = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: StateFade(
          on: hovered.value,
          builder: (context, t, child) => Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: Color.lerp(palette.page, palette.hover, t),
              borderRadius: BorderRadius.circular(Radii.card),
              border: PixelBorder.allOf(context, color: palette.line),
            ),
            child: child,
          ),
          child: DefaultTextStyle.merge(
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    Glyph(Glyphs.decide, size: 13, color: palette.accent),
                    Expanded(
                      child: Text(
                        '${question.codeLabel} · $text',
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    Text(standsOf(question).$1, style: small),
                  ],
                ),
                Text(on, style: small),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: question.codeLabel,
      child: card,
    );
  }
}

/// The light line a focused card draws to its element on the page, only
/// while it is focused (design page 9, *A thread focused*, How it behaves
/// 1): from the card's edge at its first line to just past the ring on its
/// element, curving there, as the margin lays the card out and as the page
/// tells where the element is. It fades in and out; focusing another card
/// glides it to that card's element over motion.md's medium time, rather
/// than one going as the other comes. [card] is the focused card's key
/// among [cards], or null for none; its element is its note's, as [places]
/// has it, or [element], in the page's room, for a new note's. The page is
/// laid out [pageWidth] wide, and the margin starts [marginLeft] in.
class PageThreadLine extends StatefulWidget {
  const PageThreadLine({
    super.key,
    required this.card,
    required this.cards,
    required this.places,
    required this.element,
    required this.pageWidth,
    required this.marginLeft,
  });

  final String? card;
  final ValueListenable<Map<String, Rect>> cards;
  final ValueListenable<PagePlaces?> places;
  final Rect? element;
  final double pageWidth;
  final double marginLeft;

  @override
  State<PageThreadLine> createState() => _PageThreadLineState();
}

/// Where a line goes from and to.
typedef _Ends = ({Offset from, Offset to});

class _PageThreadLineState extends State<PageThreadLine>
    with TickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    value: widget.card == null ? 0 : 1,
  );
  late final AnimationController _glide = AnimationController(
    vsync: this,
    value: 1,
  );
  late final CurvedAnimation _gliding = Motion.curved(_glide);

  /// The card it goes from, kept as it fades out, and where it went from
  /// and to as focus moved on to it, which it glides from.
  late String? _shown = widget.card;
  _Ends? _was;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _fade.duration = motion.short;
    _glide.duration = motion.medium;
  }

  @override
  void didUpdateWidget(PageThreadLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final card = widget.card;
    if (card == oldWidget.card) return;
    if (card == null) {
      unawaited(_fade.reverse());
      return;
    }
    // From where it stands now, as the old one laid it out.
    _was = oldWidget.card == null ? null : _endsNow(oldWidget);
    _shown = card;
    if (_was != null) unawaited(_glide.forward(from: 0));
    unawaited(_fade.forward());
  }

  @override
  void dispose() {
    _gliding.dispose();
    _glide.dispose();
    _fade.dispose();
    super.dispose();
  }

  /// Where the line stands now, laid out as [line] has it, gliding from
  /// where it was.
  _Ends? _endsNow(PageThreadLine line) {
    final card = _shown;
    if (card == null) return null;
    final target = _endsOf(card, line);
    final was = _was;
    if (target == null || was == null || _glide.isCompleted) return target;
    final t = _gliding.value;
    return (
      from: Offset.lerp(was.from, target.from, t)!,
      to: Offset.lerp(was.to, target.to, t)!,
    );
  }

  /// How far down a card its first line stands, and how far past its
  /// element's sides the ring stands, in the page's pixels (the script's
  /// ring).
  static const _firstLine = 16.0;
  static const _ring = 6.0;

  /// Where the line for [card] goes, as [line] lays it out: null while the
  /// card or its element isn't laid out, or the element reaches the card.
  static _Ends? _endsOf(String card, PageThreadLine line) {
    final from = line.cards.value[card];
    if (from == null) return null;
    final placed = line.places.value;
    final scale = placed != null && placed.viewport.width > 0
        ? line.pageWidth / placed.viewport.width
        : 1.0;
    Rect? to;
    if (card == _composerKey) {
      to = line.element;
    } else if (card.startsWith(_noteKey)) {
      final rect = placed?.notes[card.substring(_noteKey.length)];
      if (rect != null) {
        to = Rect.fromLTRB(
          rect.left * scale,
          rect.top * scale,
          rect.right * scale,
          rect.bottom * scale,
        );
      }
    }
    if (to == null) return null;
    final start = Offset(line.marginLeft + from.left, from.top + _firstLine);
    final end = Offset(
      math.min(to.right + _ring * scale, line.marginLeft - 1),
      to.top + math.min(to.height, 2 * _firstLine) / 2,
    );
    if (end.dx >= start.dx) return null;
    return (from: start, to: end);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _LinePainter(
      ends: () => _endsNow(widget),
      shown: _fade,
      repaint: Listenable.merge([widget.cards, widget.places, _fade, _glide]),
      color: Palette.of(context).line2,
    ),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.ends,
    required this.shown,
    required Listenable repaint,
    required this.color,
  }) : super(repaint: repaint);

  final _Ends? Function() ends;
  final Animation<double> shown;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = shown.value;
    final line = ends();
    if (opacity <= 0 || line == null) return;
    final (:from, :to) = line;
    // Level at both ends, as page 9's path curves from the card to the
    // element.
    final across = from.dx - to.dx;
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(
        from.dx - across / 3,
        from.dy,
        to.dx + across / 3,
        to.dy,
        to.dx,
        to.dy,
      );
    final ink = color.withValues(alpha: color.a * opacity);
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      )
      ..drawCircle(to, 2, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => true;
}
