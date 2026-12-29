import 'dart:ui' show SemanticsAction;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show Container, EdgeInsets, EditableText, SizeTransition;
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
import '../phone/new_chat_draft_test.dart' show backToHome;
import '../support/agents.dart' show withGrok;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/picker_fixtures.dart';
import '../support/semantics.dart';
import 'agent_card_test.dart'
    show chooseAgent, inCard, openCard, openDesignPages, pick, rowsOf, tabOf;
import 'new_chat_draft_test.dart' show reopenDraft, showChatIn;
import 'new_chat_roles_test.dart' show HeldRoles;
import 'new_chat_runs_on_test.dart'
    show chooseRole, inNewCard, openCoordinatorChat, openNewChat, tapInCard;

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

/// Grok's lists (L383): its tabs, as the shipped models.yaml names them,
/// Composer, which takes no effort, then Grok 4.6 and Grok 4.7 at low to
/// xhigh; and beyond them Auto and GPT-6 Luna.
const grokBeyondItsTabs = AgentModels(
  agent: AgentKind('grok'),
  models: ['Composer', 'Grok 4.6', 'Grok 4.7'],
  efforts: ['low', 'medium', 'high', 'xhigh'],
  listed: [
    ListedModel('Auto', []),
    ListedModel('Grok 4.7', ['low', 'medium', 'high', 'xhigh']),
    ListedModel('Grok 4.6', ['low', 'medium', 'high', 'xhigh']),
    ListedModel('Composer', []),
    ListedModel('GPT-6 Luna', ['none', 'low', 'medium', 'high', 'xhigh']),
  ],
);

/// Codex's lists: its tabs, as the shipped models.yaml names them, luna,
/// terra, sol and astra at low to xhigh; and beyond them gpt-5.5.
const codexBeyondItsTabs = AgentModels(
  agent: AgentKind.codex,
  models: ['luna', 'terra', 'sol', 'astra'],
  efforts: ['low', 'medium', 'high', 'xhigh'],
  listed: [
    ListedModel('luna', ['low', 'medium', 'high', 'xhigh']),
    ListedModel('terra', ['low', 'medium', 'high', 'xhigh']),
    ListedModel('sol', ['low', 'medium', 'high', 'xhigh']),
    ListedModel('astra', ['low', 'medium', 'high', 'xhigh']),
    ListedModel('gpt-5.5', ['low', 'medium', 'high']),
  ],
);

/// Codex's lists from a server since L428, each model by its id too
/// (L428): its tabs luna, terra, sol and astra, astra gpt-6.2-astra, at low
/// to xhigh; and beyond them gpt-5.5.
const codexByIds = AgentModels(
  agent: AgentKind.codex,
  models: ['luna', 'terra', 'sol', 'astra'],
  ids: ['gpt-6-luna', 'gpt-6.1-terra', 'gpt-6.2-sol', 'gpt-6.2-astra'],
  efforts: ['low', 'medium', 'high', 'xhigh'],
  listed: [
    ListedModel('luna', ['low', 'medium', 'high', 'xhigh'], id: 'gpt-6-luna'),
    ListedModel('terra', [
      'low',
      'medium',
      'high',
      'xhigh',
    ], id: 'gpt-6.1-terra'),
    ListedModel('sol', ['low', 'medium', 'high', 'xhigh'], id: 'gpt-6.2-sol'),
    ListedModel('astra', [
      'low',
      'medium',
      'high',
      'xhigh',
    ], id: 'gpt-6.2-astra'),
    ListedModel('gpt-5.5', ['low', 'medium', 'high'], id: 'gpt-5.5'),
  ],
);

/// Codex's lists once astra moved on to gpt-6.3-astra (L428), each model
/// by its id: codexByIds' tabs, astra gpt-6.3-astra; and beyond them
/// GPT-6.2-Astra, the astra before it, and gpt-5.5.
const codexAstraPromoted = AgentModels(
  agent: AgentKind.codex,
  models: ['luna', 'terra', 'sol', 'astra'],
  ids: ['gpt-6-luna', 'gpt-6.1-terra', 'gpt-6.2-sol', 'gpt-6.3-astra'],
  efforts: ['low', 'medium', 'high', 'xhigh'],
  listed: [
    ListedModel('luna', ['low', 'medium', 'high', 'xhigh'], id: 'gpt-6-luna'),
    ListedModel('terra', [
      'low',
      'medium',
      'high',
      'xhigh',
    ], id: 'gpt-6.1-terra'),
    ListedModel('sol', ['low', 'medium', 'high', 'xhigh'], id: 'gpt-6.2-sol'),
    ListedModel('astra', [
      'low',
      'medium',
      'high',
      'xhigh',
    ], id: 'gpt-6.3-astra'),
    ListedModel('GPT-6.2-Astra', [
      'low',
      'medium',
      'high',
      'xhigh',
    ], id: 'gpt-6.2-astra'),
    ListedModel('gpt-5.5', ['low', 'medium', 'high'], id: 'gpt-5.5'),
  ],
);

/// Antigravity's lists: its tab, as the shipped models.yaml names it,
/// Hydrogen at low and high; and beyond it Neon.
const antigravityBeyondItsTab = AgentModels(
  agent: AgentKind('antigravity'),
  models: ['Hydrogen'],
  efforts: ['low', 'high'],
  listed: [
    ListedModel('Hydrogen', ['low', 'high']),
    ListedModel('Neon', ['low', 'high']),
  ],
);

/// A backend with [chat], Design pages on its agent, in its place among
/// the rail's rows, its server describing Claude, Codex, Antigravity and
/// Grok and listing [models].
FakeBackend backendOn(Chat chat, List<AgentModels> models) => FakeBackend(
  chats: [chat, ...PickerPage.others],
  threads: {chat.id: PickerPage.thread},
  clock: drawingClock(PickerPage.now),
  described: withGrok,
)..models = models;

/// The room at each side of the words of the card's tabs that read
/// [labels], in their order.
List<double> sidesOf(WidgetTester tester, List<String> labels) => [
  for (final label in labels)
    (tester
                .widget<Container>(
                  find
                      .ancestor(
                        of: tabOf(label),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .padding!
            as EdgeInsets)
        .left,
];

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

/// Opens a new chat from Search on [backend], chooses Codex, picks [model]
/// on its card, writes [words] in its box and leaves it for Search, its
/// draft's row standing among the chats.
Future<void> leaveCodexDraft(
  WidgetTester tester,
  FakeBackend backend, {
  required String model,
  required String words,
}) async {
  await openNewChat(tester, backend);
  await chooseAgent(tester, 'Codex');
  await tapInCard(tester, model);
  await writeInComposer(tester, words);
  await showChatIn(tester, ChatState.search.id);
}

/// Starts the app on the phone on [backend], opens a new chat with +,
/// chooses Codex, picks [model] on its card, writes [words] in its box and
/// goes back to Home with Android's Back, its draft's row standing there.
Future<void> leaveCodexDraftOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  required String model,
  required String words,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, seeds: () => 'as56');
  await chooseNewChat(tester);
  await settle(tester);
  await chooseAgent(tester, 'Codex');
  await tapInCard(tester, model);
  await writeInComposer(tester, words);
  await backToHome(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages open at rest on Opus · max, its card opened and closed while Claude listed Opus 4.8 and Haiku 4.5 beyond its tabs, on the desktop, '
    'when Claude lists Opus 5.5 beyond its tabs too, as its tab Opus moved on to Opus 5.6, and the card opens again and ⋯ is clicked, '
    'then Opus 5.5 drops down among the Others.',
    (tester) async {
      final backend = PickerPage.backend(PickerPage.designPages)
        ..models = const [claudeBeyondItsTabs];
      await openDesignPages(tester, backend);
      await openCard(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);

      backend.models = [
        AgentModels(
          agent: AgentKind.claude,
          models: claudeBeyondItsTabs.models,
          efforts: claudeBeyondItsTabs.efforts,
          listed: [
            ...claudeBeyondItsTabs.listed!.take(4),
            const ListedModel('Opus 5.5', ['low', 'medium', 'high']),
            ...claudeBeyondItsTabs.listed!.skip(4),
          ],
        ),
      ];
      await openCard(tester);
      await deliver(tester);
      await searchModels(tester);

      expect(
        droppedOf(tester),
        'Latest: Haiku, Sonnet, Opus ✓, Fable · Others: Opus 5.5, Opus 4.8, Haiku 4.5',
      );
    },
  );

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
          'then what drops down says No results.', (tester) async {
        await openDesignPages(tester, backend);
        await openCard(tester);
        await searchModels(tester);

        await typeInSearch(tester, 'gpt');

        expect(droppedOf(tester), 'No results');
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

  group(
    'Given Design pages open at rest on Grok 4.7 · high, Grok listing Auto and GPT-6 Luna beyond its tabs, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendOn(PickerPage.onGrok, const [grokBeyondItsTabs]),
      );

      testWidgets(
        'when its avatar is clicked, '
        'then its Model row holds Composer, Grok 4.6 and Grok 4.7, Grok 4.7 marked, then ⋯ (L383).',
        (tester) async {
          await openDesignPages(tester, backend);

          await openCard(tester);

          final models = rowsOf(tester).first;
          expect(
            [
              models.values,
              models.chosen,
              tester.getRect(moreModels).left >
                  tester.getRect(tabOf('Grok 4.7')).right,
            ],
            [
              ['Composer', 'Grok 4.6', 'Grok 4.7'],
              'Grok 4.7',
              true,
            ],
          );
        },
      );

      testWidgets('when its avatar is clicked, '
          'then each tab reads its model whole, in order, inside the card.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        final card = tester.getRect(find.byType(RunsOnCard));
        final tabs = [
          for (final model in ['Composer', 'Grok 4.6', 'Grok 4.7'])
            tabOf(model),
        ];
        final rects = [for (final tab in tabs) tester.getRect(tab)];
        expect(
          [
            [
              for (final tab in tabs)
                tester.renderObject<RenderParagraph>(tab).didExceedMaxLines,
            ],
            rects[0].right < rects[1].left && rects[1].right < rects[2].left,
            rects.every(
              (rect) => rect.left > card.left && rect.right < card.right,
            ),
          ],
          [
            [false, false, false],
            true,
            true,
          ],
        );
      });

      testWidgets(
        'when its avatar is clicked, '
        "then its tabs' sides narrow alike, under a card's 10, down to 4 at the least, as Composer needs (L383).",
        (tester) async {
          await openDesignPages(tester, backend);

          await openCard(tester);

          final sides = sidesOf(tester, ['Composer', 'Grok 4.6', 'Grok 4.7']);
          expect(
            [sides.toSet().length, sides.first < 10, sides.first >= 4],
            [1, true, true],
          );
        },
      );

      testWidgets(
        'when ⋯ is clicked, '
        "then Grok's models drop down: Latest, its tabs, Grok 4.7 checked, then Others, Auto and GPT-6 Luna.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await searchModels(tester);

          expect(
            droppedOf(tester),
            'Latest: Composer, Grok 4.6, Grok 4.7 ✓ · Others: Auto, GPT-6 Luna',
          );
        },
      );

      testWidgets(
        'when its avatar is clicked, '
        'then its foot says a pick counts from its next turn and becomes your Grok default, other chats keeping theirs (other-agents/p9 C).',
        (tester) async {
          await openDesignPages(tester, backend);

          await openCard(tester);

          expect(
            inCard(
              find.text(
                'From its next turn, and becomes your Grok default. '
                'Other chats keep theirs.',
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given Design pages paused on Grok 4.7 · high, Grok listing Auto and GPT-6 Luna beyond its tabs, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendOn(
          PickerPage.onGrok.copyWith(
            agentId: null,
            pausedAt: DateTime(2026, 11, 12, 16, 10),
          ),
          const [grokBeyondItsTabs],
        ),
      );

      testWidgets(
        'when its avatar is clicked, '
        'then its foot says a pick counts from its resume and becomes your Grok default, other chats keeping theirs (other-agents/p9 C).',
        (tester) async {
          await openDesignPages(tester, backend);

          await openCard(tester);

          expect(
            inCard(
              find.text(
                'From its resume, and becomes your Grok default. '
                'Other chats keep theirs.',
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given a new chat from Search in no role, Grok listing Auto and GPT-6 Luna beyond its tabs, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = FakeBackend(chats: ChatState.atRest, described: withGrok)
              ..models = const [grokBeyondItsTabs],
      );

      testWidgets(
        'when Grok is chosen on its card, '
        "then its foot says no role, and Grok's default, from your first message, and nothing of your default, as its launch names no model.",
        (tester) async {
          await openNewChat(tester, backend);

          await chooseAgent(tester, 'Grok');

          expect(
            inNewCard("No role: uses Grok's default. From your first message."),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Grok is chosen and Grok 4.6 picked on its card, '
        'then its foot says the pick counts from your first message and becomes your Grok default (other-agents/p9 C).',
        (tester) async {
          await openNewChat(tester, backend);

          await chooseAgent(tester, 'Grok');
          await tapInCard(tester, 'Grok 4.6');

          expect(
            inNewCard(
              'From your first message, and becomes your Grok default.',
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open at rest on Opus · max, Claude listing its shipped tabs, Haiku, Sonnet, Opus and Fable, on the desktop, "
    'when its avatar is clicked, '
    "then its tabs' sides narrow alike, under a card's 10, as Sonnet needs, and Sonnet reads whole (L383).",
    (tester) async {
      await openDesignPages(
        tester,
        backendOn(
          PickerPage.on(AgentKind.claude, const RunsOn('Opus', 'max')),
          const [claudeBeyondItsTabs],
        ),
      );

      await openCard(tester);

      final sides = sidesOf(tester, ['Haiku', 'Sonnet', 'Opus', 'Fable']);
      expect(
        [
          sides.toSet().length,
          sides.first < 10 && sides.first >= 4,
          tester
              .renderObject<RenderParagraph>(tabOf('Sonnet'))
              .didExceedMaxLines,
        ],
        [1, true, false],
      );
    },
  );

  testWidgets(
    "Given Design pages open at rest on terra · high, Codex listing its shipped tabs, luna, terra, sol and astra, on the desktop, "
    'when its avatar is clicked, '
    "then its tabs keep a card's 10 at their sides, their words whole (L383).",
    (tester) async {
      await openDesignPages(
        tester,
        backendOn(
          PickerPage.on(AgentKind.codex, const RunsOn('terra', 'high')),
          const [codexBeyondItsTabs],
        ),
      );

      await openCard(tester);

      expect(sidesOf(tester, ['luna', 'terra', 'sol', 'astra']), [
        10,
        10,
        10,
        10,
      ]);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Hydrogen · high, Antigravity listing its shipped tab, Hydrogen, on the desktop, "
    'when its avatar is clicked, '
    "then its tab keeps a card's 10 at its sides, its words whole (L383).",
    (tester) async {
      await openDesignPages(
        tester,
        backendOn(
          PickerPage.on(
            const AgentKind('antigravity'),
            const RunsOn('Hydrogen', 'high'),
          ),
          const [antigravityBeyondItsTab],
        ),
      );

      await openCard(tester);

      expect(sidesOf(tester, ['Hydrogen']), [10]);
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

      /// Opens the new chat, and picks [effort] on its card.
      Future<void> openPicking(WidgetTester tester, String effort) async {
        await openNewChat(tester, backend);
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
        row: 'Design pages · kestrel',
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
    "Given Design pages running on Codex's gpt-6.1-astra at high, a version before its tab astra's, from a server before L428, which tells no ids, on the desktop, "
    'when its avatar is clicked and astra picked, '
    'then the server is asked to run it on astra, by its name, at high.',
    (tester) async {
      final chat = PickerPage.on(
        AgentKind.codex,
        const RunsOn('gpt-6.1-astra', 'high'),
      );
      final backend = backendOn(chat, const [codexBeyondItsTabs]);
      await openDesignPages(tester, backend);
      await openCard(tester);

      await pick(tester, 'astra');

      expect(backend.picks, [(chat.id, const RunsOn('astra', 'high'))]);
    },
  );

  group(
    "Given Design pages running on Codex's gpt-6.1-astra at high, by its id, under the label astra its server gave while astra was gpt-6.1-astra, Codex's lists naming astra gpt-6.2-astra by its id, on the desktop,",
    () {
      late Chat chat;
      late FakeBackend backend;

      setUp(() {
        chat = PickerPage.on(
          AgentKind.codex,
          const RunsOn('astra', 'high', id: 'gpt-6.1-astra'),
        );
        backend = backendOn(chat, const [codexByIds]);
      });

      testWidgets('when its avatar is clicked, '
          'then its Model row marks gpt-6.1-astra, by its id, and not astra.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(rowsOf(tester).first.chosen, 'gpt-6.1-astra');
      });

      testWidgets(
        'when its avatar is clicked and astra picked, '
        "then the server is asked to run it on astra, by gpt-6.2-astra's id, at high.",
        (tester) async {
          await openDesignPages(tester, backend);
          await openCard(tester);

          await pick(tester, 'astra');

          expect(backend.picks, [
            (chat.id, const RunsOn('astra', 'high', id: 'gpt-6.2-astra')),
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages running on Codex's GPT-6.1-Astra at high, by its id, astra at high picked and waiting, Codex listing GPT-6.1-Astra beyond its tabs, each by its id, on the desktop, "
    'when its avatar is clicked and GPT-6.1-Astra, what it runs on, picked from ⋯, '
    'then the server is asked to run it on GPT-6.1-Astra, by its id, at high, to take the waiting pick away.',
    (tester) async {
      final chat = PickerPage.on(
        AgentKind.codex,
        const RunsOn('GPT-6.1-Astra', 'high', id: 'gpt-6.1-astra'),
      ).copyWith(pick: const RunsOn('astra', 'high', id: 'gpt-6.2-astra'));
      final backend = backendOn(chat, [
        AgentModels(
          agent: AgentKind.codex,
          models: codexByIds.models,
          ids: codexByIds.ids,
          efforts: codexByIds.efforts,
          listed: [
            ...codexByIds.listed!,
            const ListedModel('GPT-6.1-Astra', [
              'low',
              'medium',
              'high',
              'xhigh',
            ], id: 'gpt-6.1-astra'),
          ],
        ),
      ]);
      await openDesignPages(tester, backend);
      await openCard(tester);

      await searchModels(tester);
      await pickFound(tester, 'GPT-6.1-Astra');

      expect(backend.picks, [
        (chat.id, const RunsOn('GPT-6.1-Astra', 'high', id: 'gpt-6.1-astra')),
      ]);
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

      await tester.tap(tabOf('Opus'));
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

      await tester.tap(tabOf('Opus'));
      await tester.pump();
      await tester.pump(motionLimit);
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(backend.launchedOn, [('Opus', 'low')]);
    },
  );

  testWidgets(
    "Given a new chat from Search, on Codex, its lists naming astra gpt-6.2-astra by its id, on the desktop, "
    'when astra is picked on its card and its first message sent, '
    "then its agent starts on gpt-6.2-astra, the id astra's tab showed.",
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest)
        ..models = const [codexByIds];
      await openNewChat(tester, backend);
      await chooseAgent(tester, 'Codex');

      await tester.tap(tabOf('astra'));
      await tester.pump();
      await tester.pump(motionLimit);
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(
        [for (final (model, _) in backend.launchedOn) model],
        ['gpt-6.2-astra'],
      );
    },
  );

  testWidgets(
    "Given a new chat from Search as Coordinator, its server's roles yet to come, the coordinator's file running it on Claude, and Claude's lists naming Opus claude-opus-5-6 by its id, on the desktop, "
    'when Opus is picked on its card, the roles come and its first message is sent, '
    "then its agent starts on claude-opus-5-6, the id Opus's tab showed.",
    (tester) async {
      final backend =
          HeldRoles(
              chats: ChatState.atRest,
              roleFiles: const [
                Role(name: Role.coordinator, agent: AgentKind.claude),
              ],
            )
            ..models = const [
              AgentModels(
                agent: AgentKind.claude,
                models: ['Sonnet', 'Opus'],
                ids: ['claude-sonnet-5-5', 'claude-opus-5-6'],
                efforts: ['high', 'max'],
              ),
            ];
      await openNewChat(tester, backend);
      await chooseRole(tester, 'Coordinator');

      await tapInCard(tester, 'Opus');
      backend.letThrough();
      await deliver(tester);
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(
        [for (final (model, _) in backend.launchedOn) model],
        ['claude-opus-5-6'],
      );
    },
  );

  group(
    "Given a new chat's draft from Search, on Codex, astra picked on its card while Codex's lists named astra gpt-6.2-astra by its id, its words left for Search, "
    "and Codex's lists naming astra gpt-6.3-astra since, with GPT-6.2-Astra beyond its tabs, each by its id, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest)
          ..models = const [codexByIds];
      });

      testWidgets(
        'when the draft is opened again, '
        'then its card marks GPT-6.2-Astra, the model its pick was, by its id.',
        (tester) async {
          await leaveCodexDraft(
            tester,
            backend,
            model: 'astra',
            words: 'Review the fixture.',
          );
          backend.models = const [codexAstraPromoted];

          await reopenDraft(tester, 'Review the fixture.');
          await settle(tester);

          expect(rowsOf(tester).first.chosen, 'GPT-6.2-Astra');
        },
      );

      testWidgets('when the draft is opened again and its first message sent, '
          'then its agent starts on gpt-6.2-astra, the id its pick was.', (
        tester,
      ) async {
        await leaveCodexDraft(
          tester,
          backend,
          model: 'astra',
          words: 'Review the fixture.',
        );
        backend.models = const [codexAstraPromoted];

        await reopenDraft(tester, 'Review the fixture.');
        await settle(tester);
        await sendFromComposer(tester, 'Review the fixture.');
        await settle(tester);

        expect(
          [for (final (model, _) in backend.launchedOn) model],
          ['gpt-6.2-astra'],
        );
      });

      testWidgets(
        'when the draft is opened again, astra picked on its card and its first message sent, '
        "then its agent starts on gpt-6.3-astra, the id astra's tab shows now.",
        (tester) async {
          await leaveCodexDraft(
            tester,
            backend,
            model: 'astra',
            words: 'Review the fixture.',
          );
          backend.models = const [codexAstraPromoted];

          await reopenDraft(tester, 'Review the fixture.');
          await settle(tester);
          await tapInCard(tester, 'astra');
          await sendFromComposer(tester, 'Review the fixture.');
          await settle(tester);

          expect(
            [for (final (model, _) in backend.launchedOn) model],
            ['gpt-6.3-astra'],
          );
        },
      );
    },
  );

  group(
    "Given a new chat's draft on the phone, on Codex, astra picked on its card while Codex's lists named astra gpt-6.2-astra by its id, its words left for Home, "
    "and Codex's lists naming astra gpt-6.3-astra since, with GPT-6.2-Astra beyond its tabs, each by its id,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest)
          ..models = const [codexByIds];
      });

      testWidgets(
        'when its row on Home is tapped, '
        'then its card marks GPT-6.2-Astra, the model its pick was, by its id.',
        (tester) async {
          await leaveCodexDraftOnPhone(
            tester,
            backend,
            model: 'astra',
            words: 'Review the fixture.',
          );
          backend.models = const [codexAstraPromoted];

          await tester.tap(chatRowOf('New chat'));
          await settle(tester);

          expect(rowsOf(tester).first.chosen, 'GPT-6.2-Astra');
        },
      );

      testWidgets('when its row on Home is tapped and its first message sent, '
          'then its agent starts on gpt-6.2-astra, the id its pick was.', (
        tester,
      ) async {
        await leaveCodexDraftOnPhone(
          tester,
          backend,
          model: 'astra',
          words: 'Review the fixture.',
        );
        backend.models = const [codexAstraPromoted];

        await tester.tap(chatRowOf('New chat'));
        await settle(tester);
        await sendFromComposer(tester, 'Review the fixture.');
        await settle(tester);

        expect(
          [for (final (model, _) in backend.launchedOn) model],
          ['gpt-6.2-astra'],
        );
      });

      testWidgets(
        'when its row on Home is tapped, astra picked on its card and its first message sent, '
        "then its agent starts on gpt-6.3-astra, the id astra's tab shows now.",
        (tester) async {
          await leaveCodexDraftOnPhone(
            tester,
            backend,
            model: 'astra',
            words: 'Review the fixture.',
          );
          backend.models = const [codexAstraPromoted];

          await tester.tap(chatRowOf('New chat'));
          await settle(tester);
          await tapInCard(tester, 'astra');
          await sendFromComposer(tester, 'Review the fixture.');
          await settle(tester);

          expect(
            [for (final (model, _) in backend.launchedOn) model],
            ['gpt-6.3-astra'],
          );
        },
      );
    },
  );
}
