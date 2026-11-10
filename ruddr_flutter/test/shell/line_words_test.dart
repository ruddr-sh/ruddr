import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import 'formatted_bubble_test.dart' show styleOf;
import 'team_lines_test.dart' show openThread;

/// What you asked the agent, before the call its thread ends in.
final asked = YourMessage(
  id: 'asked',
  at: DateTime(2026, 11, 6, 14, 11),
  text: "Check the info lines' fonts.",
);

/// The agent's call of [tool], which the adapter sums up as [summary].
ToolCall callOf(String tool, String summary) => ToolCall(
  id: 'call',
  at: DateTime(2026, 11, 6, 14, 12),
  name: tool,
  summary: summary,
);

void main() {
  testWidgets("Given Design pages' thread ending in its Bash call, "
      "which Claude describes as Show herdr's working tree status, "
      'when the chat opens, '
      "then the description is set in Geist, as the line's words are.", (
    tester,
  ) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      callOf('Bash', "Show herdr's working tree status"),
    ], chats: FileState.chats);

    expect(
      styleOf(tester, "Show herdr's working tree status").fontFamily,
      Fonts.ui,
    );
  });

  testWidgets("Given Design pages' thread ending in its Grep for "
      'InfoDetail.code, '
      'when the chat opens, '
      "then the search's pattern is set in Geist.", (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      callOf('Grep', 'InfoDetail.code'),
    ], chats: FileState.chats);

    expect(styleOf(tester, 'InfoDetail.code').fontFamily, Fonts.ui);
  });

  testWidgets("Given Design pages' thread ending in its WebSearch for "
      'Flutter text scaling, '
      'when the chat opens, '
      'then the query is set in Geist.', (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      callOf('WebSearch', 'Flutter text scaling'),
    ], chats: FileState.chats);

    expect(styleOf(tester, 'Flutter text scaling').fontFamily, Fonts.ui);
  });

  testWidgets("Given Design pages' thread ending in its Agent call, "
      "Audit the info lines' fonts, "
      'when the chat opens, '
      "then the task's description is set in Geist.", (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      callOf('Agent', "Audit the info lines' fonts"),
    ], chats: FileState.chats);

    expect(styleOf(tester, "Audit the info lines' fonts").fontFamily, Fonts.ui);
  });

  testWidgets("Given Design pages' thread ending in its call of a tool the "
      'app knows nothing of, mcp__posthog__exec, on list insights, '
      'when the chat opens, '
      'then what it was called on is set in Geist.', (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      callOf('mcp__posthog__exec', 'list insights'),
    ], chats: FileState.chats);

    expect(styleOf(tester, 'list insights').fontFamily, Fonts.ui);
  });

  testWidgets("Given Design pages' thread ending in its WebFetch of "
      'https://docs.flutter.dev/ui/layout, '
      'when the chat opens, '
      'then the URL is set as code.', (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      callOf('WebFetch', 'https://docs.flutter.dev/ui/layout'),
    ], chats: FileState.chats);

    expect(
      styleOf(tester, 'https://docs.flutter.dev/ui/layout').fontFamily,
      Fonts.code,
    );
  });

  testWidgets("Given Design pages' thread ending in its Glob of "
      'ruddr_flutter/lib/**/*.dart, '
      'when the chat opens, '
      "then the path's pattern is set as code.", (tester) async {
    await openThread(tester, FileState.designPages.id, [
      asked,
      callOf('Glob', 'ruddr_flutter/lib/**/*.dart'),
    ], chats: FileState.chats);

    expect(
      styleOf(tester, 'ruddr_flutter/lib/**/*.dart').fontFamily,
      Fonts.code,
    );
  });

  testWidgets("Given the Codex reviewer's thread ending in its command, "
      'git status --short, '
      'when the chat opens, '
      'then the command is set as code.', (tester) async {
    await openThread(tester, TeamState.reviewer.id, [
      asked,
      callOf('command', 'git status --short'),
    ], chats: TeamState.chats);

    expect(styleOf(tester, 'git status --short').fontFamily, Fonts.code);
  });
}
