import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:qr/qr.dart';

import '../backend/backend.dart';
import '../model/phone_pairing.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/turning.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'account.dart' show accountMenuAsksProvider, accountProvider, offerOf;
import 'chat_name.dart' show NameField, NameFieldLook, foldedName;
import 'machine_state.dart' show machineCalledProvider, machineProvider;
import 'menu_toast.dart';
import 'on_its_way.dart' show secondsLeft, secondsLeftChange;
import 'out_of_reach.dart' show serverHereProvider;
import 'paired_phones.dart';
import 'pc_network.dart';
import 'time.dart';
import 'wifi_forward.dart' show wifiForwardProvider;
import 'wifi_relay_gate.dart';

/// What Pair a phone shows while it's open (phone.md, *On your own Wi-Fi*;
/// design page 84, #desk-qr-side): the QR of the code the server gave last,
/// which carries this PC's ways in as it reads them as the code comes, and
/// when that code ends, or that this PC has none, with [noWayIn]; this
/// machine's name from the first of either; then the phone that paired, or why
/// the server refused.
typedef PairPhoneShown = ({
  String? name,
  PairingQr? qr,
  DateTime? endsAt,
  bool noWayIn,
  PhonePaired? paired,
  String? refused,
});

/// Pair a phone's pairing while its panel shows: opened as it opens, so
/// that each opening makes a new code, and ended as the panel starts to
/// go, which ends the code it showed (rule 6; [PairPhone.end]).
final pairPhoneProvider =
    NotifierProvider.autoDispose<PairPhone, PairPhoneShown>(PairPhone.new);

class PairPhone extends Notifier<PairPhoneShown> {
  /// The code the server gave last, which the QR carries once the machine's
  /// name is known with it.
  PairingOffer? _offer;

  /// The pairing it hears, until it ends.
  StreamSubscription<PhonePairing>? _heard;

  /// This PC's ways in as they were when it last showed, and those of them the
  /// code carries: on Windows, those Ruddr's app listens on. Both are read
  /// again every [_lookEvery] while the panel shows, so that no code leads
  /// nowhere (A634). None before it showed.
  ({List<String> all, List<String> carried})? _ways;
  Timer? _looking;
  static const _lookEvery = Duration(seconds: 2);

  /// Whether a look waits for Ruddr's app to listen.
  var _asking = false;

  @override
  PairPhoneShown build() {
    final backend = ref.watch(backendProvider);
    final network = ref.watch(pcNetworkProvider);
    // The name the QR carries is the machine's, as its info tells it, and
    // as a rename changes it, which the code shown takes: no QR goes
    // without it, as a phone keeps the name it carries.
    final named = machineProvider.select((machine) => machine.value?.name);
    final forward = ref.watch(wifiForwardProvider);
    ({List<String> all, List<String> carried}) ways() {
      final all = network == null ? const <String>[] : waysIn(network.read());
      return (all: all, carried: forward?.listensOn(all) ?? all);
    }

    void show() {
      final offer = _offer;
      final name = ref.read(named);
      if (offer == null || name == null) return;
      final (:all, :carried) = _ways = ways();
      final code = carried.isNotEmpty;
      state = (
        name: name,
        qr: code ? PairingQr.of(offer, addresses: carried, name: name) : null,
        endsAt: code ? offer.endsAt : null,
        noWayIn: all.isEmpty,
        paired: null,
        refused: null,
      );
    }

    void showAnew() {
      if (state.paired == null && state.refused == null) show();
    }

    // Shows the ways in as they are now, if they moved. One Ruddr's Windows
    // app doesn't listen on yet, it's asked for, and the code waits until it
    // does.
    Future<void> look() async {
      if (_offer == null || _asking) return;
      final was = _ways;
      void showMoved() {
        final now = ways();
        if (!listEquals(now.all, _ways?.all) ||
            !listEquals(now.carried, _ways?.carried)) {
          showAnew();
        }
      }

      showMoved();
      final (:all, :carried) = ways();
      if (forward == null || carried.length == all.length) return;
      _asking = true;
      try {
        await forward.listenNow();
      } finally {
        _asking = false;
      }
      if (_looking == null) return;
      showMoved();
      // Windows' rules are the new network's.
      if (was != null && !listEquals(was.all, all)) forward.refresh().ignore();
    }

    ref.listen(named, (_, _) {
      showAnew();
      look().ignore();
    });
    _looking = Timer.periodic(_lookEvery, (_) => look().ignore());
    _heard = backend.pairPhone().listen(
      (heard) {
        switch (heard) {
          case PairingOffer():
            _offer = heard;
            show();
            look().ignore();
          case PhonePaired():
            state = (
              name: state.name,
              qr: state.qr,
              endsAt: state.endsAt,
              noWayIn: false,
              paired: heard,
              refused: null,
            );
        }
      },
      onError: (Object error, StackTrace stack) {
        if (error is Refused) {
          state = (
            name: state.name,
            qr: state.qr,
            endsAt: state.endsAt,
            noWayIn: false,
            paired: null,
            refused: switch (error) {
              RefusedOnPc() => error.on(ref.read(thisPcProvider)),
              _ => error.reason,
            },
          );
          return;
        }
        // The server out of reach, which the bar's foot says.
        _report(error, stack, 'while pairing a phone');
      },
    );
    ref.onDispose(end);
    return (
      name: null,
      qr: null,
      endsAt: null,
      noWayIn: false,
      paired: null,
      refused: null,
    );
  }

  /// Ends the pairing, and with it the code it shows, as Esc or Cancel
  /// starts the panel's going (rule 6): at once, not once it has gone
  /// (motion.md).
  void end() {
    _heard?.cancel().ignore();
    _heard = null;
    _looking?.cancel();
    _looking = null;
  }

  /// Renames this machine as you [typed] it, unless that's the name it has
  /// (the coordinator on A308, 4); an empty name gives it back its host's,
  /// as the server does (S448). The QR shown takes the name the machine's
  /// info then tells. Returns what its field shows meanwhile: the name
  /// typed, or for an empty one the name it has until then.
  String rename(String typed) {
    if (!ref.mounted) return typed;
    final name = state.name;
    if (name == null || typed == name) return typed;
    ref
        .read(backendProvider)
        .renameMachine(typed)
        .catchError(
          (Object error, StackTrace stack) =>
              _report(error, stack, 'while renaming this machine'),
        );
    return typed.isEmpty ? name : typed;
  }

  static void _report(Object error, StackTrace stack, String doing) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      );
}

/// What a sentence calls the machine your agents run on, wherever one names
/// it, as Pair a phone's words do (S573), the R's offer (A438) and an agent
/// that isn't on it (A652): this PC, or this Mac where Machine's head says
/// This Mac, on that machine itself; elsewhere its name, as Machine's head
/// there says it ([machineCalledProvider]).
final thisPcProvider = Provider<String>((ref) {
  final called = ref.watch(machineCalledProvider);
  if (!ref.watch(serverHereProvider)) return called;
  return called == 'This Mac' ? 'this Mac' : 'this PC';
});

/// What the toast says once a phone on [system] paired (#desk-paired).
String pairedHead(String? system) => switch (system) {
  final system? => 'Your $system phone is paired',
  null => 'Your phone is paired',
};

/// The words under it.
const pairedLine = 'It reaches Ruddr on this Wi-Fi.';

/// What stands in the QR's place while [thisPc] has no address a phone reaches
/// it at (A634): on no network of its own, or on a VPN's alone.
String noWayInWords(String thisPc) =>
    "${thisPc.replaceFirst('t', 'T')} isn't on a network your phone can "
    'reach. Connect it to your Wi-Fi.';

/// The wait beside the QR, with the time its code has left as
/// [secondsLeft] counts it, as `4:12`; with none before the first code.
String waitingFor(int? seconds) => switch (seconds) {
  final seconds? =>
    'Waiting for your phone · '
        '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}',
  null => 'Waiting for your phone',
};

/// [code], six letters, as Can't scan? shows it: in two threes, as
/// `KTF 4QX`.
String codeWords(String code) =>
    code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

/// [key], a SHA-256 in hex, as Can't scan? shows it: its first eight
/// characters in capitals, in two fours, as `3F9A C21E`.
String keyWords(String key) {
  final start = key.substring(0, key.length < 8 ? key.length : 8);
  final upper = start.toUpperCase();
  return upper.length == 8
      ? '${upper.substring(0, 4)} ${upper.substring(4)}'
      : upper;
}

/// Pair a phone's panel, risen from the R as its menu rises, wider for the
/// code (design page 84): what it shows, [PairPhoneCode], in its frame,
/// [PairPanelFrame], which a state of its own can stand in too.
class PairPhonePanel extends StatelessWidget {
  const PairPhonePanel({super.key, required this.onClose});

  /// What closes it: Esc, Cancel, a phone paired.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => WifiRelayGate(
    onClose: onClose,
    ready: (context) => PairPhoneCode(onClose: onClose),
  );
}

/// The frame of Pair a phone's panel (the page's `.nw-pair`): the surface,
/// [width] wide, its line around it, 14 over what it holds, 16 at its
/// sides and 12 under it, in the small type's second ink; its [body], its
/// [list] when it has one, then its [foot] ([PairPanelFoot]).
class PairPanelFrame extends StatelessWidget {
  const PairPanelFrame({
    super.key,
    required this.body,
    this.list,
    required this.foot,
  });

  final List<Widget> body;

  /// What scrolls once a short window has no room for all of it, its [body]
  /// and its [foot] staying where they are, from side to side, so that its
  /// rows' grounds reach past its words.
  final Widget? list;

  final Widget foot;

  static const _sides = EdgeInsets.symmetric(horizontal: 16);

  /// Its width, its line's inside it.
  static const width = 452.0;

  @override
  Widget build(BuildContext context) => SheetPanel(
    width: width,
    padding: const EdgeInsets.only(top: 14, bottom: 12),
    child: DefaultTextStyle.merge(
      style: TextStyle(fontSize: FontSizes.s, color: Palette.of(context).ink2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final part in body) Padding(padding: _sides, child: part),
          if (list case final list?)
            Flexible(
              child: GlideScrollView(padding: _sides, child: list),
            ),
          Padding(padding: _sides, child: foot),
        ],
      ),
    ),
  );
}

/// A title in Pair a phone's panel (the page's `.nw-pair h4`).
class PairPanelTitle extends StatelessWidget {
  const PairPanelTitle(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => RouteTitle(
    child: Text(
      words,
      style: TextStyle(
        fontSize: FontSizes.l,
        fontWeight: FontWeight.w600,
        color: Palette.of(context).ink,
      ),
    ),
  );
}

/// The foot of Pair a phone's panel (the page's `.nw-foot`): over its line,
/// 12 under what's above and 10 over what it holds, its [lead] at its start
/// when it has one, and its [buttons] at its end, each 8 from the next.
class PairPanelFoot extends StatelessWidget {
  const PairPanelFoot({super.key, this.lead, required this.buttons});

  final Widget? lead;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.only(top: 10),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Palette.of(context).line)),
    ),
    child: Row(
      spacing: 8,
      children: [
        Expanded(child: lead ?? const SizedBox.shrink()),
        ...buttons,
      ],
    ),
  );
}

/// What Pair a phone shows (design page 84, #desk-qr-side; phone-net/p4 A):
/// its title, 18 over the QR at its side, with Can't scan? under it, which
/// turns its square over to its words and back, the panel keeping its
/// height (#desk-qr-side-cant); beside it the lede, the machine's name,
/// which you can change, and the wait, counting the code's time down, a
/// fresh code coming by itself as each ends; where this PC has no address a
/// phone reaches, [noWayInWords] in the QR's place, and no wait, until it has
/// one, when the code comes by itself (A634); under both, the phones paired
/// with this PC ([PairedPhones]), which scroll once they're taller than the
/// window leaves them; at its foot, that the QR carries this PC's key, and
/// Cancel. Its code is made as it comes, and ended as it goes: Esc or Cancel
/// ends it. Once a phone paired, the panel goes, and a toast says so
/// (#desk-paired); a server that refuses says why in a toast instead.
class PairPhoneCode extends HookConsumerWidget {
  const PairPhoneCode({super.key, required this.onClose});

  final VoidCallback onClose;

  /// The side of the QR's square (`.nw-qp`'s `--q`).
  static const qrSide = 152.0;

  /// The owner's lede, beside the QR, on [thisPc] ([thisPcProvider]).
  static String _lede(String thisPc) =>
      'With your phone connected on the same Wi-Fi as $thisPc, open Ruddr '
      'and scan the QR code.';

  /// What its foot says of the QR, on [thisPc].
  static String _lock(String thisPc) =>
      "The QR code also carries $thisPc's key, which the phone checks";

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final thisPc = ref.watch(thisPcProvider);
    final shown = ref.watch(pairPhoneProvider);
    final pairing = ref.watch(pairPhoneProvider.notifier);
    ref.listen(pairPhoneProvider, (was, now) {
      final toast = ref.read(menuToastProvider.notifier);
      if (now.paired case final paired? when was?.paired == null) {
        // Without a plan, its Anywhere opens the R's menu on the offer
        // (A438; page 110, rule 7); read now, as the panel goes.
        final menu = ref.read(accountMenuAsksProvider);
        final offers = offerOf(ref.read(accountProvider).value) != null;
        onClose();
        toast.show(
          pairedHead(paired.system),
          glyph: Glyphs.check,
          line: pairedLine,
          action: offers ? (label: 'Anywhere', onTap: menu.ask) : null,
        );
      } else if (now.refused case final reason? when was?.refused == null) {
        onClose();
        toast.show(reason);
      }
    });
    final cantScan = useState(false);
    final qr = shown.qr;
    final words = cantScan.value && qr != null;
    final side = Column(
      children: [
        SizedBox.square(
          dimension: qrSide,
          // Each takes the whole square, as the QR's words turn it over.
          child: CrossFade(
            child: SizedBox.expand(
              key: ValueKey((words, shown.noWayIn)),
              child: shown.noWayIn
                  ? _NoWayIn(noWayInWords(thisPc))
                  : words
                  ? _Words(qr: qr)
                  : PairingQrCode(payload: qr?.payload),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Button(
            label: words ? 'Show the QR' : "Can't scan?",
            look: ButtonLook.ghost,
            small: true,
            onPressed: qr == null
                ? null
                : () => cantScan.value = !cantScan.value,
          ),
        ),
      ],
    );
    final beside = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(_lede(thisPc), style: TextStyle(color: palette.ink3)),
        _NameField(name: shown.name, onRename: pairing.rename),
        if (!shown.noWayIn) _Wait(endsAt: shown.endsAt),
      ],
    );
    return PairPanelFrame(
      body: [
        const PairPanelTitle('Pair a phone'),
        // 18 between its title and the QR (phone-net/p4 A).
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            SizedBox(width: qrSide, child: side),
            Expanded(child: beside),
          ],
        ),
      ],
      list: const PairedPhones(),
      foot: PairPanelFoot(
        lead: Row(
          spacing: 6,
          children: [
            Glyph(Glyphs.lock, size: 14, color: palette.ink3),
            Flexible(
              child: Text(
                _lock(thisPc),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
              ),
            ),
          ],
        ),
        buttons: [
          Button(
            label: 'Cancel',
            look: ButtonLook.ghost,
            small: true,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// A QR of [payload] (the page's `.nw-qr`): its modules near black on white
/// whatever the theme, as a phone's camera reads them best, 9 in from its
/// rounded edge, the line inside it; only its white before there's a code.
class PairingQrCode extends HookWidget {
  const PairingQrCode({super.key, required this.payload});

  final String? payload;

  /// Its ground and its modules, the page's in both themes.
  static const _ground = Color(0xFFFFFFFF);
  static const _modules = Color(0xFF111111);

  /// The room between its edge and its modules.
  static const _room = 9.0;

  /// Its corners.
  static const _corner = 8.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final payload = this.payload;
    final image = useMemoized(
      () => payload == null
          ? null
          : QrImage(
              QrCode.fromData(
                data: payload,
                errorCorrectLevel: QrErrorCorrectLevel.L,
              ),
            ),
      [payload],
    );
    return Semantics(
      image: true,
      label: image == null ? null : 'QR code',
      child: Container(
        padding: const EdgeInsets.all(_room),
        decoration: BoxDecoration(
          color: _ground,
          borderRadius: BorderRadius.circular(_corner),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_corner),
          border: PixelBorder.allOf(context, color: palette.line),
        ),
        child: image == null
            ? null
            : CustomPaint(size: Size.infinite, painter: _QrPainter(image)),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.image);

  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    final count = image.moduleCount;
    final module = size.shortestSide / count;
    final modules = Path();
    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        if (!image.isDark(row, column)) continue;
        modules.addRect(
          Rect.fromLTWH(column * module, row * module, module, module),
        );
      }
    }
    canvas.drawPath(
      modules,
      Paint()
        ..color = PairingQrCode._modules
        // Edge to edge, with no seam between two modules.
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.image != image;
}

/// The QR's square turned over (`.nw-flip`): this PC's first way in with
/// its port, the code, and the key's first eight characters, for a phone
/// that can't scan it, on the well.
class _Words extends StatelessWidget {
  const _Words({required this.qr});

  final PairingQr qr;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    Widget label(String words) => Text(
      words,
      style: TextStyle(fontSize: 10.5, height: 14 / 10.5, color: palette.ink3),
    );
    // What it says, in the mono font: 11.5 on lines of 16 but the code.
    TextStyle said({
      double size = 11.5,
      double line = 16,
      FontWeight weight = FontWeight.w500,
      double spacing = 0,
      Color? color,
    }) => TextStyle(
      fontFamily: Fonts.mono,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing * size,
      height: line / size,
      color: color ?? palette.ink,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(PairingQrCode._corner),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label('Address'),
          Text(
            [?qr.addresses.firstOrNull, '${qr.port}'].join(':'),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: said(),
          ),
          const SizedBox(height: 6),
          label('Code'),
          Text(
            codeWords(qr.code),
            style: said(
              size: 19,
              line: 24,
              weight: FontWeight.w600,
              spacing: .1,
            ),
          ),
          const SizedBox(height: 6),
          label('Key'),
          Text(
            keyWords(qr.key),
            style: said(spacing: .06, color: palette.ink2),
          ),
        ],
      ),
    );
  }
}

/// Why no code shows, in the QR's square, on the well its words turn over to.
class _NoWayIn extends StatelessWidget {
  const _NoWayIn(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(PairingQrCode._corner),
        ),
        child: Text(
          words,
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.ink2),
        ),
      ),
    );
  }
}

/// The machine's name (`.nw-name`): what the phone calls this PC, its own
/// at first ([name], none before the first code), in a field that stands
/// as one ([NameField], boxed). Enter keeps what you typed, and so does the
/// focus leaving it, as a click or a touch elsewhere does, and Esc leaves
/// the name as it was (the coordinator on A308, 4): [onRename] gives the
/// name it shows then.
class _NameField extends HookWidget {
  const _NameField({required this.name, required this.onRename});

  final String? name;
  final String Function(String typed) onRename;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final field = useTextEditingController(text: name ?? '');
    final focus = useFocusNode(debugLabel: 'Machine name');
    // The name as it comes, or as it changes, while you aren't in it.
    useEffect(() {
      if (name case final name? when !focus.hasFocus && field.text != name) {
        field.text = name;
      }
      return null;
    }, [name]);
    // The focus leaving keeps what you typed, its runs of whitespace one
    // space and trimmed, as a name's field does.
    final rename = useRef(onRename)..value = onRename;
    useEffect(() {
      void left() {
        if (!focus.hasFocus) {
          field.text = rename.value(foldedName(field.text));
        }
      }

      focus.addListener(left);
      return () => focus.removeListener(left);
    }, [focus]);
    final named = useRef(name)..value = name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(
          'Machine name',
          style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
        ),
        // Nothing to rename before the first code shows.
        IgnorePointer(
          ignoring: name == null,
          child: ExcludeFocus(
            excluding: name == null,
            child: NameField(
              field: field,
              focus: focus,
              look: NameFieldLook.boxed,
              autofocus: false,
              style: TextStyle(fontSize: FontSizes.m, color: palette.ink),
              onKeep: focus.unfocus,
              onLeave: () {
                field.text = named.value ?? '';
                focus.unfocus();
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// The wait (`.nw-wait`): the mark of what's under way turning, and the
/// time the code has left, to [endsAt], counting down each second.
class _Wait extends HookConsumerWidget {
  const _Wait({required this.endsAt});

  final DateTime? endsAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final endsAt = this.endsAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => secondsLeftChange(endsAt, now),
    );
    return Row(
      spacing: 8,
      children: [
        TurningRing(size: 12, ring: palette.line2, lead: palette.ink2),
        Flexible(
          child: Text(
            waitingFor(endsAt == null ? null : secondsLeft(endsAt, now)),
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
