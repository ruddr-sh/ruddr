import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../shell/changes_state.dart';
import '../shell/whats_new.dart';
import '../theme/palette.dart';
import 'app_bar.dart';

/// Changes on the phone (design page 13's phone, `.pscreen`): the whole
/// timeline as a screen, under its app bar with ← and its title, a node for
/// each build this device ran, the newest first, ending in Older builds as
/// you scroll while more lies below. It comes from What's new in Home's ⋮,
/// or rises from What's new's sheet, which goes once it has risen over it.
class ChangesScreen extends HookConsumerWidget {
  const ChangesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final nodes = ref.watch(changesAtStartProvider).nodes;
    final more = useState(false);
    final route = ModalRoute.of(context);
    // Once it has risen over What's new's sheet, the sheet goes.
    useEffect(() {
      final animation = route?.animation;
      final onRisen = ref.read(changesScreenProvider)?.onRisen;
      if (animation == null || onRisen == null) return null;
      var done = false;
      void risen(AnimationStatus status) {
        if (done || !status.isCompleted) return;
        done = true;
        onRisen();
      }

      animation.addStatusListener(risen);
      risen(animation.status);
      return () => animation.removeStatusListener(risen);
    }, [route]);
    bool heard(ScrollNotification notification) {
      more.value = notification.metrics.extentAfter > 0;
      return false;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PhoneAppBar(
          onBack: () => Navigator.of(context).maybePop(),
          title: Text(
            'Changes',
            maxLines: 1,
            // As `.ab-t b` sets a screen's title.
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
        ),
        Container(height: 1, color: palette.line),
        Expanded(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) {
              more.value = notification.metrics.extentAfter > 0;
              return false;
            },
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: heard,
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 14),
                child: ChangeTimeline(
                  nodes: nodes,
                  place: ChangesPlace.phoneScreen,
                  goesOn: more.value,
                ),
              ),
            ),
          ),
        ),
        if (more.value)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 16, 0),
            child: Row(
              children: [
                TimelineGoesOn(
                  label: 'Older builds as you scroll',
                  place: ChangesPlace.phoneScreen,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
