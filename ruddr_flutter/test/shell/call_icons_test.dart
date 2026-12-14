import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../fidelity/live_call_test.dart' show chats;
import '../support/app.dart' show findGlyph;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import 'from_agents_captures_test.dart'
    show clickLine, openOnDesktop, openOnPhone;
import 'from_agents_test.dart' show lineOf;
import 'team_lines_test.dart' show wordsOf;

// Each call's line leads with its kind's icon, in place of its tool's name
// (tool-icons/p1 A; shell.md, *A call leads with its kind's icon*; design
// page 76, #run and #agents).

/// What you asked Search's agent, before its calls.
final asked = YourMessage(
  id: 'search-8',
  at: DateTime(2026, 11, 6, 14, 30),
  text: 'Capture B with no search history too.',
);

/// Search's agent's [n]th call since you asked: of its tool's [name], as
/// its line says it, of [kind], as its agent called it [asCalled], on its
/// own words [summary], the file it names when [file].
ToolCall callOf(
  int n,
  String name, {
  required ToolKind? kind,
  String? asCalled,
  String? summary,
  bool file = false,
  bool running = false,
}) => ToolCall(
  id: 'search-${n + 8}',
  at: DateTime(2026, 11, 6, 14, 30, n),
  name: name,
  kind: kind,
  asCalled: asCalled,
  summary: summary,
  files: file && summary != null ? [summary] : null,
  callId: 'toolu-$n',
  running: running,
);

/// Search's thread, then your ask and [calls] after it.
List<ThreadItem> searchThen(List<ToolCall> calls) => [
  ...ChatState.searchThread,
  asked,
  ...calls,
];

/// The icon the thread's line that reads [words] leads with: its kind's
/// icon, or the chevron of a run at rest; null for none.
GlyphData? iconOf(WidgetTester tester, String words) => tester
    .widgetList<Glyph>(
      find.descendant(of: lineOf(words), matching: find.byType(Glyph)),
    )
    .firstOrNull
    ?.data;

/// Rests the pointer on the icon of the thread's line that reads [words],
/// and waits out its tip's coming in.
Future<void> pointAtIconOf(WidgetTester tester, String words) async {
  final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(pointer.removePointer);
  await pointer.addPointer(location: Offset.zero);
  await pointer.moveTo(
    tester.getCenter(
      find.descendant(of: lineOf(words), matching: find.byType(Glyph)).first,
    ),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Its Grep, Edit, Bash and Read, as Claude's adapter gives them.
final fourCalls = [
  callOf(1, 'Grep', kind: ToolKind.search, summary: 'recent searches'),
  callOf(
    2,
    'Edit',
    kind: ToolKind.edit,
    summary: '~/code/Larch/lib/search/empty_state.dart',
    file: true,
  ),
  callOf(3, 'Bash', kind: ToolKind.run, summary: 'Run the search tests'),
  callOf(
    4,
    'Read',
    kind: ToolKind.read,
    summary: '~/code/Larch/lib/search/search_history.dart',
    file: true,
  ),
];

void main() {
  group(
    "Given Search's thread ending in its agent's run of a Grep, an Edit, a Bash and a Read call,",
    () {
      testWidgets(
        'when the run is opened, '
        'then its lines lead with the magnifier, the pencil, the terminal and the file, in order (tool-icons/p1 A).',
        (tester) async {
          await openOnDesktop(
            tester,
            chats: ChatState.chats,
            thread: searchThen(fourCalls),
          );

          await clickLine(tester, 'search_history.dart');

          expect(
            [
              for (final words in [
                'recent searches',
                'empty_state.dart',
                'Run the search tests',
                'search_history.dart',
              ])
                iconOf(tester, words),
            ],
            [Glyphs.search, Glyphs.edit, Glyphs.terminal, Glyphs.file],
          );
        },
      );

      testWidgets(
        'when the run is opened, '
        "then each line reads its call's own words, a file's name then its folder, with no tool's name (tool-icons/p1 A).",
        (tester) async {
          await openOnDesktop(
            tester,
            chats: ChatState.chats,
            thread: searchThen(fourCalls),
          );

          await clickLine(tester, 'search_history.dart');

          expect(
            [
              for (final words in [
                'recent searches',
                'empty_state.dart',
                'Run the search tests',
                'search_history.dart',
              ])
                wordsOf(tester, words),
            ],
            [
              ['recent searches'],
              ['empty_state.dart', '~/code/Larch/lib/search'],
              ['Run the search tests'],
              ['search_history.dart', '~/code/Larch/lib/search'],
            ],
          );
        },
      );

      testWidgets(
        'when the run is opened on the phone, upright, '
        'then its lines lead with the magnifier, the pencil, the terminal and the file, in order (tool-icons/p1 A).',
        (tester) async {
          setPhoneDrawingSize(tester);
          await openOnPhone(
            tester,
            chats: ChatState.chats,
            thread: searchThen(fourCalls),
          );

          await clickLine(tester, 'search_history.dart');

          expect(
            [
              for (final words in [
                'recent searches',
                'empty_state.dart',
                'Run the search tests',
                'search_history.dart',
              ])
                iconOf(tester, words),
            ],
            [Glyphs.search, Glyphs.edit, Glyphs.terminal, Glyphs.file],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's run of a Grep and a Bash call, "
    'when the chat opens, '
    "then the run rests on the Bash's line, the chevron, then its words alone (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(1, 'Grep', kind: ToolKind.search, summary: 'recent searches'),
          callOf(
            2,
            'Bash',
            kind: ToolKind.run,
            summary: 'Run the search tests',
          ),
        ]),
      );

      expect(iconOf(tester, 'Run the search tests'), Glyphs.chevronRight);
      expect(wordsOf(tester, 'Run the search tests'), ['Run the search tests']);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's call of Codex's MCP tool probe · echo, on hello, "
    'when the chat opens, '
    "then its line leads with <>, then reads the tool's name and hello (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(
            1,
            'probe · echo',
            kind: ToolKind.other,
            asCalled: 'echo',
            summary: 'hello',
          ),
        ]),
      );

      expect(iconOf(tester, 'hello'), Glyphs.code);
      expect(wordsOf(tester, 'hello'), ['probe · echo', 'hello']);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's call of Codex's extension clock.sleep, named by its kind, "
    'when the chat opens, '
    "then its line leads with <>, then reads clock.sleep alone (tool-icons/p1 A; L396).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(
            1,
            'clock.sleep',
            kind: ToolKind.other,
            asCalled: 'clock.sleep',
          ),
        ]),
      );

      expect(iconOf(tester, 'clock.sleep'), Glyphs.code);
      expect(wordsOf(tester, 'clock.sleep'), ['clock.sleep']);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's Skill call, taking up probe-lemon, "
    'when the chat opens, '
    "then its line reads the skill's \$, then the skill's name alone (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(1, 'Skill', kind: ToolKind.skill, summary: 'probe-lemon'),
        ]),
      );

      expect(wordsOf(tester, 'probe-lemon'), [r'$', 'probe-lemon']);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's Bash call Run the search tests, of no kind, as a server before S424 sends it, "
    'when the chat opens, '
    "then its line leads with <>, not the terminal, then reads Bash and its words, as Other's does (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(1, 'Bash', kind: null, summary: 'Run the search tests'),
        ]),
      );

      expect(iconOf(tester, 'Run the search tests'), Glyphs.code);
      expect(wordsOf(tester, 'Run the search tests'), [
        'Bash',
        'Run the search tests',
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's web search for flutter text scaling, as Codex calls it web_search, "
    'when the chat opens, '
    'then its line leads with the globe, then reads the query alone (tool-icons/p1 A).',
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(
            1,
            'web_search',
            kind: ToolKind.web,
            summary: 'flutter text scaling',
          ),
        ]),
      );

      expect(iconOf(tester, 'flutter text scaling'), Glyphs.web);
      expect(wordsOf(tester, 'flutter text scaling'), ['flutter text scaling']);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's helper started on Count the files in lib/search, as Antigravity calls it invoke_subagent, "
    'when the chat opens, '
    "then its line leads with the two people, then reads the helper's task alone (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(
            1,
            'invoke_subagent',
            kind: ToolKind.agent,
            summary: 'Count the files in lib/search',
          ),
        ]),
      );

      expect(iconOf(tester, 'Count the files in lib/search'), Glyphs.team);
      expect(wordsOf(tester, 'Count the files in lib/search'), [
        'Count the files in lib/search',
      ]);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's TodoWrite call, which has no words of its own, "
    'when the chat opens, '
    "then its line leads with the list, then reads the tool's name (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([callOf(1, 'TodoWrite', kind: ToolKind.plan)]),
      );

      expect(iconOf(tester, 'TodoWrite'), Glyphs.list);
      expect(wordsOf(tester, 'TodoWrite'), ['TodoWrite']);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's TodoWrite call of a list alone, its words empty, as Claude's adapter gives them, "
    'when the chat opens, '
    "then its line leads with the list, then reads the tool's name (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(1, 'TodoWrite', kind: ToolKind.plan, summary: ''),
        ]),
      );

      expect(iconOf(tester, 'TodoWrite'), Glyphs.list);
      expect(wordsOf(tester, 'TodoWrite'), ['TodoWrite']);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's command dart test test/search, as Codex called it exec_command, "
    "when the pointer rests on its line's icon, "
    'then a tip names the tool exec_command (tool-icons/p1 A).',
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(
            1,
            'command',
            kind: ToolKind.run,
            asCalled: 'exec_command',
            summary: 'dart test test/search',
          ),
        ]),
      );

      await pointAtIconOf(tester, 'dart test test/search');

      expect(find.text('exec_command'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's thread ending in its agent's edit of empty_state.dart, as Grok called it editToolCall, "
    "when the pointer rests on its line's pencil, "
    "then the tip names the tool editToolCall, and not the file's whole path (tool-icons/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: searchThen([
          callOf(
            1,
            'Edit',
            kind: ToolKind.edit,
            asCalled: 'editToolCall',
            summary: '~/code/Larch/lib/search/empty_state.dart',
            file: true,
          ),
        ]),
      );

      await pointAtIconOf(tester, 'empty_state.dart');

      expect(
        [
          find.text('editToolCall').evaluate().length,
          find
              .textContaining('Larch/lib/search/empty_state.dart')
              .evaluate()
              .length,
        ],
        [1, 0],
      );
    },
  );

  testWidgets(
    "Given Search's agent running its Bash call Capture B with no search history, "
    'when the chat opens, '
    "then the line of what it does now reads the call's words, with no icon of its kind and no tool's name (tool-icons/p1 A, live-line/p1 A).",
    (tester) async {
      await openOnDesktop(
        tester,
        chats: chats,
        thread: searchThen([
          callOf(
            1,
            'Bash',
            kind: ToolKind.run,
            asCalled: 'Bash',
            summary: 'Capture B with no search history',
            running: true,
          ),
        ]),
      );

      final live = find.byType(LiveLine);
      expect(
        [
          find
              .descendant(
                of: live,
                matching: find.text('Capture B with no search history'),
              )
              .evaluate()
              .length,
          find
              .descendant(of: live, matching: findGlyph(Glyphs.terminal))
              .evaluate()
              .length,
          find
              .descendant(of: live, matching: find.text('Bash'))
              .evaluate()
              .length,
        ],
        [1, 0, 0],
      );
    },
  );
}
