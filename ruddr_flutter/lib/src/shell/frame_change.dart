import 'dart:ui' show FlutterView;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;

import '../shell.dart' show Shell;
import '../theme/form_factor.dart';
import 'chat_area.dart' show ChatArea;
import 'decisions_state.dart';
import 'keys_place.dart';
import 'pages_state.dart' show pageSpotsProvider;
import 'side_panel.dart' show sideWidthsProvider;
import 'side_widths.dart' show SideWidths;
import 'trail.dart';
import 'window_frame.dart' show windowFrameProvider;

/// The window as wide and as tall as it is: the frame it takes, and how wide
/// it is between Android's bars, in its own pixels.
typedef WindowRoom = ({FormFactor frame, double width});

/// Whether the window has room for Threads' lane between a chat and its panel
/// (threads.md, *A lane on a wide window*; [SideWidths.laneFitsIn]): from the
/// window as it opens, then as it changes size ([FrameChange]) and as the rail
/// does. Never in the phone's frame.
final laneFitsProvider = NotifierProvider<LaneFits, bool>(LaneFits.new);

class LaneFits extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(sideWidthsProvider.select((widths) => widths.rail));
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return false;
    return _laneFitsIn(
      ref.read,
      roomOf(view, onPhone: ref.read(onPhoneProvider)),
    );
  }

  /// The window changed: whether it [fits] now.
  void fits(bool fits) => state = fits;
}

/// Whether a window of [room] has room for Threads' lane, as [read] reads the
/// rail's width and whether the app draws bigger there, as on a desktop.
bool _laneFitsIn(
  T Function<T>(ProviderListenable<T> provider) read,
  WindowRoom room,
) {
  if (room.frame == FormFactor.phone) return false;
  final zoom = read(windowFrameProvider) == null ? 1 : Shell.zoom;
  return read(sideWidthsProvider).laneFitsIn(room.width / zoom);
}

/// Keeps what you're in in front as the window changes size (A543), whichever
/// way it goes, and the keys with it ([KeysPlace]). Where a chat and its side
/// panel no longer stand side by side, the panel takes the chat's place, as
/// its screen in the phone's frame; but with the keys in the chat, the chat
/// stays, its panel waiting behind it to stand beside it again once there's
/// room.
///
/// It hears each change before the window builds for it, so that the first
/// frame shows what stays, with nothing sliding in.
final frameChangeProvider = Provider<FrameChange>(FrameChange._);

class FrameChange {
  FrameChange._(this._ref);

  final Ref _ref;

  WindowRoom? _was;

  /// The panel that waits behind its chat, whose keys you had, by what it
  /// belongs to, and how what it holds came to be open.
  ({Object? owner, SidePanel panel, PanelTrail? how})? _waits;

  /// The window opens, or changed, to [now].
  void to(WindowRoom now) {
    final was = _was;
    _was = now;
    if (was == null || was == now) return;
    _ref.read(keysPlaceProvider).windowChanges();
    // A lane that no longer fits puts Threads in the panel before that may
    // wait behind the chat, and one that fits again takes Threads from the
    // panel that came back.
    final lane = _ref.read(laneFitsProvider.notifier);
    final fits = _laneFitsIn(_ref.read, now);
    if (!fits) lane.fits(fits);
    switch ((_holdsBoth(was), _holdsBoth(now))) {
      case (true, false):
        _keepsChat();
      case (false, true):
        _panelComesBack();
      case _:
    }
    lane.fits(fits);
  }

  /// Whether a window of [room] holds a chat and its panel side by side, as
  /// the window's body lays them out.
  bool _holdsBoth(WindowRoom room) {
    if (room.frame == FormFactor.phone) return false;
    return _ref.read(sideWidthsProvider).fitIn(room.width);
  }

  /// With the keys in the chat, its panel waits behind it: closed, it stands
  /// again as it was once both fit ([_panelComesBack]), unless you opened
  /// something in it since.
  void _keepsChat() {
    final panel = _ref.read(sidePanelProvider);
    // One the server is still opening lands only in the panel that asked.
    if (!panel.open || panel.whole || panel.reviewAsked != null) return;
    final keys = FocusManager.instance.primaryFocus?.context;
    if (keys?.findAncestorWidgetOfExactType<ChatArea>() == null) return;
    final owner = _ref.read(panelOwnerProvider);
    final page = panel.agentPage;
    final spot = page == null ? null : _ref.read(pageSpotsProvider).here(page);
    _waits = (
      owner: owner,
      panel: spot == null ? panel : panel.at(spot),
      how: _ref.read(trailProvider)[owner],
    );
    _ref.read(sidePanelProvider.notifier).giveBack(owner, const SidePanel());
  }

  void _panelComesBack() {
    final waits = _waits;
    _waits = null;
    if (waits == null) return;
    final (:owner, :panel, :how) = waits;
    if (_ref.read(sidePanelsProvider)[owner]?.open ?? false) return;
    _ref.read(sidePanelProvider.notifier).giveBack(owner, panel);
    if (how != null) _ref.read(trailProvider.notifier).giveBack(owner, how);
  }
}

/// Hears the window [context] stands in change size, for [FrameChange],
/// while the root's readers run ([reads]).
void useFrameChange(
  BuildContext context,
  WidgetRef ref, {
  required bool reads,
}) {
  final view = View.of(context);
  useEffect(() {
    if (!reads) return null;
    final change = ref.read(frameChangeProvider);
    void changed() =>
        change.to(roomOf(view, onPhone: ref.read(onPhoneProvider)));
    changed();
    final hears = _HearsRoom(changed);
    WidgetsBinding.instance.addObserver(hears);
    return () => WidgetsBinding.instance.removeObserver(hears);
  }, [reads, view]);
}

/// The room of [view]'s window, on the phone when [onPhone].
WindowRoom roomOf(FlutterView view, {required bool onPhone}) {
  final size = view.physicalSize / view.devicePixelRatio;
  final bars = view.padding.left + view.padding.right;
  return (
    frame: FormFactor.ofWindow(size, onPhone: onPhone),
    width: size.width - bars / view.devicePixelRatio,
  );
}

class _HearsRoom with WidgetsBindingObserver {
  _HearsRoom(this._changed);

  final VoidCallback _changed;

  @override
  void didChangeMetrics() => _changed();
}
