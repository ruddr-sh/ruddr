import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/time.dart';

import 'app.dart' show deliver;
import 'fixtures.dart';
import 'motion.dart';

// An agent's start as its row tells it (S677, A487): Design pages' agent,
// launched in t3 on the pages' day, hc telling nothing of it yet.

/// Design pages, its agent starting in t3 since [since], a start given
/// [limit].
Chat designPagesStarting({required DateTime since, required Duration limit}) =>
    ChatState.designPages.copyWith(
      agentId: 't3',
      state: AgentState.idle,
      running: false,
      startingSince: since,
      startLimit: limit,
    );

/// Design pages, its agent in, at rest in t3, as its row tells it then:
/// nothing of its start.
final designPagesIn = ChatState.designPages.copyWith(
  agentId: 't3',
  state: AgentState.idle,
  running: false,
  word: 'idle',
);

/// Design pages, its agent called as its start told nothing for [limit].
Chat designPagesCalled({required Duration limit}) =>
    ChatState.designPages.copyWith(
      agentId: 't3',
      state: AgentState.stopped,
      running: false,
      stop: AgentStop.noStatus,
      startLimit: limit,
    );

/// Lets the window's clock come to [time], what shows then opening or
/// folding whole: an agent's avatar moves as it starts, so its motion is
/// waited out rather than settled.
Future<void> comeTo(WidgetTester tester, DateTime time) async {
  final clock = ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(clockProvider);
  await tester.pump(time.difference(clock.now()));
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Tells [backend] that Design pages is [chat] now, and lets it reach the
/// window, what it opens or folds whole.
Future<void> tellDesignPages(
  WidgetTester tester,
  FakeBackend backend,
  Chat chat,
) async {
  backend.chats = [
    for (final each in backend.chats) each.id == chat.id ? chat : each,
  ];
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// What the open chat's live line reads, its words, then its time; empty
/// with no line.
String liveLineReads(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(LiveLine), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
].join(' · ');
