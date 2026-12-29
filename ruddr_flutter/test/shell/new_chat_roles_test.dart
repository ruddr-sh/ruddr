import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/templates.dart' show inRolesView, rolesView;
import 'agent_card_test.dart' as card show openRoles, roleMenu;
import 'agent_card_test.dart' show agentValue, chooseAgent, roleValueOf;
import 'new_chat_test.dart' as fresh;

/// A backend whose roles come once the test lets them, as a slow server's
/// do.
class HeldRoles extends FakeBackend {
  HeldRoles({super.chats, super.threads, super.roleFiles, super.clock});

  // Made in the test, as it first holds or lets the roles through: one made
  // in a group's setUp, outside the test's fake time, would let them come
  // only after the test.
  late final _gate = Completer<void>();

  @override
  Future<List<Role>> roles({ProjectId? project}) async {
    await _gate.future;
    return super.roles(project: project);
  }

  /// Lets the roles come.
  void letThrough() => _gate.complete();
}

/// A backend whose roles, and then its agents' starts, each come once the
/// test lets them.
class HeldRolesAndStarts extends HeldRoles {
  HeldRolesAndStarts({super.chats, super.roleFiles});

  final _starts = Completer<void>();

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
    await _starts.future;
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

  /// Lets the starts through.
  void letStartsThrough() => _starts.complete();
}

/// A backend that can't be reached for its roles, as a server that is down.
class UnreachableRoles extends FakeBackend {
  UnreachableRoles({super.chats});

  @override
  Future<List<Role>> roles({ProjectId? project}) async =>
      throw StateError('The server is down.');
}

/// What the open menu's items read, in order.
List<String> menuItems(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(find.byType(MenuItem)))
    item.label,
];

/// The check on the menu item that reads [label], the choice made.
Finder checkOn(String label) =>
    find.descendant(of: fresh.item(label), matching: findGlyph(Glyphs.check));

/// The agent the open card's Agent row names.
AgentKind runsOn(WidgetTester tester) =>
    tester.widget<AgentValue>(agentValue).agent.kind;

/// How far what holds the menu item that reads [label] has opened, from 0
/// to 1.
double opened(WidgetTester tester, String label) => tester
    .widget<SizeTransition>(
      find
          .ancestor(
            of: fresh.item(label),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .sizeFactor
    .value;

/// How far what [finder] finds has faded in, from none, 0, to whole, 1,
/// through each fade around it.
double fadedOf(WidgetTester tester, Finder finder) => tester
    .widgetList<FadeTransition>(
      find.ancestor(of: finder, matching: find.byType(FadeTransition)),
    )
    .fold(1.0, (faded, fade) => faded * fade.opacity.value);

/// Opens the roles on the new chat's card, standing in its chat area, and
/// waits for them to drop down.
Future<void> openRoles(WidgetTester tester) => card.openRoles(tester);

/// Taps what the open menu reads as [label], and waits for what it moves.
Future<void> choose(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: floatingMenus, matching: find.text(label)),
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group('Given a new chat opened from Search, on a server with its shipped roles,', () {
    testWidgets('when you choose Reviewer from the roles on its card, '
        'then the Role row on its card reads Reviewer.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      await choose(tester, 'Reviewer');

      expect(roleValueOf(tester), 'Reviewer');
    });

    testWidgets('when you choose Reviewer from the roles on its card, '
        'then the roles fold away, and its card stays.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      await choose(tester, 'Reviewer');

      expect(
        (
          roles: card.roleMenu.evaluate().length,
          card: find.byType(NewChatCard).evaluate().length,
        ),
        (roles: 0, card: 1),
      );
    });

    testWidgets(
      'when you choose Reviewer from the roles on its card and open it again, '
      'then Reviewer is checked.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        await choose(tester, 'Reviewer');
        await openRoles(tester);

        expect(checkOn('Reviewer'), findsOneWidget);
        expect(checkOn('Coordinator'), findsNothing);
      },
    );

    testWidgets(
      'when you choose Reviewer from the roles on its card , '
      'then the Agent row on its card reads Codex, the agent the reviewer\'s file names.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        await choose(tester, 'Reviewer');

        expect(runsOn(tester), AgentKind.codex);
      },
    );

    testWidgets('when you choose Reviewer from the roles on its card, '
        'then the chat area says your first message starts its reviewer.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      await choose(tester, 'Reviewer');

      expect(
        fresh.inChatArea("Your first message starts this chat's reviewer."),
        findsOneWidget,
      );
    });

    testWidgets(
      'when you choose Reviewer from the roles on its card and send its first message, '
      'then its reviewer starts on Codex.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        await choose(tester, 'Reviewer');
        await fresh.sendFromComposer(tester, 'Review the change below.');
        await tester.pump();

        expect(
          [for (final (kind, _, _, _, role) in backend.launched) (kind, role)],
          [(AgentKind.codex, 'reviewer')],
        );
      },
    );

    testWidgets(
      'when you choose Reviewer and Claude as its agent, and send its first message, '
      'then its reviewer starts on Claude.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        await choose(tester, 'Reviewer');
        await chooseAgent(tester, 'Claude');
        await fresh.sendFromComposer(tester, 'Review the change below.');
        await tester.pump();

        expect(
          [for (final (kind, _, _, _, role) in backend.launched) (kind, role)],
          [(AgentKind.claude, 'reviewer')],
        );
      },
    );

    testWidgets(
      'when you choose Codex as its agent and Implementer after it, '
      'then the Agent row on its card reads Claude, the agent the implementer\'s file names.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await chooseAgent(tester, 'Codex');
        await openRoles(tester);
        await choose(tester, 'Implementer');

        expect(runsOn(tester), AgentKind.claude);
      },
    );

    testWidgets('when you choose Reviewer and No role after it, '
        'then the Agent row on its card keeps Codex.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      await choose(tester, 'Reviewer');
      await openRoles(tester);
      await choose(tester, 'No role');

      expect(runsOn(tester), AgentKind.codex);
    });

    testWidgets('when you choose No role from the roles on its card, '
        'then the Role row on its card reads Add a role.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      await choose(tester, 'No role');

      expect(roleValueOf(tester), 'Add a role');
    });

    testWidgets('when you choose No role from the roles on its card, '
        'then the chat area says your first message starts its agent.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      await choose(tester, 'No role');

      expect(
        fresh.inChatArea("Your first message starts this chat's agent."),
        findsOneWidget,
      );
    });

    testWidgets(
      'when you choose No role from the roles on its card and send its first message, '
      'then its agent starts on Claude, in no role.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        await choose(tester, 'No role');
        await fresh.sendFromComposer(tester, 'Next: the empty state.');
        await tester.pump();

        expect(
          [for (final (kind, _, _, _, role) in backend.launched) (kind, role)],
          [(AgentKind.claude, null)],
        );
      },
    );
  });

  testWidgets(
    'Given a new chat on the phone, pushed over Home, on a server with its shipped roles, '
    'when you choose Reviewer from the roles on its card, '
    'then the Role row on its card reads Reviewer.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        ),
      );
      await chooseNewChat(tester);
      await settle(tester);
      await openRoles(tester);

      await tester.tap(fresh.item('Reviewer'));
      await settle(tester);

      expect(roleValueOf(tester), 'Reviewer');
    },
  );

  group(
    'Given the phone at Home, on a server with its shipped roles, the coordinator\'s among them,',
    () {
      testWidgets('when New chat is chosen from Home\'s +, '
          'then the Role row on its card reads Add a role.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(
            chats: ChatState.atRest,
            roleFiles: FakeBackend.shippedRoles,
          ),
        );

        await chooseNewChat(tester);
        await settle(tester);

        expect(roleValueOf(tester), 'Add a role');
      });

      testWidgets(
        'when New chat is chosen from Home\'s + and its first message is sent, '
        'then its agent starts in no role.',
        (tester) async {
          setPhoneDrawingSize(tester);
          final backend = FakeBackend(
            chats: ChatState.atRest,
            roleFiles: FakeBackend.shippedRoles,
          );
          await pumpApp(tester, backend: backend);

          await chooseNewChat(tester);
          await settle(tester);
          await fresh.sendFromComposer(tester, 'Next: the empty state.');
          await tester.pump();

          expect([for (final launch in backend.launched) launch.$5], [null]);
        },
      );
    },
  );

  group('Given a server whose roles have no coordinator\'s,', () {
    testWidgets('when you open a new chat from Search, '
        'then the Role row on its card reads Add a role.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: const [
          Role(name: 'implementer', agent: AgentKind.claude),
          Role(name: 'reviewer', agent: AgentKind.codex),
        ],
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(roleValueOf(tester), 'Add a role');
    });

    testWidgets(
      'when you open a new chat from Search and the roles on its card, '
      'then it offers No role, checked, the server\'s roles, and Empty for a team.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(name: 'implementer', agent: AgentKind.claude),
            Role(name: 'reviewer', agent: AgentKind.codex),
          ],
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await openRoles(tester);

        expect(menuItems(tester), [
          'No role',
          'Implementer',
          'Reviewer',
          'Empty',
          'Roles and teams…',
        ]);
        expect(checkOn('No role'), findsOneWidget);
      },
    );

    testWidgets(
      'when you open a new chat from Search and send its first message, '
      'then its agent starts in no role.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(name: 'implementer', agent: AgentKind.claude),
            Role(name: 'reviewer', agent: AgentKind.codex),
          ],
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await fresh.sendFromComposer(tester, 'Next: the empty state.');
        await tester.pump();

        expect([for (final launch in backend.launched) launch.$5], [null]);
      },
    );
  });

  group('Given a server whose coordinator\'s file runs it on Codex,', () {
    const codexCoordinator = [
      Role(name: Role.coordinator, agent: AgentKind.codex),
    ];

    testWidgets(
      'when you open a new chat from Search, choose Coordinator from the roles on its card , '
      'then the Agent row on its card reads Codex.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: codexCoordinator,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await openRoles(tester);
        await choose(tester, 'Coordinator');

        expect(runsOn(tester), AgentKind.codex);
      },
    );

    testWidgets(
      'when you open a new chat from Search, choose Coordinator from the roles on its card and send its first message, '
      'then its coordinator starts on Codex.',
      (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: codexCoordinator,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await openRoles(tester);
        await choose(tester, 'Coordinator');
        await fresh.sendFromComposer(tester, 'Next: the empty state.');
        await tester.pump();

        expect(
          [for (final (kind, _, _, _, role) in backend.launched) (kind, role)],
          [(AgentKind.codex, 'coordinator')],
        );
      },
    );
  });

  group('Given a server whose roles are yet to come,', () {
    testWidgets('when you open a new chat from Search, '
        'then the Role row on its card reads Add a role.', (tester) async {
      final backend = HeldRoles(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(roleValueOf(tester), 'Add a role');
    });

    testWidgets(
      'when you open a new chat from Search and the roles on its card, '
      'then it offers Coordinator and No role, checked.',
      (tester) async {
        final backend = HeldRoles(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await openRoles(tester);

        expect(menuItems(tester), [
          'No role',
          'Coordinator',
          'Roles and teams…',
        ]);
        expect(checkOn('No role'), findsOneWidget);
      },
    );

    testWidgets(
      'when you open a new chat from Search and the roles on its card, '
      'then still bars stand under Coordinator, where the rest will be, above Roles and teams… (A345).',
      (tester) async {
        final backend = HeldRoles(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await openRoles(tester);

        final bars = find.descendant(
          of: card.roleMenu,
          matching: find.byType(StillBars),
        );
        expect(
          tester.getRect(fresh.item('Coordinator')).bottom <=
                  tester.getRect(bars).top &&
              tester.getRect(bars).bottom <=
                  tester.getRect(fresh.item('Roles and teams…')).top,
          isTrue,
        );
      },
    );

    testWidgets(
      'when you open a new chat from Search and send its first message, '
      'then its agent starts on Claude in no role.',
      (tester) async {
        final backend = HeldRoles(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await fresh.sendFromComposer(tester, 'Next: the empty state.');
        await tester.pump();

        expect(
          [for (final (kind, _, _, _, role) in backend.launched) (kind, role)],
          [(AgentKind.claude, null)],
        );
      },
    );
  });

  group(
    'Given a new chat opened from Search with the roles on its card dropped down, its server\'s shipped roles yet to come,',
    () {
      testWidgets('when they come, '
          'then the server\'s other roles start opening in place.', (
        tester,
      ) async {
        final backend = HeldRoles(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        backend.letThrough();
        await deliver(tester);
        await tester.pump(midMotion);

        expect(opened(tester, 'Implementer'), inExclusiveRange(0, 1));
      });

      testWidgets(
        'when they come, '
        'then the server\'s other roles fade in as they open (loading.md, *Motion*).',
        (tester) async {
          final backend = HeldRoles(
            chats: ChatState.atRest,
            roleFiles: FakeBackend.shippedRoles,
          );
          await pumpApp(tester, backend: backend, seeds: () => 'as56');
          await fresh.showChat(tester, ChatState.search.id);
          await tapPlus(tester);
          await tester.pump(motionLimit);
          await tester.pump();
          await openRoles(tester);

          backend.letThrough();
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            fadedOf(tester, fresh.item('Implementer')),
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets(
        'when they come, '
        'then within motion.md\'s limit the roles offer Coordinator, No role, checked, the server\'s other roles, and Empty for a team.',
        (tester) async {
          final backend = HeldRoles(
            chats: ChatState.atRest,
            roleFiles: FakeBackend.shippedRoles,
          );
          await pumpApp(tester, backend: backend, seeds: () => 'as56');
          await fresh.showChat(tester, ChatState.search.id);
          await tapPlus(tester);
          await tester.pump(motionLimit);
          await tester.pump();
          await openRoles(tester);

          backend.letThrough();
          await deliver(tester);
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(menuItems(tester), [
            'No role',
            'Coordinator',
            'Implementer',
            'Reviewer',
            'Empty',
            'Roles and teams…',
          ]);
          expect(checkOn('No role'), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given a new chat opened from Search with the roles on its card dropped down, its server\'s roles yet to come, with no coordinator\'s among them,',
    () {
      testWidgets('when they come, '
          'then Coordinator starts folding away in place.', (tester) async {
        final backend = HeldRoles(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(name: 'implementer', agent: AgentKind.claude),
            Role(name: 'reviewer', agent: AgentKind.codex),
          ],
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        backend.letThrough();
        await deliver(tester);
        await tester.pump(midMotion);

        expect(opened(tester, 'Coordinator'), inExclusiveRange(0, 1));
      });

      testWidgets(
        'when they come, '
        'then within motion.md\'s limit the roles offer No role, checked, the server\'s roles, and Empty for a team.',
        (tester) async {
          final backend = HeldRoles(
            chats: ChatState.atRest,
            roleFiles: const [
              Role(name: 'implementer', agent: AgentKind.claude),
              Role(name: 'reviewer', agent: AgentKind.codex),
            ],
          );
          await pumpApp(tester, backend: backend, seeds: () => 'as56');
          await fresh.showChat(tester, ChatState.search.id);
          await tapPlus(tester);
          await tester.pump(motionLimit);
          await tester.pump();
          await openRoles(tester);

          backend.letThrough();
          await deliver(tester);
          final moved = await settle(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(menuItems(tester), [
            'No role',
            'Implementer',
            'Reviewer',
            'Empty',
            'Roles and teams…',
          ]);
          expect(checkOn('No role'), findsOneWidget);
        },
      );

      testWidgets('when they come, '
          'then the Role row on its card reads Add a role.', (tester) async {
        final backend = HeldRoles(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(name: 'implementer', agent: AgentKind.claude),
            Role(name: 'reviewer', agent: AgentKind.codex),
          ],
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        backend.letThrough();
        await deliver(tester);
        await settle(tester);

        expect(roleValueOf(tester), 'Add a role');
      });
    },
  );

  testWidgets(
    'Given reduced motion and a new chat opened from Search with the roles on its card dropped down, its server\'s shipped roles yet to come, '
    'when they come, '
    'then the next frame shows the server\'s other roles in full.',
    (tester) async {
      setReducedMotion(tester);
      final backend = HeldRoles(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      backend.letThrough();
      await deliver(tester);

      expect(moving(tester), isFalse);
      expect(opened(tester, 'Implementer'), 1);
    },
  );

  group(
    'Given a new chat opened from Search, its server\'s shipped roles yet to come,',
    () {
      testWidgets('when you choose Codex as its agent and they come, '
          'then the Agent row on its card keeps Codex.', (tester) async {
        final backend = HeldRoles(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        await chooseAgent(tester, 'Codex');
        backend.letThrough();
        await deliver(tester);
        await settle(tester);

        expect(runsOn(tester), AgentKind.codex);
      });

      testWidgets('when you choose No role and they come, '
          'then the Role row on its card keeps Add a role.', (tester) async {
        final backend = HeldRoles(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        );
        await pumpApp(tester, backend: backend, seeds: () => 'as56');
        await fresh.showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRoles(tester);

        await choose(tester, 'No role');
        backend.letThrough();
        await deliver(tester);
        await settle(tester);

        expect(roleValueOf(tester), 'Add a role');
      });

      testWidgets(
        'when you choose Codex as its agent and Coordinator after it, and they come, '
        'then the Agent row on its card reads Claude, the agent the coordinator\'s file names.',
        (tester) async {
          final backend = HeldRoles(
            chats: ChatState.atRest,
            roleFiles: FakeBackend.shippedRoles,
          );
          await pumpApp(tester, backend: backend, seeds: () => 'as56');
          await fresh.showChat(tester, ChatState.search.id);
          await tapPlus(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          await chooseAgent(tester, 'Codex');
          await openRoles(tester);
          await choose(tester, 'Coordinator');
          backend.letThrough();
          await deliver(tester);

          expect(runsOn(tester), AgentKind.claude);
        },
      );
    },
  );

  testWidgets('Given a server that can\'t be reached for its roles, '
      'when you open a new chat from Search and the roles on its card, '
      'then it offers Coordinator and No role, checked.', (tester) async {
    final backend = UnreachableRoles(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend, seeds: () => 'as56');
    await fresh.showChat(tester, ChatState.search.id);
    await tapPlus(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    await openRoles(tester);

    expect(menuItems(tester), ['No role', 'Coordinator', 'Roles and teams…']);
    expect(checkOn('No role'), findsOneWidget);
  });

  group(
    "Given a server that can't be reached for its roles, its read of them over,",
    () {
      late UnreachableRoles backend;

      setUp(() => backend = UnreachableRoles(chats: ChatState.atRest));

      testWidgets(
        'when you open a new chat from Search and the roles on its card, '
        'then no still bars stand in them, as no roles come (A345).',
        (tester) async {
          await pumpApp(tester, backend: backend, seeds: () => 'as56');
          await fresh.showChat(tester, ChatState.search.id);
          await tapPlus(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          await openRoles(tester);

          expect(
            find.descendant(
              of: card.roleMenu,
              matching: find.byType(StillBars),
            ),
            findsNothing,
          );
        },
      );

      testWidgets(
        'when you open a new chat on the phone and the roles on its card, '
        'then no still bars stand in them, as no roles come (A345).',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await chooseNewChat(tester);
          await settle(tester);

          await openRoles(tester);
          await settle(tester);

          expect(
            find.descendant(
              of: card.roleMenu,
              matching: find.byType(StillBars),
            ),
            findsNothing,
          );
        },
      );
    },
  );

  testWidgets(
    'Given a new chat opened from Search as its reviewer, whose role the server has dropped since, '
    'when you send its first message, '
    'then it comes back to the field.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);
      await choose(tester, 'Reviewer');
      backend.roleFiles = [
        for (final role in FakeBackend.shippedRoles)
          if (role.name != 'reviewer') role,
      ];

      await fresh.sendFromComposer(tester, 'Review the change below.');
      await tester.pump();

      expect(find.text('Not sent · no role reviewer'), findsOneWidget);
      expect(
        tester.widget<EditableText>(fresh.field).controller.text,
        'Review the change below.',
      );
    },
  );

  testWidgets(
    'Given a server that gained a role after a new chat came and went, '
    'when + opens another and you open the roles on its card, '
    'then it offers the role gained.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await fresh.showChat(tester, ChatState.search.id);
      backend.roleFiles = [
        ...FakeBackend.shippedRoles,
        const Role(name: 'tester', agent: AgentKind.claude),
      ];

      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await openRoles(tester);

      expect(fresh.item('Tester'), findsOneWidget);
    },
  );

  group('Given a new chat on a server with its shipped roles, in no role,', () {
    // Opened from Search on the desktop, light or dark.
    Future<void> onDesktop(WidgetTester tester, Brightness theme) async {
      setSystemBrightness(tester, theme);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        ),
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await settle(tester);
    }

    // Chosen from Home's + on the phone, light or dark, over its bars.
    Future<void> onPhone(WidgetTester tester, Brightness theme) async {
      setSystemBrightness(tester, theme);
      const bars = FakeViewPadding(top: 30, bottom: 24);
      tester.view.padding = bars;
      tester.view.viewPadding = bars;
      addTearDown(tester.view.reset);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          roleFiles: FakeBackend.shippedRoles,
        ),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);
    }

    testWidgets(
      'when you click Roles and teams… in the roles on its card on the desktop and what moves ends, '
      'then Roles and teams takes the chat area with no card left over it (L374).',
      (tester) async {
        await onDesktop(tester, Brightness.light);
        await openRoles(tester);

        await tester.tap(fresh.item('Roles and teams…'));
        await settle(tester);

        expect(
          (
            view: rolesView.evaluate().length,
            card: find
                .byType(RunsOnCard, skipOffstage: false)
                .evaluate()
                .length,
          ),
          (view: 1, card: 0),
        );
      },
    );

    testWidgets('when it is captured on the desktop in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await onDesktop(tester, Brightness.light);

      expect(await captureWindow(tester, 'l130/desktop.light'), desktopDrawing);
    });

    testWidgets('when it is captured on the desktop in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      await onDesktop(tester, Brightness.dark);

      expect(await captureWindow(tester, 'l130/desktop.dark'), desktopDrawing);
    });

    testWidgets('when it is captured on the phone in the light theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      await onPhone(tester, Brightness.light);

      expect(await captureWindow(tester, 'l130/phone.light'), phoneDrawing);
    });

    testWidgets('when it is captured on the phone in the dark theme, '
        "then the capture is the phone's drawing's size.", (tester) async {
      await onPhone(tester, Brightness.dark);

      expect(await captureWindow(tester, 'l130/phone.dark'), phoneDrawing);
    });
  });

  testWidgets(
    "Given a server with its shipped roles and kestrel's own planner, "
    'when you open a new chat from Search, move it to kestrel by its project chip and open the roles on its card, '
    "then it offers kestrel's planner before yours, and Empty for a team after them.",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
        projectRoles: {
          Projects.kestrel.id: const [
            Role(
              name: 'planner',
              agent: AgentKind.claude,
              place: TemplatePlace.project,
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(fresh.chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(fresh.item('kestrel'));
      await settle(tester);
      await openRoles(tester);

      expect(menuItems(tester), [
        'No role',
        'Planner',
        'Coordinator',
        'Implementer',
        'Reviewer',
        'Empty',
        'Roles and teams…',
      ]);
    },
  );

  testWidgets(
    "Given a server with its shipped roles and kestrel's own planner, "
    'when you open a new chat from Search, move it to kestrel by its project chip and click Roles and teams… in the roles on its card, '
    "then Roles and teams opens at kestrel, its planner among the roles.",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: FakeBackend.shippedRoles,
        projectRoles: {
          Projects.kestrel.id: const [
            Role(
              name: 'planner',
              agent: AgentKind.claude,
              place: TemplatePlace.project,
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await fresh.showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(fresh.chip('Larch'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(fresh.item('kestrel'));
      await settle(tester);

      await openRoles(tester);
      await tester.tap(fresh.item('Roles and teams…'));
      await deliver(tester);
      await settle(tester);

      expect(inRolesView(find.text('planner')), findsWidgets);
    },
  );
}
