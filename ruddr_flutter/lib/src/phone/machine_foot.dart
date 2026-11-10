import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/machine.dart';
import '../shell/machine_panel.dart';
import '../shell/machine_state.dart';
import '../shell/status_bar.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/whole_pixels.dart';

/// The machine at Home's foot (the shell page's home, its pin 4; shell.md,
/// *The status bar*): the status bar's line, shorter, under a rule, in its
/// order. Each vendor's week left behind its own mark, then CPU, RAM and
/// Disk as icons with how much is in use, plain, and – for a figure the
/// server doesn't have.
/// A tap opens the Machine panel as a sheet, where the resets and the
/// models' own windows are.
class MachineFoot extends ConsumerWidget {
  const MachineFoot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final machine = ref.watch(machineProvider).value ?? const Machine();
    final figures = [
      for (final vendor in vendors)
        (markOf(vendor), vendor.label, leftOf(weekOf(machine, vendor))),
      null,
      (Glyphs.cpu, 'CPU', cpuOf(machine)),
      (Glyphs.ram, 'RAM', ramOf(machine)),
      (Glyphs.disk, 'Disk', diskOf(machine)),
    ];
    return Popover(
      anchor: (context, toggle) => Semantics(
        button: true,
        label: 'Machine',
        value: [
          for (final figure in figures)
            if (figure case (_, final name, final figure))
              '$name ${figure.label}',
        ].join(', '),
        onTap: toggle,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              border: PixelBorder.of(
                context,
                top: BorderSide(color: palette.line),
              ),
            ),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(Radii.card),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final figure in figures)
                    switch (figure) {
                      (final glyph, _, final figure) => Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 5,
                        children: [
                          Glyph(glyph, size: 14, color: palette.ink3),
                          Text(
                            figure.label,
                            style: TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              height: 1,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: palette.ink2,
                            ),
                          ),
                        ],
                      ),
                      null => SizedBox(
                        width: 1,
                        height: 14,
                        child: ColoredBox(color: palette.line2),
                      ),
                    },
                ],
              ),
            ),
          ),
        ),
      ),
      panel: (context, close) => MachinePanel(onClose: close),
    );
  }
}
