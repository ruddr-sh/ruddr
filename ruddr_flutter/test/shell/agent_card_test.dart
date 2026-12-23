import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/role_menu.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/stair_slider.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import '../support/templates.dart' show itemSaying, rolesView;
import 'compaction_test.dart' show restOn;

// The agent's card (picker.md; design page 12): nothing names the model at
// rest; the header's avatar names it as you rest on it, and opens its card,
// two rows, its models and its efforts, a click on either picking it. A pick
// made while the agent works waits for its turn's end, with a ring on the
// avatar; then a line in the chat says it.

/// The open chat's agent's avatar, in its header.
final agentAvatar = find.byType(AgentAvatar);

/// What [finder] finds in the open agent's card, a running chat's or a new
/// chat's.
Finder inCard(Finder finder) =>
    find.descendant(of: find.byType(RunsOnCard), matching: finder);

/// The open card's Model and Effort rows, an agent's or a new chat's, each
/// as what it offers and what it marks: its models' tabs, then its
/// efforts' slider.
List<({List<String?> values, String? chosen})> rowsOf(WidgetTester tester) {
  final card = find.byType(RunsOnCard);
  final models = find.descendant(
    of: card,
    matching: find.byType(Tabs<String?>),
  );
  final efforts = find.descendant(of: card, matching: find.byType(StairSlider));
  return [
    if (models.evaluate().isNotEmpty)
      switch (tester.widget<Tabs<String?>>(models.first)) {
        final tabs => (values: tabs.values, chosen: tabs.chosen),
      },
    for (final slider in tester.widgetList<StairSlider>(efforts))
      (values: slider.values, chosen: slider.chosen),
  ];
}

/// The tab that reads [label] in the card.
Finder tabOf(String label) => inCard(find.text(label));

/// The thumb of the card's efforts' slider, on the effort marked.
Finder get effortMark => inCard(find.byType(StairThumb));

/// How opaque the ring on the header's avatar is drawn.
double ringOf(WidgetTester tester) => opacityOf(tester, find.byType(PickRing));

/// How many lines of the thread say [what].
int linesSaying(String what) => find
    .byWidgetPredicate((widget) => widget is InfoLineRow && widget.what == what)
    .evaluate()
    .length;

/// Starts the app at the page's time on [backend], and opens Design pages.
Future<void> openDesignPages(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend, clock: drawingClock(PickerPage.now));
  await showChat(tester, PickerPage.designPages.id);
}

/// Clicks the header's avatar, and waits for its card to have grown.
Future<void> openCard(WidgetTester tester) async {
  await tester.tap(agentAvatar);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Clicks the tab that reads [label] in the card, and lets the server's
/// answer and its row come.
Future<void> pick(WidgetTester tester, String label) async {
  await tester.tap(tabOf(label));
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// The open card's Role row's value: the role's name, or Add a role.
Finder get roleValue => inCard(find.byType(RoleValue));

/// What the card's Role row's value reads, its roles' dropdown aside while
/// it's open.
String roleValueOf(WidgetTester tester) {
  final dropdown = find
      .descendant(of: roleMenu, matching: find.byType(Text))
      .evaluate()
      .toSet();
  return [
    for (final text
        in find
            .descendant(of: roleValue, matching: find.byType(Text))
            .evaluate())
      if (!dropdown.contains(text)) ?(text.widget as Text).data,
  ].join(' ');
}

/// The open dropdown of the card's roles.
final roleMenu = find.byType(RoleMenuPanel);

/// Clicks the card's Role row's value, and waits for its dropdown to grow.
Future<void> openRoles(WidgetTester tester) async {
  await tester.tap(roleValue);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// What the open dropdown of the card's roles lists: each item's words in
/// its order, ✓ after the one checked.
String rolesOf(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(of: roleMenu, matching: find.byType(MenuItem)),
  ))
    item.chosen ? '${item.label} ✓' : item.label,
].join(', ');

/// Opens the card's roles and clicks the one that reads [label], and lets
/// the server's answer and its row come.
Future<void> pickRole(WidgetTester tester, String label) async {
  await openRoles(tester);
  await tester.tap(
    find.descendant(
      of: roleMenu,
      matching: find.widgetWithText(MenuItem, label),
    ),
  );
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// The open card's Agent row's value: its agent, locked or a dropdown.
Finder get agentValue => inCard(find.byType(AgentValue));

/// The agents dropped down from the card's Agent row, as a menu, or as the
/// phone's sheet.
final agentMenu = find.ancestor(
  of: find.widgetWithText(MenuItem, 'Codex'),
  matching: find.byType(MenuPanel),
);

/// Clicks the card's Agent row's value, and waits for its agents to drop
/// down.
Future<void> openAgents(WidgetTester tester) async {
  await tester.tap(agentValue);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Opens the card's agents and clicks the one named [name], and waits for
/// the card to redraw its rows.
Future<void> chooseAgent(WidgetTester tester, String name) async {
  await openAgents(tester);
  await tester.tap(find.widgetWithText(MenuItem, name));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// A backend whose server answers each pick once the test lets it, in
/// [answers], which can refuse it instead; then as [FakeBackend] does.
class PickingLater extends FakeBackend {
  PickingLater({super.chats, super.threads, super.clock});

  /// The answer to each pick asked for, in order.
  final answers = <Completer<void>>[];

  @override
  Future<void> pick(ChatId chat, RunsOn runsOn) async {
    final answer = Completer<void>();
    answers.add(answer);
    await answer.future;
    await super.pick(chat, runsOn);
  }
}

/// Ends Design pages' turn on [backend], as the server does: its agent at
/// rest, and the pick that waited applied.
void endTurn(FakeBackend backend) {
  backend.chats = [
    for (final chat in backend.chats)
      chat.id == PickerPage.designPages.id
          ? chat.copyWith(state: AgentState.idle, word: 'idle')
          : chat,
  ];
  backend.applyPick(PickerPage.designPages.id);
}

void main() {
  group(
    "Given Design pages open at rest, kestrel's coordinator on Claude running Opus · max, on the desktop,",
    () {
      testWidgets('when it is open, '
          'then nothing on the screen names its model.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        expect(find.textContaining('Opus'), findsNothing);
      });

      testWidgets('when the pointer rests on its avatar, '
          'then its tip says coordinator · Claude · Opus · max.', (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await restOn(tester, agentAvatar);

        expect(find.text('coordinator · Claude · Opus · max'), findsOneWidget);
      });

      testWidgets(
        'when its avatar is clicked, '
        "then its card's title reads coordinator in kestrel, clear above its rows.",
        (tester) async {
          await openDesignPages(
            tester,
            PickerPage.backend(PickerPage.designPages),
          );

          await openCard(tester);

          final role = tester.getRect(inCard(find.text('coordinator')));
          final project = tester.getRect(inCard(find.text('in kestrel')));
          final rows = tester.getRect(inCard(find.text('Agent')));
          expect(
            (
              after: project.left > role.right,
              inLine: (project.center.dy - role.center.dy).abs() < 1,
              above: project.bottom < rows.top,
            ),
            (after: true, inLine: true, above: true),
          );
        },
      );

      testWidgets(
        'when its avatar is clicked, '
        "then its card opens, its rows their rows' distance apart, Role to Agent, Agent to Model and Model to Effort.",
        (tester) async {
          await openDesignPages(
            tester,
            PickerPage.backend(PickerPage.designPages),
          );

          await openCard(tester);

          final tops = [
            for (final label in ['Role', 'Agent', 'Model', 'Effort'])
              tester.getRect(inCard(find.text(label))).top,
          ];
          expect(
            [tops[1] - tops[0], tops[2] - tops[1], tops[3] - tops[2]],
            [
              moreOrLessEquals(RunsOnCard.apart),
              moreOrLessEquals(RunsOnCard.apart),
              moreOrLessEquals(RunsOnCard.apart),
            ],
          );
        },
      );

      testWidgets(
        'when its avatar is clicked, '
        'then its rows read Role, Agent, Model and Effort from the top, each named at its start.',
        (tester) async {
          await openDesignPages(
            tester,
            PickerPage.backend(PickerPage.designPages),
          );

          await openCard(tester);

          final labels = [
            for (final label in ['Role', 'Agent', 'Model', 'Effort'])
              tester.getRect(inCard(find.text(label))),
          ];
          expect(
            (
              inOrder:
                  labels[0].bottom < labels[1].top &&
                  labels[1].bottom < labels[2].top &&
                  labels[2].bottom < labels[3].top,
              inLine: {for (final label in labels) label.left}.length == 1,
              first: labels.every(
                (label) => label.right < tester.getRect(agentValue).left,
              ),
            ),
            (inOrder: true, inLine: true, first: true),
          );
        },
      );

      testWidgets('when its avatar is clicked, '
          "then its Model row is Claude's models, Opus marked.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await openCard(tester);

        final models = rowsOf(tester).first;
        expect(
          [models.values, models.chosen],
          [
            ['Haiku', 'Sonnet', 'Opus', 'Fable'],
            'Opus',
          ],
        );
      });

      testWidgets('when its avatar is clicked, '
          "then its Effort row is Claude's efforts, max marked.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await openCard(tester);

        final efforts = rowsOf(tester).last;
        expect(
          [efforts.values, efforts.chosen],
          [
            ['low', 'medium', 'high', 'xhigh', 'max'],
            'max',
          ],
        );
      });

      testWidgets(
        'when its avatar is clicked, '
        'then the card says a pick counts from its next turn and becomes your Claude default, other chats keeping theirs (other-agents/p9 C).',
        (tester) async {
          await openDesignPages(
            tester,
            PickerPage.backend(PickerPage.designPages),
          );

          await openCard(tester);

          expect(
            inCard(
              find.text(
                'From its next turn, and becomes your Claude default. '
                'Other chats keep theirs.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its avatar is clicked, '
          'then the card stands under the avatar, out past its left edge.', (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await openCard(tester);

        final avatar = tester.getRect(agentAvatar);
        final card = tester.getRect(find.byType(AgentCard));
        expect(
          (card.top > avatar.bottom, card.left < avatar.left),
          (true, true),
        );
      });

      testWidgets(
        'when its avatar is clicked, '
        "then its efforts' words stand whole under their stops, in order, apart and inside the card.",
        (tester) async {
          await openDesignPages(
            tester,
            PickerPage.backend(PickerPage.designPages),
          );

          await openCard(tester);

          final card = tester.getRect(find.byType(RunsOnCard));
          final words = [
            for (final effort in ['low', 'medium', 'high', 'xhigh', 'max'])
              tester.getRect(
                find.descendant(
                  of: find.byType(StairSlider),
                  matching: find.text(effort),
                ),
              ),
          ];
          expect(
            (
              apart: [
                for (var at = 1; at < words.length; at++)
                  words[at - 1].right < words[at].left,
              ].every((apart) => apart),
              inside: words.every(
                (word) => word.left > card.left && word.right < card.right,
              ),
            ),
            (apart: true, inside: true),
          );
        },
      );

      testWidgets('when its avatar is clicked and high is clicked, '
          'then the server is asked to run it on Opus · high.', (tester) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'high');

        expect(backend.picks, [
          (PickerPage.designPages.id, const RunsOn('Opus', 'high')),
        ]);
      });

      testWidgets('when its avatar is clicked and Sonnet is clicked, '
          'then the server is asked to run it on Sonnet · max.', (
        tester,
      ) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'Sonnet');

        expect(backend.picks, [
          (PickerPage.designPages.id, const RunsOn('Sonnet', 'max')),
        ]);
      });

      testWidgets('when its avatar is clicked and max, marked, is clicked, '
          'then the server is asked nothing.', (tester) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await openDesignPages(tester, backend);
        await openCard(tester);

        await pick(tester, 'max');

        expect(backend.picks, isEmpty);
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          'then the card stays open, high marked.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await pick(tester, 'high');

        expect(rowsOf(tester).last.chosen, 'high');
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          'then one line in its thread says Opus · high from here.', (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await pick(tester, 'high');

        expect(linesSaying('Opus · high from here'), 1);
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          'then its avatar wears no ring.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await pick(tester, 'high');

        expect(ringOf(tester), 0);
      });

      testWidgets('when its avatar is clicked, '
          'then the card starts growing from the avatar.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await tester.tap(agentAvatar);
        await tester.pump();
        final started = moving(tester);
        await tester.pump(midMotion);

        expect(
          (
            started,
            grownOf(tester, find.byType(AgentCard)) > 0 &&
                grownOf(tester, find.byType(AgentCard)) < 1,
          ),
          (true, true),
        );
      });

      testWidgets('when its avatar is clicked, '
          'then the card has grown whole within 300 ms.', (tester) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await tester.tap(agentAvatar);
        await tester.pump();
        final moved = await settle(tester);

        expect(
          (moved <= motionLimit, grownOf(tester, find.byType(AgentCard))),
          (true, 1.0),
        );
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          "then the efforts' thumb starts gliding from max to high.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);
        final from = tester.getRect(effortMark).center.dx;
        final to = tester.getRect(tabOf('high')).center.dx;

        await tester.tap(tabOf('high'));
        await tester.pump();
        await tester.pump(midMotion);

        final at = tester.getRect(effortMark).center.dx;
        expect(at < from && at > to, true);
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          "then the efforts' thumb has come over high within 300 ms.", (
        tester,
      ) async {
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(
          tester.getRect(effortMark).center.dx,
          moreOrLessEquals(tester.getRect(tabOf('high')).center.dx),
        );
      });
    },
  );

  group(
    'Given Design pages open at rest on Claude Code 2.1.300, on the desktop,',
    () {
      final onVersion = PickerPage.designPages.copyWith(
        agentVersion: const AgentVersion(runs: '2.1.300'),
      );

      testWidgets('when its avatar is clicked, '
          'then its Agent row reads Claude 2.1.300.', (tester) async {
        await openDesignPages(tester, PickerPage.backend(onVersion));

        await openCard(tester);

        expect(
          [
            for (final text in tester.widgetList<Text>(
              find.descendant(of: agentValue, matching: find.byType(Text)),
            ))
              ?text.data,
          ].join(' '),
          'Claude 2.1.300',
        );
      });

      testWidgets('when its avatar is clicked and its Agent row is clicked, '
          'then no agents drop down, as a running chat keeps its agent.', (
        tester,
      ) async {
        await openDesignPages(tester, PickerPage.backend(onVersion));
        await openCard(tester);

        await tester.tap(agentValue);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(find.widgetWithText(MenuItem, 'Codex'), findsNothing);
      });
    },
  );

  testWidgets(
    "Given Design pages open at rest on Opus · max, its agent's list naming Opus and no efforts, as a role's model alone makes it, on the desktop, "
    'when its avatar is clicked, '
    'then its card has a Model row and no Effort row.',
    (tester) async {
      final backend = PickerPage.backend(PickerPage.designPages)
        ..models = const [
          AgentModels(agent: AgentKind.claude, models: ['Opus'], efforts: []),
        ];
      await openDesignPages(tester, backend);

      await openCard(tester);

      expect(
        (
          model: inCard(find.text('Model')).evaluate().length,
          effort: inCard(find.text('Effort')).evaluate().length,
          slider: inCard(find.byType(StairSlider)).evaluate().length,
        ),
        (model: 1, effort: 0, slider: 0),
      );
    },
  );

  testWidgets(
    'Given Design pages open at rest, in a project named Pebble Synchronization Performance and Compatibility Improvements for Desktop and Mobile, on the desktop, '
    'when its avatar is clicked, '
    "then its title's role and project stand in one line inside its card.",
    (tester) async {
      const project =
          'Pebble Synchronization Performance and Compatibility '
          'Improvements for Desktop and Mobile';
      await openDesignPages(
        tester,
        PickerPage.backend(PickerPage.designPages.copyWith(project: project)),
      );

      await openCard(tester);

      final card = tester.getRect(find.byType(RunsOnCard));
      final role = tester.getRect(inCard(find.text('coordinator')));
      final at = tester.getRect(inCard(find.text('in $project')));
      expect(
        (
          inside: card.left <= role.left && at.right <= card.right,
          inLine: (at.center.dy - role.center.dy).abs() < 1,
          after: at.left > role.right,
        ),
        (inside: true, inLine: true, after: true),
      );
    },
  );

  testWidgets(
    "Given Design pages open at rest in kestrel's coordinator, kestrel's own reviewer and your coordinator to choose from, on the desktop, "
    'when its avatar is clicked and its roles drop down, '
    "then they read No role, kestrel's Reviewer, then your Coordinator, checked, then Roles and teams….",
    (tester) async {
      final backend = PickerPage.backend(PickerPage.designPages)
        ..roleFiles = const [
          Role(name: Role.coordinator, agent: AgentKind.claude),
        ];
      backend.projectRoles[Projects.kestrel.id] = const [
        Role(
          name: 'reviewer',
          agent: AgentKind.claude,
          place: TemplatePlace.project,
        ),
      ];
      await openDesignPages(tester, backend);
      await openCard(tester);

      await openRoles(tester);

      expect(
        rolesOf(tester),
        'No role, Reviewer, Coordinator ✓, Roles and teams…',
      );
    },
  );

  testWidgets(
    'Given Design pages open at rest, its card open on the desktop with its roles dropped down, '
    'when Roles and teams… is clicked and what moves ends, '
    'then Roles and teams shows with no card left over it (L374).',
    (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.designPages));
      await openCard(tester);
      await openRoles(tester);

      await tester.tap(
        find.descendant(of: roleMenu, matching: itemSaying('Roles and teams…')),
      );
      await settle(tester);

      expect(
        (
          view: rolesView.evaluate().length,
          card: find.byType(RunsOnCard, skipOffstage: false).evaluate().length,
        ),
        (view: 1, card: 0),
      );
    },
  );

  testWidgets(
    'Given Design pages open at rest, its card open on the desktop with its roles dropped down, '
    'when Roles and teams… is clicked and half a short motion passes, '
    'then the card is folding back into its avatar (L374).',
    (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.designPages));
      await openCard(tester);
      await openRoles(tester);

      await tester.tap(
        find.descendant(of: roleMenu, matching: itemSaying('Roles and teams…')),
      );
      await tester.pump();
      await tester.pump(midMotion);
      final grown = grownOf(tester, find.byType(AgentCard));

      expect(grown > 0 && grown < 1, isTrue);
    },
  );

  testWidgets(
    "Given Design pages open at rest on Claude, whose descriptor's mark is a rectangle the app can't read, on the desktop, "
    'when its avatar is clicked, '
    "then its Agent row leads with a terminal's mark, as an agent with no mark of its own.",
    (tester) async {
      await openDesignPages(
        tester,
        FakeBackend(
          chats: [PickerPage.designPages, ...PickerPage.others],
          threads: {PickerPage.designPages.id: PickerPage.thread},
          clock: drawingClock(PickerPage.now),
          described: const Agents([
            AgentDescriptor(
              kind: AgentKind.claude,
              name: 'Claude',
              program: 'Claude Code',
              mark:
                  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
                  '<rect width="24" height="24"/></svg>',
            ),
            FakeAgents.codex,
          ]),
        ),
      );

      await openCard(tester);

      expect(
        tester
            .widgetList<Glyph>(
              find.descendant(of: agentValue, matching: find.byType(Glyph)),
            )
            .first
            .data,
        same(Glyphs.terminal),
      );
    },
  );

  group(
    'Given Design pages open at rest on Opus · max, on the desktop, under reduced motion,',
    () {
      testWidgets('when its avatar is clicked, '
          'then one frame shows the card whole, and nothing moves.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );

        await tester.tap(agentAvatar);
        await tester.pump();
        await tester.pump();

        expect(
          (grownOf(tester, find.byType(AgentCard)), moving(tester)),
          (1.0, false),
        );
      });

      testWidgets('when its avatar is clicked and high is clicked, '
          "then one frame brings the efforts' thumb over high.", (
        tester,
      ) async {
        setReducedMotion(tester);
        await openDesignPages(
          tester,
          PickerPage.backend(PickerPage.designPages),
        );
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();
        await tester.pump();

        expect(
          tester.getRect(effortMark).center.dx,
          moreOrLessEquals(tester.getRect(tabOf('high')).center.dx),
        );
      });
    },
  );

  group(
    'Given Design pages open at rest on Opus · max, with a server that answers a pick only when let, on the desktop,',
    () {
      late PickingLater backend;

      setUp(
        () => backend = PickingLater(
          chats: [PickerPage.designPages, ...PickerPage.others],
          threads: {PickerPage.designPages.id: PickerPage.thread},
          clock: drawingClock(PickerPage.now),
        ),
      );

      testWidgets('when high is picked in its card, '
          'then its card marks high before the server answers.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();

        expect(rowsOf(tester).last.chosen, 'high');
      });

      testWidgets('when high is picked in its card and the server refuses, '
          'then its card marks max again, and the refusal is reported.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        await openCard(tester);

        await tester.tap(tabOf('high'));
        await tester.pump();
        backend.answers.single.completeError(const Refused('refused'));
        await deliver(tester);
        await tester.pump(motionLimit);
        final refusal = tester.takeException();

        expect(rowsOf(tester).last.chosen, 'max');
        expect(
          refusal,
          isA<Refused>().having((error) => error.reason, 'reason', 'refused'),
        );
      });
    },
  );

  group('Given Design pages open at work on Opus · max, on the desktop,', () {
    testWidgets('when high is picked in its card, '
        'then the server is asked to run it on Opus · high.', (tester) async {
      final backend = PickerPage.backend(PickerPage.working);
      await openDesignPages(tester, backend);
      await openCard(tester);

      await pick(tester, 'high');

      expect(backend.picks, [
        (PickerPage.designPages.id, const RunsOn('Opus', 'high')),
      ]);
    });

    testWidgets('when high is picked in its card, '
        'then its avatar wears the ring.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);

      await pick(tester, 'high');

      expect(ringOf(tester), 1);
    });

    testWidgets('when high is picked in its card, '
        'then the ring starts fading in.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);

      await tester.tap(tabOf('high'));
      await deliver(tester);
      await tester.pump(midMotion);

      expect(ringOf(tester) > 0 && ringOf(tester) < 1, true);
    });

    testWidgets('when high is picked in its card, '
        'then no line comes into its thread yet.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);

      await pick(tester, 'high');

      expect(linesSaying('Opus · high from here'), 0);
    });

    testWidgets(
      'when high is picked in its card and the pointer rests on its avatar, '
      'then its tip says Opus · high from its next turn, and Opus · max until then.',
      (tester) async {
        await openDesignPages(tester, PickerPage.backend(PickerPage.working));
        await openCard(tester);
        await pick(tester, 'high');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(motionLimit);

        await restOn(tester, agentAvatar);

        expect(
          find.text('Opus · high from its next turn · Opus · max until then'),
          findsOneWidget,
        );
      },
    );

    testWidgets('when high and after it max are picked in its card, '
        'then its avatar wears no ring.', (tester) async {
      await openDesignPages(tester, PickerPage.backend(PickerPage.working));
      await openCard(tester);
      await pick(tester, 'high');

      await pick(tester, 'max');

      expect(ringOf(tester), 0);
    });
  });

  group(
    'Given Design pages at work, with Opus · high picked to run on from its next turn, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PickerPage.backend(
          PickerPage.working.copyWith(pick: const RunsOn('Opus', 'high')),
        ),
      );

      testWidgets('when it is open, '
          "then its card marks the pick's high.", (tester) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(rowsOf(tester).last.chosen, 'high');
      });

      testWidgets('when its turn ends, '
          'then one line in its thread says Opus · high from here.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        await settle(tester);

        expect(linesSaying('Opus · high from here'), 1);
      });

      testWidgets('when its turn ends, '
          'then its avatar wears no ring.', (tester) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        await settle(tester);

        expect(ringOf(tester), 0);
      });

      testWidgets('when its turn ends, '
          'then the ring starts fading out.', (tester) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(ringOf(tester) > 0 && ringOf(tester) < 1, true);
      });

      testWidgets('when its turn ends, '
          'then the ring has gone within 300 ms.', (tester) async {
        await openDesignPages(tester, backend);

        endTurn(backend);
        await deliver(tester);
        final moved = await settle(tester);

        expect((moved <= motionLimit, ringOf(tester)), (true, 0.0));
      });
    },
  );

  testWidgets(
    'Given Design pages at work, with Opus · high picked to run on from its next turn, on the desktop, under reduced motion, '
    'when its turn ends, '
    'then one frame takes the ring away.',
    (tester) async {
      setReducedMotion(tester);
      final backend = PickerPage.backend(
        PickerPage.working.copyWith(pick: const RunsOn('Opus', 'high')),
      );
      await openDesignPages(tester, backend);

      endTurn(backend);
      await deliver(tester);
      await tester.pump();

      expect(ringOf(tester), 0);
    },
  );

  group(
    'Given Design pages paused, with Opus · high picked to run on from its resume, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PickerPage.backend(
          PickerPage.designPages.copyWith(
            agentId: null,
            pausedAt: DateTime(2026, 11, 12, 16, 10),
            pick: const RunsOn('Opus', 'high'),
          ),
        ),
      );

      testWidgets(
        'when the pointer rests on its avatar, '
        'then its tip says Opus · high from its resume, and Opus · max until then.',
        (tester) async {
          await openDesignPages(tester, backend);

          await restOn(tester, agentAvatar);

          expect(
            find.text('Opus · high from its resume · Opus · max until then'),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its avatar is clicked, '
          'then the card says a pick counts from its resume.', (tester) async {
        await openDesignPages(tester, backend);

        await openCard(tester);

        expect(
          inCard(find.text('From its resume. Other chats keep theirs.')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Design pages open at rest on Opus · max, a server that lists no agent's models yet, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PickerPage.backend(PickerPage.designPages)
              ..models = const [],
      );

      testWidgets(
        'when its avatar is clicked, '
        'then its card opens with its Role and Agent rows, and no Model or Effort row.',
        (tester) async {
          await openDesignPages(tester, backend);

          await tester.tap(agentAvatar);
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            [
              for (final label in ['Role', 'Agent', 'Model', 'Effort'])
                if (inCard(find.text(label)).evaluate().isNotEmpty) label,
            ],
            ['Role', 'Agent'],
          );
        },
      );

      testWidgets('when the pointer rests on its avatar, '
          'then its tip says coordinator · Claude · Opus · max.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await restOn(tester, agentAvatar);

        expect(find.text('coordinator · Claude · Opus · max'), findsOneWidget);
      });
    },
  );
}
