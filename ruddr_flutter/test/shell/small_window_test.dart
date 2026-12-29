import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show NewChatProjectChip;
import 'package:ruddr_flutter/src/shell/roles_view.dart'
    show RoleInstructions, RolesTeamsView, TemplateList;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/desktop_reader.dart' show desktopReaderViews;
import '../support/fixtures.dart' show ChatState;
import '../support/large_text.dart';
import '../support/machine.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/tabs.dart';
import '../support/templates.dart';
import 'agent_card_models_test.dart'
    show claudeBeyondItsTabs, pickFound, searchModels;
import 'agent_card_test.dart' show tabOf;
import 'new_chat_runs_on_test.dart' show openNewChat;
import 'providers_split_test.dart' show fourProviders;

// The desktop in a small window, 600 × 480, the smallest that keeps its frame
// (A649), as one beside another window: what you opened is read whole or in
// turn, and its buttons are in reach.

const _small = Size(600, 480);

/// Opens [view] as the screen reader's list has it, in the drawing's window.
Future<void> _open(WidgetTester tester, String view) =>
    desktopReaderViews.firstWhere((each) => each.name == view).open(tester);

/// Draws the window [size].
Future<void> _draw(WidgetTester tester, Size size) async {
  setWindowSize(tester, size);
  await tester.pump();
  await settle(tester);
}

/// The list's row of the role or the team named [name].
Finder _row(String name) =>
    find.descendant(of: templateList, matching: find.text(name));

/// What a role's or a team's pane has at its name.
final _duplicate = inRolesView(buttonSaying('Duplicate'));

final _instructions = inRolesView(
  find.descendant(
    of: find.byType(RoleInstructions),
    matching: find.byType(EditableText),
  ),
);

/// How wide the first letter of [paragraph]'s words and a … stand in its type:
/// with less, a line cut short draws nothing.
double _firstLetterOf(RenderParagraph paragraph) {
  final painter = TextPainter(
    text: TextSpan(
      text: '${paragraph.text.toPlainText().characters.first}…',
      style: paragraph.text.style,
    ),
    textDirection: TextDirection.ltr,
    textScaler: paragraph.textScaler,
  )..layout();
  addTearDown(painter.dispose);
  return painter.width;
}

/// The name of [model] in its tab on New chat's card.
RenderParagraph _modelName(WidgetTester tester, String model) =>
    tester.renderObject(
      find
          .descendant(of: newChatCard, matching: find.text(model))
          .hitTestable()
          .first,
    );

/// Whether the first letter of [paragraph]'s words is drawn whole in it.
bool _showsFirstLetter(RenderParagraph paragraph) {
  final letter = paragraph.getBoxesForSelection(
    const TextSelection(baseOffset: 0, extentOffset: 1),
  );
  return letter.isNotEmpty &&
      letter.first.right > letter.first.left &&
      letter.first.right <= paragraph.size.width;
}

/// How far each of the efforts' words ends before the next begins.
List<double> _roomBetweenEfforts(WidgetTester tester, List<String> efforts) {
  final words = [
    for (final effort in efforts)
      if (find.descendant(of: newChatCard, matching: find.text(effort))
          case final word when word.evaluate().isNotEmpty)
        tester.getRect(word),
  ];
  return [
    for (final (at, word) in words.skip(1).indexed) word.left - words[at].right,
  ];
}

void main() {
  group("Given Providers' Add a Claude subscription open,", () {
    testWidgets('when the window is 600 × 480, '
        'then Cancel and Add stand whole in it, nothing running over.', (
      tester,
    ) async {
      await _open(tester, 'Add a subscription');

      await _draw(tester, _small);

      final panel = tester.getRect(providersPanel);
      for (final button in ['Cancel', 'Add']) {
        final at = inProvidersPanel(buttonSaying(button));
        expect(at.hitTestable(), findsOneWidget);
        expect(panel.expandToInclude(tester.getRect(at)), panel);
      }
      expect(unreadable(tester), isEmpty);
    });

    testWidgets(
      'when the window is 600 × 480 and you scroll its fields to their end, '
      'then its plan can be pressed, over Cancel and Add.',
      (tester) async {
        await _open(tester, 'Add a subscription');
        await _draw(tester, _small);

        await turnWheel(
          tester,
          tester.getCenter(inProvidersPanel(find.text('Its token'))),
          600,
        );
        await settle(tester);

        final max = inProvidersPanel(find.text('Max'));
        expect(max.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(max).bottom,
          lessThan(tester.getRect(inProvidersPanel(buttonSaying('Add'))).top),
        );
      },
    );
  });

  testWidgets(
    'Given Providers open on Claude, Codex, Antigravity and Grok in a window of 600 × 480, more than it holds, '
    'when you scroll it to its end, '
    "then Grok's name can be pressed there, nothing running over.",
    (tester) async {
      await showDesktop(tester, fourProviders());
      await shiftClickProviders(tester, claudeMark);
      await _draw(tester, _small);
      final grok = inProvidersPanel(find.text('Grok'));
      expect(grok.hitTestable(), findsNothing);

      await turnWheel(tester, tester.getCenter(providersPanel), 2000);
      await settle(tester);

      expect(grok.hitTestable(), findsOneWidget);
      expect(unreadable(tester), isEmpty);
    },
  );

  group("Given Roles and teams open from kestrel's Design pages,", () {
    late FakeBackend backend;

    setUp(() => backend = TemplatesPage.backend());

    Future<void> open(WidgetTester tester) async {
      await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
      await openRolesAndTeams(tester);
    }

    testWidgets('when the window is 600 × 480, '
        'then its list stands alone, as wide as its place.', (tester) async {
      await open(tester);

      await _draw(tester, _small);

      expect(
        tester.getSize(find.byType(TemplateList)).width,
        tester.getSize(find.byType(RolesTeamsView)).width,
      );
      expect(_duplicate, findsNothing);
      expect(unreadable(tester, within: rolesView), isEmpty);
    });

    testWidgets(
      'when the window is 600 × 480 and you pick implementer, '
      "then implementer stands in the list's place, its instructions and Duplicate in reach.",
      (tester) async {
        await open(tester);
        await _draw(tester, _small);

        await tester.tap(_row('implementer'));
        await settle(tester);

        expect(find.byType(TemplateList), findsNothing);
        expect(_instructions.hitTestable(), findsOneWidget);
        expect(_duplicate.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'when the window is 600 × 480, you pick implementer and press its Back, '
      'then the list stands in its place again.',
      (tester) async {
        await open(tester);
        await _draw(tester, _small);
        await tester.tap(_row('implementer'));
        await settle(tester);

        await tester.tap(iconButtonSaying('Back to the list'));
        await settle(tester);

        expect(_row('implementer').hitTestable(), findsOneWidget);
        expect(_duplicate, findsNothing);
      },
    );

    testWidgets(
      'when the window is 600 × 480, you pick implementer and press Escape, '
      'then the list stands in its place again, Roles and teams still open.',
      (tester) async {
        await open(tester);
        await _draw(tester, _small);
        await tester.tap(_row('implementer'));
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(_row('implementer').hitTestable(), findsOneWidget);
        expect(_duplicate, findsNothing);
      },
    );

    testWidgets(
      'when the window is 600 × 480, you pick implementer and press Duplicate, '
      "then the list stands in its place, the copy's name in its field.",
      (tester) async {
        await open(tester);
        await _draw(tester, _small);
        await tester.tap(_row('implementer'));
        await settle(tester);

        await tester.tap(_duplicate);
        await settle(tester);

        final field = tester.widget<EditableText>(
          find.descendant(
            of: templateList,
            matching: find.byType(EditableText),
          ),
        );
        expect(field.controller.text, 'implementer-copy');
      },
    );

    testWidgets(
      "when you write in reviewer's instructions and the window narrows to 600 × 480, "
      'then you still write there.',
      (tester) async {
        await open(tester);
        await tester.enterText(_instructions, 'Be brief.');
        await settle(tester);

        await _draw(tester, _small);

        final field = tester.widget<EditableText>(_instructions);
        expect(field.controller.text, 'Be brief.');
        expect(field.focusNode.hasFocus, isTrue);
      },
    );

    testWidgets('when the window is 1280 × 800, '
        'then the list and what is picked stand side by side, with no Back.', (
      tester,
    ) async {
      await open(tester);

      await _draw(tester, desktopDrawing);

      expect(
        tester.getRect(find.byType(TemplateList)).right,
        lessThanOrEqualTo(tester.getRect(_instructions).left),
      );
      expect(iconButtonSaying('Back to the list'), findsNothing);
    });

    testWidgets('when the window is 600 × 480 and you pick implementer, '
        'then it comes up from below as it fades in, a step each frame.', (
      tester,
    ) async {
      await open(tester);
      await _draw(tester, _small);
      await tester.tap(_row('implementer'));
      await tester.pump();

      final tops = await eachFrame(
        tester,
        Motion.full.medium + midMotion,
        () => tester.getRect(_duplicate).top,
      );

      expect(tops, stepsEachFrameTo(tops.last));
      expect(tops.first, greaterThan(tops.last));
    });
  });

  group('Given a new chat in Larch, on Opus at high,', () {
    testWidgets(
      'when the window is 600 × 480, '
      "then its project's chip stands whole in its head, its name cut after its first letter at the least, nothing running over.",
      (tester) async {
        await _open(tester, 'New chat');

        await _draw(tester, _small);

        expect(tester.takeException(), isNull);
        final chip = find.byType(NewChatProjectChip);
        expect(chip.hitTestable(), findsOneWidget);
        final name = tester.renderObject<RenderParagraph>(
          find.descendant(of: chip, matching: find.byType(RichText)).first,
        );
        expect(name.didExceedMaxLines, isTrue);
        expect(name.size.width, greaterThanOrEqualTo(_firstLetterOf(name)));
      },
    );

    testWidgets('when the window is 600 × 480, '
        'then of its models Opus alone keeps its whole name.', (tester) async {
      await _open(tester, 'New chat');

      await _draw(tester, _small);

      bool whole(String model) {
        final name = _modelName(tester, model);
        return name.getMaxIntrinsicWidth(double.infinity) <=
            name.size.width + precisionErrorTolerance;
      }

      expect(
        [
          for (final model in ['Haiku', 'Sonnet', 'Opus', 'Fable'])
            whole(model),
        ],
        [false, false, true, false],
      );
    });

    testWidgets('when the window is 600 × 480, '
        "then each of its models' tabs shows its first letter.", (
      tester,
    ) async {
      await _open(tester, 'New chat');

      await _draw(tester, _small);

      expect(
        [
          for (final model in ['Haiku', 'Sonnet', 'Opus', 'Fable'])
            _showsFirstLetter(_modelName(tester, model)),
        ],
        [true, true, true, true],
      );
    });

    testWidgets('when the window is 600 × 480 and you pick Sonnet, '
        "then Sonnet's tab opens as Opus's gives way, a step each frame.", (
      tester,
    ) async {
      await _open(tester, 'New chat');
      await _draw(tester, _small);
      Finder tab(String model) => find
          .descendant(of: newChatCard, matching: find.text(model))
          .hitTestable()
          .first;
      await tester.tap(tab('Sonnet'));
      await tester.pump();

      final widths = await eachFrame(
        tester,
        Motion.full.medium + midMotion,
        () => (
          sonnet: tabRectOf(tester, tab('Sonnet')).width,
          opus: tabRectOf(tester, tab('Opus')).width,
        ),
      );

      final sonnet = [for (final each in widths) each.sonnet];
      final opus = [for (final each in widths) each.opus];
      expect(sonnet, stepsEachFrameTo(sonnet.last));
      expect(sonnet.last, greaterThan(sonnet.first));
      expect(opus, stepsEachFrameTo(opus.last));
      expect(opus.last, lessThan(opus.first));
    });

    testWidgets(
      'when the window is 600 × 480 and you pick Opus 4.8 from its other models, then Sonnet, '
      "then Opus 4.8's tab goes and Sonnet keeps its whole name, nothing failing on the way.",
      (tester) async {
        await openNewChat(
          tester,
          FakeBackend(chats: ChatState.atRest)
            ..models = const [claudeBeyondItsTabs],
        );
        await _draw(tester, _small);
        await searchModels(tester);
        await pickFound(tester, 'Opus 4.8');
        await settle(tester);
        expect(tabOf('Opus 4.8').hitTestable(), findsOneWidget);

        await tester.tap(tabOf('Sonnet').hitTestable());
        await settle(tester);

        expect(tester.takeException(), isNull);
        expect(tabOf('Opus 4.8').hitTestable(), findsNothing);
        expect(
          tester
              .renderObject<RenderParagraph>(tabOf('Sonnet').hitTestable())
              .didExceedMaxLines,
          isFalse,
        );
      },
    );

    testWidgets(
      'when the window is 600 × 480, '
      'then its efforts name the first, the last and the chosen, clear of each other.',
      (tester) async {
        await _open(tester, 'New chat');

        await _draw(tester, _small);

        Finder effort(String name) =>
            find.descendant(of: newChatCard, matching: find.text(name));
        expect(effort('low'), findsOneWidget);
        expect(effort('high'), findsOneWidget);
        expect(effort('max'), findsOneWidget);
        expect(
          _roomBetweenEfforts(tester, [
            'low',
            'medium',
            'high',
            'xhigh',
            'max',
          ]),
          everyElement(greaterThan(0)),
        );
      },
    );

    testWidgets('when the window is 1280 × 800, '
        'then every model and every effort is named whole.', (tester) async {
      await _open(tester, 'New chat');

      await _draw(tester, desktopDrawing);

      for (final word in [
        ...['Haiku', 'Sonnet', 'Opus', 'Fable'],
        ...['low', 'medium', 'high', 'xhigh', 'max'],
      ]) {
        final at = find
            .descendant(of: newChatCard, matching: find.text(word))
            .hitTestable();
        expect(at, findsWidgets, reason: word);
        expect(
          tester.renderObject<RenderParagraph>(at.first).didExceedMaxLines,
          isFalse,
          reason: word,
        );
      }
    });
  });
}
