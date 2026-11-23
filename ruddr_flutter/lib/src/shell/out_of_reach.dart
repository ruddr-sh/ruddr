import 'dart:io' show InternetAddress, InternetAddressType;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/reach.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import 'on_its_way.dart' show secondsLeft, secondsLeftChange;
import 'time.dart';

// Out of reach (loading.md; design page 26, loading/p2 A, p3 A): when the
// server can't be reached, the window's foot is painted in the warning's
// tint and says so once, for the whole app, its words the button that tries
// again now. Every view keeps what it shows.

/// The app's reach of its server, as its streams tell it
/// ([Backend.reach]).
final serverReachProvider = NotifierProvider<ServerReachState, ServerReach>(
  ServerReachState.new,
);

class ServerReachState extends Notifier<ServerReach> {
  @override
  ServerReach build() {
    final reach = ref.watch(backendProvider).reach;
    void heard() => state = reach.value;
    reach.addListener(heard);
    ref.onDispose(() => reach.removeListener(heard));
    return reach.value;
  }

  /// Opens every stream waiting to open again, at once.
  void tryNow() => ref.read(backendProvider).reach.tryNow();
}

/// The server the build talks to, as it names it; null where the window
/// doesn't know it.
final serverAddressProvider = Provider<Uri?>((ref) => null);

/// Whether [address] is on a tailnet: a `*.ts.net` name, or an address in
/// Tailscale's 100.64.0.0/10.
bool onTailscale(Uri? address) {
  if (address == null) return false;
  final host = address.host.toLowerCase();
  if (host.endsWith('.ts.net')) return true;
  final ip = InternetAddress.tryParse(host);
  if (ip == null || ip.type != InternetAddressType.IPv4) return false;
  final [first, second, ...] = ip.rawAddress;
  return first == 100 && second >= 64 && second < 128;
}

/// When the next of the app's streams tries again, as [reach] says it from
/// [now]: "trying again in 3 s", or "trying again" once it's due.
String tryingAgain(ServerReach reach, DateTime now) =>
    switch (secondsLeft(reach.nextTry, now)) {
      0 => 'trying again',
      final seconds => 'trying again in $seconds s',
    };

/// The time [reach]'s next try's seconds next drop by one after [now]; null
/// once none is ahead.
DateTime? tryingAgainChanges(ServerReach reach, DateTime now) =>
    secondsLeftChange(reach.nextTry, now);

/// The ground the window's foot is painted while the server can't be
/// reached, and its line (page 26's `.statusbar` in its drop states): the
/// warning's tint over [ground].
({Color ground, Color line}) unreachedPaint(Palette palette, Color ground) => (
  ground: Color.alphaBlend(palette.levelWarn.withValues(alpha: .12), ground),
  line: Color.alphaBlend(
    palette.levelWarn.withValues(alpha: .30),
    palette.line,
  ),
);

/// How much of the machine's figures shows while the server can't be
/// reached: they're from before (page 26's `.sbf`).
const unreachedFigures = .45;

/// The words that try again now while the server can't be reached, at the
/// status bar's start (page 26's `.reach`): its icon in the warning's
/// colour, "Can't reach the server", and since when and when it tries
/// again; "Try again now" as their tip. A click opens every stream waiting
/// to open again at once.
class UnreachedButton extends HookConsumerWidget {
  const UnreachedButton({super.key, required this.reach});

  final ServerReach reach;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => tryingAgainChanges(reach, now),
    );
    final hovered = useState(false);
    final since = reach.since;
    return Tip(
      tip: 'Try again now',
      child: TouchTarget(
        child: Semantics(
          button: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              onTap: ref.read(serverReachProvider.notifier).tryNow,
              child: Container(
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: hovered.value
                      ? palette.levelWarn.withValues(alpha: .14)
                      : null,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Glyph(Glyphs.offline, size: 14, color: palette.levelWarn),
                    Text(
                      "Can't reach the server",
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.ink,
                      ),
                    ),
                    Text(
                      [
                        if (since != null) 'since ${stampLabel(since, now)}',
                        tryingAgain(reach, now),
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.ink2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What Home's foot says on the phone while the server can't be reached,
/// in place of the machine's figures (page 26's `.pfoot .reach`): its icon
/// in the warning's colour by "Can't reach your server", and under it, on
/// a Tailscale address, that Tailscale may be off, then when it tries
/// again. A tap opens every stream waiting to open again at once. The foot
/// is painted as the desktop's status bar is ([unreachedPaint]).
class UnreachedFoot extends HookConsumerWidget {
  const UnreachedFoot({super.key, required this.reach});

  final ServerReach reach;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => tryingAgainChanges(reach, now),
    );
    final tailscale = onTailscale(ref.watch(serverAddressProvider));
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: ref.read(serverReachProvider.notifier).tryNow,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            spacing: 8,
            children: [
              Glyph(Glyphs.offline, size: 16, color: palette.levelWarn),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      "Can't reach your server",
                      style: TextStyle(fontSize: 13, color: palette.ink),
                    ),
                    Text(
                      [
                        if (tailscale) 'Tailscale may be off',
                        tryingAgain(reach, now),
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.ink2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
