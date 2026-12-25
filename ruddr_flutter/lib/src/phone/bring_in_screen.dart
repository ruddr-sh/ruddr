import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shell/bring_in.dart';
import '../shell/bring_in_view.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/wheel_glide.dart';
import 'page_screen.dart';

/// Bring in on the phone (design page 17's phone, Bring in): your running
/// agents, each with its face, its name and its own Bring in, by
/// repository, those not running under each one's count as on the desktop,
/// Find in the app bar ([BringInFind]), Bring in all at the foot; the
/// agents start on your machine. Back leaves it, as Not now does; what is
/// coming in goes on.
class BringInScreen extends ConsumerWidget {
  const BringInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(bringInProvider);
    if (shown == null) return const SizedBox.shrink();
    final count = FoundCount.of(ref, shown);
    return ListScreen(
      title: 'Bring in',
      detail: count.line,
      find: const BringInFind(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FoundOrWait(
              // Over Bring in all while it shows; the app bar has its line.
              child: GlideScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                bars: count.toBring > 0 ? BarsAt.foot : BarsAt.none,
                child: const FoundList(),
              ),
            ),
          ),
          if (count.toBring > 0)
            Padding(
              // As drawn, well above the screen's foot.
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 64),
              child: Button(
                label: 'Bring in all ${count.toBring}',
                glyph: Glyphs.bringIn,
                look: ButtonLook.ink,
                wide: true,
                onPressed: ref.read(bringInProvider.notifier).bringInAll,
              ),
            ),
        ],
      ),
    );
  }
}
