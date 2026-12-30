import 'dart:io' show InternetAddress, InternetAddressType;
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/reach.dart';
import '../model/asleep.dart';
import '../model/pairing.dart' show AppPairing;
import '../theme/form_factor.dart' show onPhoneProvider;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/cross_fade.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf, spanWidthOf;
import '../widgets/popover.dart' show Popover;
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import 'mac_install.dart' show installOfferProvider;
import 'machine_state.dart' show machineCalledProvider;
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

/// Its computer's own word that it sleeps, where the phone's screens say that
/// the server can't be reached ([phoneUnreachedProvider]): they say that in
/// its place (loading.md, *Your computer asleep*). Null with no such word.
final phoneAsleepProvider = Provider<ComputerAsleep?>(
  (ref) => ref.watch(phoneUnreachedProvider)
      ? ref.watch(serverReachProvider.select((reach) => reach.asleep))
      : null,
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

/// The ground what says that the computer sleeps is painted, and its line
/// (design page 139's `.hd.slp`): the theme's own, as nothing is wrong.
({Color ground, Color line}) asleepPaint(Palette palette) =>
    (ground: palette.surface, line: palette.line);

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

/// What they say while the computer sleeps that they call [name].
String _asleepWords(String name) => '$name is asleep';

/// What stands between what a head's line says and its detail.
const _headDot = ' · ';

/// What a head's line says, and its detail after [_headDot].
typedef HeadSaid = ({String words, String? detail});

/// What a head has room for of [_asleepWords] of [name], and [since] when, as
/// it [fits]: all of it, its name cut with … while [_leastOfName] of its letters
/// stand, or in fewer words, down to [least] of since when; null where not even
/// that fits whole, and the moon stands alone.
HeadSaid? _asleepIn(
  String name, {
  required String since,
  required String least,
  required bool Function(HeadSaid said) fits,
}) {
  final detail = 'since $since';
  final whole = name.characters.length;
  for (var kept = whole; kept >= math.min(_leastOfName, whole); kept--) {
    final cut = kept == whole ? name : '${name.characters.take(kept)}…';
    final said = (words: _asleepWords(cut), detail: detail);
    if (fits(said)) return said;
  }
  const words = 'Asleep';
  final shorter = [
    for (final when in [detail, since, least]) (words: words, detail: when),
  ];
  return [...shorter, (words: least, detail: null)].where(fits).firstOrNull;
}

/// How many letters of a computer's name a head's line cuts it to at the least.
const _leastOfName = 3;

/// What they add on a Tailscale address ([onTailscale]).
const _tailscaleWords = 'Tailscale may be off';

/// What Home's foot says on the phone while the server can't be reached,
/// in place of the machine's figures (page 26's `.pfoot .reach`): its icon
/// in the warning's colour by "Can't reach your server", and under it, on
/// a Tailscale address, that Tailscale may be off, then when it tries
/// again. A tap opens every stream waiting to open again at once. The foot
/// is painted as the desktop's status bar is ([unreachedPaint]). While its
/// computer sleeps, by its own word, it says that and since when instead, by a
/// moon in the muted ink (design page 139).
class UnreachedFoot extends HookConsumerWidget {
  const UnreachedFoot({super.key, required this.reach});

  final ServerReach reach;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asleep = reach.asleep;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => asleep == null
          ? tryingAgainChanges(reach, now)
          : sleptLabelChanges(asleep.since, now),
    );
    final tailscale = onTailscale(ref.watch(serverAddressProvider));
    return TouchTarget.heard(
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: ref.read(serverReachProvider.notifier).tryNow,
          child: asleep != null
              ? PhoneFootWords(
                  words: _asleepWords(
                    asleep.name ?? ref.watch(machineCalledProvider),
                  ),
                  detail:
                      'since ${sleptLabel(asleep.since, now, Hours.of(context))}',
                  glyph: Glyphs.moon,
                  glyphInk: Palette.of(context).ink3,
                )
              : PhoneFootWords(
                  words: _unreachedWords,
                  detail: [
                    if (tailscale) _tailscaleWords,
                    tryingAgain(reach, now),
                  ].join(' · '),
                ),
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
/// server answers, or its computer turns out to sleep ([AsleepLine]), it says
/// what it said last, as it fades out. In a sheet it says [since] when instead
/// ([SheetUnreached]).
class UnreachedLine extends HookConsumerWidget {
  const UnreachedLine({super.key, this.since = false});

  final bool since;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final now = ref.watch(serverReachProvider);
    final last = useRef(now);
    if (now.lost && now.asleep == null) last.value = now;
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
    return _TriesNow(
      child: PhoneHeadWords(words: _unreachedWords, detail: detail),
    );
  }
}

/// What the head of a phone's screen says under its title while its computer
/// sleeps, by its own word (loading.md, *Your computer asleep*; design page
/// 139's `.hd.slp`): "Studio-PC is asleep · since 22:35", by a moon in the
/// muted ink, as nothing is wrong. In less room it says less, but never cuts
/// since when: with no room for it whole, the moon stands alone, and a tap says
/// the line too. A screen reader hears it all. A tap asks for the server again at
/// once, as [UnreachedLine]'s does. Once the server answers, it says what it said
/// last, as it fades out.
class AsleepLine extends HookConsumerWidget {
  const AsleepLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(serverReachProvider.select((reach) => reach.asleep));
    final last = useRef(now);
    if (now != null) last.value = now;
    final word = last.value;
    final time = useTime(
      ref.watch(clockProvider),
      (now) => word == null ? null : sleptLabelChanges(word.since, now),
    );
    if (word == null) return const SizedBox.shrink();
    final String name = word.name ?? ref.watch(machineCalledProvider);
    final hours = Hours.of(context);
    final since = sleptLabel(word.since, time, hours);
    final least = sleptShortLabel(word.since, time, hours);
    return _TriesNow(
      child: PhoneHeadWords(
        words: _asleepWords(name),
        detail: 'since $since',
        glyph: Glyphs.moon,
        glyphInk: Palette.of(context).ink3,
        cut: (fits) => _asleepIn(name, since: since, least: least, fits: fits),
        onTapped: ref.read(serverReachProvider.notifier).tryNow,
      ),
    );
  }
}

/// [child], a head's line, whose tap opens every stream waiting to open again
/// at once.
class _TriesNow extends ConsumerWidget {
  const _TriesNow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TouchTarget(
    child: Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: ref.read(serverReachProvider.notifier).tryNow,
        child: child,
      ),
    ),
  );
}

/// What a phone's head says under its title while it's painted (design page
/// 124's and 128's `.hd.out em`): the warning's icon, or [glyph] in
/// [glyphInk], [words], then [detail], muted, when there's any, on one line,
/// cut at its end, or as [cut] cuts it, down to its icon alone, whose tap says
/// the line then.
class PhoneHeadWords extends StatelessWidget {
  const PhoneHeadWords({
    super.key,
    required this.words,
    this.detail,
    this.glyph = Glyphs.offline,
    this.glyphInk,
    this.cut,
    this.onTapped,
  });

  final String words;
  final String? detail;

  /// Its icon: the server out of reach's, unless given.
  final GlyphData glyph;

  /// Its icon's ink: the warning's, unless given.
  final Color? glyphInk;

  /// What it says of [words] and [detail] in its room, given whether as much
  /// fits there, null for its icon alone; none for a line cut at its end.
  final HeadSaid? Function(bool Function(HeadSaid said) fits)? cut;

  /// What a tap on its icon alone does, as one on the line does, besides saying
  /// the line.
  final VoidCallback? onTapped;

  static const _iconSize = 14.0;
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(
      fontSize: FontSizes.s,
      height: 1.25,
      color: palette.ink,
    );
    const figures = [FontFeature.tabularFigures()];
    TextSpan drawn(HeadSaid said) => TextSpan(
      text: said.words,
      children: [
        if (said.detail case final detail?)
          TextSpan(
            text: '$_headDot$detail',
            style: TextStyle(color: palette.ink2, fontFeatures: figures),
          ),
      ],
    );
    final whole = [words, ?detail].join(_headDot);
    final icon = Glyph(
      glyph,
      size: _iconSize,
      color: glyphInk ?? palette.levelWarn,
    );
    Widget line(HeadSaid said) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _gap,
      children: [
        icon,
        Flexible(
          child: Text.rich(
            drawn(said),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: style,
            semanticsLabel: whole,
          ),
        ),
      ],
    );
    final cut = this.cut;
    if (cut == null) return line((words: words, detail: detail));
    return LayoutBuilder(
      builder: (context, room) {
        final left = room.maxWidth - _iconSize - _gap;
        final said = cut(
          (said) => spanWidthOf(context, drawn(said), style: style) <= left,
        );
        if (said != null) return line(said);
        return Semantics(
          label: whole,
          child: Tip(
            tip: whole,
            excludeFromSemantics: true,
            onPhoneTap: true,
            onTapped: onTapped,
            child: icon,
          ),
        );
      },
    );
  }
}

/// Under the title of a phone's sheet of what the PC tells, as Machine's,
/// Providers' and Pause all's, which stand over Home's foot: while the server
/// can't be reached, since when, as the head of a screen says it
/// ([UnreachedLine]), what the sheet shows being from before (loading.md,
/// *Out of reach*; A570), or that its computer sleeps ([AsleepLine]). It folds
/// open as the server goes, and away as it's back. Nothing on the desktop, whose
/// foot stays in sight and says it.
class SheetUnreached extends ConsumerWidget {
  const SheetUnreached({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!Popover.inSheet(context)) return const SizedBox.shrink();
    return Fold(
      fades: true,
      child: ref.watch(phoneUnreachedProvider)
          ? CrossFade(
              alignment: Alignment.centerLeft,
              child: ref.watch(phoneAsleepProvider) == null
                  ? const UnreachedLine(since: true)
                  : const AsleepLine(),
            )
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
    this.tip,
    this.detail,
    this.glyph = Glyphs.offline,
    this.glyphInk,
    this.action,
  });

  final String words;

  /// What a tap on [words] shows, over them, as the command they ask for.
  final String? tip;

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
    final said = Text(
      words,
      style: TextStyle(fontSize: 13, color: palette.ink),
    );
    // What it offers stands under its words where the phone's text is larger,
    // which leaves them a word a line beside it (A496).
    final under = action != null && TextSize.larger(context);
    final row = ConstrainedBox(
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
                if (tip case final tip?)
                  Tip(
                    tip: tip,
                    onPhoneTap: true,
                    above: true,
                    widest: FootWords.widestTip,
                    child: said,
                  )
                else
                  said,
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
              row,
              Align(alignment: Alignment.centerRight, child: action),
            ],
          )
        : row;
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
