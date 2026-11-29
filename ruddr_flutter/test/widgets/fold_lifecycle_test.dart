import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/motion.dart';

const contentKey = ValueKey('fold content');

/// A fold whose visible content the scenario controls.
Widget changingFold(ValueNotifier<bool> shown) => ValueListenableBuilder<bool>(
  valueListenable: shown,
  builder: (context, visible, child) => Fold(child: visible ? child : null),
  child: const SizedBox(key: contentKey, width: 80, height: 120),
);

/// A fold that keeps what it folds away, whose content the scenario shows
/// or not (A181).
Widget keepingFold(ValueNotifier<bool> shown) => ValueListenableBuilder<bool>(
  valueListenable: shown,
  builder: (context, visible, child) =>
      Fold(keeps: true, child: visible ? child : null),
  child: const SizedBox(key: contentKey, width: 80, height: 120),
);

/// Supplies the direction and system motion setting to a small fold scene.
Widget frame(Widget scene, {bool reducedMotion = false}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(disableAnimations: reducedMotion),
    child: scene,
  ),
);

void main() {
  testWidgets(
    'Given an open fold outside the thread in a column resting on its top, '
    'when its content leaves, '
    'then the content keeps its top while folding and disappears within the motion limit.',
    (tester) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        frame(Align(alignment: Alignment.topLeft, child: changingFold(shown))),
      );
      final before = tester.getRect(find.byKey(contentKey));

      shown.value = false;
      await tester.pump();
      await tester.pump(midMotion);
      final during = tester.getRect(find.byKey(contentKey));
      final folding = tester.getSize(find.byType(Fold)).height;
      await tester.pump(motionLimit);

      expect(during.top, before.top);
      expect(folding, inExclusiveRange(0, before.height));
      expect(find.byKey(contentKey), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given a fold resting on its foot that is partway through closing, '
    'when its content returns before it closes, '
    'then it resumes from its current size without jumping and opens fully at the same foot.',
    (tester) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        frame(
          RestsOnFoot(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: changingFold(shown),
            ),
          ),
        ),
      );
      final full = tester.getSize(find.byType(Fold)).height;
      final foot = tester.getRect(find.byKey(contentKey)).bottom;
      shown.value = false;
      await tester.pump();
      await tester.pump(midMotion);
      final interrupted = tester.getRect(find.byType(Fold));

      shown.value = true;
      await tester.pump();
      final resumed = tester.getRect(find.byType(Fold));
      await tester.pump(midMotion ~/ 2);
      final opening = tester.getSize(find.byType(Fold)).height;
      await tester.pump(motionLimit);

      expect(resumed, interrupted);
      expect(opening, inExclusiveRange(interrupted.height, full));
      expect(tester.getSize(find.byType(Fold)).height, full);
      expect(tester.getRect(find.byKey(contentKey)).bottom, foot);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets('Given reduced motion and an empty fold resting on its foot, '
      'when content arrives, '
      'then the next frame shows it fully without a running animation.', (
    tester,
  ) async {
    final shown = ValueNotifier(false);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      frame(
        RestsOnFoot(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: changingFold(shown),
          ),
        ),
        reducedMotion: true,
      ),
    );

    shown.value = true;
    await tester.pump();

    expect(find.byKey(contentKey), findsOneWidget);
    expect(
      tester.getSize(find.byType(Fold)).height,
      tester.getSize(find.byKey(contentKey)).height,
    );
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given reduced motion and an open fold resting on its foot, '
      'when its content leaves, '
      'then the next frame has no content or running animation.', (
    tester,
  ) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      frame(
        RestsOnFoot(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: changingFold(shown),
          ),
        ),
        reducedMotion: true,
      ),
    );

    shown.value = false;
    await tester.pump();

    expect(find.byKey(contentKey), findsNothing);
    expect(tester.getSize(find.byType(Fold)).height, 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('Given an open fold that keeps what it folds away,', () {
    late ValueNotifier<bool> shown;

    setUp(() => shown = ValueNotifier(true));

    tearDown(() => shown.dispose());

    testWidgets('when its content leaves and the fold closes, '
        'then the content stays built, out of sight, the fold shut.', (
      tester,
    ) async {
      await tester.pumpWidget(
        frame(Align(alignment: Alignment.topLeft, child: keepingFold(shown))),
      );

      shown.value = false;
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          find.byKey(contentKey).evaluate().length,
          find.byKey(contentKey, skipOffstage: false).evaluate().length,
          tester.getSize(find.byType(Fold)).height,
        ),
        (0, 1, 0),
      );
    });

    testWidgets('when its content leaves, the fold closes, and it comes back, '
        'then it opens as the same element it was.', (tester) async {
      await tester.pumpWidget(
        frame(Align(alignment: Alignment.topLeft, child: keepingFold(shown))),
      );
      final was = tester.element(find.byKey(contentKey));
      shown.value = false;
      await tester.pump();
      await tester.pump(motionLimit);

      shown.value = true;
      await tester.pump();
      await tester.pump(motionLimit);

      expect(identical(tester.element(find.byKey(contentKey)), was), isTrue);
    });
  });
}
