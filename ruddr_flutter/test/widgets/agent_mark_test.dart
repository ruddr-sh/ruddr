import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/agents.dart';

// An agent's mark, read from its descriptor's SVG (A147): what the server
// sends for Claude and Codex draws as the app's own marks did, and one the
// app can't read draws as a terminal's.

/// [glyph]'s grid, then each of its marks' path data.
List<Object> drawingOf(GlyphData glyph) => [
  glyph.grid,
  for (final mark in glyph.marks) (mark as PathMark).data,
];

void main() {
  test("Given Claude's descriptor, its mark the server's SVG, "
      'when its mark is read, '
      "then it draws Claude's own mark's path on its 24-unit grid.", () {
    final mark = agentMarkOf(FakeAgents.claude);

    expect(drawingOf(mark), drawingOf(Glyphs.claude));
  });

  test("Given Codex's descriptor, its mark the server's SVG, "
      'when its mark is read, '
      "then it draws OpenAI's own mark's path on its 24-unit grid.", () {
    final mark = agentMarkOf(FakeAgents.codex);

    expect(drawingOf(mark), drawingOf(Glyphs.codex));
  });

  test(
    "Given Antigravity's descriptor, its mark the server's SVG, "
    'when its mark is read, '
    "then it draws a path of its own, neither a terminal's nor another agent's.",
    () {
      final mark = agentMarkOf(FakeAgents.antigravity);

      expect(mark.marks.single, isA<PathMark>());
      expect([
        agentMarkOf(FakeAgents.claude),
        agentMarkOf(FakeAgents.codex),
        agentMarkOf(FakeAgents.grok),
        Glyphs.terminal,
      ], isNot(contains(mark)));
    },
  );

  test("Given Plover's descriptor, its mark a ring, "
      'when its mark is read, '
      "then it draws the ring's path on its 24-unit grid.", () {
    final mark = agentMarkOf(plover);

    expect(drawingOf(mark), [
      24.0,
      'M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20Z'
          'm0 4a6 6 0 1 1 0 12a6 6 0 1 1 0-12Z',
    ]);
  });

  test('Given an agent no descriptor describes, '
      'when its mark is read, '
      "then it draws as a terminal's.", () {
    final mark = agentMarkOf(
      const AgentDescriptor.unknown(AgentKind('plover')),
    );

    expect(mark, same(Glyphs.terminal));
  });

  test('Given a descriptor whose mark is a rectangle, with no path, '
      'when its mark is read, '
      "then it draws as a terminal's.", () {
    final mark = agentMarkOf(
      const AgentDescriptor(
        kind: AgentKind('plover'),
        name: 'Plover',
        program: 'Plover CLI',
        mark:
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
            '<rect width="24" height="24"/></svg>',
      ),
    );

    expect(mark, same(Glyphs.terminal));
  });

  test(
    "Given the app's code, "
    "when the places that draw Claude's mark are read, "
    "then each draws it through its descriptor's mark, as the status bar does (L368).",
    () {
      final ownMarks = [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              file.path != 'lib/src/widgets/glyph.dart')
            if (file.readAsStringSync().contains(RegExp(r'\bGlyphs\.claude\b')))
              file.path,
      ];

      expect(ownMarks, isEmpty);
    },
  );
}
