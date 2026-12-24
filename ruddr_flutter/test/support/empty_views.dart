import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show Chat;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import 'app.dart';
import 'fixtures.dart';
import 'phone.dart' show setPhoneDrawingSize;
import 'project_terminals.dart' show waitOutMotion;
import 'pull_requests.dart' show HarborPulls;

// A project's Decisions, Pages, Notes and Terminals with nothing in them, or
// one thing (A474; github.md, *A view that holds nothing says so with its
// face at rest*): harbor's, one of the made-up projects.

/// harbor's one decision, page, note and terminal, each Docs pass's or
/// yours, and the servers that hold them.
abstract final class HarborViews {
  /// Docs pass's P1, waiting on you.
  static final berths = Decision(
    id: const DecisionId(701),
    project: MadeUp.harbor.id,
    topic: 'guide',
    code: 'p1',
    chat: MadeUp.docsPass.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 5),
    question: 'Does the guide list the berths?',
  );

  /// [berths], settled.
  static final berthsSettled = berths.copyWith(
    state: DecisionState.settled,
    settledAt: DateTime(2026, 11, 6, 14, 15),
  );

  /// Docs pass's page.
  static final outline = AgentPage(
    id: const PageId(702),
    project: MadeUp.harbor.id,
    topic: 'outline',
    chat: MadeUp.docsPass.id,
    file: 'docs/outline.html',
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 8),
    title: 'The outline',
  );

  /// Docs pass's artifact.
  static final tides = ArtifactLink(
    url: Uri.parse('https://claude.ai/public/artifacts/tides'),
    at: DateTime(2026, 11, 6, 14, 9),
    title: 'Tide tables',
  );

  /// Your note.
  static final pilots = Note(
    id: 'pilots',
    project: MadeUp.harbor.id,
    title: 'Ask the pilots',
    text: 'Which channel they call on.',
    updatedAt: DateTime(2026, 11, 6, 13),
  );

  /// Your terminal in Docs pass.
  static final bash = ChatTerminal(
    address: 't-harbor',
    chat: MadeUp.docsPass.id,
    name: 'bash',
    startedAt: DateTime(2026, 11, 6, 14, 2),
    printedAt: DateTime(2026, 11, 6, 14, 2),
  );

  /// The made-up projects' server, harbor with these [decisions], [pages],
  /// [artifacts], [notes] and [terminals], and nothing else in its views,
  /// among [chats].
  static FakeBackend backend({
    List<Chat>? chats,
    List<Decision> decisions = const [],
    List<AgentPage> pages = const [],
    List<ArtifactLink> artifacts = const [],
    List<Note> notes = const [],
    List<ChatTerminal> terminals = const [],
  }) {
    final backend = FakeBackend(
      chats: chats ?? MadeUp.chats,
      projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
      decisions: decisions,
      pages: pages,
      notes: {MadeUp.harbor.id: notes},
    );
    backend.chatLinks[MadeUp.docsPass.id] = ChatLinks(artifacts: artifacts);
    for (final terminal in terminals) {
      backend.addChatTerminal(terminal);
    }
    return backend;
  }
}

/// Starts the app on the phone on [backend], at the page's phone's size and
/// [HarborPulls.drawnAt], in Projects on harbor, its [page] over Home.
Future<void> startPhoneOnHarbor(
  WidgetTester tester,
  FakeBackend backend, {
  required ProjectPage page,
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    onPhone: true,
    clock: drawingClock(HarborPulls.drawnAt),
  );
  await showProject(tester, MadeUp.harbor.id, page: page);
  await waitOutMotion(tester);
}
