import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show AgentValue;
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/folder_path.dart' show FolderPathField;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/corners.dart' show cornerIn;
import 'agent_card_test.dart'
    show agentValue, chooseAgent, openAgents, openRoles;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/row_selection.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/typed_folder.dart' show rowsSayingTab;

/// Finds [text] in the chat area.
Finder inChatArea(String text) =>
    find.descendant(of: find.byType(ChatArea), matching: find.text(text));

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// Finds the row whose first line reads [line]: a chat's name and project.
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// How much of the row whose first line reads [line] shows as it opens or
/// folds.
double rowShown(WidgetTester tester, String line) => tester
    .getSize(
      find.ancestor(
        of: rowOf(line),
        matching: find.bySubtype<SizeTransition>(),
      ),
    )
    .height;

/// The colour the row whose first line reads [line] draws its chat's name
/// in, before the project.
Color? nameColour(WidgetTester tester, String line) =>
    (tester
                .widget<Text>(
                  find.descendant(of: rowOf(line), matching: find.text(line)),
                )
                .textSpan!
            as TextSpan)
        .style!
        .color;

/// The header chip that reads [label].
Finder chip(String label) => find.widgetWithText(HeaderChip, label);

/// The menu item that reads [label].
Finder item(String label) => find.widgetWithText(MenuItem, label);

/// The composer's field.
final field = find.descendant(
  of: find.byType(Composer),
  matching: find.byType(EditableText),
);

/// How far the open menu has grown from its chip, from 0 to 1.
double menuGrowth(WidgetTester tester) => grownOf(tester, floatingMenus);

/// Opens [chat] and waits for it to fade in.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Writes [text] in the composer and sends it with Ctrl+Enter.
Future<void> sendFromComposer(WidgetTester tester, String text) async {
  await tester.enterText(field, text);
  await ctrlEnter(tester);
}

/// The project chip's field for a folder's path.
final pathField = find.descendant(
  of: floatingMenus,
  matching: find.byType(EditableText),
);

/// What the project chip's field for a path opens in.
final fieldFold = find
    .ancestor(of: pathField, matching: find.bySubtype<SizeTransition>())
    .first;

/// How far the project chip's field for a path has opened, from 0 to 1.
double fieldOpening(WidgetTester tester) =>
    tester.widget<SizeTransition>(fieldFold).sizeFactor.value;

/// The folders under the project chip's field, in order, each with whether
/// it's highlighted.
List<(String, bool)> _foldersOffered(WidgetTester tester) => [
  for (final row in tester.widgetList<Semantics>(
    find.descendant(
      of: find.descendant(
        of: floatingMenus,
        matching: find.byType(FolderPathField),
      ),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.selected != null,
      ),
    ),
  ))
    (row.properties.label!, row.properties.selected!),
];

/// Types [path] in the project chip's field and takes it, as Enter does.
Future<void> typePath(WidgetTester tester, String path) async {
  await tester.pump(motionLimit);
  await tester.enterText(pathField, path);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Pumps frames, with no time passing, until [finder] finds something.
Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var frame = 0; frame < 10 && finder.evaluate().isEmpty; frame++) {
    await tester.pump();
  }
}

/// A backend whose agents start once the test lets them, as a slow
/// machine's do.
class SlowStarts extends FakeBackend {
  SlowStarts({super.chats, super.clock});

  final _gate = Completer<void>();

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    await _gate.future;
    return super.launch(
      kind: kind,
      folder: folder,
      task: task,
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      images: images,
      name: name,
      chips: chips,
      sendId: sendId,
    );
  }

  /// Lets the start through.
  void letThrough() => _gate.complete();
}

/// A backend that fails to start agents, as a server that can't start
/// them refuses to.
class FailingStarts extends FakeBackend {
  FailingStarts({super.chats});

  /// How many starts were tried.
  var tried = 0;

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    tried++;
    throw const Refused("couldn't start the agent");
  }
}

void main() {
  readsSemantics();

  group('Given Search open,', () {
    testWidgets(
      'when you tap +, '
      'then a new chat opens in Search\'s project, in no role, named after your first message.',
      (tester) async {
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
          seeds: () => 'as56',
        );
        await showChat(tester, ChatState.search.id);

        await tapPlus(tester);
        await tester.pump(motionLimit);

        expect(inChatArea('New chat'), findsOneWidget);
        expect(chip('Larch'), findsOneWidget);
        expect(
          find.descendant(
            of: newChatCard,
            matching: find.text(
              "No role: uses Claude's default. From your first message.",
            ),
          ),
          findsOneWidget,
        );
        expect(inChatArea('named after your first message'), findsOneWidget);
      },
    );

    testWidgets('when you tap +, '
        'then the chat area says your first message starts its agent.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await showChat(tester, ChatState.search.id);

      await tapPlus(tester);
      await tester.pump(motionLimit);

      expect(
        inChatArea("Your first message starts this chat's agent."),
        findsOneWidget,
      );
    });

    testWidgets(
      'when you tap +, '
      'then the composer has the focus, asking what the chat should work on.',
      (tester) async {
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
          seeds: () => 'as56',
        );
        await showChat(tester, ChatState.search.id);

        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(find.text('What should this chat work on?'), findsOneWidget);
        expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      },
    );

    testWidgets('when you tap +, '
        'then its avatar is drawn from a seed of its own.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await showChat(tester, ChatState.search.id);

      await tapPlus(tester);
      await tester.pump(motionLimit);

      final avatar = tester.widget<ChatAvatar>(
        find.descendant(
          of: find.byType(ChatArea),
          matching: find.byType(ChatAvatar),
        ),
      );
      expect(avatar.chat.avatarSeed, 'as56');
    });

    testWidgets('when you tap +, '
        'then the new chat starts fading in.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await showChat(tester, ChatState.search.id);

      await tapPlus(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        opacityOf(tester, inChatArea('What should this chat work on?')),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when you tap +, '
        'then its row starts opening in at the top of the list.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await showChat(tester, ChatState.search.id);
      final top = tester.getTopLeft(rowOf('Retry fix · pebble_sync')).dy;

      await tapPlus(tester);
      await tester.pump(midMotion);
      final shown = rowShown(tester, 'New chat · Larch');
      await tester.pump(motionLimit);
      final full = rowShown(tester, 'New chat · Larch');

      expect(shown, inExclusiveRange(0, full));
      expect(tester.getTopLeft(rowOf('New chat · Larch')).dy, top);
    });

    testWidgets(
      'when you tap +, '
      'then its row reads Not started, and is the one selected within motion.md\'s limit.',
      (tester) async {
        await pumpApp(
          tester,
          backend: FakeBackend(chats: ChatState.atRest),
          frame: FakeFrame(),
          seeds: () => 'as56',
        );
        await showChat(tester, ChatState.search.id);

        await tapPlus(tester);
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(
          find.descendant(
            of: rowOf('New chat · Larch'),
            matching: find.text('Not started'),
          ),
          findsOneWidget,
        );
        expect(
          rowSelectionOf(tester)!.rect,
          rectMoreOrLessEquals(tester.getRect(rowOf('New chat · Larch'))),
        );
      },
    );

    testWidgets('when you tap +, '
        'then its row names it New chat, muted until its agent titles it.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await showChat(tester, ChatState.search.id);

      await tapPlus(tester);
      await tester.pump(motionLimit);

      expect(nameColour(tester, 'New chat · Larch'), Palette.light.ink3);
    });

    testWidgets('when you tap + and write, and tap + again, '
        'then it stays the one new chat, with what you wrote.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.enterText(field, 'Next: the empty state for Search.');

      await tapPlus(tester);
      await tester.pump(motionLimit);

      expect(rowOf('New chat · Larch'), findsOneWidget);
      expect(
        tester.widget<EditableText>(field).controller.text,
        'Next: the empty state for Search.',
      );
    });
  });

  testWidgets('Given no chat open, '
      'when you tap +, '
      'then the new chat opens in the latest chat\'s project.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await tapPlus(tester);
    await tester.pump(motionLimit);

    expect(chip('pebble_sync'), findsOneWidget);
  });

  testWidgets('Given no chats, '
      'when the rail shows, '
      'then + can be pressed.', (tester) async {
    await pumpApp(tester, backend: FakeBackend());

    expect(
      tester.getSemantics(find.bySemanticsLabel('New chat')),
      isSemantics(label: 'New chat', isButton: true, isEnabled: true),
    );
  });

  testWidgets('Given no chats, '
      'when you tap +, '
      'then a new chat opens in No project.', (tester) async {
    await pumpApp(tester, backend: FakeBackend());

    await tapPlus(tester);
    await tester.pump(motionLimit);

    expect(find.text('What should this chat work on?'), findsOneWidget);
    expect(chip('No project'), findsOneWidget);
  });

  group('Given no chats and a new chat,', () {
    late FakeBackend backend;

    Future<void> openNew(WidgetTester tester) async {
      backend = FakeBackend(folders: {'~/code/kestrel'});
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await tapPlus(tester);
      await tester.pump(motionLimit);
    }

    testWidgets('when you send its first message, '
        "then its agent starts in No project's own folder.", (tester) async {
      await openNew(tester);

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(backend.launched, [
        (
          AgentKind.claude,
          '~/.ruddr/agents/no_project',
          'Next: the empty state for Search.',
          'as56',
          null,
        ),
      ]);
    });

    testWidgets('when you type a folder\'s path in its project chip, '
        'then the chip names the folder\'s project.', (tester) async {
      await openNew(tester);

      await tester.tap(chip('No project'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(item('Another folder…'));
      await tester.pump();
      await typePath(tester, '~/code/kestrel');

      expect(chip('kestrel'), findsOneWidget);
      expect(floatingMenus, findsNothing);
    });

    testWidgets('when you type a folder\'s path and send its first message, '
        'then its agent starts in that folder.', (tester) async {
      await openNew(tester);
      await tester.tap(chip('No project'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(item('Another folder…'));
      await tester.pump();
      await typePath(tester, '~/code/kestrel');

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(backend.launched, [
        (
          AgentKind.claude,
          '~/code/kestrel',
          'Next: the empty state for Search.',
          'as56',
          null,
        ),
      ]);
    });
  });

  group(
    "Given Another folder… chosen in a new chat's project menu, on a machine with ~/code/kestrel and ~/code/kestrel_site,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          folders: {'~/code/kestrel', '~/code/kestrel_site'},
        ),
      );

      Future<void> openPath(WidgetTester tester) async {
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await tapPlus(tester);
        await settle(tester);
        await tester.tap(chip('No project'));
        await tester.pump();
        await settle(tester);
        await tester.tap(item('Another folder…'));
        await tester.pump();
        await settle(tester);
      }

      testWidgets(
        'when you type ~/code/kes, '
        'then both complete it under the field, the first highlighted, with none to be made (L732).',
        (tester) async {
          await openPath(tester);

          await tester.enterText(pathField, '~/code/kes');
          await settle(tester);

          expect(_foldersOffered(tester), [
            ('~/code/kestrel', true),
            ('~/code/kestrel_site', false),
          ]);
        },
      );

      testWidgets('when you type ~/code/kes, '
          'then kestrel alone says Tab, which writes it (L747).', (
        tester,
      ) async {
        await openPath(tester);

        await tester.enterText(pathField, '~/code/kes');
        await settle(tester);

        expect(rowsSayingTab(tester), ['~/code/kestrel']);
      });

      testWidgets('when you type ~/code/kes, press ↓ and press Enter, '
          'then the chat moves to kestrel_site, and the menu goes (L732).', (
        tester,
      ) async {
        await openPath(tester);
        await tester.enterText(pathField, '~/code/kes');
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await settle(tester);

        expect(chip('kestrel_site'), findsOneWidget);
        expect(floatingMenus, findsNothing);
      });

      testWidgets('when you type ~/code/kes and press Tab, '
          'then the path reads ~/code/kestrel/ (L732).', (tester) async {
        await openPath(tester);
        await tester.enterText(pathField, '~/code/kes');
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await settle(tester);

        expect(
          tester.widget<EditableText>(pathField).controller.text,
          '~/code/kestrel/',
        );
      });

      testWidgets(
        'when you type ~/code/kes and click ~/code/kestrel_site under it, '
        'then the chat moves to kestrel_site (L732).',
        (tester) async {
          await openPath(tester);
          await tester.enterText(pathField, '~/code/kes');
          await settle(tester);

          await tester.tap(find.text('~/code/kestrel_site'));
          await tester.pump();
          await settle(tester);

          expect(chip('kestrel_site'), findsOneWidget);
        },
      );

      testWidgets(
        'when you press Escape in the field, '
        'then Another folder… is back in its place, the menu open still (L732).',
        (tester) async {
          await openPath(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await settle(tester);

          expect(item('Another folder…'), findsOneWidget);
          expect(pathField, findsNothing);
        },
      );
    },
  );

  group('Given a new chat opened from Search, moved to a folder that isn\'t '
      'there,', () {
    late FakeBackend backend;

    Future<void> openNew(WidgetTester tester) async {
      backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(item('Another folder…'));
      await tester.pump();
      await typePath(tester, '~/code/nowhere');
    }

    testWidgets('when you send its first message, '
        'then nothing starts, and the failure is reported.', (tester) async {
      await openNew(tester);

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(
        find.textContaining('Not sent · no folder at ', findRichText: true),
        findsOneWidget,
      );
      expect(backend.launched, isEmpty);
    });

    testWidgets('when you send its first message, '
        'then it comes back to the field.', (tester) async {
      await openNew(tester);

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();
      tester.takeException();

      expect(
        tester.widget<EditableText>(field).controller.text,
        'Next: the empty state for Search.',
      );
    });
  });

  group('Given a new chat opened from Search,', () {
    testWidgets(
      'when you open its project chip, '
      "then its menu lists the projects in the order they were made, as the rail's foot does, then No project, then Another folder….",
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await tester.tap(chip('Larch'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          tester
              .widgetList<MenuItem>(find.byType(MenuItem))
              .map((i) => i.label),
          [
            'Larch',
            'field_notebook',
            'kestrel',
            'Basalt upkeep',
            'pebble_sync',
            'No project',
            'Another folder…',
          ],
        );
      },
    );

    testWidgets('when you open its project chip, '
        'then its menu checks Larch alone.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);

      final checks = find.descendant(
        of: floatingMenus,
        matching: findGlyph(Glyphs.check),
      );
      expect(checks, findsOneWidget);
      expect(
        find.descendant(of: item('Larch'), matching: checks),
        findsOneWidget,
      );
    });

    testWidgets('when you open its project chip, '
        'then the menu starts growing from the chip.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(menuGrowth(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when you open its project chip, '
        'then within motion.md\'s limit the menu is open under the chip.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(chip('Larch'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(menuGrowth(tester), 1);
      final menu = tester.getRect(floatingMenus);
      final anchor = tester.getRect(chip('Larch'));
      expect(menu.left, anchor.left);
      expect(menu.top, greaterThanOrEqualTo(anchor.bottom));
    });

    testWidgets(
      'when you tap Another folder… in its project menu, '
      "then within motion.md's limit its field takes the menu's corners less how far in from the menu's edge it stands.",
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await tester.tap(chip('Larch'));
        await tester.pump();
        await tester.pump(motionLimit);

        await tester.tap(item('Another folder…'));
        await tester.pump();
        await tester.pump(motionLimit);

        final (:corner, :inset) = cornerIn(
          tester,
          find
              .ancestor(of: pathField, matching: find.byType(DecoratedBox))
              .first,
          floatingMenus,
        );
        expect(corner, Radii.inside(Radii.float, inset));
      },
    );

    testWidgets('when you tap Another folder… in its project menu, '
        'then the path\'s field starts opening in its place.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tap(item('Another folder…'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(item('Another folder…'), findsOneWidget);
      expect(fieldOpening(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when you tap Another folder… in its project menu, '
        'then within motion.md\'s limit the path\'s field is open where '
        'Another folder… was, in a menu as wide.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);
      final menu = tester.getRect(floatingMenus);
      final another = tester.getRect(item('Another folder…'));

      await tester.tap(item('Another folder…'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(item('Another folder…'), findsNothing);
      expect(fieldOpening(tester), 1);
      expect(tester.getRect(fieldFold).top, another.top);
      expect(tester.getRect(floatingMenus).width, menu.width);
    });

    testWidgets('when you choose kestrel from its project menu, '
        'then the chat and its row move to kestrel.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tap(item('kestrel'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(chip('kestrel'), findsOneWidget);
      expect(rowOf('New chat · kestrel'), findsOneWidget);
    });

    testWidgets('when you choose kestrel from its project menu, '
        'then the menu folds back into the chip within motion.md\'s limit.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tap(item('kestrel'));
      await tester.pump();
      await tester.pump(midMotion);
      final folding = menuGrowth(tester);
      await tester.pump(motionLimit);

      expect(folding, inExclusiveRange(0, 1));
      expect(floatingMenus, findsNothing);
    });

    testWidgets(
      'when you choose kestrel from its project menu and send its first message, '
      'then its agent starts in kestrel.',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await tester.tap(chip('Larch'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.tap(item('kestrel'));
        await tester.pump();

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        expect(backend.launched.single.$2, '~/code/kestrel');
      },
    );

    testWidgets('when you press Escape in its project menu, '
        'then the menu closes.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(floatingMenus, findsNothing);
    });

    testWidgets('when you open its project chip, '
        'then the composer keeps the focus.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    });

    testWidgets('when you tap outside its project menu, '
        'then the menu closes and the chat stays in Larch.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);

      await tester.tap(
        inChatArea("Your first message starts this chat's agent."),
      );
      await tester.pump();
      await tester.pump(motionLimit);

      expect(floatingMenus, findsNothing);
      expect(chip('Larch'), findsOneWidget);
    });

    testWidgets(
      'when you open the roles on its card, '
      'then they offer No role, checked, Coordinator and the server\'s other roles, Empty for a team, then Roles and teams….',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await openRoles(tester);

        expect(
          tester
              .widgetList<MenuItem>(find.byType(MenuItem))
              .map((i) => i.label),
          [
            'No role',
            'Coordinator',
            'Implementer',
            'Reviewer',
            'Empty',
            'Roles and teams…',
          ],
        );
        expect(
          find.descendant(
            of: item('No role'),
            matching: findGlyph(Glyphs.check),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when you open the agents on its card, '
        'then they offer Claude, checked, or Codex.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await openAgents(tester);

      final agents = tester.widgetList<MenuItem>(find.byType(MenuItem));
      expect(agents.map((item) => item.label), ['Claude', 'Codex']);
      expect(agents.where((item) => item.chosen).map((item) => item.label), [
        'Claude',
      ]);
    });

    testWidgets('when you choose Codex from the agents on its card, '
        'then its Agent row names Codex.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await chooseAgent(tester, 'Codex');

      expect(tester.widget<AgentValue>(agentValue).agent.kind, AgentKind.codex);
    });

    testWidgets(
      'when you choose Codex from the agents on its card and send its first message, '
      'then Codex\'s agent starts.',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await chooseAgent(tester, 'Codex');

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        expect(backend.launched.single.$1, AgentKind.codex);
      },
    );

    testWidgets(
      'when you send its first message, '
      'then its agent starts on Claude in Larch in no role, with it as its task, under the avatar\'s seed.',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        expect(backend.launched, [
          (
            AgentKind.claude,
            '~/code/Larch',
            'Next: the empty state for Search.',
            'as56',
            null,
          ),
        ]);
      },
    );

    testWidgets('when its first message starts its agent, '
        'then the chat carries on in place, without fading in again.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await pumpUntilFound(
        tester,
        inThread('Next: the empty state for Search.'),
      );

      expect(
        opacityOf(tester, inThread('Next: the empty state for Search.')),
        1,
      );
    });

    testWidgets('when its first message starts its agent, '
        'then its row carries on in place, without opening in again.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      final full = rowShown(tester, 'New chat · Larch');

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await pumpUntilFound(
        tester,
        inThread('Next: the empty state for Search.'),
      );

      expect(rowShown(tester, 'New chat · Larch'), full);
    });

    testWidgets('when its first message starts its agent, '
        'then the composer keeps the focus.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await pumpUntilFound(
        tester,
        inThread('Next: the empty state for Search.'),
      );

      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    });

    testWidgets('when its first message starts its agent, '
        'then its header names it New chat, muted, in Larch.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await pumpUntilFound(
        tester,
        inThread('Next: the empty state for Search.'),
      );

      expect(
        tester.widget<Text>(inChatArea('New chat')).style!.color,
        Palette.light.ink3,
      );
      expect(inChatArea('Larch'), findsOneWidget);
      expect(chip('Larch'), findsNothing);
    });

    testWidgets('when you send a second message while its agent starts, '
        'then it goes to that agent once it has started.', (tester) async {
      final slow = SlowStarts(chats: ChatState.atRest);
      final backend = slow;
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      await sendFromComposer(tester, 'Both widths, please.');
      await tester.pump();
      final before = [...slow.sent];
      slow.letThrough();
      await deliver(tester);

      expect(before, isEmpty);
      expect(slow.sent, [(const ChatId(9), 'Both widths, please.')]);
    });

    testWidgets('when you open another chat, '
        'then its row starts folding away.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      final full = rowShown(tester, 'New chat · Larch');

      await tester.tap(rowOf('Search · Larch'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(rowShown(tester, 'New chat · Larch'), inExclusiveRange(0, full));
    });

    testWidgets('when you open another chat, '
        'then its row is gone within motion.md\'s limit.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(rowOf('Search · Larch'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(rowOf('New chat · Larch'), findsNothing);
    });
  });

  group(
    'Given a new chat opened from Search, and a server that fails to start agents,',
    () {
      testWidgets('when you send its first message, '
          'then it comes back to the field.', (tester) async {
        final backend = FailingStarts(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();
        tester.takeException();

        expect(
          tester.widget<EditableText>(field).controller.text,
          'Next: the empty state for Search.',
        );
      });

      testWidgets('when you send its first message twice, '
          'then its agent\'s start is tried each time.', (tester) async {
        final backend = FailingStarts(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();
        await ctrlEnter(tester);
        await tester.pump();

        expect(backend.tried, 2);
      });
    },
  );

  group('Given reduced motion and Search open,', () {
    testWidgets('when you tap +, '
        'then the next frame shows the new chat and its row in full.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await tapPlus(tester);
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(
        opacityOf(tester, inChatArea('What should this chat work on?')),
        1,
      );
      expect(
        rowShown(tester, 'New chat · Larch'),
        rowShown(tester, 'Search · Larch'),
      );
    });

    testWidgets('when you tap + and open its project chip, '
        'then the next frame shows its menu in full.', (tester) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump();

      await tester.tap(chip('Larch'));
      await tester.pump();

      expect(moving(tester), isFalse);
      expect(menuGrowth(tester), 1);
    });
  });
}
