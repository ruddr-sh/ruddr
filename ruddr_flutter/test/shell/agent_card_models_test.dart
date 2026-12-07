import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText, SizeTransition;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/section_label.dart';

import '../phone/agent_sheet_test.dart' show openSheet;
import '../phone/compaction_test.dart' show openOnPhone;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import 'agent_card_test.dart'
    show inCard, openCard, openDesignPages, pick, rowsOf, tabOf;
import 'new_chat_runs_on_test.dart' show openCoordinatorChat, openNewChat;

// The agent's card finds any of its models (A191; picker.md, *Model*;
// design page 28's pins 4 to 6): ⋯ at the end of its tabs turns them into a
// search in place, the cursor in it, the agent's models dropping down under
// it, Latest then Others, what you type narrowing them. A pick sets the
// model, with the effort that goes with it, and the effort's stops follow
// the model: a model that takes none shows none, and is picked with none.

/// Claude's lists: its tabs, Haiku, Sonnet, Opus and Fable, at low to max;
/// and beyond them Opus 4.8 at low, medium and high, and Haiku 4.5 at none.
const claudeBeyondItsTabs = AgentModels(
  agent: AgentKind.claude,
  models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
  efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
  listed: [
    ListedModel('Fable', ['low', 'medium', 'high', 'xhigh', 'max']),
    ListedModel('Opus', ['low', 'medium', 'high', 'xhigh', 'max']),
    ListedModel('Sonnet', ['low', 'medium', 'high', 'xhigh', 'max']),
    ListedModel('Haiku', ['low', 'medium', 'high', 'xhigh', 'max']),
    ListedModel('Opus 4.8', ['low', 'medium', 'high']),
    ListedModel('Haiku 4.5', []),
  ],
);

/// ⋯ at the end of the card's tabs, More models.
Finder get moreModels => inCard(
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'More models',
  ),
);

/// The search the card's tab row turns into.
Finder get modelSearch => inCard(find.byType(FindField));

/// The models dropped down under the card's search.
final modelMenu = find.byType(ModelMenuPanel);

/// Clicks ⋯ in the card, and waits for its models to have dropped down.
Future<void> searchModels(WidgetTester tester) async {
  await tester.tap(moreModels);
  // The search shows, and asks its models down after its frame.
  await tester.pump();
  // They start to drop.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// What drops down under the card's search: each head with its models
/// after it, ✓ after the one checked, as `Latest: Opus ✓ · Others: Opus
/// 4.8`; or what it says with none.
String droppedOf(WidgetTester tester) {
  final heads = <String>[];
  final parts = find.descendant(
    of: modelMenu,
    matching: find.byWidgetPredicate(
      (widget) => widget is SectionLabel || widget is MenuItem,
    ),
  );
  for (final widget in tester.widgetList(parts)) {
    switch (widget) {
      case SectionLabel(:final text):
        heads.add('$text:');
      case MenuItem(:final label, :final chosen) when heads.isNotEmpty:
        final head = heads.removeLast();
        final sep = head.endsWith(':') ? ' ' : ', ';
        heads.add('$head$sep${chosen ? '$label ✓' : label}');
      case MenuItem(:final label):
        heads.add(label);
    }
  }
  return heads.join(' · ');
}

/// Types [text] in the card's search, and waits out the rows it folds
/// away and opens in.
Future<void> typeInSearch(WidgetTester tester, String text) async {
  await tester.enterText(modelSearch, text);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// How far the row of what dropped down that reads [label] stands open:
/// 1 once whole, 0 once folded away.
double openOf(WidgetTester tester, String label) => tester
    .widget<SizeTransition>(
      find
          .ancestor(
            of: find.descendant(of: modelMenu, matching: find.text(label)),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .sizeFactor
    .value;

/// Clicks the model named [label] in what dropped down, and lets the
/// server's answer and its row come.
Future<void> pickFound(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: modelMenu,
      matching: find.widgetWithText(MenuItem, label),
    ),
  );
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  group(
    'Given Design pages open at rest on Opus · max, Claude listing Opus 4.8 at low, medium and high and Haiku 4.5 at none beyond its tabs, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PickerPage.backend(PickerPage.designPages)
          ..models = const [claudeBeyondItsTabs];
      });

      testWidgets('when its avatar is clicked, '
          'then ⋯ ends its tab row, after Fable.', (tester) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(
          tester.getRect(moreModels).left >
              tester.getRect(tabOf('Fable')).right,
          isTrue,
        );
      });

      testWidgets('when its avatar is clicked, '
          'then its card keeps the width a card takes on the desktop.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(
          tester
              .getSize(
                find.descendant(
                  of: find.byType(RunsOnCard),
                  matching: find.byType(MenuPanel),
                ),
              )
              .width,
          RunsOnCard.width,
        );
      });

      testWidgets(
        'when ⋯ is clicked, '
        'then its models drop down as wide as the search they drop from, no wider.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await searchModels(tester);

          expect(
            tester.getSize(modelMenu).width,
            tester.getSize(modelSearch).width,
          );
        },
      );

      testWidgets('when its avatar is clicked, '
          'then a screen reader can tap More models.', (tester) async {
        final semantics = tester.ensureSemantics();
        await openDesignPages(tester, backend);

        await openCard(tester);

        final more = tester
            .getSemantics(
              find.descendant(
                of: moreModels,
                matching: find.bySemanticsLabel('More models'),
              ),
            )
            .getSemanticsData();
        semantics.dispose();
        expect(more.hasAction(SemanticsAction.tap), isTrue);
      });

      testWidgets(
        'when ⋯ is clicked, '
        "then its tab row is a search for Claude's models, the cursor in it.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await searchModels(tester);

          expect(
            (
              tabs: inCard(find.byType(Tabs<String?>)).evaluate().length,
              hint: inCard(
                find.text("Search Claude's models"),
              ).evaluate().length,
              cursor: tester
                  .widget<EditableText>(
                    find.descendant(
                      of: modelSearch,
                      matching: find.byType(EditableText),
                    ),
                  )
                  .focusNode
                  .hasFocus,
            ),
            (tabs: 0, hint: 1, cursor: true),
          );
        },
      );

      testWidgets(
        'when ⋯ is clicked, '
        "then Claude's models drop down: Latest, its tabs, Opus checked, then Others, Opus 4.8 and Haiku 4.5.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await searchModels(tester);

          expect(
            droppedOf(tester),
            'Latest: Haiku, Sonnet, Opus ✓, Fable · Others: Opus 4.8, Haiku 4.5',
          );
        },
      );

      testWidgets('when ⋯ is clicked, '
          'then its models stand under the search, as wide as it.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await searchModels(tester);

        final search = tester.getRect(modelSearch);
        final menu = tester.getRect(modelMenu);
        expect(
          (
            under: menu.top >= search.bottom,
            left: (menu.left - search.left).abs() < 1,
            right: (menu.right - search.right).abs() < 1,
          ),
          (under: true, left: true, right: true),
        );
      });

      testWidgets('when ⋯ is clicked and 4.8 is typed, '
          'then Others alone drops down, with Opus 4.8.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await typeInSearch(tester, '4.8');

        expect(droppedOf(tester), 'Others: Opus 4.8');
      });

      testWidgets('when ⋯ is clicked and 4.8 is typed, '
          'then midway Haiku folds away.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await tester.enterText(modelSearch, '4.8');
        await tester.pump();
        await tester.pump(midMotion);

        expect(openOf(tester, 'Haiku'), inExclusiveRange(0, 1));
      });

      testWidgets('when ⋯ is clicked and gpt is typed, '
          'then what drops down says Nothing found.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await typeInSearch(tester, 'gpt');

        expect(droppedOf(tester), 'Nothing found');
      });

      testWidgets(
        'when ⋯ is clicked and Opus 4.8 is picked, '
        'then the server is asked to run it on Opus 4.8 at high, the highest it takes below max.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await searchModels(tester);

          await pickFound(tester, 'Opus 4.8');

          expect(backend.picks.last, (
            PickerPage.designPages.id,
            const RunsOn('Opus 4.8', 'high'),
          ));
        },
      );

      testWidgets(
        'when ⋯ is clicked and Opus 4.8 is picked, '
        'then the tab row is back, Opus 4.8 marked among the tabs after Fable.',
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await searchModels(tester);

          await pickFound(tester, 'Opus 4.8');

          final models = rowsOf(tester).first;
          expect(
            [models.values, models.chosen],
            [
              ['Haiku', 'Sonnet', 'Opus', 'Fable', 'Opus 4.8'],
              'Opus 4.8',
            ],
          );
        },
      );

      testWidgets(
        'when ⋯ is clicked and Opus 4.8 is picked, '
        "then the effort's slider has three stops, low, medium and high, high marked.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);
          await searchModels(tester);

          await pickFound(tester, 'Opus 4.8');

          final efforts = rowsOf(tester).last;
          expect(
            [efforts.values, efforts.chosen],
            [
              ['low', 'medium', 'high'],
              'high',
            ],
          );
        },
      );

      testWidgets('when ⋯ is clicked and Haiku 4.5 is picked, '
          'then the server is asked to run it on Haiku 4.5 with no effort.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await pickFound(tester, 'Haiku 4.5');

        expect(backend.picks.last, (
          PickerPage.designPages.id,
          const RunsOn('Haiku 4.5', ''),
        ));
      });

      testWidgets('when ⋯ is clicked and Haiku 4.5 is picked, '
          'then the card stays, Haiku 4.5 marked, with no Effort row.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await pickFound(tester, 'Haiku 4.5');

        expect(
          [
            rowsOf(tester).first.chosen,
            inCard(find.text('Effort')).evaluate().length,
          ],
          ['Haiku 4.5', 0],
        );
      });

      testWidgets('when ⋯ is clicked and Escape is pressed, '
          'then the card shows its tab row again, Opus marked.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(motionLimit);

        final models = rowsOf(tester).first;
        expect(
          [models.values, models.chosen, modelMenu.evaluate().length],
          [
            ['Haiku', 'Sonnet', 'Opus', 'Fable'],
            'Opus',
            0,
          ],
        );
      });

      testWidgets('when ⋯ is clicked and × is clicked, '
          'then the card shows its tab row again, Opus marked.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await tester.tap(
          find.descendant(
            of: modelSearch,
            matching: find.bySemanticsLabel('Back to the tabs'),
          ),
        );
        await tester.pump();
        await tester.pump(motionLimit);

        final models = rowsOf(tester).first;
        expect(
          [models.values, models.chosen, modelMenu.evaluate().length],
          [
            ['Haiku', 'Sonnet', 'Opus', 'Fable'],
            'Opus',
            0,
          ],
        );
      });

      testWidgets('when ⋯ is clicked, '
          'then midway the tab row fades out as the search fades in.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await tester.tap(moreModels);
        await tester.pump();
        await tester.pump(midMotion);

        final tabs = opacityOf(tester, inCard(find.byType(Tabs<String?>)));
        final search = opacityOf(tester, modelSearch);
        expect(
          (tabs: tabs > 0 && tabs < 1, search: search > 0 && search < 1),
          (tabs: true, search: true),
        );
      });
    },
  );

  testWidgets(
    "Given Design pages open at rest on Opus · max, Claude's list never read, as from a server before L274, on the desktop, "
    'when its avatar is clicked, '
    'then its tab row has no ⋯.',
    (tester) async {
      final backend = PickerPage.backend(PickerPage.designPages)
        ..models = const [
          AgentModels(
            agent: AgentKind.claude,
            models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
            efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
          ),
        ];
      await openDesignPages(tester, backend);

      await openCard(tester);

      final models = rowsOf(tester).first;
      expect(
        [models.values, moreModels.evaluate().length],
        [
          ['Haiku', 'Sonnet', 'Opus', 'Fable'],
          0,
        ],
      );
    },
  );

  testWidgets(
    "Given Design pages open at rest on Opus · max, Claude's tabs all retired and its list holding Opus and Opus 4.8, on the desktop, "
    'when its avatar is clicked, '
    'then its Model row holds Opus, marked, then ⋯.',
    (tester) async {
      final backend = PickerPage.backend(PickerPage.designPages)
        ..models = const [
          AgentModels(
            agent: AgentKind.claude,
            models: [],
            efforts: [],
            listed: [
              ListedModel('Opus', ['low', 'high', 'max']),
              ListedModel('Opus 4.8', ['low', 'high']),
            ],
          ),
        ];
      await openDesignPages(tester, backend);

      await openCard(tester);

      final models = rowsOf(tester).first;
      expect(
        [models.values, models.chosen, moreModels.evaluate().length],
        [
          ['Opus'],
          'Opus',
          1,
        ],
      );
    },
  );

  group(
    'Given a new chat from Search, on Claude at high, picked on its card, Claude listing Haiku 4.5 at none beyond its tabs,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest)
          ..models = const [claudeBeyondItsTabs];
      });

      /// Opens the new chat and its card, and picks [effort] on it.
      Future<void> openPicking(WidgetTester tester, String effort) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);
        await tester.tap(tabOf(effort));
        await tester.pump();
        await tester.pump(motionLimit);
      }

      testWidgets(
        'when Haiku 4.5 is picked from ⋯ and its first message is sent, '
        'then its agent starts on Haiku 4.5 at none.',
        (tester) async {
          await openPicking(tester, 'high');

          await searchModels(tester);
          await pickFound(tester, 'Haiku 4.5');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(motionLimit);
          await sendFromComposer(tester, 'Next: the empty state for Search.');
          await tester.pump();

          expect(backend.launchedOn, [('Haiku 4.5', '')]);
        },
      );

      testWidgets('when Haiku 4.5 is picked from ⋯, then Opus from its tabs, '
          'then its effort is low, the lowest Opus takes.', (tester) async {
        await openPicking(tester, 'high');

        await searchModels(tester);
        await pickFound(tester, 'Haiku 4.5');
        await tester.tap(tabOf('Opus'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(rowsOf(tester).last.chosen, 'low');
      });
    },
  );

  testWidgets(
    'Given Design pages on the phone at rest on Opus · max, Claude listing Opus 4.8 at low, medium and high beyond its tabs, '
    "when the app bar's avatar, ⋯ and Opus 4.8 are tapped, "
    'then the server is asked to run it on Opus 4.8 at high.',
    (tester) async {
      final backend = PickerPage.backend(PickerPage.designPages)
        ..models = const [claudeBeyondItsTabs];
      await openOnPhone(
        tester,
        backend,
        now: PickerPage.now,
        row: 'Design pages · herdr',
      );
      await openSheet(tester);

      await searchModels(tester);
      await pickFound(tester, 'Opus 4.8');

      expect(backend.picks.last, (
        PickerPage.designPages.id,
        const RunsOn('Opus 4.8', 'high'),
      ));
    },
  );

  // One rule under every card's pick (the owner's ruling, A191 round 4):
  // the effort a pick carries is the current model's own, none where it
  // doesn't take the one shown, whatever that came from.

  testWidgets(
    "Given Design pages running on Haiku 4.5 at high, as its launch's settings took it from its role, Claude listing Opus 4.8 and Haiku 4.5 beyond its tabs, on the desktop, "
    'when its avatar is clicked and Opus picked, '
    'then the server is asked to run it on Opus at low, its lowest, as Haiku 4.5 takes none.',
    (tester) async {
      final chat = PickerPage.designPages.copyWith(
        runsOn: const RunsOn('Haiku 4.5', 'high'),
      );
      final backend = PickerPage.backend(chat)
        ..models = const [claudeBeyondItsTabs];
      await openDesignPages(tester, backend);
      await openCard(tester);

      await pick(tester, 'Opus');

      expect(backend.picks, [(chat.id, const RunsOn('Opus', 'low'))]);
    },
  );

  testWidgets(
    'Given Design pages running on Opus at high, Claude listing Opus 4.8 and Haiku 4.5 beyond its tabs, on the desktop, '
    'when its avatar is clicked and Sonnet picked, '
    'then the server is asked to run it on Sonnet at high, which it keeps.',
    (tester) async {
      final chat = PickerPage.designPages.copyWith(
        runsOn: const RunsOn('Opus', 'high'),
      );
      final backend = PickerPage.backend(chat)
        ..models = const [claudeBeyondItsTabs];
      await openDesignPages(tester, backend);
      await openCard(tester);

      await pick(tester, 'Sonnet');

      expect(backend.picks, [(chat.id, const RunsOn('Sonnet', 'high'))]);
    },
  );

  testWidgets(
    "Given a new chat chosen as its coordinator, whose coordinator's file names Haiku 4.5 at high, Claude listing Opus 4.8 and Haiku 4.5 beyond its tabs, on the desktop, "
    'when Opus is picked on its card and its first message sent, '
    'then its coordinator starts on Opus at low, its lowest, as Haiku 4.5 takes none.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: const [
          Role(
            name: Role.coordinator,
            agent: AgentKind.claude,
            model: 'Haiku 4.5',
            effort: 'high',
          ),
        ],
      )..models = const [claudeBeyondItsTabs];
      await openCoordinatorChat(tester, backend);
      await openRunsOn(tester);

      await tester.tap(tabOf('Opus'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(backend.launchedOn, [('Opus', 'low')]);
    },
  );

  testWidgets(
    "Given a new chat chosen as its coordinator, whose coordinator's file names Haiku 4.5 and no effort, Claude listing Opus 4.8 and Haiku 4.5 beyond its tabs, its own not known yet, on the desktop, "
    'when Opus is picked on its card and its first message sent, '
    'then its coordinator starts on Opus at low, its lowest, as Haiku 4.5 takes none.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: const [
          Role(
            name: Role.coordinator,
            agent: AgentKind.claude,
            model: 'Haiku 4.5',
          ),
        ],
      )..models = const [claudeBeyondItsTabs];
      await openCoordinatorChat(tester, backend);
      await openRunsOn(tester);

      await tester.tap(tabOf('Opus'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(backend.launchedOn, [('Opus', 'low')]);
    },
  );
}
