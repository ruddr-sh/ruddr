import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/phone_pairing.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/ask_once.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/row_ground.dart';
import '../widgets/shown_fade.dart';
import '../widgets/whole_pixels.dart';
import 'pc_press.dart';
import 'time.dart';

/// The phones paired with this PC, as Pair a phone's panel lists them while
/// it's open ([PairedPhone.listed]); loading until the server first tells
/// them, as one from before S574 never does.
final pairedPhonesProvider = StreamProvider.autoDispose<List<PairedPhone>>(
  (ref) => ref.watch(backendProvider).pairedPhones().map(PairedPhone.listed),
);

/// The phones that can reach this PC, under Pair a phone's code (S574;
/// phone.md, *On your own Wi-Fi*; design page 102, 1 to 4): under a line,
/// Paired, then each by its model, here now or when it was last here, those
/// here now first, then the latest here. With none, nothing. Those there as
/// the panel opens show with it; the list folds open as the first pairs, and
/// away as the last goes, and a phone that goes folds away in place.
class PairedPhones extends ConsumerWidget {
  const PairedPhones({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phones = ref.watch(pairedPhonesProvider).value;
    if (phones == null) return const SizedBox.shrink();
    return Fold(
      cutsOpen: false,
      child: phones.isEmpty
          ? null
          : Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                border: PixelBorder.of(
                  context,
                  top: BorderSide(color: palette.line),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 3,
                children: [
                  Text(
                    'Paired',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
                  GlideColumn(
                    children: [
                      for (final phone in phones)
                        _Phone(key: ValueKey(phone.id), phone: phone),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

/// [phone]'s row (`.up-row`): its name, and at its end that it's here now or
/// when it was last here, nothing for one that hasn't been since the server
/// keeps it. Resting on it shows its ground and its Unpair, the icon that
/// removes a subscription in Providers, which asks once, in place
/// ([AskOnce]); both stay while its question is open.
class _Phone extends HookConsumerWidget {
  const _Phone({super.key, required this.phone});

  final PairedPhone phone;

  static const _height = 30.0;

  /// How far past its ends its ground reaches.
  static const _groundOut = 8.0;

  /// How far past its end its icon stands, so that the trash itself stands
  /// near where the panel's other parts end.
  static const _iconOut = 4.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final resting = useState(false);
    final asking = useState(false);
    final lit = resting.value || asking.value;
    final last = phone.here ? null : phone.lastHere;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => last == null ? null : lineTimeLabelChanges(last, now),
    );
    final label = 'Unpair ${phone.name}';
    return MouseRegion(
      onEnter: (_) => resting.value = true,
      onExit: (_) => resting.value = false,
      child: RowGround(
        on: lit,
        out: _groundOut,
        child: SizedBox(
          height: _height,
          child: Row(
            spacing: 8,
            children: [
              Glyph(Glyphs.phone, size: 14, color: palette.ink3),
              Expanded(
                child: Text(
                  phone.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: FontSizes.m, color: palette.ink),
                ),
              ),
              Transform.translate(
                offset: const Offset(_iconOut, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (hereWords(phone, now, hours) case final words?)
                      Text(
                        words,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: phone.here ? palette.levelOk : palette.ink3,
                        ),
                      ),
                    AskOnce(
                      title: '$label?',
                      words: "It can't reach Ruddr until it scans a new code.",
                      yes: 'Unpair',
                      onYes: () {
                        final press = ref.read(pcPressProvider);
                        if (press.why case final why?) return why;
                        unawaited(
                          ref
                              .read(backendProvider)
                              .unpairPhone(phone.id)
                              .catchError(
                                (Object error, StackTrace stack) =>
                                    press.failed(
                                      error,
                                      stack,
                                      'while unpairing a phone',
                                    ),
                              ),
                        );
                        return null;
                      },
                      onOpen: (open) => asking.value = open,
                      anchor: (context, ask) => ShownFade(
                        shown: lit,
                        rest: IconButtonAtRest(label: label, onPressed: ask),
                        child: IconButtonGhost(
                          glyph: Glyphs.trash,
                          label: label,
                          onPressed: ask,
                        ),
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

/// Whether [phone] is here now, or when it was last here, at [now]: its
/// time that day, and its date before that; none for one that hasn't been
/// here since the server keeps it.
String? hereWords(PairedPhone phone, DateTime now, Hours hours) =>
    switch (phone) {
      PairedPhone(here: true) => 'here now',
      PairedPhone(:final lastHere?) =>
        'last here ${lineTimeLabel(lastHere, now, hours)}',
      _ => null,
    };
