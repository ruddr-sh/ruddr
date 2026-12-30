import 'dart:io' show InternetAddress, InternetAddressType;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/reach.dart';
import '../model/pairing.dart' show AppPairing;
import '../theme/form_factor.dart' show onPhoneProvider;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/popover.dart' show Popover;
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import 'mac_install.dart' show installOfferProvider;
import 'on_its_way.dart' show WaitFace, secondsLeft, secondsLeftChange;
import 'page_web.dart' show isLoopback;
import 'pairing_state.dart' show appPairingProvider;
import 'time.dart';
import 'window_frame.dart' show windowFrameProvider;

// Out of reach (loading.md; design page 26, loading/p2 A, p3 A): when the
// server can't be reached, the window's foot is painted in the warning's
// tint and says so once, for the whole app, its words the button that tries
// again now. Every view keeps what it shows.

/// The app's reach of its server, as its streams tell it
/// ([Backend.reach]). A Ruddr that offers to install itself on a Mac waits
/// for none: its server comes once it's in Applications, so nothing's out
/// of reach before (A408).
final serverReachProvider = NotifierProvider<ServerReachState, ServerReach>(
  ServerReachState.new,
);

class ServerReachState extends Notifier<ServerReach> {
  @override
  ServerReach build() {
    if (ref.watch(installOfferProvider) != null) {
      return const ServerReach.reached();
    }
    final reach = ref.watch(backendProvider).reach;
    void heard() => state = reach.value;
    reach.addListener(heard);
    ref.onDispose(() => reach.removeListener(heard));
    return reach.value;
  }

  /// Opens every stream waiting to open again, at once.
  void tryNow() => ref.read(backendProvider).reach.tryNow();
}

/// Whether the phone's own screens say the server can't be reached: Home's
/// foot, and the head of every screen over it ([UnreachedLine]). On a
/// desktop, the window's start line says it, in the frame's foot under
/// whatever shows (A401), so its narrow window's screens say nothing; nor
/// does a phone paired with no PC, which has none to reach.
final phoneUnreachedProvider = Provider<bool>(
  (ref) =>
      ref.watch(windowFrameProvider) == null &&
      ref.watch(appPairingProvider) != AppPairing.unpaired &&
      ref.watch(serverReachProvider.select((reach) => reach.lost)),
);

/// The server the build talks to, as it names it; null where the window
/// doesn't know it.
final serverAddressProvider = Provider<Uri?>((ref) => null);

/// Whether the server the app talks to runs on the app's own computer: never
/// on the phone; on a desktop, unless its build names one on another
/// computer, as a Mac's that names a PC's on the tailnet (A123).
final serverHereProvider = Provider<bool>((ref) {
  if (ref.watch(onPhoneProvider)) return false;
  final address = ref.watch(serverAddressProvider);
  return address == null || isLoopback(address.host);
});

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

/// What the window's foot says while the server can't be reached.
const unreachedWords = "Can't reach the server";

/// The words that try again now while the server can't be reached, at the
/// status bar's start (page 26's `.reach`): its icon in the warning's
/// colour, "Can't reach the server", and since when and when it tries
/// again; "Try again now" as their tip. A click opens every stream waiting
/// to open again at once, unless [onTap] does more, as asking WSL whether
/// it runs (`StartupState.tryNow`).
class UnreachedButton extends HookConsumerWidget {
  const UnreachedButton({
    super.key,
    required this.reach,
    this.onTap,
    this.wraps = false,
  });

  final ServerReach reach;
  final VoidCallback? onTap;

  /// Whether its words take as many lines as they need ([FootWords.wraps]).
  final bool wraps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => tryingAgainChanges(reach, now),
    );
    final since = reach.since;
    return FootButton(
      words: unreachedWords,
      detail: [
        if (since != null) 'since ${stampLabel(since, now, hours)}',
        tryingAgain(reach, now),
      ].join(' · '),
      tip: 'Try again now',
      onTap: onTap ?? ref.read(serverReachProvider.notifier).tryNow,
      wraps: wraps,
    );
  }
}

/// What went wrong at the status bar's start, painted, its words the
/// button that sets it right (page 26's `.reach`; design page 41's foot):
/// its icon in the warning's colour, [words], then [detail] muted, with
/// [tip] as its tip; tinted while the pointer is over it. In less room than
/// it needs, [detail] is cut, and stands whole in the tip, over [tip] (A523),
/// after [words] where those are cut too (L629).
class FootButton extends HookWidget {
  const FootButton({
    super.key,
    required this.words,
    required this.detail,
    required this.tip,
    required this.onTap,
    this.wraps = false,
  });

  final String words;
  final String detail;
  final String tip;
  final VoidCallback onTap;

  /// Whether its words take as many lines as they need ([FootWords.wraps]).
  final bool wraps;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final button = TouchTarget(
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
              wraps: wraps,
              ground: hovered.value
                  ? palette.levelWarn.withValues(alpha: .14)
                  : null,
            ),
          ),
        ),
      ),
    );
    if (wraps) return Tip(tip: tip, child: button);
    return LayoutBuilder(
      builder: (context, room) =>
          FootWords.widthOf(context, words, detail) <= room.maxWidth
          ? Tip(tip: tip, child: button)
          : Tip.rich(
              TextSpan(
                children: [
                  if (FootWords.widthOf(context, words) > room.maxWidth)
                    TextSpan(text: '$words · '),
                  TextSpan(text: '$detail\n'),
                  TextSpan(
                    text: tip,
                    style: TextStyle(
                      color: palette.page.withValues(alpha: .72),
                    ),
                  ),
                ],
              ),
              widest: FootWords.widestTip,
              child: button,
            ),
    );
  }
}

/// What the status bar's start says (page 26's `.reach`; design page 41's
/// foot): the warning's offline icon, or [glyph] in the muted ink where
/// nothing is wrong, as the theme Ctrl+Shift+L turned to says itself
/// (navigation.md), [words] in the ink, then [detail] muted; or, while
/// something is [going], Ruddr's face moving beside [words], muted
/// (`.reach.go`); on [ground], as a pointer over it tints it. One that
/// [wraps], in the narrow frame's foot, takes as many lines as its words
/// and [detail] need, at most as wide as its room, [detail] under the words
/// where it doesn't fit beside them, its icon by their first line (A401's
/// round 5 ruling); else it stands on the bar's one line, [detail] cut with …
/// where that has less room than it needs (A523), and [words] where there's
/// no room for those either (L629).
class FootWords extends StatelessWidget {
  const FootWords({
    super.key,
    required this.words,
    this.detail,
    this.going = false,
    this.glyph,
    this.glyphInk,
    this.ground,
    this.wraps = false,
  });

  final String words;
  final String? detail;
  final bool going;
  final GlyphData? glyph;

  /// Its [glyph]'s ink: the second, unless given.
  final Color? glyphInk;

  final Color? ground;
  final bool wraps;

  /// How tall its one line is.
  static const lineHeight = 22.0;

  /// The room at each end of its one line, and between its parts.
  static const _ends = 6.0;
  static const _apart = 8.0;

  /// How wide its icon, or the face in its place, is.
  static const _mark = 14.0;

  /// How wide the tip that says a cut line whole goes, its lines wrapping.
  static const widestTip = 360.0;

  /// How wide its one line stands with [words] and [detail] whole.
  static double widthOf(BuildContext context, String words, [String? detail]) {
    double wide(String text) => lineWidthOf(
      context,
      text,
      style: const TextStyle(
        fontSize: FontSizes.s,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ).ceilToDouble();
    return 2 * _ends +
        _mark +
        _apart +
        wide(words) +
        (detail == null ? 0 : _apart + wide(detail));
  }

  /// The least room its one line takes while the figures after it can give
  /// it: [words] whole, and of a detail, where it's [detailed], a character
  /// and its …, without which a cut line shows nothing.
  static double leastOf(
    BuildContext context,
    String words, {
    required bool detailed,
  }) => widthOf(context, words, detailed ? 'm…' : null);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    final mark = switch ((going, glyph)) {
      (true, _) => const WaitFace(size: _mark, working: true),
      (false, final glyph?) => Glyph(
        glyph,
        size: _mark,
        color: glyphInk ?? palette.ink2,
      ),
      (false, null) => Glyph(
        Glyphs.offline,
        size: _mark,
        color: palette.levelWarn,
      ),
    };
    final wordsStyle = TextStyle(
      fontSize: FontSizes.s,
      color: going ? palette.ink2 : palette.ink,
    );
    final detailStyle = TextStyle(
      fontSize: FontSizes.s,
      color: palette.ink2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final decoration = BoxDecoration(
      color: ground,
      borderRadius: BorderRadius.circular(Radii.control(lineHeight)),
    );
    if (wraps) {
      return Container(
        constraints: const BoxConstraints(minHeight: lineHeight),
        padding: const EdgeInsets.symmetric(horizontal: _ends, vertical: 2),
        decoration: decoration,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: _apart,
          children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: mark),
            // Its detail beside its words while it fits there, else under
            // them, each wrapping as it needs.
            Flexible(
              child: Wrap(
                spacing: _apart,
                children: [
                  Text(words, style: wordsStyle),
                  if (detail != null) Text(detail, style: detailStyle),
                ],
              ),
            ),
          ],
        ),
      );
    }
    // With no room for its words, they're cut themselves, its detail gone.
    Widget line({required bool cut}) => Container(
      height: lineHeight,
      padding: const EdgeInsets.symmetric(horizontal: _ends),
      decoration: decoration,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _apart,
        children: [
          mark,
          if (cut)
            Flexible(
              child: Text(
                words,
                style: wordsStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          else
            Text(words, style: wordsStyle),
          if (detail != null && !cut)
            Flexible(
              child: Text(
                detail,
                style: detailStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, room) =>
          line(cut: widthOf(context, words) > room.maxWidth),
    );
  }
}

/// [FootWords] with nothing to click, cut with … where its one line has less
/// room than it needs, and whole in its tip then, as a [FootButton]'s are
/// (L629).
class FootSays extends StatelessWidget {
  const FootSays({super.key, required this.line});

  final FootWords line;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) =>
        FootWords.widthOf(context, line.words, line.detail) <= room.maxWidth
        ? line
        : Tip.rich(
            TextSpan(text: [line.words, ?line.detail].join(' · ')),
            widest: FootWords.widestTip,
            child: line,
          ),
  );
}

/// What the phone's screens say while the server can't be reached.
const _unreachedWords = "Can't reach your server";

/// What they add on a Tailscale address ([onTailscale]).
const _tailscaleWords = 'Tailscale may be off';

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
          words: _unreachedWords,
          detail: [
            if (tailscale) _tailscaleWords,
            tryingAgain(reach, now),
          ].join(' · '),
        ),
      ),
    );
  }
}

/// What the head of a phone's screen says under its title while the server
/// can't be reached, as Home's foot does ([UnreachedFoot]; design page 124,
/// A): the warning's icon, the same words, then when it tries again, or on
/// a Tailscale address that Tailscale may be off, on one line, cut at its
/// end. A tap opens every stream waiting to open again at once. Once the
/// server answers, it says what it said last, as it fades out. In a sheet it
/// says [since] when instead ([SheetUnreached]).
class UnreachedLine extends HookConsumerWidget {
  const UnreachedLine({super.key, this.since = false});

  final bool since;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final now = ref.watch(serverReachProvider);
    final last = useRef(now);
    if (now.lost) last.value = now;
    final reach = last.value;
    final time = useTime(
      ref.watch(clockProvider),
      (now) => switch (reach.since) {
        final at? when since => stampLabelChanges(at, now),
        _ => tryingAgainChanges(reach, now),
      },
    );
    final detail = switch (reach.since) {
      final at? when since => 'since ${stampLabel(at, time, hours)}',
      _ when onTailscale(ref.watch(serverAddressProvider)) => _tailscaleWords,
      _ => tryingAgain(reach, time),
    };
    return TouchTarget(
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: ref.read(serverReachProvider.notifier).tryNow,
          child: PhoneHeadWords(words: _unreachedWords, detail: detail),
        ),
      ),
    );
  }
}

/// What a phone's head says under its title while it's painted (design page
/// 124's and 128's `.hd.out em`): the warning's icon, [words], then
/// [detail], muted, when there's any, on one line, cut at its end.
class PhoneHeadWords extends StatelessWidget {
  const PhoneHeadWords({super.key, required this.words, this.detail});

  final String words;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Glyph(Glyphs.offline, size: 14, color: palette.levelWarn),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: words,
              children: [
                if (detail case final detail?)
                  TextSpan(
                    text: ' · $detail',
                    style: TextStyle(
                      color: palette.ink2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.25,
              color: palette.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// Under the title of a phone's sheet of what the PC tells, as Machine's,
/// Providers' and Pause all's, which stand over Home's foot: while the server
/// can't be reached, since when, as the head of a screen says it
/// ([UnreachedLine]), what the sheet shows being from before (loading.md,
/// *Out of reach*; A570). It folds open as the server goes, and away as it's
/// back. Nothing on the desktop, whose foot stays in sight and says it.
class SheetUnreached extends ConsumerWidget {
  const SheetUnreached({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!Popover.inSheet(context)) return const SizedBox.shrink();
    return Fold(
      fades: true,
      child: ref.watch(phoneUnreachedProvider)
          ? const UnreachedLine(since: true)
          : null,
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
    // What it offers stands under its words where the phone's text is larger,
    // which leaves them a word a line beside it (A496).
    final under = action != null && TextSize.larger(context);
    final said = ConstrainedBox(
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
          if (!under) ?action,
        ],
      ),
    );
    return under
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              said,
              Align(alignment: Alignment.centerRight, child: action),
            ],
          )
        : said;
  }
}

/// What a foot offers on the phone: [label], in ink, after [lead], muted,
/// when given, the whole of it taking the tap, [onTap], at [fontSize]; the
/// label [muted] too, when it is. At Home's foot's end
/// ([PhoneFootWords.action]), as Scan again (design page 84's `.nw-again`)
/// and the demo's Leave (page 100's `.dm-band`) do; at Pair with your PC's,
/// "No PC near you? Try a demo" (page 100's `.dm-try`), and Privacy, muted,
/// under it (page 101's `.sf-foot`; L498).
class PhoneFootAction extends StatelessWidget {
  const PhoneFootAction({
    super.key,
    required this.label,
    required this.onTap,
    this.lead,
    this.fontSize = 13,
    this.muted = false,
  });

  final String label;
  final VoidCallback onTap;

  /// What it says before [label], muted, which a screen reader leaves out.
  final String? lead;

  final double fontSize;

  /// Whether its label is muted, as [lead] is, rather than in ink.
  final bool muted;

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
                fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
                color: muted ? palette.ink3 : palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
