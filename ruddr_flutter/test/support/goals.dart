import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/goal_box.dart';
import 'package:ruddr_flutter/src/shell/goal_strip.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show BubbleView;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'fixtures.dart';

// A chat's goal and its loop (S531, A368; design page 96): the box's ◎,
// its menu and chip, the strip on the box's head, and the thread's lines.

/// A time on the drawing's day, 6 November 2026.
DateTime goalAt(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Every chat at rest, Search's thread as page 96 draws it before what
/// you set, then [after], its goal's or its loop's lines.
FakeBackend searchWith(List<ThreadItem> after, {List<Chat>? chats}) =>
    FakeBackend(
      chats: chats ?? ChatState.atRest,
      projects: Projects.all,
      threads: {
        ChatState.search.id: [...ChatState.searchThread, ...after],
      },
    );

/// The agents of a server whose Codex keeps a goal, as its account lists no
/// model with a persistent mode (S534).
final codexKeepingGoals = _codexWith(goals: true);

/// The agents of a server whose Codex keeps a goal on [accounts] alone, of its
/// Main and its other subscriptions, by their names (S534).
Agents codexKeepingGoalsOn(Set<String> accounts) =>
    _codexWith(goals: accounts.contains('Main'), goalsOn: accounts);

Agents _codexWith({required bool goals, Set<String>? goalsOn}) => Agents([
  FakeAgents.claude,
  AgentDescriptor(
    kind: FakeAgents.codex.kind,
    name: FakeAgents.codex.name,
    program: FakeAgents.codex.program,
    mark: FakeAgents.codex.mark,
    can: {...FakeAgents.codex.can, if (goals) AgentCan.goals},
    goalsOn: goalsOn,
    skillMark: FakeAgents.codex.skillMark,
    commandMark: FakeAgents.codex.commandMark,
  ),
]);

/// Search as Codex's chat rather than Claude's.
final searchOnCodex = Chat(
  id: ChatState.search.id,
  name: ChatState.search.name,
  project: ChatState.search.project,
  projectId: ChatState.search.projectId,
  palette: ChatState.search.palette,
  folder: ChatState.search.folder,
  kind: AgentKind.codex,
  latest: ChatState.search.latest,
  latestAt: ChatState.search.latestAt,
  seed: ChatState.search.seed,
);

/// The box's ◎, beside its clip.
Finder get goalButton => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'A goal or a loop',
);

/// The chip of what the box sets.
Finder aimChip(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(AimChip));

/// The chip's ✕, which makes the box's words a message again.
Finder get backToMessage => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'Back to a message',
);

/// The strip of a goal or a loop on the box's head.
Finder get goalStrip => find.byType(GoalStrip);

/// [label], an action of the strip's.
Finder stripAction(String label) =>
    find.descendant(of: goalStrip, matching: find.text(label));

/// What the strip says, its words and where it stands, as it reads.
String stripSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: goalStrip, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan?.toPlainText() ?? '',
].join(' ');

/// The time line over your message whose words are [text], the first of
/// them: its bubble's first words, which stand over it.
String? timeLineOf(WidgetTester tester, String text) => tester
    .widgetList<Text>(
      find.descendant(
        of: find
            .ancestor(of: find.text(text), matching: find.byType(BubbleView))
            .first,
        matching: find.byType(Text),
      ),
    )
    .first
    .data;
