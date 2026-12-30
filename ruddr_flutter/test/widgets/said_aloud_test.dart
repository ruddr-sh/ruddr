import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/out_of_sight.dart';
import 'package:ruddr_flutter/src/widgets/said_aloud.dart';

import '../support/motion.dart';
import '../support/said_aloud.dart';
import '../support/semantics.dart';

// What a screen reader says aloud as it changes (A775): by an announcement on a
// desktop, and by its own engine on a phone. The app's places are
// test/shell/said_aloud_test's.

/// A window that shows what [builder] makes of [words] as they change.
Future<void> _show(
  WidgetTester tester,
  ValueNotifier<String?> words,
  Widget Function(String? words) builder,
) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: ValueListenableBuilder(
        valueListenable: words,
        builder: (context, words, _) => builder(words),
      ),
    ),
  ),
);

/// Why something didn't go, [words], in the fold it comes and goes in.
Widget _refusal(String? words) => Fold(
  child: words == null
      ? null
      : SaidAloud(words: words, asks: true, child: Text(words)),
);

void main() {
  readsSemantics();

  testWidgets('Given a box on Windows with nothing said under it, '
      'when why it refused your message comes, '
      'then it is announced once, at once.', (tester) async {
    final words = ValueNotifier<String?>(null);
    addTearDown(words.dispose);
    await _show(tester, words, _refusal);

    words.value = 'Not sent · Still starting…';
    await settle(tester);

    expect(announced(tester), [
      (words: 'Not sent · Still starting…', atOnce: true),
    ]);
  }, variant: onWindows);

  testWidgets("Given a review's place on Windows that said 1 of 3, "
      'when it goes on to 2 of 3, '
      "then that alone is announced, after what's being read.", (tester) async {
    final words = ValueNotifier<String?>('1 of 3');
    addTearDown(words.dispose);
    await _show(
      tester,
      words,
      (words) => SaidAloud(words: words, child: Text(words!)),
    );
    announced(tester);

    words.value = '2 of 3';
    await settle(tester);

    expect(announced(tester), [(words: '2 of 3', atOnce: false)]);
  }, variant: onWindows);

  testWidgets('Given a line on Windows that was said, '
      'when all around it is drawn again, '
      'then nothing is announced.', (tester) async {
    final around = ValueNotifier<String?>('before');
    addTearDown(around.dispose);
    Widget drawn(String? around) => Column(
      children: [
        Text(around!),
        const SaidAloud(words: 'Allow?', asks: true, child: Text('Allow?')),
      ],
    );
    await _show(tester, around, drawn);
    announced(tester);

    around.value = 'after';
    await settle(tester);

    expect(announced(tester), isEmpty);
  }, variant: onWindows);

  testWidgets(
    'Given a refusal on Windows that was said and is halfway folded away, '
    'when the same one comes back, '
    'then it is announced again.',
    (tester) async {
      final words = ValueNotifier<String?>('That name is taken');
      addTearDown(words.dispose);
      await _show(tester, words, _refusal);
      announced(tester);
      words.value = null;
      await tester.pump();
      await tester.pump(midMotion);

      words.value = 'That name is taken';
      await settle(tester);

      expect(announced(tester), [(words: 'That name is taken', atOnce: true)]);
    },
    variant: onWindows,
  );

  group('Given a window with nothing said in it,', () {
    late ValueNotifier<String?> words;

    setUp(() {
      words = ValueNotifier(null);
      addTearDown(words.dispose);
    });

    Future<void> show(WidgetTester tester) => _show(
      tester,
      words,
      (words) => Column(
        children: [
          if (words != null) ...[
            const SaidAloud(words: '2 of 3', child: Text('2 of 3')),
            SaidAloud(words: words, asks: true, child: Text(words)),
          ],
        ],
      ),
    );

    testWidgets(
      'when a place and a question come in the same frame on Windows, '
      'then they are announced as one, at once, the question first.',
      (tester) async {
        await show(tester);

        words.value = 'Allow?';
        await settle(tester);

        expect(announced(tester), [(words: 'Allow?\n2 of 3', atOnce: true)]);
      },
      variant: onWindows,
    );

    testWidgets(
      'when a place and a question come in the same frame on a Mac, '
      "then the question is announced at once, and the place after what's being read.",
      (tester) async {
        await show(tester);

        words.value = 'Allow?';
        await settle(tester);

        expect(announced(tester), [
          (words: 'Allow?', atOnce: true),
          (words: '2 of 3', atOnce: false),
        ]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });

  group('Given a line on Windows under a dialog,', () {
    late ValueNotifier<bool> covered;
    late ValueNotifier<String?> words;

    setUp(() {
      covered = ValueNotifier(false);
      words = ValueNotifier('1 of 3');
      addTearDown(covered.dispose);
      addTearDown(words.dispose);
    });

    Future<void> show(WidgetTester tester) async {
      await _show(
        tester,
        words,
        (words) => ValueListenableBuilder(
          valueListenable: covered,
          builder: (context, covered, _) => Stack(
            children: [
              SaidAloud(words: words, child: Text(words!)),
              if (covered) const BlockSemantics(child: Text('Delete it?')),
            ],
          ),
        ),
      );
      covered.value = true;
      await settle(tester);
      announced(tester);
    }

    testWidgets('when the dialog goes, '
        'then the line is not announced again.', (tester) async {
      await show(tester);

      covered.value = false;
      await settle(tester);

      expect(announced(tester), isEmpty);
    }, variant: onWindows);

    testWidgets('when its words change and the dialog then goes, '
        'then they are announced once.', (tester) async {
      await show(tester);

      words.value = '2 of 3';
      await settle(tester);
      covered.value = false;
      await settle(tester);

      expect(announced(tester), [(words: '2 of 3', atOnce: false)]);
    }, variant: onWindows);
  });

  group('Given a place kept out of sight on Windows,', () {
    late ValueNotifier<bool> hidden;
    late ValueNotifier<String?> words;

    setUp(() {
      hidden = ValueNotifier(true);
      words = ValueNotifier('1 of 3');
      addTearDown(hidden.dispose);
      addTearDown(words.dispose);
    });

    Future<void> show(WidgetTester tester) => _show(
      tester,
      words,
      (words) => ValueListenableBuilder(
        valueListenable: hidden,
        builder: (context, hidden, _) => OutOfSight(
          hidden: hidden,
          child: SaidAloud(words: words, child: Text(words!)),
        ),
      ),
    );

    testWidgets('when its words change, '
        'then nothing is announced.', (tester) async {
      await show(tester);

      words.value = '2 of 3';
      await settle(tester);

      expect(announced(tester), isEmpty);
    }, variant: onWindows);

    testWidgets('when its words change and it then shows, '
        'then they are announced once.', (tester) async {
      await show(tester);

      words.value = '2 of 3';
      await settle(tester);
      hidden.value = false;
      await settle(tester);

      expect(announced(tester), [(words: '2 of 3', atOnce: false)]);
    }, variant: onWindows);
  });

  group('Given a box on an Android phone with nothing said under it,', () {
    late ValueNotifier<String?> words;

    setUp(() {
      words = ValueNotifier(null);
      addTearDown(words.dispose);
    });

    testWidgets('when why it refused your message comes, '
        "then it is a live region, which the phone's engine says.", (
      tester,
    ) async {
      await _show(tester, words, _refusal);

      words.value = 'Not sent · Still starting…';
      await settle(tester);

      final heard = heardNamed('Not sent · Still starting…');
      expect(heard.flagsCollection.isLiveRegion, isTrue);
    });

    testWidgets('when why it refused your message comes, '
        'then nothing is announced over it.', (tester) async {
      await _show(tester, words, _refusal);

      words.value = 'Not sent · Still starting…';
      await settle(tester);

      expect(announced(tester), isEmpty);
    });
  });

  group('Given a refusal on a phone that is said and halfway folded away,', () {
    late ValueNotifier<String?> words;

    setUp(() {
      words = ValueNotifier('That name is taken');
      addTearDown(words.dispose);
    });

    Future<void> foldAway(WidgetTester tester) async {
      await _show(tester, words, _refusal);
      words.value = null;
      await tester.pump();
      await tester.pump(midMotion);
    }

    testWidgets('when a screen reader looks for it, '
        'then it has gone, though it is still drawn.', (tester) async {
      await foldAway(tester);

      final heard = screenReaderLabels();

      expect(heard, isEmpty);
      expect(find.text('That name is taken'), findsOne);
    });

    testWidgets('when the same one comes back, '
        "then it is a live region again, which the phone's engine says.", (
      tester,
    ) async {
      await foldAway(tester);

      words.value = 'That name is taken';
      await settle(tester);

      final heard = heardNamed('That name is taken');
      expect(heard.flagsCollection.isLiveRegion, isTrue);
    });
  });

  test("Given a widget's code that marks its words as live, "
      'when the guard reads it, '
      'then it names that line.', () {
    const source = '''
return Semantics(
  liveRegion: true,
  child: Text(why),
);
''';

    final found = saidIn('lib/src/shell/why.dart', source);

    expect(found, ['lib/src/shell/why.dart:2: liveRegion: true,']);
  });

  test("Given a widget's code that announces its words itself, "
      'when the guard reads it, '
      'then it names that line.', () {
    const source = 'SemanticsService.sendAnnouncement(view, why, ltr);';

    final found = saidIn('lib/src/shell/why.dart', source);

    expect(found, [
      'lib/src/shell/why.dart:1: SemanticsService.sendAnnouncement(view, why, ltr);',
    ]);
  });

  test("Given the app's code in lib, "
      'when the guard reads it, '
      'then only the one piece says anything aloud.', () {
    final found = saidInApp();

    expect(found, isEmpty);
  });
}
