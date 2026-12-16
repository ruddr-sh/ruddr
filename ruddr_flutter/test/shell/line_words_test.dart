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

/// The agent's call of [tool], which the adapter sums up as [summary],
/// and marks as code or not, [code] (S426), null from a server before it;
/// of [kind], none unless given.
ToolCall callOf(
  String tool,
  String summary, {
  required bool? code,
  ToolKind? kind,
}) => ToolCall(
  id: 'call',
  at: DateTime(2026, 11, 6, 14, 12),
  name: tool,
  kind: kind,
  summary: summary,
  summaryCode: code,
);

void main() {
  testWidgets(
    "Given Design pages' thread ending in its Bash call, which Claude describes as Show kestrel's working tree status, words as its adapter marks them, "
    'when the chat opens, '
    "then the description is set in Geist, as the line's words are.",
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('Bash', "Show kestrel's working tree status", code: false),
      ], chats: FileState.chats);

      expect(
        styleOf(tester, "Show kestrel's working tree status").fontFamily,
        Fonts.ui,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its Grep for InfoDetail.code, words as its adapter marks them, "
    'when the chat opens, '
    "then the search's pattern is set in Geist.",
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('Grep', 'InfoDetail.code', code: false),
      ], chats: FileState.chats);

      expect(styleOf(tester, 'InfoDetail.code').fontFamily, Fonts.ui);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its WebSearch for Flutter text scaling, words as its adapter marks them, "
    'when the chat opens, '
    'then the query is set in Geist.',
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('WebSearch', 'Flutter text scaling', code: false),
      ], chats: FileState.chats);

      expect(styleOf(tester, 'Flutter text scaling').fontFamily, Fonts.ui);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its Agent call, Audit the info lines' fonts, words as its adapter marks them, "
    'when the chat opens, '
    "then the task's description is set in Geist.",
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('Agent', "Audit the info lines' fonts", code: false),
      ], chats: FileState.chats);

      expect(
        styleOf(tester, "Audit the info lines' fonts").fontFamily,
        Fonts.ui,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its call of a tool no adapter knows, mcp__posthog__exec, on list insights, words as its adapter marks them, "
    'when the chat opens, '
    'then what it was called on is set in Geist.',
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('mcp__posthog__exec', 'list insights', code: false),
      ], chats: FileState.chats);

      expect(styleOf(tester, 'list insights').fontFamily, Fonts.ui);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its WebFetch of https://docs.flutter.dev/ui/layout, which its adapter marks as code, "
    'when the chat opens, '
    'then the URL is set as code.',
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('WebFetch', 'https://docs.flutter.dev/ui/layout', code: true),
      ], chats: FileState.chats);

      expect(
        styleOf(tester, 'https://docs.flutter.dev/ui/layout').fontFamily,
        Fonts.code,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its Glob of ruddr_flutter/lib/**/*.dart, which its adapter marks as code, "
    'when the chat opens, '
    "then the path's pattern is set as code.",
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('Glob', 'ruddr_flutter/lib/**/*.dart', code: true),
      ], chats: FileState.chats);

      expect(
        styleOf(tester, 'ruddr_flutter/lib/**/*.dart').fontFamily,
        Fonts.code,
      );
    },
  );

  testWidgets(
    "Given the Codex reviewer's thread ending in its command, git status --short, which its adapter marks as code, "
    'when the chat opens, '
    'then the command is set as code.',
    (tester) async {
      await openThread(tester, TeamState.reviewer.id, [
        asked,
        callOf('command', 'git status --short', code: true),
      ], chats: TeamState.chats);

      expect(styleOf(tester, 'git status --short').fontFamily, Fonts.code);
    },
  );

  testWidgets(
    "Given the Codex reviewer's thread ending in its exec call, git diff --stat, which its adapter marks as code, "
    'when the chat opens, '
    'then the command is set as code (S426).',
    (tester) async {
      await openThread(tester, TeamState.reviewer.id, [
        asked,
        callOf('exec', 'git diff --stat', code: true),
      ], chats: TeamState.chats);

      expect(styleOf(tester, 'git diff --stat').fontFamily, Fonts.code);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its Bash call with no description, named by its command, git log --oneline -3, which its adapter marks as code, "
    'when the chat opens, '
    'then the command is set as code (S426).',
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('Bash', 'git log --oneline -3', code: true),
      ], chats: FileState.chats);

      expect(styleOf(tester, 'git log --oneline -3').fontFamily, Fonts.code);
    },
  );

  testWidgets(
    "Given the Codex reviewer's thread ending in its command, git status --short, from a server before S426, unmarked, "
    'when the chat opens, '
    'then the command is set as code, as before (chat.md, One machine decides it, 3).',
    (tester) async {
      await openThread(tester, TeamState.reviewer.id, [
        asked,
        callOf('command', 'git status --short', code: null),
      ], chats: TeamState.chats);

      expect(styleOf(tester, 'git status --short').fontFamily, Fonts.code);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its Bash call, Show kestrel's working tree status, from a server before S426, unmarked, "
    'when the chat opens, '
    'then the description is set in Geist, as before (chat.md, One machine decides it, 3).',
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('Bash', "Show kestrel's working tree status", code: null),
      ], chats: FileState.chats);

      expect(
        styleOf(tester, "Show kestrel's working tree status").fontFamily,
        Fonts.ui,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its Skill call, taking up probe-lemon, from a server before S426, its kind a skill and its words unmarked, "
    'when the chat opens, '
    "then the skill's name is set as code, as its \$ leads it (tool-icons/p1 A).",
    (tester) async {
      await openThread(tester, FileState.designPages.id, [
        asked,
        callOf('Skill', 'probe-lemon', code: null, kind: ToolKind.skill),
      ], chats: FileState.chats);

      expect(styleOf(tester, 'probe-lemon').fontFamily, Fonts.code);
    },
  );
}
