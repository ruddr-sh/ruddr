import 'dart:async';

import 'package:flutter/gestures.dart' show kMiddleMouseButton;
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;

import '../model/chat.dart' show ChatId;
import '../model/project.dart' show ProjectId;
import 'decisions_state.dart' show PageList, PageNoteShows, sidePanelProvider;
import 'issue_glance.dart'
    show IssueAtGlance, IssueGlanceOver, IssueGlanceShown, issueGlanceProvider;
import 'live_glance.dart' show LiveGlanceOver;
import 'live_pages.dart' show liveGlanceProvider, livePagesProvider;
import 'news.dart' show ThreadCover;
import 'trail.dart' show Place, PlaceHere;

/// [child], one of the window's panes: what stands in the chat's place, the
/// side panel, or Threads' lane. A link or a door Shift+clicked in it opens
/// over it, whatever it shows, under its head (live.md, *A Glance*; A808): a
/// page on the web in [LiveGlanceOver], an issue in [IssueGlanceOver], each
/// grown from the click. It closes as what the pane [shows] gives way to
/// another, or as something covers it. The phone has none: each thing has its
/// own screen there.
///
/// A chat under one isn't read meanwhile ([ThreadCover]).
class GlancePane extends ConsumerStatefulWidget {
  const GlancePane({
    super.key,
    required this.under,
    required this.shows,
    this.holdsTabs = false,
    required this.child,
  });

  /// How tall its head is.
  final double under;

  /// What it shows, as it's told apart from what else it could.
  final ProviderListenable<Object?> shows;

  /// Whether a site's tab opens in it, over which its Glance widens then.
  final bool holdsTabs;

  final Widget child;

  static _GlancePaneState? _paneOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_GlancePaneScope>()?.pane;

  /// What opens at a glance as [context] asks it now: over the pane it stands
  /// in, from [at], or where that was last pressed; null in none.
  static GlanceHere? of(BuildContext context, WidgetRef ref, {Offset? at}) {
    final pane = _paneOf(context);
    return pane == null
        ? null
        : pane._asked = GlanceHere._(
            pane,
            place: PlaceHere.of(context, ref),
            at: at ?? pane._pressed,
            over: ref.read(pane.widget.shows),
          );
  }

  /// [of], where the press on what stands at [context] asks for a Glance: with
  /// Shift held, but for a middle click, which does what it does without.
  static GlanceHere? asked(BuildContext context, WidgetRef ref) =>
      HardwareKeyboard.instance.isShiftPressed &&
          !(_paneOf(context)?._middle ?? false)
      ? of(context, ref)
      : null;

  /// Whether a press at [context] can ask for one.
  static bool holds(BuildContext context) => _paneOf(context) != null;

  @override
  ConsumerState<GlancePane> createState() => _GlancePaneState();
}

/// A Glance asked for in a pane, as its press finds it: from the [place] what
/// was pressed stands in, and [at] where in the window. What takes a while to
/// say what it opens opens nothing once another was asked for there, or the
/// pane shows something else than what it was asked [over].
class GlanceHere {
  const GlanceHere._(
    this._pane, {
    required this.place,
    required this.at,
    required this.over,
  });

  final _GlancePaneState _pane;
  final Place place;
  final Offset? at;
  final Object? over;

  /// Whether it opens still, as told above.
  bool get stands => _pane._stands(this);

  /// Opens the page at [url], whose tab stands among [chat]'s once it's opened
  /// as one.
  void site(Uri url, {ChatId? chat}) => _pane._site(this, url, chat);

  /// Opens project [project]'s issue [number].
  void issue(ProjectId project, int number) =>
      _pane._issue(this, project, number);
}

/// An issue at a glance over a pane: its [project], the [place] its link stands
/// in, and what its project's says of it.
typedef _IssueOver = ({
  ProjectId project,
  Place place,
  IssueGlanceShown shown,
  ProviderSubscription<IssueAtGlance?> follows,
});

class _GlancePaneState extends ConsumerState<GlancePane> {
  /// Where in the window it was last pressed, and whether by a middle click.
  Offset? _pressed;
  var _middle = false;

  /// The Glance last asked for in it.
  GlanceHere? _asked;

  /// The issue at a glance over it, as its project's says ([_issueMoved]);
  /// null for none.
  _IssueOver? _shown;

  @override
  void initState() {
    super.initState();
    ref.listenManual(widget.shows, (was, now) {
      if (was != now) _close();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // After the tree builds, which no provider changes in.
    if (ThreadCover.of(context)) scheduleMicrotask(_close);
  }

  /// Whether what [asked] opens still opens.
  bool _stands(GlanceHere asked) =>
      mounted &&
      identical(asked, _asked) &&
      ref.read(widget.shows) == asked.over;

  void _site(GlanceHere asked, Uri url, ChatId? chat) {
    if (!_stands(asked)) return;
    ref
        .read(livePagesProvider.notifier)
        .glance(
          url,
          chat: chat,
          over: (pane: this, place: asked.place, widens: widget.holdsTabs),
          at: asked.at,
        );
  }

  void _issue(GlanceHere asked, ProjectId project, int number) {
    if (!_stands(asked)) return;
    final glance = issueGlanceProvider(project);
    _shown?.follows.close();
    _shown = (
      project: project,
      place: asked.place,
      shown: ref.read(glance.notifier),
      follows: ref.listenManual(glance, (_, next) => _issueMoved(next)),
    );
    _shown!.shown.open(number, null, at: asked.at, over: this);
  }

  void _issueMoved(IssueAtGlance? next) {
    if (next?.over != this) {
      _shown?.follows.close();
      _shown = null;
    }
    if (mounted) setState(() {});
  }

  /// What was asked for goes too, though the pane may show the same again.
  void _close() {
    _asked = null;
    if (!mounted) return;
    if (ref.read(liveGlanceProvider)?.over?.pane == this) {
      ref.read(livePagesProvider.notifier).closeGlance();
    }
    _shown?.shown.close();
  }

  /// ⤢ on the issue [over] it, [number]: it opens where a click on its link
  /// would have opened it, on the thread of your [note] where one is given.
  void _inPlace(_IssueOver over, int number, {String? note}) => ref
      .read(sidePanelProvider.notifier)
      .openIssue(
        over.project,
        number,
        shows: note == null ? const PageList() : PageNoteShows(note),
        from: over.place,
      );

  @override
  void dispose() {
    if (_shown case (:final shown, :final follows, project: _, place: _)?) {
      follows.close();
      scheduleMicrotask(() => shown.goneFrom(this));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final site = ref.watch(
      liveGlanceProvider.select(
        (glance) => glance?.over?.pane == this && glance?.leaves == null,
      ),
    );
    final issue = _shown;
    final glancing = site || issue != null && !issue.follows.read()!.leaves;
    return _GlancePaneScope(
      pane: this,
      child: Listener(
        onPointerDown: (event) {
          _pressed = event.position;
          _middle = event.buttons == kMiddleMouseButton;
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            ThreadCover(covered: glancing, child: widget.child),
            if (issue != null)
              Positioned.fill(
                key: ValueKey((IssueGlanceOver, issue.project)),
                top: widget.under,
                child: IssueGlanceOver(
                  project: issue.project,
                  over: this,
                  onPlace: (number, {note}) =>
                      _inPlace(issue, number, note: note),
                ),
              ),
            Positioned.fill(
              key: const ValueKey(LiveGlanceOver),
              top: widget.under,
              child: LiveGlanceOver.pane(this),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlancePaneScope extends InheritedTheme {
  const _GlancePaneScope({required this.pane, required super.child});

  final _GlancePaneState pane;

  /// So that what opens from it in the window's overlay finds it too, as a
  /// row's menu.
  @override
  Widget wrap(BuildContext context, Widget child) =>
      _GlancePaneScope(pane: pane, child: child);

  @override
  bool updateShouldNotify(_GlancePaneScope oldWidget) => pane != oldWidget.pane;
}
