import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/dashed_line.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/view_swap.dart';
import 'pair_phone.dart';
import 'wifi_firewall.dart';
import 'wifi_forward.dart';

// Pair a phone, before Windows lets your phone reach Ruddr (A310; design page
// 84, #desk-allow and #desk-blocked; phone.md, *On your own Wi-Fi*).

/// Pair a phone's panel as Windows' firewall lets it be: on Windows, the
/// first time, Ruddr asks before Windows does ([WifiAsk]), and told no, it
/// says how to undo it ([WifiBlocked]); once Windows lets the app answer
/// on your Wi-Fi, and off Windows, [ready], the code. In a package of
/// Windows' own, which holds the firewall's rule, nothing asks, and it opens
/// on the code (A410). It opens on how the forwarding last stood, reads
/// Windows' rules afresh, and turns only when they differ (the coordinator
/// on A310, 2), what comes cross-fading in as the panel glides to its height
/// (motion.md).
class WifiRelayGate extends HookConsumerWidget {
  const WifiRelayGate({super.key, required this.onClose, required this.ready});

  /// What closes the panel: Not now, Close.
  final VoidCallback onClose;

  /// The panel once Windows lets the app answer: its code.
  final WidgetBuilder ready;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forward = ref.watch(wifiForwardProvider);
    if (forward == null) return ready(context);
    return _Gate(forward: forward, onClose: onClose, ready: ready);
  }
}

class _Gate extends HookWidget {
  const _Gate({
    required this.forward,
    required this.onClose,
    required this.ready,
  });

  final WifiForward forward;
  final VoidCallback onClose;
  final WidgetBuilder ready;

  @override
  Widget build(BuildContext context) {
    useEffect(() {
      unawaited(forward.refresh());
      return null;
    }, [forward]);
    final state = useValueListenable(forward.state);
    return ViewSwap(
      rise: 0,
      expand: false,
      child: switch (_faceOf(state, packaged: forward.packaged)) {
        _Face.ask => WifiAsk(
          key: const ValueKey(_Face.ask),
          onNotNow: onClose,
          onAllow: () => unawaited(forward.allow()),
        ),
        _Face.blocked => WifiBlocked(
          key: const ValueKey(_Face.blocked),
          public: state.last?.public ?? false,
          onClose: onClose,
          onTryAgain: () => unawaited(forward.tryAgain()),
        ),
        _Face.ready => KeyedSubtree(
          key: const ValueKey(_Face.ready),
          child: ready(context),
        ),
      },
    );
  }

  /// The ask before Allow, while Windows asks, and once its rules went;
  /// the steps while they block; else the code, the last read allowing it
  /// or none read yet. In a package, never the ask: with its rule gone,
  /// Windows keeps the phone out as one that blocks does.
  static _Face _faceOf(WifiForwardState state, {required bool packaged}) {
    if (!packaged && (!state.allowed || state.waiting)) return _Face.ask;
    return switch (state.last?.let) {
      WifiLet.unasked => packaged ? _Face.blocked : _Face.ask,
      WifiLet.blocked => _Face.blocked,
      WifiLet.allowed || null => _Face.ready,
    };
  }
}

enum _Face { ask, blocked, ready }

/// Ruddr's ask before Windows' (design page 84, #desk-allow; phone-net/p2
/// A): the shield beside its title and the owner's words, then Not now and
/// Allow, which brings Windows' own ask, once, as the administrator.
class WifiAsk extends StatelessWidget {
  const WifiAsk({super.key, required this.onNotNow, required this.onAllow});

  final VoidCallback onNotNow;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return PairPanelFrame(
      body: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.well,
                borderRadius: BorderRadius.circular(Radii.control(34)),
              ),
              child: Glyph(Glyphs.shield, color: palette.ink2),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  const PairPanelTitle('Let your phone reach Ruddr'),
                  Text(
                    "Ruddr's app forwards your phone's connection on this "
                    'Wi-Fi to the Ruddr server in WSL. This request requires '
                    "approval as the PC's administrator.",
                    style: TextStyle(color: palette.ink3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
      foot: PairPanelFoot(
        buttons: [
          Button(
            label: 'Not now',
            look: ButtonLook.ghost,
            small: true,
            onPressed: onNotNow,
          ),
          Button(
            label: 'Allow',
            glyph: Glyphs.shield,
            look: ButtonLook.primary,
            small: true,
            onPressed: onAllow,
          ),
        ],
      ),
    );
  }
}

/// Windows told no (design page 84, #desk-blocked): it keeps saying no by
/// itself, so the panel says how to undo it in Windows Security, with a
/// line of its own for a Wi-Fi marked [public], only when that's what keeps
/// the phone out; then Close and Try again, which asks again.
class WifiBlocked extends StatelessWidget {
  const WifiBlocked({
    super.key,
    required this.public,
    required this.onClose,
    required this.onTryAgain,
  });

  final bool public;
  final VoidCallback onClose;
  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const bold = TextStyle(fontWeight: FontWeight.w700);
    return PairPanelFrame(
      body: [
        const PairPanelTitle('Windows blocked Ruddr on your Wi-Fi'),
        const SizedBox(height: 2),
        Text(
          "Your phone can't reach this PC until Windows lets Ruddr through its "
          'firewall.',
          style: TextStyle(color: palette.ink3),
        ),
        const SizedBox(height: 12),
        _Step(
          number: 1,
          words: const TextSpan(
            children: [
              TextSpan(text: 'In Windows Security, open '),
              TextSpan(text: 'Firewall & network protection', style: bold),
              TextSpan(text: ', then '),
              TextSpan(text: 'Allow an app through firewall', style: bold),
              TextSpan(text: '.'),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const _Step(
          number: 2,
          words: TextSpan(
            children: [
              TextSpan(text: 'Find '),
              TextSpan(text: 'Ruddr', style: bold),
              TextSpan(text: ' and tick '),
              TextSpan(text: 'Private', style: bold),
              TextSpan(text: '.'),
            ],
          ),
        ),
        // The Public line opens in as a read finds the Wi-Fi's mark keeping
        // the phone out, and folds away as one finds it no more, while the
        // foot glides (motion.md).
        Fold(
          child: public
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 1,
                      child: CustomPaint(
                        painter: DashedLine(
                          color: palette.line,
                          ratio: MediaQuery.devicePixelRatioOf(context),
                          width: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Glyph(Glyphs.alert, color: palette.levelWarn),
                        ),
                        Expanded(
                          child: Text.rich(
                            const TextSpan(
                              children: [
                                TextSpan(text: 'Your Wi-Fi is marked '),
                                TextSpan(text: 'Public', style: bold),
                                TextSpan(
                                  text:
                                      ', which keeps your phone out too: mark it '
                                      'Private in Settings, Network & internet.',
                                ),
                              ],
                            ),
                            style: TextStyle(color: palette.ink),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : null,
        ),
      ],
      foot: PairPanelFoot(
        buttons: [
          Button(
            label: 'Close',
            look: ButtonLook.ghost,
            small: true,
            onPressed: onClose,
          ),
          Button(label: 'Try again', small: true, onPressed: onTryAgain),
        ],
      ),
    );
  }
}

/// A numbered step (the page's `.nw-steps li`): its number in a well's
/// round, 6 from its words.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.words});

  final int number;
  final TextSpan words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.well,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: TextStyle(fontSize: FontSizes.xs, color: palette.ink2),
          ),
        ),
        Expanded(child: Text.rich(words)),
      ],
    );
  }
}
