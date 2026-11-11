import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble, mapEquals;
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
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'decision_field.dart';
import 'decision_seen.dart';
import 'decision_thread.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'page_web.dart';
import 'pages_state.dart';
import 'queue_link.dart';
import 'side_panel.dart';
import 'team.dart';
import 'time.dart';
import 'window_bar.dart';

/// How wide the page's column is beside it (the decisions page's `.pg`).
const pageColumnWidth = 376.0;

/// A page its agent draws, in the side panel's Artifacts tab (decisions.md,
/// *A page in the app*; the decisions page's group 4): its bar, with its
/// topic, file and version, what changed since you looked and Seen, and
/// Note, and back to its chat's list once picked from it (design page 9,
/// *The chat's pages*); and the page itself, its latest version, with the app's layer on
/// it. Docked beside the chat, the page is laid out at the panel's own
/// width (L46), and the bar's Threads opens its open questions and notes
/// over it as a list, where a note's thread or a question opens too, as
/// what's picked for it to show does. Given the window, a column of them
/// stands beside the page, coming in from the panel's end as it grows.
///
/// With Note on, a click on the page pins a note to what it clicks; with it
/// off, a click works the page, and Alt+click still notes, the element under
/// the pointer outlined while Alt is held. A note's composer floats over the
/// page, over its element. A new version reloads where you were, at your
/// state and as far down, once a note you're writing is sent or closed, and
/// outlines what changed since the version you saw, until Seen; the first
/// you see outlines nothing, and is seen as it shows.
class PagePane extends ConsumerStatefulWidget {
  const PagePane({
    super.key,
    required this.page,
    required this.expanded,
    required this.shows,
    required this.goes,
    this.active = true,
    this.onBack,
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

  @override
  ConsumerState<PagePane> createState() => _PagePaneState();
}

class _PagePaneState extends ConsumerState<PagePane> {
  /// How narrow the page is laid out at the least, as the panel grows.
  static const _narrowest = 640.0;

  late final PageSurface _surface;
  late final StreamSubscription<PageEvent> _heard;

  /// The version the page shows, once loaded, and the one loading.
  int? _shown;
  int? _loading;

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

  /// Whether the page's questions and notes show as a list over it, docked:
  /// once Threads opens it, or a note or a question is picked to show.
  late bool _listOpen = !widget.expanded && widget.shows is! PageList;

  @override
  void initState() {
    super.initState();
    _surface = ref.read(pageWebProvider).surface();
    _heard = _surface.events.listen(_hear);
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
    // window, the column shows it, and the list gives way to it.
    if (widget.goes != oldWidget.goes) {
      _listOpen = !widget.expanded && widget.shows is! PageList;
    } else if (widget.expanded && !oldWidget.expanded) {
      _listOpen = false;
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    unawaited(_heard.cancel());
    _surface.dispose();
    _words.dispose();
    _focus.dispose();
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
      // The first opens where the panel was opened for; a new version
      // where you were, as far down.
      final address = first ? _addressFor(widget.shows, view) : _address;
      final y = first ? null : await _surface.scrollY();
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
      'surface': css(palette.surface),
      'line2': css(palette.line2),
    };
  }

  void _hear(PageEvent event) {
    if (!mounted) return;
    final reading = ref.read(pageReadingProvider(widget.page).notifier);
    final panel = ref.read(sidePanelProvider.notifier);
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
      case PagePick(question: true, :final id):
        if (int.tryParse(id) case final id?) {
          panel.showOnPage(PageQuestionShows(DecisionId(id)));
        }
      case PagePick(:final id):
        panel.showOnPage(PageNoteShows(id));
      case PageFound(:final found):
        _placed(found);
    }
  }

  /// Keeps where the layer found each note and question, as the list and
  /// the questions' order read them.
  void _placed(LayerFound found) => ref
      .read(pageReadingProvider(widget.page).notifier)
      .placed(
        notes: found.notes,
        questions: {
          for (final MapEntry(:key, :value) in found.questions.entries)
            if (int.tryParse(key) case final id?) DecisionId(id): value,
        },
      );

  /// Tells the page Alt is held, or let go, while it shows: the page itself
  /// may not hear it, under the window's keys. Escape closes the list over
  /// the page, wherever the focus is, while no note is being written.
  bool _key(KeyEvent event) {
    if (!mounted) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is! KeyDownEvent || !widget.active || _composing) return false;
      if (!_listOpen) return false;
      setState(() => _listOpen = false);
      return true;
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

  /// A click on the page closes the list over it.
  void _pageDown(PointerDownEvent _) {
    if (_listOpen) setState(() => _listOpen = false);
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
    _wanted = PageLayer(
      notes: [
        for (final note in notes)
          LayerNote(
            id: note.id,
            path: note.path,
            text: note.text,
            open: note.open,
            title: note.words,
          ),
      ],
      questions: [
        for (final question in questions)
          if (question.pageOn != null)
            LayerQuestion(
              id: '${question.id.value}',
              code: question.codeLabel,
              on: question.pageOn,
            ),
      ],
      changes: changes?.outline ?? const [],
      ring: switch (widget.shows) {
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

    final expanded = widget.expanded;
    final motion = Motion.of(context);
    Widget columnOf({required bool hug}) => _PageColumn(
      page: widget.page,
      shows: widget.shows,
      active: widget.active,
      hug: hug,
      onShowVersion: () =>
          unawaited(_quietly(_surface.firstChange(), 'while showing a change')),
    );
    final click = _note;
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PageBar(
          page: page,
          shown: shown,
          changes: changes?.count ?? 0,
          canSee: shown != null && seen > 0 && seen < shown,
          noting: _noting,
          // Given the window, the column beside the page is the list.
          listOpen: expanded ? null : _listOpen,
          onSeen: shown == null
              ? null
              : () => unawaited(_seeIn(version: shown)),
          onNoting: _toggleNoting,
          onList: _toggleList,
          onBack: widget.onBack,
        ),
        Expanded(
          child: ColoredBox(
            color: palette.well,
            child: LayoutBuilder(
              builder: (context, room) {
                // The page's own pixels to the window's.
                final scale = _viewport.width > 0
                    ? room.maxWidth / _viewport.width
                    : 1.0;
                final at = _at;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Listener(
                      onPointerDown: _pageDown,
                      child: _surface.build(context),
                    ),
                    if (click != null && at != null)
                      CustomSingleChildLayout(
                        delegate: _NextToElement(
                          Rect.fromLTWH(
                            at.left * scale,
                            at.top * scale,
                            at.width * scale,
                            at.height * scale,
                          ),
                        ),
                        child: _Grow(
                          open: _composing,
                          onGone: () {
                            if (mounted && !_composing) {
                              setState(() => _note = null);
                            }
                          },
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
                    // Docked, the list, as tall as what it holds, grows
                    // from Threads at the bar's end.
                    if (!expanded)
                      Positioned(
                        top: 8,
                        right: 8,
                        width: math.min(
                          pageColumnWidth,
                          math.max(0, room.maxWidth - 16),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: math.max(0, room.maxHeight - 16),
                          ),
                          child: AnimatedSwitcher(
                            duration: motion.medium,
                            switchInCurve: Motion.curve,
                            switchOutCurve: Motion.reverseCurve,
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.topRight,
                              children: [...previous, ?current],
                            ),
                            transitionBuilder: (child, shows) => FadeTransition(
                              opacity: shows,
                              child: ScaleTransition(
                                scale: Tween(
                                  begin: .96,
                                  end: 1.0,
                                ).animate(shows),
                                alignment: Alignment.topRight,
                                child: child,
                              ),
                            ),
                            child: _listOpen
                                ? _ListOver(
                                    key: const ValueKey('list'),
                                    child: columnOf(hug: true),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
    return ColoredBox(
      color: palette.page,
      child: LayoutBuilder(
        builder: (context, room) {
          // The page is laid out at the width it has once the panel rests,
          // docked or given the window, from the start of the panel's
          // motion, and shows as much of it as the room lets: it lays out
          // once as the panel moves, not at each of its widths, and the
          // motion uncovers it (L45). Docked, that is the panel's own
          // width, as a drag on its line leaves it (L46).
          final widths = PanelWidths.of(context);
          final whole = widths?.whole ?? room.maxWidth;
          final docked = widths?.docked ?? room.maxWidth;
          final width = expanded
              ? math.max(whole - pageColumnWidth, _narrowest)
              : docked;
          // Given the window, the column comes in from the panel's end as
          // the panel grows to it.
          final grown = !expanded
              ? 0.0
              : whole - docked > 1
              ? clampDouble((room.maxWidth - docked) / (whole - docked), 0, 1)
              : 1.0;
          final columnLeft = room.maxWidth - pageColumnWidth * grown;
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: math.max(0, columnLeft),
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: width,
                    maxWidth: width,
                    child: main,
                  ),
                ),
              ),
              if (expanded)
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: columnLeft,
                  width: pageColumnWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: palette.page,
                      border: PixelBorder.of(
                        context,
                        left: BorderSide(color: palette.line),
                      ),
                    ),
                    child: columnOf(hug: false),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The page's bar (the decisions page's `.pg-bar`): its topic, its file
/// and the version it shows, cut at its end in a narrow panel; once a
/// version came since the one you saw, how many changes it outlines and
/// Seen; then Note, which turns note mode on and off, and, docked, Threads,
/// which opens the page's questions and notes as a list over it, and
/// closes it (L46).
class _PageBar extends StatelessWidget {
  const _PageBar({
    required this.page,
    required this.shown,
    required this.changes,
    required this.canSee,
    required this.noting,
    required this.listOpen,
    required this.onSeen,
    required this.onNoting,
    required this.onList,
    required this.onBack,
  });

  final AgentPage? page;
  final int? shown;
  final int changes;
  final bool canSee;
  final bool noting;

  /// Whether the list shows over the page; null while there's no Threads.
  final bool? listOpen;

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
      height: 40,
      // The back arrow's icon stands about where the page's would.
      padding: EdgeInsets.fromLTRB(onBack == null ? 16 : 6, 0, 12, 0),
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
          delegate: _BarLayout(),
          children: [
            // What the page is takes the room the rest leaves, its file
            // cut short first, then its end.
            LayoutId(
              id: _BarPart.title,
              child: CutRow(
                spacing: 8,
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
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        page.file,
                        style: const TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 12,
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
                  Semantics(
                    toggled: noting,
                    child: Button(
                      label: 'Note',
                      glyph: Glyphs.pin,
                      small: true,
                      look: noting ? ButtonLook.primary : ButtonLook.plain,
                      onPressed: onNoting,
                    ),
                  ),
                  if (listOpen case final open?)
                    Semantics(
                      toggled: open,
                      child: Button(
                        label: 'Threads',
                        glyph: Glyphs.comment,
                        small: true,
                        look: open ? ButtonLook.primary : ButtonLook.plain,
                        onPressed: onList,
                      ),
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

/// The bar's parts, as [_BarLayout] places them.
enum _BarPart { title, changes, buttons }

/// Lays the bar out as a row 8 apart: the buttons at its end, whole; what
/// changed before them, whole while it fits, cut short once the panel is
/// too narrow for it; and what the page is in the room left, cut first.
class _BarLayout extends MultiChildLayoutDelegate {
  _BarLayout();

  static const _gap = 8.0;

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
        loose.copyWith(maxWidth: math.max(0.0, end - _gap)),
      );
      end = math.max(0.0, end - _gap - changes.width);
      positionChild(_BarPart.changes, centred(changes, end));
    }
    final title = layoutChild(
      _BarPart.title,
      BoxConstraints.tightFor(
        width: math.max(0.0, end - _gap),
      ).copyWith(maxHeight: size.height),
    );
    positionChild(_BarPart.title, centred(title, 0));
  }

  @override
  bool shouldRelayout(_BarLayout oldDelegate) => false;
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
/// popovers*).
class _Grow extends StatefulWidget {
  const _Grow({required this.open, required this.onGone, required this.child});

  final bool open;
  final VoidCallback onGone;
  final Widget child;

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
      child: ScaleTransition(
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

/// What an element is called, as a note on it says it: its text, on one
/// line, or its tag while it has none.
String elementTitleOf(String text, String path) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return line.isNotEmpty ? line : tagOfPath(path);
}

/// The page's column (the decisions page's `.pg-side`): its open questions
/// and notes, a note's thread, or a question, each cross-fading in; beside
/// the page given the window, or over it docked, where it [hug]s what it
/// holds.
class _PageColumn extends StatelessWidget {
  const _PageColumn({
    required this.page,
    required this.shows,
    required this.active,
    required this.hug,
    required this.onShowVersion,
  });

  final PageId page;
  final PageShows shows;
  final bool active;
  final bool hug;
  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => hug
          ? Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            )
          : Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: switch (shows) {
        PageList() => _PageList(key: ValueKey(shows), page: page, hug: hug),
        PageNoteShows(:final note) => _NoteThread(
          key: ValueKey(shows),
          page: page,
          note: note,
          hug: hug,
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

/// What floats over the page from the bar's Threads, docked (L46): a card
/// holding the page's column.
class _ListOver extends StatelessWidget {
  const _ListOver({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line),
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

/// What's on the page (the decisions page's *A note on the page*): its open
/// questions in page order, each with its code, its question and its
/// state; then its notes, the open ones, then the resolved, then those
/// whose element is gone. Picking one opens it in the column and takes the
/// page to it. With no notes, it says how to pin one.
class _PageList extends ConsumerWidget {
  const _PageList({super.key, required this.page, required this.hug});

  final PageId page;

  /// Whether it is as tall as its rows, over the page.
  final bool hug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final reading = ref.watch(pageReadingProvider(page));
    final view = ref.watch(pageViewProvider(page)).value;
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      reading,
    );
    final notes = notesInPageOrder(view?.notes ?? const [], reading);
    final mono = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      color: palette.ink3,
    );
    return Column(
      mainAxisSize: hug ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ColumnHead(
          children: [
            Text(
              'On this page',
              style: TextStyle(fontWeight: FontWeight.w600, color: palette.ink),
            ),
          ],
        ),
        Flexible(
          fit: hug ? FlexFit.loose : FlexFit.tight,
          child: ListView(
            shrinkWrap: hug,
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
            children: [
              if (questions.isNotEmpty) ...[
                _Section(label: 'Open', count: questions.length),
                for (final question in questions)
                  _ListRow(
                    key: ValueKey(question.id),
                    lead: Text(question.codeLabel, style: mono),
                    text:
                        listed[question.id] ??
                        '${question.topicLabel} ${question.codeLabel}',
                    at: reading.nameOf(question.pageAt ?? ''),
                    onTap: () =>
                        panel.showOnPage(PageQuestionShows(question.id)),
                  ),
              ],
              _Section(label: 'Notes', count: notes.length),
              if (notes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    'Turn Note on and click anything on the page to pin a '
                    'note to it, or Alt+click it.',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      height: 1.4,
                      color: palette.ink3,
                    ),
                  ),
                ),
              for (final note in notes)
                _ListRow(
                  key: ValueKey(note.id),
                  lead: const Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox.square(dimension: 20, child: YouDisc()),
                  ),
                  text: note.words.split('\n').first,
                  at: reading.gone(note.id)
                      ? 'Gone'
                      : note.open
                      ? reading.nameOf(note.address)
                      : 'Resolved',
                  faded: !note.open || reading.gone(note.id),
                  onTap: () => panel.showOnPage(PageNoteShows(note.id)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A part's heading in the list (the decisions page's `.pg-sec`), with how
/// many it holds.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 30,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
      alignment: Alignment.centerLeft,
      child: Row(
        spacing: 8,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              height: 1,
              letterSpacing: .08 * 10.5,
              color: palette.ink3,
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              height: 1,
              color: palette.ink3,
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of the list (the decisions page's `.pg-row`): its lead, a code or
/// your disc, its words, and its state, or where it stands.
class _ListRow extends HookWidget {
  const _ListRow({
    super.key,
    required this.lead,
    required this.text,
    required this.at,
    required this.onTap,
    this.faded = false,
  });

  final Widget lead;
  final String text;
  final String at;
  final VoidCallback onTap;

  /// Whether it is done with, resolved or gone: its words muted.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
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
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: palette.hover.withValues(alpha: palette.hover.a * t),
                borderRadius: BorderRadius.circular(8),
              ),
              child: row,
            ),
            child: Row(
              children: [
                SizedBox(width: 30, child: lead),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: faded ? palette.ink3 : palette.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  at,
                  maxLines: 1,
                  style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A note's thread (the decisions page's *Its thread*): Back to the list,
/// what it notes and at which state, where it stands; then your note and
/// what you wrote since, its agent's replies, and each version that
/// answered it, with what changed and, for the latest, Show; and a field,
/// whose words open it again once resolved.
class _NoteThread extends HookConsumerWidget {
  const _NoteThread({
    super.key,
    required this.page,
    required this.note,
    required this.hug,
    required this.onShowVersion,
  });

  final PageId page;
  final String note;

  /// Whether it is as tall as what it holds, over the page: its field
  /// under its last entry rather than at the column's foot.
  final bool hug;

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
      mainAxisSize: hug ? MainAxisSize.min : MainAxisSize.max,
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
        Flexible(
          fit: hug ? FlexFit.loose : FlexFit.tight,
          child: ListView(
            shrinkWrap: hug,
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
                    ),
                    PageEntryKind.resolve => const Padding(
                      padding: EdgeInsets.only(left: 2),
                      child: InfoLineRow(glyph: Glyphs.check, what: 'Resolved'),
                    ),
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

/// A note's field, at its thread's foot (the decisions page's `.dbar`):
/// your words in it, which open it again once resolved; Enter sends on the
/// desktop. Under it, why the last didn't go, when it didn't.
class _NoteField extends HookConsumerWidget {
  const _NoteField({
    required this.page,
    required this.note,
    required this.open,
  });

  final PageId page;
  final String note;
  final bool open;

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
          if (refusal.value case final reason?)
            Padding(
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
