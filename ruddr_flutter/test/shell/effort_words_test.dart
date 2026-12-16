import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/stair_slider.dart';

import '../phone/agent_sheet_test.dart' show openSheet;
import '../phone/compaction_test.dart' show openOnPhone;
import '../support/app.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import 'agent_card_test.dart' show inCard, openCard, openDesignPages;

// Effort's words on an agent's card (L380; picker.md, *Effort*; the
// owner, 2026-12-09: "The `xhigh` is being cut"): each level's word shows
// whole inside the slider, its first from the track's start and its last
// to its end, on the desktop's card and the phone's sheet.

/// Claude's lists with its efforts ending at xhigh, as Codex's and Grok's
/// do: its tabs, at low, medium, high and xhigh.
const claudeToXhigh = AgentModels(
  agent: AgentKind.claude,
  models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
  efforts: ['low', 'medium', 'high', 'xhigh'],
);

/// Design pages at rest on Opus · high, its agent's efforts ending at
/// xhigh.
FakeBackend toXhigh() => PickerPage.backend(
  PickerPage.designPages.copyWith(runsOn: const RunsOn('Opus', 'high')),
)..models = const [claudeToXhigh];

/// The word of the card's efforts that reads [effort].
Finder effortWord(String effort) => inCard(
  find.descendant(of: find.byType(StairSlider), matching: find.text(effort)),
);

/// Which of [efforts]' words stand whole inside the card's slider's box.
List<String> wordsInside(WidgetTester tester, List<String> efforts) {
  final slider = tester.getRect(inCard(find.byType(StairSlider)));
  return [
    for (final effort in efforts)
      if (switch (tester.getRect(effortWord(effort))) {
        final word =>
          word.left >= slider.left &&
              word.right <= slider.right &&
              word.top >= slider.top &&
              word.bottom <= slider.bottom,
      })
        effort,
  ];
}

/// Clicks the card's effort word [effort], and lets the server's answer
/// and its row come.
Future<void> clickWord(WidgetTester tester, String effort) async {
  await tester.tap(effortWord(effort));
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    'Given Design pages open at rest on Opus · max, Claude at low to max, on the desktop, '
    'when its avatar is clicked, '
    "then each of its efforts' words, max's too, stands whole inside its slider.",
    (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.designPages));

      await openCard(tester);

      expect(wordsInside(tester, ['low', 'medium', 'high', 'xhigh', 'max']), [
        'low',
        'medium',
        'high',
        'xhigh',
        'max',
      ]);
    },
  );

  group(
    'Given Design pages open at rest on Opus · high, Claude at low to xhigh, on the desktop,',
    () {
      testWidgets(
        'when its avatar is clicked, '
        "then each of its efforts' words, xhigh's too, stands whole inside its slider.",
        (tester) async {
          await openDesignPages(tester, toXhigh());

          await openCard(tester);

          expect(wordsInside(tester, ['low', 'medium', 'high', 'xhigh']), [
            'low',
            'medium',
            'high',
            'xhigh',
          ]);
        },
      );

      testWidgets(
        'when its avatar is clicked and xhigh, its last word, is clicked, '
        'then the server is asked to run it on Opus · xhigh.',
        (tester) async {
          final backend = toXhigh();
          await openDesignPages(tester, backend);
          await openCard(tester);

          await clickWord(tester, 'xhigh');

          expect(backend.picks, [
            (PickerPage.designPages.id, const RunsOn('Opus', 'xhigh')),
          ]);
        },
      );

      testWidgets(
        'when its avatar is clicked and low, its first word, is clicked, '
        'then the server is asked to run it on Opus · low.',
        (tester) async {
          final backend = toXhigh();
          await openDesignPages(tester, backend);
          await openCard(tester);

          await clickWord(tester, 'low');

          expect(backend.picks, [
            (PickerPage.designPages.id, const RunsOn('Opus', 'low')),
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages on the phone at rest on Opus · max, Claude at low to max, '
    "when the app bar's avatar is tapped, "
    "then each of its efforts' words, max's too, stands whole inside its slider.",
    (tester) async {
      await openOnPhone(
        tester,
        PickerPage.backend(PickerPage.designPages),
        now: PickerPage.now,
        row: 'Design pages · kestrel',
      );

      await openSheet(tester);

      expect(wordsInside(tester, ['low', 'medium', 'high', 'xhigh', 'max']), [
        'low',
        'medium',
        'high',
        'xhigh',
        'max',
      ]);
    },
  );

  testWidgets(
    'Given Design pages on the phone at rest on Opus · high, Claude at low to xhigh, '
    "when the app bar's avatar is tapped, "
    "then each of its efforts' words, xhigh's too, stands whole inside its slider.",
    (tester) async {
      await openOnPhone(
        tester,
        toXhigh(),
        now: PickerPage.now,
        row: 'Design pages · kestrel',
      );

      await openSheet(tester);

      expect(wordsInside(tester, ['low', 'medium', 'high', 'xhigh']), [
        'low',
        'medium',
        'high',
        'xhigh',
      ]);
    },
  );
}
