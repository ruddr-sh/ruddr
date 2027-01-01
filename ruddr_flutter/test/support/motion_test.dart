import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/floating.dart';
import 'package:ruddr_flutter/src/widgets/shown_fade.dart';

import 'motion.dart';

/// Fades its text in over [fade] from its first frame, on a hook's ticker.
class _HookFade extends HookWidget {
  const _HookFade({required this.fade});

  final Duration fade;

  @override
  Widget build(BuildContext context) {
    final controller = useAnimationController(duration: fade);
    useEffect(() {
      controller.forward();
      return null;
    }, const []);
    return FadeTransition(opacity: controller, child: const Text('Fading'));
  }
}

/// Fades its text in over [fade] and again, without end, on a hook's ticker.
class _EndlessHookFade extends HookWidget {
  const _EndlessHookFade({required this.fade});

  final Duration fade;

  @override
  Widget build(BuildContext context) {
    final controller = useAnimationController(duration: fade);
    useEffect(() {
      controller.repeat();
      return null;
    }, const []);
    return FadeTransition(opacity: controller, child: const Text('Fading'));
  }
}

void main() {
  testWidgets('Given a ring hidden in a ShownFade, '
      'when it starts showing, '
      'then midway something moves.', (tester) async {
    final shown = ValueNotifier(false);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, value, _) =>
              ShownFade(shown: value, child: const Text('Ring')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    shown.value = true;
    await tester.pump();
    await tester.pump(midMotion);
    final moves = moving(tester);
    await tester.pump(motionLimit);

    expect(moves, isTrue);
  });

  testWidgets(
    'Given an anchor with its Floating card hidden, '
    'when the card shows and its frame passes, '
    "then the callback it leaves for the next frame doesn't count as moving.",
    (tester) async {
      final controller = OverlayPortalController();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Floating(
              controller: controller,
              place: (_) => const FloatBeside(gap: 8),
              growth: kAlwaysCompleteAnimation,
              floating: (_) => const Text('Card'),
              child: const Text('Anchor'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.show();
      await tester.pump();

      expect(
        (waiting: tester.binding.transientCallbackCount, moves: moving(tester)),
        (waiting: 1, moves: false),
      );
    },
  );

  testWidgets('Given a line in a LayoutBuilder, '
      'when it is built anew as a frame ends, '
      "then the callback that waits to build it doesn't count as moving.", (
    tester,
  ) async {
    final line = ValueNotifier('Read');
    addTearDown(line.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LayoutBuilder(
          builder: (_, _) => ValueListenableBuilder(
            valueListenable: line,
            builder: (_, words, _) => Text(words),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    tester.binding
      ..addPostFrameCallback((_) => line.value = 'Read again')
      ..scheduleFrame();
    await tester.pump();

    expect(
      (waiting: tester.binding.transientCallbackCount, moves: moving(tester)),
      (waiting: 1, moves: false),
    );
  });

  testWidgets('Given a hook fading text in over two seconds, '
      'when settle runs from its first frame, '
      "then it reports at least the fade's two seconds.", (tester) async {
    const fade = Duration(seconds: 2);
    await tester.pumpWidget(const MaterialApp(home: _HookFade(fade: fade)));

    final moved = await settle(tester);

    expect(moved, greaterThanOrEqualTo(fade));
  });

  testWidgets('Given a hook fading text in again and again without end, '
      'when settle runs, '
      'then it throws rather than report how long it moved.', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: _EndlessHookFade(fade: motionLimit)),
    );

    Object? failure;
    try {
      await settle(tester);
    } on FlutterError catch (error) {
      failure = error;
    }

    expect(failure, isA<FlutterError>());
  });

  test(
    'Given what a sheet reads as it comes down, a step lower at each frame until it rests at 84, '
    'when it is matched against a step at each frame to 84, '
    'then it matches.',
    () {
      expect(<double>[-60, -20, 30, 70, 84, 84], stepsEachFrameTo(84));
    },
  );

  test(
    'Given what a sheet reads as it comes down, standing still a frame on its way to 84, '
    'when it is matched against a step at each frame to 84, '
    'then it does not match.',
    () {
      expect(<double>[-60, -20, -20, 70, 84], isNot(stepsEachFrameTo(84)));
    },
  );

  test(
    'Given what a sheet reads as it comes down, leaping from where it starts to 84, '
    'when it is matched against a step at each frame to 84, '
    'then it does not match.',
    () {
      expect(<double>[-60, 84, 84, 84], isNot(stepsEachFrameTo(84)));
    },
  );

  test(
    'Given what a panel reads as it rises, a step higher at each frame until it rests at 400, '
    'when it is matched against a step at each frame to 400, '
    'then it matches.',
    () {
      expect(<double>[600, 520, 450, 410, 400], stepsEachFrameTo(400));
    },
  );
}
