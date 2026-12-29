import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/phone_pairing.dart';
import '../shell/message_text.dart' show launchLinkProvider;
import '../shell/out_of_reach.dart' show PhoneFootAction, PhoneFootWords;
import '../shell/pair_phone.dart' show keyWords;
import '../shell/pairing_state.dart' show pairedPcProvider;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/own_menu.dart';
import '../widgets/touch_target.dart';
import 'app_bar.dart' show PhoneAppBar;
import 'local_network.dart';
import 'page_screen.dart' show ListScreen;
import 'phone_page.dart' show PhoneRoute;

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
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while opening Ruddr's privacy page"),
      ),
    );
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

/// The phone's camera, reading QR codes (A315): Scan's view, which the
/// tests stand a still one in for.
abstract interface class QrScanner {
  /// The camera's view, filling its place, telling [onRead] the words of
  /// each QR it reads, as often as it reads one.
  Widget view({required ValueChanged<String> onRead});
}

/// The phone's camera, through mobile_scanner.
final qrScannerProvider = Provider<QrScanner>((ref) => const CameraScanner());

/// [QrScanner] through mobile_scanner: QR codes alone, the camera's view
/// covering its place.
final class CameraScanner implements QrScanner {
  const CameraScanner();

  @override
  Widget view({required ValueChanged<String> onRead}) =>
      _CameraView(onRead: onRead);
}

class _CameraView extends HookWidget {
  const _CameraView({required this.onRead});

  final ValueChanged<String> onRead;

  @override
  Widget build(BuildContext context) {
    final controller = useMemoized(
      () => MobileScannerController(formats: const [BarcodeFormat.qrCode]),
    );
    useEffect(
      () =>
          () => unawaited(controller.dispose()),
      [controller],
    );
    return MobileScanner(
      controller: controller,
      onDetect: (capture) {
        for (final code in capture.barcodes) {
          if (code.rawValue case final words?) onRead(words);
        }
      },
      // A camera it may not open, or that fails, stays dark: Type it is
      // under it.
      errorBuilder: (context, error) => const SizedBox.expand(),
    );
  }
}

/// What a pairing that failed says, in the words its screen gives it
/// (the coordinator's answer on A315, 1): none of the PC's ways in
/// answered, with [noWayIn]'s; another key answered; the server refused
/// the code, in its own words; or another server than the QR's answered
/// (A331). Anything else is as none answering.
String pairingFailed(Object error, {required String noWayIn}) =>
    switch (error) {
      KeyChanged() => keyChangedWords,
      Refused(:final reason) => reason,
      NotFromThisPc() => notFromThisPcWords,
      _ => noWayIn,
    };

/// What a pairing says when its PC answers with another key (A315).
const keyChangedWords = 'Its key changed. Check the address on your PC.';

/// What a pairing says when the server that answers its claim names
/// another EndpointId than its QR's (anywhere.md, *How the two meet*;
/// A331).
const notFromThisPcWords = "This code didn't come from this PC.";

/// What Scan and the moved foot say when none of a PC's ways in answers:
/// [name] isn't at its Wi-Fi's [address] (design page 84, #phone-moved).
String notAtWords(String name, String address) => "$name isn't at $address";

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
        Text(
          'Pair with your PC',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: palette.ink,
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
/// it claims, the line under the square says so; a pairing that failed
/// says why there, and the camera reads on, so that the next code pairs,
/// though not the same one again. Type it instead stands at its foot.
class ScanScreen extends HookConsumerWidget {
  const ScanScreen({super.key});

  /// The camera's ground, the same in either theme (`.nw-cam`).
  static const ground = Color(0xFF0D0F12);

  /// What's said over it.
  static const _words = Color(0xFFF4F4F6);

  /// The square's side and its corners' (`.nw-sq`).
  static const _square = 260.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final backend = ref.watch(backendProvider);
    // The QR it pairs with now, and the last one that failed, with why.
    final pairing = useState<PairingQr?>(null);
    final failed = useState<(String, String)?>(null);
    Future<void> read(String words) async {
      if (pairing.value != null || failed.value?.$1 == words) return;
      final qr = PairingQr.read(words);
      if (qr == null) return;
      pairing.value = qr;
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
        failed.value = (
          words,
          pairingFailed(
            error,
            noWayIn: notAtWords(_nameOf(qr), qr.addresses.first),
          ),
        );
      } finally {
        if (context.mounted) pairing.value = null;
      }
    }

    final under = switch ((pairing.value, failed.value)) {
      (final qr?, _) => Text(
        'Pairing with ${_nameOf(qr)}…',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: FontSizes.l, color: _words),
      ),
      (null, (_, final why)) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          Glyph(Glyphs.alert, size: 16, color: palette.levelWarn),
          Flexible(
            child: Text(
              why,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: FontSizes.l, color: _words),
            ),
          ),
        ],
      ),
      (null, null) => Text(
        'Point at the code in Pair a phone',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: FontSizes.l,
          color: _words.withValues(alpha: .86),
        ),
      ),
    };
    return LayoutBuilder(
      builder: (context, room) {
        // The square stands where the drawing has it, or higher on a
        // shorter screen.
        final top = math.min(220.0, (room.maxHeight - _square) / 2);
        return Stack(
          fit: StackFit.expand,
          children: [
            ref.watch(qrScannerProvider).view(onRead: read),
            CustomPaint(
              painter: _SquarePainter(top: top, side: _square),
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
                title: const Text(
                  'Scan the code on your PC',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: _words,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: top + _square + 28,
              child: under,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 48,
              child: Center(
                child: _Words(
                  'Type it instead',
                  onTap: ref.read(pairScreenProvider.notifier).type,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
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

/// The square Scan points at its code with (`.nw-sq`): the camera
/// darkened around it, and its four corners in white.
class _SquarePainter extends CustomPainter {
  const _SquarePainter({required this.top, required this.side});

  final double top;
  final double side;

  static const _corner = 18.0;
  static const _arm = 44.0;

  @override
  void paint(Canvas canvas, Size size) {
    final square = Rect.fromLTWH((size.width - side) / 2, top, side, side);
    final round = RRect.fromRectAndRadius(
      square,
      const Radius.circular(_corner),
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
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
        ..moveTo(x, y + dy * _arm)
        ..lineTo(x, y + dy * _corner)
        ..arcToPoint(
          Offset(x + dx * _corner, y),
          radius: const Radius.circular(_corner),
          clockwise: dx * dy > 0,
        )
        ..lineTo(x + dx * _arm, y);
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
  bool shouldRepaint(_SquarePainter old) => old.top != top || old.side != side;
}

/// Type it (design page 84, #phone-type), Can't scan?'s other half: the
/// address and the code as the PC shows them, then the key the server at
/// that address offers, its first eight characters, for you to match with
/// the PC's, and Pair at the screen's foot, which claims over a connection
/// that takes that key alone. The key is read once the address has a host
/// and a port, the newest address winning; Pair waits for it and the
/// code's six letters. What failed says so in the key's box (the
/// coordinator's answer on A315, 1 to 3).
class TypeItScreen extends HookConsumerWidget {
  const TypeItScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backend = ref.watch(backendProvider);
    final address = useTextEditingController();
    final code = useTextEditingController();
    useListenable(code);
    // The address its key was read at, and the key, or none when nothing
    // answered there.
    final read = useState<(String, int, String?)?>(null);
    // How many addresses were typed: the key read for the newest alone
    // shows, though an older one named the same address.
    final typed = useRef(0);
    final failed = useState<String?>(null);
    final claiming = useState(false);
    void addressChanged(String words) {
      final reading = ++typed.value;
      failed.value = null;
      read.value = null;
      final at = _addressOf(words);
      if (at == null) return;
      final (host, port) = at;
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

    final letters = code.text.replaceAll(RegExp('[^A-Za-z0-9]'), '');
    final key = read.value?.$3;
    Future<void> pair() async {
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
        failed.value = pairingFailed(error, noWayIn: _nothingAt(host, port));
      } finally {
        if (context.mounted) claiming.value = false;
      }
    }

    final box = switch (read.value) {
      (_, _, final key?) => _KeyBox(offered: key, failed: failed.value),
      (final host, final port, null) => _KeyBox(
        offered: null,
        failed: _nothingAt(host, port),
      ),
      null => null,
    };
    return ListScreen(
      title: 'Pair with your PC',
      detail: null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  _TypedField(
                    label: 'Address',
                    field: address,
                    hint: 'As your PC shows it under Can\'t scan?',
                    keyboard: TextInputType.url,
                    onChanged: addressChanged,
                  ),
                  _TypedField(
                    label: 'Code',
                    field: code,
                    spacing: .14,
                    capitals: true,
                    onChanged: (_) => failed.value = null,
                  ),
                  ?box,
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Button(
              label: 'Pair',
              look: ButtonLook.primary,
              wide: true,
              onPressed: key != null && letters.length == 6 && !claiming.value
                  ? () => unawaited(pair())
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  /// What Type it says when nothing answers at [host] on [port].
  static String _nothingAt(String host, int port) =>
      'Nothing answers at $host:$port';

  /// The host and port [typed] names, as `192.168.1.23:8744`: none while it
  /// lacks either.
  static (String, int)? _addressOf(String typed) {
    final uri = Uri.tryParse('https://${typed.trim()}');
    if (uri == null || uri.host.isEmpty || !uri.hasPort) return null;
    if (uri.port < 1 || uri.port > 65535) return null;
    return (uri.host, uri.port);
  }
}

/// One of Type it's fields (`.nw-fld`): its [label], the box you type in,
/// in the mono font, its letters [spacing] apart, in [capitals] when told,
/// and a [hint] under it.
class _TypedField extends StatelessWidget {
  const _TypedField({
    required this.label,
    required this.field,
    required this.onChanged,
    this.hint,
    this.keyboard,
    this.spacing = 0,
    this.capitals = false,
  });

  final String label;
  final TextEditingController field;
  final ValueChanged<String> onChanged;
  final String? hint;
  final TextInputType? keyboard;
  final double spacing;
  final bool capitals;

  /// Its box's height (`.nw-fld > b`).
  static const _height = 46.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hint = this.hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: palette.ink3)),
        Container(
          height: _height,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: palette.well,
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: TextField(
              controller: field,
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
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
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
        if (hint != null)
          Text(hint, style: TextStyle(fontSize: 12.5, color: palette.ink3)),
      ],
    );
  }
}

/// The key Type it found at the address (`.nw-keychk`): "Its key is" its
/// first eight characters, and under them to pair only if your PC shows the
/// same; or, where it [failed], why, in the warning's colour.
class _KeyBox extends StatelessWidget {
  const _KeyBox({required this.offered, required this.failed});

  /// The key the address offered, in hex; none when nothing answered.
  final String? offered;

  final String? failed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final key = offered;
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
                if (key != null)
                  Text.rich(
                    TextSpan(
                      text: 'Its key is ',
                      children: [
                        TextSpan(
                          text: keyWords(key),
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
