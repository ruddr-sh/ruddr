import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart' show Role;
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show RunsOnFoot;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show NewChatProjectChip;

import '../shell/agent_card_models_test.dart'
    show antigravityBeyondItsTab, grokBeyondItsTabs;
import 'agents.dart';
import 'app.dart';
import 'fixtures.dart';
import 'motion.dart';
import 'phone.dart';
import 'templates.dart' show itemSaying;

/// A new chat's card as it stands on the phone and the desktop, its server
/// describing Claude, Codex, Antigravity and Grok (picker.md, *A new chat*;
/// A820).
abstract final class NewChatOn {
  /// A project with a long name.
  static const tideTables = Project(
    id: ProjectId(6),
    name: 'harbor-tide-tables-and-moorings',
    folder: '~/code/harbor-tide-tables-and-moorings',
    palette: ProjectPalette.warm,
  );

  /// A role whose file names Grok on Grok 4.7 · high, and one whose file names
  /// Grok alone.
  static const pilot = Role(
    name: 'pilot',
    agent: AgentKind('grok'),
    model: 'Grok 4.7',
    effort: 'high',
  );
  static const lookout = Role(name: 'lookout', agent: AgentKind('grok'));

  /// A role whose file names Claude on Opus · max, and one whose file names
  /// Claude alone.
  static const keeper = Role(
    name: 'keeper',
    agent: AgentKind.claude,
    model: 'Opus',
    effort: 'max',
  );
  static const deckhand = Role(name: 'deckhand', agent: AgentKind.claude);

  /// The chats at rest, every project and [tideTables], and the four agents
  /// with their models.
  static FakeBackend backend() => onAll(
    FakeBackend(
      chats: ChatState.atRest,
      projects: const [...Projects.all, tideTables],
    ),
  );

  /// [backend], describing the four agents, with their models and the roles.
  static FakeBackend onAll(FakeBackend backend) => backend
    ..described = withGrok
    ..roleFiles = const [pilot, lookout, keeper, deckhand]
    ..models = [...backend.models, antigravityBeyondItsTab, grokBeyondItsTabs];
}

/// Starts the app on [backend] on a phone, its screen [size], and opens a new
/// chat from Home.
Future<void> openNewChatOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = phoneDrawing,
}) async {
  setWindowSize(tester, size);
  await pumpApp(tester, backend: backend, seeds: () => 'as56');
  await chooseNewChat(tester);
  await settle(tester);
}

/// The new chat's project's chip.
Finder get newChatChip => find.byType(NewChatProjectChip);

/// Opens the new chat's project's menu, and chooses what reads [label] in it.
Future<void> chooseNewChatsProject(WidgetTester tester, String label) async {
  await tester.tap(newChatChip);
  await settle(tester);
  await tester.tap(itemSaying(label));
  await settle(tester);
}

/// The words at the foot of the new chat's card, under its rows, and on what it
/// holds there, joined by a bar.
String underRows(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(RunsOnFoot), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
].join(' | ');

/// How far what stands between a new chat's head and its box scrolls.
double newChatScrolls(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .ancestor(
            of: find.descendant(
              of: find.byType(ChatScreen),
              matching: newChatCard,
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position
    .maxScrollExtent;
