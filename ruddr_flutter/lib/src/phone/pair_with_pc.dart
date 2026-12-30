import 'dart:async';
import 'dart:io' show InternetAddress, InternetAddressType;
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/phone_pairing.dart';
import '../shell/message_text.dart' show launchLinkProvider;
import '../shell/out_of_reach.dart' show PhoneFootAction, PhoneFootWords;
import '../shell/pair_phone.dart' show keyWords;
import '../shell/pairing_state.dart' show pairedPcProvider;
import '../shell/system_settings.dart';
import '../shell/wifi_relay.dart' show wifiPort;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/field_drag.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/in_column.dart';
import '../widgets/labeled_field.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/own_menu.dart';
import '../widgets/reported.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart' show KeptInSight;
import '../widgets/whole_line.dart';
import 'app_bar.dart' show PhoneAppBar, ScreenHeading;
import 'local_network.dart';
import 'page_screen.dart' show ListScreen;
import 'phone_page.dart' show PhoneRoute;
import 'qr_scanner.dart';

// The phone's Pair with your PC (phone.md, *On your own Wi-Fi*; design page
// 84, its phone's states; A315): what a phone that keeps nothing opens on,
// Scan and Type it over it, and Scan again over Home once its PC moved.

/// Which of Pair with your PC's screens stands over the phone's first, or
/// over Home: none, Scan or Type it.
enum PairScreen { scan, type }

/// The screen of Pair with your PC that shows, as Scan the code, Type it
/// instead and Scan again open it, and Back or a pairing closes it.
final pairScreenProvider = NotifierProvider<PairScreens, PairScreen?>(
  PairScreens.new,
);

class PairScreens extends Notifier<PairScreen?> {
  @override
  PairScreen? build() => null;

  /// Opens Scan, the camera: in place, or in the root the phone's
  /// [pairingOpensProvider] names.
  void scan() => _open(PairScreen.scan);

  /// Opens Type it, in Scan's place when it shows: in place, or in the
  /// root the phone's [pairingOpensProvider] names.
  void type() => _open(PairScreen.type);

  void _open(PairScreen screen) {
    if (ref.read(pairingOpensProvider)?.call(screen) ?? false) return;
    state = screen;
  }

  /// Back, or paired: what showed under it shows, and the phone's
  /// [pairingLeftProvider] is told.
  void leave() {
    state = null;
    ref.read(pairingLeftProvider)?.call();
  }
}

/// Where Scan and Type it open in another root, saying whether it opened
/// them there: a phone's root that runs no paired runtime, or one whose
/// runtime ended, as Back or a reset ends it, opens each in a fresh paired
/// runtime's root, made as it opens (A387). None, or a no, where they open
/// in place, as in a paired runtime's root that goes on.
final pairingOpensProvider = Provider<bool Function(PairScreen screen)?>(
  (ref) => null,
);

/// What a pairing starts before its first outside work, a QR read or an
/// address typed: the paired runtime of its root, made as Scan or Type it
/// opened, which starts nothing outside the phone before (A387). Nothing
/// where its root runs one started, or none, as on the desktop.
final pairingStartsProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

/// What's told as Scan or Type it is left, by Back or paired: a paired
/// runtime's root, which ends at once a runtime that paired nothing, its
/// work under way with it, so that what that work brings back late, a
/// claim's token among it, keeps nothing (A382's map, §4, row 9; A387).
/// None in any other root.
final pairingLeftProvider = Provider<VoidCallback?>((ref) => null);

/// What's told once the phone rests on Pair with your PC, nothing over it
/// and its motion done: a paired runtime's root, which then ends a runtime
/// that paired nothing, as a pairing left or a reset ends it, and gives way
/// to an unpaired one that draws the same (A387). None in any other root.
final pairingRestsProvider = Provider<VoidCallback?>((ref) => null);

/// Ruddr's privacy page, which Privacy opens, at Machine's sheet's foot and
/// at Pair with your PC's (design pages 77 and 101; L498): the stores want
/// it reachable inside the app, not only in their listings.
const privacyPage = 'https://ruddr.sh/privacy';

/// Privacy's words, wherever it stands.
const privacyLabel = 'Privacy';

/// Opens [privacyPage] in the phone's browser, outside the app, as the
/// account's links open (account.dart). A browser that doesn't open is
/// reported, as a sign-in's is, with no words drawn.
Future<void> openPrivacyPage(WidgetRef ref) async {
  final open = ref.read(launchLinkProvider);
  try {
    final opened = await open(
      Uri.parse(privacyPage),
      mode: LaunchMode.externalApplication,
    );
    if (!opened) throw StateError('no browser opened $privacyPage');
  } catch (error, stack) {
    reportError(error, stack, "while opening Ruddr's privacy page");
  }
}

/// Try a demo, at Pair with your PC's foot (stores-demo/p3 A; A391), and
/// in each stop of a desktop's first start (startup.md, *The first
/// minutes*; A402): the phone's roots, or the desktop's, which open the
/// demo in a root of its own. None where no roots are, where neither shows
/// Try a demo.
final tryDemoProvider = Provider<VoidCallback?>((ref) => null);

/// Leave, on the demo's band (stores-demo/p1 A; A391): the demo's root,
/// which goes back to Pair with your PC, then gives way to a fresh unpaired
/// root, or on the desktop, back to the first start's stop as it stands
/// then (A402). None in any other root, where neither Home's foot nor the
/// status bar's place shows the band.
final leaveDemoProvider = Provider<VoidCallback?>((ref) => null);

/// Where Pair with your PC stands scrolled, held over the phone's roots
/// ([pairingScrollProvider]): a root that takes the place of another, as
/// the demo's at Try a demo, draws it where the one before had it, on a
/// phone on its side, whose screen scrolls (A391). The screen that shows
/// keeps it as it scrolls, and puts it back at the top as it goes with no
/// other in its place, so that the next to come starts there.
final class PairingScroll {
  /// How far down it stands.
  double offset = 0;

  /// The screen that keeps it now.
  Object? _keeper;
}

/// Pair with your PC's scroll, the phone's roots' one; each place it shows
/// with none has its own.
final pairingScrollProvider = Provider<PairingScroll>((ref) => PairingScroll());

/// What a pairing that failed says, by its kind and never in the server's
/// words (A571): none of the PC's ways in answered, with [noWayIn]'s, its
/// screen's own; else the words of its kind, a sentence that says what to do.
/// Anything else is as a claim that broke off.
String pairingFailed(Object error, {required String noWayIn}) =>
    switch (error) {
      NoWayIn() => noWayIn,
      KeyChanged() => keyChangedWords,
      NotFromThisPc() => notFromThisPcWords,
      CodeRefused() => codeRefusedWords,
      HeldOff() => heldOffWords,
      PairingNotKept() => notKeptWords,
      _ => claimBrokeWords,
    };

/// What a pairing says when its PC answers with another key (A315).
const keyChangedWords = 'Its key changed. Check the address on your PC.';

/// What a pairing says when the server that answers its claim names
/// another EndpointId than its QR's (anywhere.md, *How the two meet*;
/// A331).
const notFromThisPcWords =
    "This code is another PC's. Use the one on the PC you want.";

/// What a pairing says when its PC takes no such code (A571).
const codeRefusedWords =
    'That code is wrong, already used, or more than 5 minutes old. Get a new '
    'one on your PC.';

/// What a pairing says when its PC takes no code from this phone for a
/// minute, the right one neither, as too many came wrong (A571).
const heldOffWords =
    'Too many wrong codes. Wait a minute, then use the one your PC '
    'shows.';

/// What Scan says of a code of Ruddr's that no phone can pair with, as one
/// drawn while its PC was on no network, with no address (A634).
const unusableCodeWords =
    "This code can't pair your phone. Check your PC's Wi-Fi, then open "
    'Pair a phone again.';

/// How long a PC takes no code from a phone it holds off (S448).
const heldOffFor = Duration(minutes: 1);

/// What a pairing says when its PC answered and its claim then broke off, or
/// its server failed (A571). It asks for a new code, as Scan reads no code
/// twice and the one it sent may be used.
const claimBrokeWords =
    "Pairing didn't finish. Open Pair a phone on your PC and try "
    'again.';

/// What a pairing says when the phone's keychain couldn't keep it (A571).
const notKeptWords =
    "This phone couldn't save the pairing. Open Pair a phone on your "
    'PC and try again.';

/// What Type it says under an address that can't be one (A571).
const notAnAddressWords = 'Enter an address, such as 192.168.1.23.';

/// What the moved foot says when none of a PC's ways in answers: [name], at
/// its Wi-Fi's [address] (design page 84, #phone-moved).
String notAtWords(String name, String address) =>
    'No answer from $name at $address';

/// What Scan and Type it say when nothing answers [from] there: what to look
/// at on both.
String noAnswerWords(String from) =>
    'No answer from $from. Check that Ruddr is open on your PC, and that both '
    'are on the same Wi-Fi.';

/// The name a QR gives its PC, or Your PC for one that gives none.
String _nameOf(PairingQr qr) => qr.name.isEmpty ? 'Your PC' : qr.name;

/// What Pair with your PC says to do: for a phone that keeps no PC's name,
/// where Ruddr for the PC is, then what to do there (page 84's
/// #phone-first; L556), as one that came by the store may have none there
/// yet; or, for a phone whose PC reset its pairing, what to do on that PC,
/// by the name [kept] it keeps, until a new QR replaces it (the
/// coordinator's answers on A315). The address is words, never a link: a
/// phone leads nowhere to buy (payments.md, n41).
String _firstWords(String? kept) => switch (kept) {
  final name? when name.isNotEmpty =>
    "On $name, open the R's menu and choose Pair a phone. Your phone and "
        '$name need the same Wi-Fi.',
  _ =>
    "Get Ruddr for your PC at ruddr.sh. There, open the R's menu and choose "
        'Pair a phone. Your phone and your PC need the same Wi-Fi.',
};

/// [words] as a screen reader says them: ruddr.sh by its dot.
String _spoken(String words) => words.replaceAll('ruddr.sh', 'ruddr dot sh');

/// Pair with your PC, in place of the phone's Home while it holds no token
/// (design page 84, #phone-first): Ruddr's mark, what to do on the PC, and
/// Scan the code or Type it instead, in the screen's middle. It needs no
/// sign-in. At its foot, apart from them, "No PC near you? Try a demo",
/// where the phone's roots open the demo ([tryDemoProvider]; design page
/// 100's `#pair-foot`; stores-demo/p3 A), and Privacy, muted, on the
/// foot's last line under it, whatever the demo ([openPrivacyPage]; page
/// 101's `.sf-foot`; L498): Scan and Type it stand in the screen's middle,
/// and on a screen too short for them and the foot, as a phone turned on
/// its side, the foot comes after them as it scrolls.
class PairWithPcScreen extends HookConsumerWidget {
  const PairWithPcScreen({super.key});

  /// The width of its two buttons (`.nw-first .btn`).
  static const _buttonWidth = 260.0;

  /// How far the foot's last line stands over the screen's foot (page
  /// 101's `.sf-foot`).
  static const _footRoom = 40.0;

  /// Each line of the foot, a touch high at least.
  static const _footLine = minTouch;

  /// How far apart the foot's lines stand (page 101's `.sf-foot`'s gap,
  /// less the room each line's words take above and below them).
  static const _footGap = 2.0;

  /// Try a demo's words: its question, then what it does.
  static const noPcWords = 'No PC near you? ';
  static const tryDemoLabel = 'Try a demo';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tryDemo = ref.watch(tryDemoProvider);
    // Where the one before it stood scrolled, when it takes its place.
    final held = ref.watch(pairingScrollProvider);
    final scroll = useScrollController(initialScrollOffset: held.offset);
    useEffect(() {
      final keeper = Object();
      held._keeper = keeper;
      void keep() {
        held
          ..offset = scroll.offset
          .._keeper = keeper;
      }

      scroll.addListener(keep);
      return () {
        scroll.removeListener(keep);
        if (identical(held._keeper, keeper)) held.offset = 0;
      };
    }, [held, scroll]);
    // The foot's lines: Try a demo where the roots open the demo, then
    // Privacy.
    final lines = [
      if (tryDemo != null)
        PhoneFootAction(
          lead: noPcWords,
          label: tryDemoLabel,
          fontSize: 14,
          onTap: tryDemo,
        ),
      PhoneFootAction(
        label: privacyLabel,
        fontSize: 14,
        muted: true,
        onTap: () => openPrivacyPage(ref),
      ),
    ];
    // The foot's room under the group, and as much over it, so that the
    // group stands in the screen's middle, with one line in the foot or
    // two; words larger than a line's room grow the foot.
    final bottom = _footRoom + MediaQuery.paddingOf(context).bottom;
    final footLines = lines.length * _footLine;
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            children: [
              SizedBox(height: footLines + bottom),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: _group(context, ref),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: bottom),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: footLines),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    heightFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: _footGap,
                        children: lines,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Its mark, its words and its two ways to pair.
  Widget _group(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final screens = ref.read(pairScreenProvider.notifier);
    final words = _firstWords(
      ref.watch(pairedPcProvider.select((pc) => pc?.name)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Glyph(Glyphs.mark, size: 44, color: palette.ink),
        const SizedBox(height: 18),
        ScreenHeading(
          child: Text(
            'Pair with your PC',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          words,
          semanticsLabel: _spoken(words),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: FontSizes.l,
            height: 1.45,
            color: palette.ink2,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: _buttonWidth,
          child: Button(
            label: 'Scan the code',
            glyph: Glyphs.scan,
            look: ButtonLook.primary,
            wide: true,
            onPressed: screens.scan,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: _buttonWidth,
          child: Button(
            label: 'Type it instead',
            look: ButtonLook.ghost,
            wide: true,
            onPressed: screens.type,
          ),
        ),
      ],
    );
  }
}

/// Scan (design page 84, #phone-scan): the camera, dark around the square
/// you point at the code in Pair a phone, which pairs as it's read. While
/// it claims, the line under the square says so, and goes on saying so as
/// Scan leaves, paired; a pairing that failed says why there until the next
/// code is read (A571), and the camera reads on, so that the next code
/// pairs, though not the same one again, unless its PC held the phone off:
/// it took that code untried, so the same one pairs once the minute is over
/// ([heldOffFor]). Type it instead stands at its foot.
/// With the phone on its side, the square takes the height there is, and the
/// line and Type it instead stand beside it (A571).
class ScanScreen extends HookConsumerWidget {
  const ScanScreen({super.key});

  /// The camera's ground, the same in either theme (`.nw-cam`).
  static const ground = Color(0xFF0D0F12);

  /// What's said over it.
  static const _words = Color(0xFFF4F4F6);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final backend = ref.watch(backendProvider);
    // The QR it pairs with now, or has paired with, and why the last one
    // failed.
    final pairing = useState<PairingQr?>(null);
    final failed = useState<String?>(null);
    // The words of the last one that failed, which it reads no more.
    final tried = useRef<String?>(null);
    // Runs while its PC holds the phone off, from when it first said so. It
    // took no code then, so the last one is read again once that's over.
    final heldOff = useRef<Timer?>(null);
    useEffect(
      () =>
          () => heldOff.value?.cancel(),
      const [],
    );
    Future<void> read(String words) async {
      if (pairing.value != null || tried.value == words) return;
      final qr = PairingQr.read(words);
      if (qr == null) {
        if (!PairingQr.isOurs(words)) return;
        tried.value = words;
        failed.value = unusableCodeWords;
        return;
      }
      pairing.value = qr;
      failed.value = null;
      // Read before anything waits: Scan may be gone once it's done.
      final network = ref.read(localNetworkProvider);
      final starts = ref.read(pairingStartsProvider);
      try {
        await network?.ask();
        await starts();
        await backend.pairOnWiFi(qr);
        if (!context.mounted) return;
        ref.read(pairScreenProvider.notifier).leave();
      } catch (error) {
        if (!context.mounted) return;
        pairing.value = null;
        tried.value = words;
        failed.value = pairingFailed(
          error,
          noWayIn: noAnswerWords('${_nameOf(qr)} at ${qr.addresses.first}'),
        );
        if (error is HeldOff) {
          heldOff.value ??= Timer(heldOffFor, () {
            heldOff.value = null;
            tried.value = null;
          });
        } else {
          heldOff.value?.cancel();
          heldOff.value = null;
        }
      }
    }

    return ref
        .watch(qrScannerProvider)
        .view(
          onRead: read,
          builder: (preview, camera) {
            final under = switch ((pairing.value, failed.value, camera)) {
              (final qr?, _, _) => Text(
                'Pairing with ${_nameOf(qr)}…',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: FontSizes.l, color: _words),
              ),
              (null, final why?, _) => Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Glyph(Glyphs.alert, size: 16, color: palette.levelWarn),
                  Flexible(
                    child: Text(
                      why,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: FontSizes.l,
                        color: _words,
                      ),
                    ),
                  ),
                ],
              ),
              (null, null, _) => CrossFade(
                child: camera == ScanCamera.ready
                    ? Text(
                        'Point at the code in Pair a phone',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: FontSizes.l,
                          color: _words.withValues(alpha: .86),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            };
            return ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  preview,
                  if (camera != ScanCamera.ready)
                    const ColoredBox(color: ScanScreen.ground),
                  CustomMultiChildLayout(
                    delegate: _ScanLayout(
                      bar: PhoneAppBar.heightOf(context),
                      // Its longest words' lines, each laid out in whole points.
                      least:
                          (TextSize.larger(context) ? 5 : 4) *
                          TextSize.line(context, FontSizes.l).ceilToDouble(),
                    ),
                    children: [
                      // Under the words: it darkens all there is around it.
                      LayoutId(
                        id: _ScanPart.square,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const ScanSquare(),
                            _CameraNotice(
                              camera: camera,
                              openSettings: () => ref.read(
                                openSettingsProvider,
                              )(SettingsPart.camera),
                            ),
                          ],
                        ),
                      ),
                      LayoutId(id: _ScanPart.words, child: under),
                      LayoutId(
                        id: _ScanPart.type,
                        child: _Words(
                          'Type it instead',
                          onTap: ref.read(pairScreenProvider.notifier).type,
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    // The phone's app bar, its ← and its words in the camera's
                    // white.
                    child: PhoneAppBar(
                      isHead: false,
                      onBack: () => PhoneRoute.of(context).back(),
                      ink: _words,
                      title: const ScreenHeading(child: _ScanTitle()),
                    ),
                  ),
                ],
              ),
            );
          },
        );
  }
}

/// Scan's title, whole at any size of the phone's text (A649): on one line, as
/// much smaller as takes it to fit ([WholeLine]), else on two at the text's
/// own size, as tall as its bar.
class _ScanTitle extends StatelessWidget {
  const _ScanTitle();

  static const _title = 'Scan the code on your PC';
  static const _style = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.2,
    color: ScanScreen._words,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final smaller = WholeLine.sizeIn(context, _title, _style, room.maxWidth);
      final two =
          smaller == null &&
          lineWidthOf(context, _title, style: _style) > room.maxWidth;
      return Text(
        _title,
        maxLines: two ? 2 : 1,
        softWrap: two,
        overflow: TextOverflow.ellipsis,
        style: _style.copyWith(fontSize: smaller),
      );
    },
  );
}

/// The square tells what keeps it from scanning (A594).
class _CameraNotice extends StatelessWidget {
  const _CameraNotice({required this.camera, required this.openSettings});

  final ScanCamera camera;
  final VoidCallback openSettings;

  @override
  Widget build(BuildContext context) {
    final words = switch (camera) {
      ScanCamera.refused => "Ruddr can't use the camera",
      ScanCamera.missing => 'This phone has no camera',
      ScanCamera.busy => 'Another app is using the camera',
      ScanCamera.failed => "The camera didn't start",
      ScanCamera.waiting || ScanCamera.ready => null,
    };
    return CrossFade(
      child: KeyedSubtree(
        key: ValueKey(words),
        child: words == null
            ? const SizedBox.shrink()
            : Center(
                child: SingleChildScrollView(
                  primary: false,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        words,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: FontSizes.l,
                          color: ScanScreen._words,
                        ),
                      ),
                      if (camera == ScanCamera.refused)
                        _Words('Open Settings', onTap: openSettings),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// What [_ScanLayout] places on Scan, under its bar.
enum _ScanPart { square, words, type }

/// Where Scan's square, its line and Type it instead stand (A571).
///
/// Upright, the square stands where the drawing has it (`.nw-sq`), or as
/// high as leaves its line's room between it and Type it instead, at the
/// screen's foot: the room its longest words take, [least], so that the
/// square stays as it is while the line changes. Where larger text and a
/// short screen leave less than its side, the square takes what they leave.
///
/// On its side, the square takes the height under the bar, or half the
/// width, and the line and Type it instead stand beside it, one over the
/// other, at its middle.
class _ScanLayout extends MultiChildLayoutDelegate {
  _ScanLayout({required this.bar, required this.least});

  /// How tall Scan's bar stands, over all of it.
  final double bar;

  /// The least room upright keeps for its line's words, however few.
  final double least;

  /// The square's side and its place, as drawn.
  static const _square = 260.0;
  static const _top = 220.0;

  /// How far the line stands under the square, or beside it, and how far
  /// Type it instead stands over the screen's foot.
  static const _under = 28.0;
  static const _foot = 48.0;

  /// The room at the screen's sides, between the line and Type it instead,
  /// and over the square and under it where it takes the height there is.
  static const _side = 24.0;
  static const _between = 12.0;

  @override
  void performLayout(Size size) =>
      size.width > size.height ? _onItsSide(size) : _upright(size);

  void _upright(Size size) {
    final words = layoutChild(
      _ScanPart.words,
      BoxConstraints(maxWidth: math.max(0, size.width - 2 * _side)),
    );
    final type = layoutChild(_ScanPart.type, BoxConstraints.loose(size));
    final typeTop = size.height - _foot - type.height;
    // The foot of the lowest square whose line has its room.
    final lowest = typeTop - _between - math.max(words.height, least) - _under;
    final drawn = math.min(_top, (size.height - _square) / 2);
    final top = math.max(bar + _between, math.min(drawn, lowest - _square));
    final side = math.max(
      0.0,
      math.min(_square, math.min(lowest - top, size.width - 2 * _side)),
    );
    layoutChild(_ScanPart.square, BoxConstraints.tight(Size.square(side)));
    positionChild(_ScanPart.square, Offset((size.width - side) / 2, top));
    positionChild(
      _ScanPart.words,
      Offset((size.width - words.width) / 2, top + side + _under),
    );
    positionChild(
      _ScanPart.type,
      Offset((size.width - type.width) / 2, typeTop),
    );
  }

  void _onItsSide(Size size) {
    final wide = math.max(0.0, size.width - 2 * _side - _under);
    final side = math.min(math.max(0.0, size.height - bar - _side), wide / 2);
    // The line's room beside it, no wider than the line is upright.
    final beside = math.min(wide - side, _square + 2 * _side);
    final words = layoutChild(
      _ScanPart.words,
      BoxConstraints(maxWidth: beside),
    );
    final type = layoutChild(_ScanPart.type, BoxConstraints(maxWidth: beside));
    final left = (size.width - side - _under - beside) / 2;
    final middle = bar + side / 2;
    layoutChild(_ScanPart.square, BoxConstraints.tight(Size.square(side)));
    positionChild(_ScanPart.square, Offset(left, bar));
    final centre = left + side + _under + beside / 2;
    final top = middle - (words.height + _between + type.height) / 2;
    positionChild(_ScanPart.words, Offset(centre - words.width / 2, top));
    positionChild(
      _ScanPart.type,
      Offset(centre - type.width / 2, top + words.height + _between),
    );
  }

  @override
  bool shouldRelayout(_ScanLayout old) => old.bar != bar || old.least != least;
}

/// Words that do what they say as you tap them, on the camera's dark.
class _Words extends StatelessWidget {
  const _Words(this.words, {required this.onTap});

  final String words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TouchTarget(
      child: Semantics(
        button: true,
        label: words,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              words,
              style: const TextStyle(
                fontSize: FontSizes.l,
                fontWeight: FontWeight.w500,
                color: ScanScreen._words,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The square Scan points at its code with (`.nw-sq`): its four corners in
/// white, and the camera darkened around it, as far as Scan's clip.
class ScanSquare extends StatelessWidget {
  const ScanSquare({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _SquarePainter(), child: SizedBox.expand());
}

class _SquarePainter extends CustomPainter {
  const _SquarePainter();

  static const _corner = 18.0;
  static const _arm = 44.0;

  /// The most of a side that each of its two corners takes, in a square made
  /// small by large text on a small phone, so that none meets the next (A649).
  static const _most = .3;

  /// How far around it the camera is darkened: past any phone's edge.
  static const _dark = 4000.0;

  @override
  void paint(Canvas canvas, Size size) {
    final square = Offset.zero & size;
    final arm = math.min(_arm, size.shortestSide * _most);
    final corner = math.min(_corner, arm);
    final round = RRect.fromRectAndRadius(square, Radius.circular(corner));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(square.inflate(_dark))
        ..addRRect(round),
      Paint()..color = const Color(0x73000000),
    );
    final corners = Path();
    for (final (x, y, dx, dy) in [
      (square.left, square.top, 1.0, 1.0),
      (square.right, square.top, -1.0, 1.0),
      (square.right, square.bottom, -1.0, -1.0),
      (square.left, square.bottom, 1.0, -1.0),
    ]) {
      corners
        ..moveTo(x, y + dy * arm)
        ..lineTo(x, y + dy * corner)
        ..arcToPoint(
          Offset(x + dx * corner, y),
          radius: Radius.circular(corner),
          clockwise: dx * dy > 0,
        )
        ..lineTo(x + dx * arm, y);
    }
    canvas.drawPath(
      corners,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SquarePainter old) => false;
}

/// How long typing rests before Type it reads the key at the address typed:
/// one with no port may have more of it to come.
const addressRests = Duration(milliseconds: 500);

/// Type it (design page 84, #phone-type), Can't scan?'s other half: the
/// address and the code as the PC shows them, then the key the server at
/// that address offers, its first eight characters, for you to match with
/// the PC's, and Pair at the screen's foot, which claims over a connection
/// that takes that key alone. An address with no port means Ruddr's own,
/// [wifiPort]. The key is read once typing rests on an address
/// ([addressRests]), or at once as you leave its field, the newest address
/// winning; Pair waits for it and the code's six letters.
///
/// What failed stands under the field it's about (the coordinator's answer
/// on A571): under Address, one that can't be one, as you leave it, and one
/// where nothing answers; under Code, one its PC refused. The key's box says
/// what's about the key, or about neither field.
///
/// Over the keyboard, the field you're in stays in sight with what failed
/// under it; where the room is too short for a field with its words and
/// Pair, as on a phone on its side, Pair comes after the fields as they
/// scroll.
class TypeItScreen extends HookConsumerWidget {
  const TypeItScreen({super.key});

  /// The room over Pair, and at its sides and under it.
  static const _overPair = 12.0;
  static const _atPair = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backend = ref.watch(backendProvider);
    final address = useTextEditingController();
    final code = useTextEditingController();
    final addressKeys = useFocusNode(debugLabel: 'Address');
    final codeKeys = useFocusNode(debugLabel: 'Code');
    useListenable(code);
    // The address its key was read at, and the key, or none when nothing
    // answered there.
    final read = useState<(String, int, String?)?>(null);
    // How many addresses were typed: the key read for the newest alone
    // shows, though an older one named the same address.
    final typed = useRef(0);
    // Waits for typing to rest on the newest address, whose key is then
    // read; none once it is.
    final rests = useRef<Timer?>(null);
    // Whether you left the address as one that can't be one.
    final noAddress = useState(false);
    final failed = useState<Object?>(null);
    final claiming = useState(false);
    void readKey() {
      rests.value?.cancel();
      rests.value = null;
      final at = _addressOf(address.text);
      if (at == null) return;
      final (host, port) = at;
      final reading = typed.value;
      // Read before anything waits: Type it may be gone once it's done.
      final network = ref.read(localNetworkProvider);
      final starts = ref.read(pairingStartsProvider);
      unawaited(() async {
        await network?.ask();
        await starts();
        final key = await backend.keyAt(host, port);
        if (!context.mounted || reading != typed.value) return;
        read.value = (host, port, key);
      }());
    }

    void addressChanged(String _) {
      typed.value++;
      failed.value = null;
      read.value = null;
      noAddress.value = false;
      rests.value?.cancel();
      rests.value = Timer(addressRests, readKey);
    }

    useEffect(
      () =>
          () => rests.value?.cancel(),
      const [],
    );
    useEffect(() {
      void leftAddress() {
        if (addressKeys.hasFocus) return;
        // Back takes its keys too, and nothing is read or said after it.
        if (ref.read(pairScreenProvider) != PairScreen.type) {
          return rests.value?.cancel();
        }
        if (rests.value != null) readKey();
        noAddress.value =
            address.text.trim().isNotEmpty && _addressOf(address.text) == null;
      }

      addressKeys.addListener(leftAddress);
      return () => addressKeys.removeListener(leftAddress);
    }, [addressKeys]);

    final letters = code.text.replaceAll(RegExp('[^A-Za-z0-9]'), '');
    final key = read.value?.$3;
    Future<void> claim() async {
      final (host, port, _) = read.value!;
      claiming.value = true;
      failed.value = null;
      try {
        await backend.pairOnWiFi(
          PairingQr(
            addresses: [host],
            port: port,
            code: letters.toUpperCase(),
            key: key!,
            name: '',
          ),
        );
        if (!context.mounted) return;
        ref.read(pairScreenProvider.notifier).leave();
      } catch (error) {
        if (!context.mounted) return;
        failed.value = error;
        claiming.value = false;
      }
    }

    // Why it isn't paired, under the field it's about, or in the key's box.
    String? underAddress, underCode, inBox;
    switch ((read.value, failed.value)) {
      case (null, _):
        underAddress = noAddress.value ? notAnAddressWords : null;
      case ((final host, _, null), _) || ((final host, _, _), NoWayIn()):
        underAddress = noAnswerWords(host);
      case (_, null):
        break;
      case ((final host, _, _), final error?):
        final words = pairingFailed(error, noWayIn: noAnswerWords(host));
        switch (error) {
          case CodeRefused() || HeldOff():
            underCode = words;
          default:
            inBox = words;
        }
    }
    final fields = [
      _TypedField(
        label: 'Address',
        field: address,
        keys: addressKeys,
        hint: 'As your PC shows it under Can\'t scan?',
        failed: underAddress,
        keyboard: TextInputType.url,
        onChanged: addressChanged,
      ),
      _TypedField(
        label: 'Code',
        field: code,
        keys: codeKeys,
        failed: underCode,
        spacing: .14,
        capitals: true,
        onChanged: (_) => failed.value = null,
      ),
      if (key != null) _KeyBox(offered: key, failed: inBox),
    ];
    // The same Pair at the foot and after the fields: a tap on it that lets
    // the keyboard go, and so brings it to the foot, still pairs.
    final pairKey = useMemoized(GlobalKey.new);
    final pair = InColumn(
      key: pairKey,
      around: _atPair,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _atPair,
          _overPair,
          _atPair,
          _atPair,
        ),
        child: Button(
          label: 'Pair',
          look: ButtonLook.primary,
          wide: true,
          onPressed: key != null && letters.length == 6 && !claiming.value
              ? () => unawaited(claim())
              : null,
        ),
      ),
    );
    final least =
        _overPair +
        TextSize.box(
          context,
          Button.wideHeight,
          fontSize: FontSizes.l,
          height: 1,
        ) +
        _atPair +
        _TypedField.leastOf(context);
    return ListScreen(
      title: 'Pair with your PC',
      detail: null,
      child: LayoutBuilder(
        builder: (context, room) {
          final short = room.maxHeight < least;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InColumn(
                        around: 16,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 16,
                            children: fields,
                          ),
                        ),
                      ),
                      if (short) pair,
                    ],
                  ),
                ),
              ),
              if (!short) pair,
            ],
          );
        },
      ),
    );
  }

  /// An address as you type it: its host, an IPv6 one in brackets, then its
  /// port if it has one.
  static final _typedAddress = RegExp(
    r'^(?:\[([0-9A-Fa-f:.]+)\]|([A-Za-z0-9._-]+))(?::([0-9]{1,5}))?$',
  );

  /// One of a name's parts, between its dots.
  static final _namePart = RegExp(
    r'^[A-Za-z0-9_](?:[A-Za-z0-9_-]*[A-Za-z0-9_])?$',
  );

  /// The host and port [typed] names, as `192.168.1.23:8744`, or as
  /// `192.168.1.23`, on Ruddr's own port, [wifiPort] (A571); none where it
  /// can't be an address: figures and dots that aren't four of 0 to 255, or
  /// what is no name either.
  static (String, int)? _addressOf(String typed) {
    final parts = _typedAddress.firstMatch(typed.trim());
    if (parts == null) return null;
    final port = switch (parts[3]) {
      final typed? => int.parse(typed),
      null => wifiPort,
    };
    if (port < 1 || port > 65535) return null;
    if (parts[1] case final inside?) {
      return InternetAddress.tryParse(inside)?.type == InternetAddressType.IPv6
          ? (inside, port)
          : null;
    }
    final host = parts[2]!;
    final named = host.split('.');
    final isOne = named.every((part) => int.tryParse(part) != null)
        ? InternetAddress.tryParse(host) != null
        : named.every(_namePart.hasMatch);
    return isOne ? (host.toLowerCase(), port) : null;
  }
}

/// One of Type it's fields (`.nw-fld`): its [label], the box you type in,
/// in the mono font, its letters [spacing] apart, in [capitals] when told,
/// and under it its [hint], or in its place, in the warning's colour, why
/// what's in it [failed] (A571). While you're in it, the box and what
/// failed stay in sight together.
class _TypedField extends HookWidget {
  const _TypedField({
    required this.label,
    required this.field,
    required this.keys,
    required this.onChanged,
    this.hint,
    this.failed,
    this.keyboard,
    this.spacing = 0,
    this.capitals = false,
  });

  final String label;
  final TextEditingController field;

  /// Whether it has the keys, as its box asks.
  final FocusNode keys;
  final ValueChanged<String> onChanged;
  final String? hint;
  final String? failed;
  final TextInputType? keyboard;
  final double spacing;
  final bool capitals;

  /// Its box's height (`.nw-fld > b`).
  static const _height = 46.0;

  /// How far its words stand over its box and under it, and their size.
  static const _apart = 6.0;
  static const _under = FontSizes.s;

  /// The least room it needs to show its box with what failed under it, two
  /// lines of it.
  static double leastOf(BuildContext context) =>
      _height + _apart + 2 * TextSize.line(context, _under);

  /// A [tap] outside it lets its keys go, but one on the bar over the
  /// fields: its ← leaves Type it whole, so nothing more is read or said of
  /// what's typed (A571).
  static void _tappedOutside(BuildContext context, PointerDownEvent tap) {
    final fields =
        Scrollable.of(context).context.findRenderObject()! as RenderBox;
    if (fields.globalToLocal(tap.position).dy < 0) return;
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    useListenable(keys);
    final failed = this.failed;
    final under = failed ?? hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _apart,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: palette.ink3),
          ),
        ),
        KeptInSight(
          kept: keys.hasFocus && failed != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: _height,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: palette.well,
                  borderRadius: BorderRadius.circular(Radii.card),
                ),
                child: LabeledField(
                  label: label,
                  child: Material(
                    type: MaterialType.transparency,
                    child: FieldDrag(
                      child: TextField(
                        controller: field,
                        focusNode: keys,
                        maxLines: 1,
                        selectionWidthStyle: BoxWidthStyle.tight,
                        contextMenuBuilder: fieldMenu,
                        autocorrect: false,
                        enableSuggestions: false,
                        keyboardType: keyboard,
                        textCapitalization: capitals
                            ? TextCapitalization.characters
                            : TextCapitalization.none,
                        onChanged: onChanged,
                        onTapOutside: (tap) => _tappedOutside(context, tap),
                        cursorColor: palette.ink,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          letterSpacing: spacing * 16,
                          height: 1.2,
                          color: palette.ink,
                        ),
                        decoration: const InputDecoration(
                          isCollapsed: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // What failed takes the hint's place, or opens under the box.
              Fold(
                child: under == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: _apart),
                        child: GlideSize(
                          alignment: Alignment.topLeft,
                          child: CrossFade(
                            alignment: Alignment.topLeft,
                            child: Text(
                              under,
                              key: ValueKey(under),
                              style: TextStyle(
                                fontSize: _under,
                                color: failed == null
                                    ? palette.ink3
                                    : palette.levelWarn,
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The key Type it found at the address (`.nw-keychk`): "Its key is" its
/// first eight characters, and under them to pair only if your PC shows the
/// same; or, where it [failed], why, in the warning's colour.
class _KeyBox extends StatelessWidget {
  const _KeyBox({required this.offered, required this.failed});

  /// The key the address offered, in hex.
  final String offered;

  final String? failed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final failed = this.failed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: palette.line2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Glyph(
              failed == null ? Glyphs.lock : Glyphs.alert,
              size: 16,
              color: failed == null ? palette.ink3 : palette.levelWarn,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text.rich(
                  TextSpan(
                    text: 'Its key is ',
                    children: [
                      TextSpan(
                        text: keyWords(offered),
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: FontSizes.l,
                          fontWeight: FontWeight.w600,
                          letterSpacing: .06 * FontSizes.l,
                          color: palette.ink,
                        ),
                      ),
                    ],
                  ),
                  style: TextStyle(fontSize: 14, color: palette.ink2),
                ),
                Text(
                  failed ??
                      'Pair only if your PC shows the same key under Can\'t '
                          'scan?',
                  style: TextStyle(
                    fontSize: failed == null ? 12.5 : 14,
                    color: failed == null ? palette.ink3 : palette.levelWarn,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Home's foot on a phone paired on the Wi-Fi whose PC none of its ways in
/// reaches (design page 84, #phone-moved; phone-net/p3 A): where it looked,
/// as "Studio-PC isn't at 192.168.1.23", and Scan again, which opens the
/// camera, to pair as the first time did, its ways in replacing the old.
class PcMovedFoot extends ConsumerWidget {
  const PcMovedFoot({super.key, required this.name, required this.address});

  /// What the phone calls the PC.
  final String name;

  /// Its Wi-Fi's way in, the first it tried.
  final String address;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PhoneFootWords(
    words: notAtWords(name, address),
    glyph: Glyphs.alert,
    action: PhoneFootAction(
      label: 'Scan again',
      onTap: () => ref.read(pairScreenProvider.notifier).scan(),
    ),
  );
}
