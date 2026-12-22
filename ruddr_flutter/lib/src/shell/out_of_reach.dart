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
import 'on_its_way.dart' show WaitFace, secondsLeft, secondsLeftChange;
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
/// to open again at once, unless [onTap] does more, as asking WSL whether
/// it runs (`StartupState.tryNow`).
class UnreachedButton extends HookConsumerWidget {
  const UnreachedButton({super.key, required this.reach, this.onTap});

  final ServerReach reach;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(
      ref.watch(clockProvider),
      (now) => tryingAgainChanges(reach, now),
    );
    final since = reach.since;
    return FootButton(
      words: "Can't reach the server",
      detail: [
        if (since != null) 'since ${stampLabel(since, now)}',
        tryingAgain(reach, now),
      ].join(' · '),
      tip: 'Try again now',
      onTap: onTap ?? ref.read(serverReachProvider.notifier).tryNow,
    );
  }
}

/// What went wrong at the status bar's start, painted, its words the
/// button that sets it right (page 26's `.reach`; design page 41's foot):
/// its icon in the warning's colour, [words], then [detail] muted, with
/// [tip] as its tip; tinted while the pointer is over it.
class FootButton extends HookWidget {
  const FootButton({
    super.key,
    required this.words,
    required this.detail,
    required this.tip,
    required this.onTap,
  });

  final String words;
  final String detail;
  final String tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return Tip(
      tip: tip,
      child: TouchTarget(
        child: Semantics(
          button: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              onTap: onTap,
              child: FootWords(
                words: words,
                detail: detail,
                ground: hovered.value
                    ? palette.levelWarn.withValues(alpha: .14)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the status bar's start says (page 26's `.reach`; design page 41's
/// foot): the warning's offline icon, or [glyph] in the muted ink where
/// nothing is wrong, as the theme Ctrl+Shift+L turned to says itself
/// (navigation.md), [words] in the ink, then [detail] muted; or, while
/// something is [going], Ruddr's face moving beside [words], muted
/// (`.reach.go`); on [ground], as a pointer over it tints it.
class FootWords extends StatelessWidget {
  const FootWords({
    super.key,
    required this.words,
    this.detail,
    this.going = false,
    this.glyph,
    this.ground,
  });

  final String words;
  final String? detail;
  final bool going;
  final GlyphData? glyph;
  final Color? ground;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(Radii.control(22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          switch ((going, glyph)) {
            (true, _) => const WaitFace(size: 14, working: true),
            (false, final glyph?) => Glyph(
              glyph,
              size: 14,
              color: palette.ink2,
            ),
            (false, null) => Glyph(
              Glyphs.offline,
              size: 14,
              color: palette.levelWarn,
            ),
          },
          Text(
            words,
            style: TextStyle(
              fontSize: FontSizes.s,
              color: going ? palette.ink2 : palette.ink,
            ),
          ),
          if (detail != null)
            Text(
              detail,
              style: TextStyle(
                fontSize: FontSizes.s,
                color: palette.ink2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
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
        child: PhoneFootWords(
          words: "Can't reach your server",
          detail: [
            if (tailscale) 'Tailscale may be off',
            tryingAgain(reach, now),
          ].join(' · '),
        ),
      ),
    );
  }
}

/// What Home's foot says on the phone in place of the machine's figures
/// (page 26's `.pfoot .reach`): its icon in the warning's colour by
/// [words], or in [glyphInk], and under them [detail], muted, when there's
/// any; [action] at its end, when given, as Scan again (design page 84's
/// `.nw-again`) or the demo's Leave ([PhoneFootAction]).
class PhoneFootWords extends StatelessWidget {
  const PhoneFootWords({
    super.key,
    required this.words,
    this.detail,
    this.glyph = Glyphs.offline,
    this.glyphInk,
    this.action,
  });

  final String words;
  final String? detail;

  /// Its icon: the server out of reach's, unless given.
  final GlyphData glyph;

  /// Its icon's ink: the warning's, unless given.
  final Color? glyphInk;

  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Row(
        spacing: 8,
        children: [
          Glyph(glyph, size: 16, color: glyphInk ?? palette.levelWarn),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(words, style: TextStyle(fontSize: 13, color: palette.ink)),
                if (detail != null)
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 13,
                      color: palette.ink2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// What a foot offers on the phone: [label], in ink, after [lead], muted,
/// when given, the whole of it taking the tap, [onTap], at [fontSize]. At
/// Home's foot's end ([PhoneFootWords.action]), as Scan again (design page
/// 84's `.nw-again`) and the demo's Leave (page 100's `.dm-band`) do; at
/// Pair with your PC's, "No PC near you? Try a demo" (page 100's
/// `.dm-try`).
class PhoneFootAction extends StatelessWidget {
  const PhoneFootAction({
    super.key,
    required this.label,
    required this.onTap,
    this.lead,
    this.fontSize = 13,
  });

  final String label;
  final VoidCallback onTap;

  /// What it says before [label], muted, which a screen reader leaves out.
  final String? lead;

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final lead = this.lead;
    return TouchTarget(
      child: Semantics(
        button: true,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 7, 6),
            child: Text.rich(
              TextSpan(
                children: [
                  if (lead != null)
                    TextSpan(
                      text: lead,
                      style: TextStyle(
                        fontWeight: FontWeight.w400,
                        color: palette.ink3,
                      ),
                    ),
                  TextSpan(text: label),
                ],
              ),
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
