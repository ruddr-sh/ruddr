import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';

import '../support/motion.dart';
import '../support/phone.dart';

// A thread's view brings its newest entry into sight as it's asked to,
// wherever it stands, and says it did (A236): a chip of a chat's answers
// asks it of a thread, though its view shows already.

/// A thread's view 200 tall, of 40 lines 40 tall, given the ask [asked]
/// holds, and telling [served] each ask it took its view to its foot for.
Widget _thread(ValueListenable<int?> asked, List<int> served) => Center(
  child: SizedBox(
    height: 200,
    child: ValueListenableBuilder<int?>(
      valueListenable: asked,
      builder: (context, toFoot, _) => FollowsFoot(
        entries: 40,
        toFoot: toFoot,
        onToFoot: served.add,
        child: Column(
          children: [
            for (var line = 1; line <= 40; line++)
              SizedBox(height: 40, child: Text('Line $line')),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    "Given a thread's view of 40 lines standing at its top, its first line in sight, "
    "when it's asked to bring its newest into sight, by ask 1, "
    'then its last line is in sight, and it says it served ask 1.',
    (tester) async {
      final asked = ValueNotifier<int?>(null);
      addTearDown(asked.dispose);
      final served = <int>[];
      await pumpFrame(tester, _thread(asked, served));
      final first = drawnShareOf(tester, find.text('Line 1'));

      asked.value = 1;
      await settle(tester);

      expect(
        (
          first: first,
          last: drawnShareOf(tester, find.text('Line 40')),
          served: served.join(', '),
        ),
        (first: 1, last: 1, served: '1'),
      );
    },
  );

  testWidgets(
    "Given a thread's view of 40 lines asked to bring its newest into sight by ask 3, "
    'when it opens, '
    'then its last line is in sight, and it says it served ask 3.',
    (tester) async {
      final asked = ValueNotifier<int?>(3);
      addTearDown(asked.dispose);
      final served = <int>[];

      await pumpFrame(tester, _thread(asked, served));
      await settle(tester);

      expect(
        (
          last: drawnShareOf(tester, find.text('Line 40')),
          served: served.join(', '),
        ),
        (last: 1, served: '3'),
      );
    },
  );
}
