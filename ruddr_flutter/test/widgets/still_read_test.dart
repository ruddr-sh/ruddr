import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';

import '../support/motion.dart';
import '../support/phone.dart';

// What you tapped of what you read keeps its top as it opens what it held,
// so that what comes shows under your finger, not over the view (A567).

/// A thread's view 200 tall, its lines 1 to 40 each 40 tall, but lines 11 to
/// 30, which [folded] keeps under a row of its own, `20 more`, until a tap
/// on it.
Widget _thread(ValueListenable<bool> folded, VoidCallback onMore) => Center(
  child: SizedBox(
    height: 200,
    child: ValueListenableBuilder<bool>(
      valueListenable: folded,
      builder: (context, folds, _) => FollowsFoot(
        entries: 40,
        child: GlideColumn(
          still: true,
          children: [
            for (var line = 1; line <= 40; line++)
              if (!folds || line <= 10 || line > 30)
                SizedBox(
                  key: ValueKey(line),
                  height: 40,
                  child: Text('Line $line'),
                )
              else if (line == 11)
                GestureDetector(
                  key: const ValueKey('more'),
                  onTap: onMore,
                  child: const SizedBox(height: 40, child: Text('20 more')),
                ),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    "Given a thread scrolled until its row of 20 more lines stands at the view's top, "
    'when you tap that row, '
    'then the first of those lines stands where the row stood.',
    (tester) async {
      final folded = ValueNotifier(true);
      addTearDown(folded.dispose);
      await pumpFrame(tester, _thread(folded, () => folded.value = false));
      final more = find.text('20 more');
      tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position
          .jumpTo(400);
      await settle(tester);
      final stood = tester.getTopLeft(more).dy;

      await tester.tap(more);
      await tester.pump();
      await settle(tester);

      // Within what the row still took as it went.
      expect(
        tester.getTopLeft(find.text('Line 11')).dy,
        moreOrLessEquals(stood, epsilon: 2),
      );
    },
  );
}
