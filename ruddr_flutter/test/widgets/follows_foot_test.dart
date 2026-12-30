import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';

import '../shell/one_card_test.dart' show latestIn, latestShown;
import '../support/code_read.dart' show wheelBy;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/sent_notes.dart' show standsBetween;

// A thread's view brings its newest entry into sight as it's asked to,
// wherever it stands, and says it did (A236): a chip of a chat's answers
// asks it of a thread, though its view shows already. What you send takes it
// to its foot unless you scrolled it since it opened, by whatever way (A768);
// each place that has one, in sent_from_top_test.dart and sent_shows_test.dart.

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

/// How many times you [sent] from a thread's box, and what the thread holds
/// after its forty lines: your message, [yours] lines long, and its agent's, as
/// many as [its].
typedef _Said = ({int sent, int yours, int its});

/// A thread's view 200 tall, of 40 lines 40 tall, with what [said] holds after
/// them, its first line on [keys].
Widget _talk(ValueListenable<_Said> said, {FocusNode? keys}) => Center(
  child: SizedBox(
    height: 200,
    child: ValueListenableBuilder<_Said>(
      valueListenable: said,
      builder: (context, said, _) => FollowsFoot(
        entries: 40 + (said.yours > 0 ? 1 : 0) + said.its,
        sends: (box: 'box', times: said.sent),
        said: {if (said.yours > 0) 'yours'},
        calls: {for (var line = 1; line <= said.its; line++) line},
        child: Column(
          children: [
            Focus(
              focusNode: keys,
              child: const SizedBox(height: 40, child: Text('Line 1')),
            ),
            for (var line = 2; line <= 40; line++)
              SizedBox(height: 40, child: Text('Line $line')),
            for (var line = 1; line <= said.yours; line++)
              SizedBox(height: 40, child: Text('Yours $line')),
            for (var line = 1; line <= said.its; line++)
              SizedBox(height: 40, child: Text('Its $line')),
          ],
        ),
      ),
    ),
  ),
);

/// How far down it the thread's view stands, and whether To the latest shows.
({double at, bool latest}) _stands(WidgetTester tester) {
  final talk = find.byType(FollowsFoot);
  return (
    at: tester.state<ScrollableState>(_view).position.pixels,
    latest:
        latestIn(talk).evaluate().isNotEmpty && latestShown(tester, talk) > 0,
  );
}

/// The thread's view.
Finder get _view => find.byType(Scrollable);

void main() {
  group("Given a thread's view of 40 lines, opened at its top,", () {
    late ValueNotifier<_Said> said;

    setUp(() => said = ValueNotifier((sent: 0, yours: 0, its: 0)));

    tearDown(() => said.dispose());

    testWidgets('when you send one line, '
        'then it is whole in sight.', (tester) async {
      await pumpFrame(tester, _talk(said));

      said.value = (sent: 1, yours: 1, its: 0);
      await settle(tester);

      expect(drawnShareOf(tester, find.text('Yours 1')), 1);
    });

    testWidgets('when you send forty lines, '
        'then the last of them is whole in sight.', (tester) async {
      await pumpFrame(tester, _talk(said));

      said.value = (sent: 1, yours: 40, its: 0);
      await settle(tester);

      expect(drawnShareOf(tester, find.text('Yours 40')), 1);
    });

    testWidgets(
      'when you send one line and its agent answers at once, '
      'then the view goes to the answer, To the latest never showing on the way.',
      (tester) async {
        await pumpFrame(tester, _talk(said));

        said.value = (sent: 1, yours: 1, its: 1);
        final showed = await eachFrame(
          tester,
          motionLimit,
          () => _stands(tester).latest,
        );

        expect(
          (
            answer: drawnShareOf(tester, find.text('Its 1')),
            showed: showed.contains(true),
          ),
          (answer: 1, showed: false),
        );
      },
    );

    testWidgets('when a line you sent from your other device comes in, '
        'then the view stays at its top, To the latest showing at its foot.', (
      tester,
    ) async {
      await pumpFrame(tester, _talk(said));

      said.value = (sent: 0, yours: 1, its: 0);
      await settle(tester);

      expect(_stands(tester), (at: 0, latest: true));
    });

    testWidgets(
      'when you turn the wheel down it, send one line and it comes back refused, '
      'then To the latest goes with it.',
      (tester) async {
        await pumpFrame(tester, _talk(said));

        await wheelBy(tester, _view, 120);
        said.value = (sent: 1, yours: 1, its: 0);
        await settle(tester);
        final (at: _, latest: before) = _stands(tester);
        said.value = (sent: 1, yours: 0, its: 0);
        await settle(tester);

        expect(
          (before: before, after: _stands(tester).latest),
          (before: true, after: false),
        );
      },
    );

    testWidgets('when its agent answers, '
        'then the view stays at its top, To the latest showing at its foot.', (
      tester,
    ) async {
      await pumpFrame(tester, _talk(said));

      said.value = (sent: 0, yours: 0, its: 1);
      await settle(tester);

      expect(_stands(tester), (at: 0, latest: true));
    });

    testWidgets(
      'when you turn the wheel down it and send one line, '
      'then the view stays where you scrolled it, To the latest showing at its foot.',
      (tester) async {
        await pumpFrame(tester, _talk(said));

        await wheelBy(tester, _view, 120);
        final stood = standsBetween(tester, _view);
        said.value = (sent: 1, yours: 1, its: 0);
        await settle(tester);

        expect(_stands(tester), (at: stood, latest: true));
      },
    );

    testWidgets(
      'when you drag it up by a finger and send one line, '
      'then the view stays where you scrolled it, To the latest showing at its foot.',
      (tester) async {
        await pumpFrame(tester, _talk(said));

        await tester.drag(_view, const Offset(0, -120));
        await settle(tester);
        final stood = standsBetween(tester, _view);
        said.value = (sent: 1, yours: 1, its: 0);
        await settle(tester);

        expect(_stands(tester), (at: stood, latest: true));
      },
    );

    testWidgets(
      'when you press Page Down on it and send one line, '
      'then the view stays where you scrolled it, To the latest showing at its foot.',
      (tester) async {
        final keys = FocusNode();
        addTearDown(keys.dispose);
        await pumpFrame(tester, _talk(said, keys: keys));

        keys.requestFocus();
        await tester.pump();
        await pressKey(tester, LogicalKeyboardKey.pageDown);
        await settle(tester);
        final stood = standsBetween(tester, _view);
        said.value = (sent: 1, yours: 1, its: 0);
        await settle(tester);

        expect(_stands(tester), (at: stood, latest: true));
      },
    );

    testWidgets(
      'when you turn the wheel down it, send one line and press To the latest, '
      'then your line is whole in sight.',
      (tester) async {
        await pumpFrame(tester, _talk(said));

        await wheelBy(tester, _view, 120);
        said.value = (sent: 1, yours: 1, its: 0);
        await settle(tester);
        await tester.tap(latestIn(find.byType(FollowsFoot)));
        await settle(tester);

        expect(drawnShareOf(tester, find.text('Yours 1')), 1);
      },
    );
  });

  testWidgets(
    "Given a thread's view of 40 lines, opened at its top, that you scrolled down and to its foot, "
    'when you send forty lines, '
    'then the last of them is whole in sight.',
    (tester) async {
      final said = ValueNotifier<_Said>((sent: 0, yours: 0, its: 0));
      addTearDown(said.dispose);
      await pumpFrame(tester, _talk(said));
      await wheelBy(tester, _view, 120);
      await wheelBy(tester, _view, 4000);

      said.value = (sent: 1, yours: 40, its: 0);
      await settle(tester);

      expect(drawnShareOf(tester, find.text('Yours 40')), 1);
    },
  );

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
