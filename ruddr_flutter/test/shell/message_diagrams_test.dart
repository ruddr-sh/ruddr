import 'package:flutter/gestures.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mermaid_core/mermaid_core.dart' as mermaid;
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageMargin;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/diagrams.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'decision_view_test.dart' show p10Embeds;
import 'formatted_bubble_test.dart' show answer, searchWith, wordsOf;
import 'page_margin_test.dart' show webWith;

// A mermaid block draws as its diagram wherever a message's Markdown draws
// (decisions.md, *Embeds*; A346): natively, in the app's palette, dagre
// laying out every one (mermaid/p1 A), and as its code, with why under it,
// when it can't be read.

/// The ink [scene] draws a box's words in: its Chat's.
int? inkOf(mermaid.RenderScene scene) => colourOfWords(scene, 'Chat');

/// What a [MarkdownBuilder] asks of where it draws, for words with no link
/// and no code.
class _Plain implements MarkdownBuilderDelegate {
  _Plain(this.context);

  @override
  final BuildContext context;

  @override
  GestureRecognizer createLink(String text, String? href, String title) =>
      TapGestureRecognizer();

  @override
  TextSpan formatText(MarkdownStyleSheet styleSheet, String code) =>
      TextSpan(text: code);
}

/// Turns the system's theme to [brightness], then steps through the turn a
/// frame at a time until all it moves has ended: the diagrams [within]
/// draws at each frame, each as the scene it paints.
Future<List<List<mermaid.RenderScene>>> turnTheme(
  WidgetTester tester,
  Brightness brightness,
  Finder within,
) async {
  setSystemBrightness(tester, brightness);
  const frame = Duration(milliseconds: 16);
  final frames = <List<mermaid.RenderScene>>[];
  for (var at = Duration.zero; at < motionLimit; at += frame) {
    await tester.pump(frame);
    frames.add(diagramsIn(tester, within));
  }
  await tester.pump(motionLimit);
  frames.add(diagramsIn(tester, within));
  return frames;
}

void main() {
  testWidgets(
    "Given an answer holding a flowchart of two groups, open in Search's chat in the light theme, "
    'when it shows, '
    "then it draws as its diagram rather than its code, its two groups around their boxes, whose words take the light theme's ink.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: searchWith([answer(Diagrams.block(Diagrams.twoGroups))]),
      );

      await showChat(tester, ChatState.search.id);

      final diagram = diagramsIn(tester, find.byType(ThreadView)).single;
      expect(
        (
          code: wordsOf('subgraph desk').evaluate().length,
          ink: colourOfWords(diagram, 'Chat'),
        ),
        (code: 0, ink: Palette.light.ink.toARGB32()),
      );
      expect(groupsOf(diagram), {'desk', 'server'});
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups, open in Search's chat in the dark theme, "
    'when it shows, '
    "then it draws as its diagram rather than its code, its two groups around their boxes, whose words take the dark theme's ink.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: searchWith([answer(Diagrams.block(Diagrams.twoGroups))]),
      );

      await showChat(tester, ChatState.search.id);

      final diagram = diagramsIn(tester, find.byType(ThreadView)).single;
      expect(
        (
          code: wordsOf('subgraph desk').evaluate().length,
          ink: colourOfWords(diagram, 'Chat'),
        ),
        (code: 0, ink: Palette.dark.ink.toARGB32()),
      );
      expect(groupsOf(diagram), {'desk', 'server'});
    },
  );

  testWidgets(
    "Given an answer holding a flowchart whose arrow leads nowhere, open in Search's chat, "
    'when it shows, '
    "then its code shows, with the package's why under it, and no diagram.",
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([answer(Diagrams.block(Diagrams.broken))]),
      );

      await showChat(tester, ChatState.search.id);

      final code = tester.getRect(wordsOf('chat -->'));
      final why = tester.getRect(find.text('Line 2: expected node id near ""'));
      expect(
        (
          under: why.top >= code.bottom,
          diagrams: diagramsIn(tester, find.byType(ThreadView)).length,
        ),
        (under: true, diagrams: 0),
      );
    },
  );

  testWidgets(
    "Given an answer holding a flowchart whose arrow leads nowhere and the same words as plain code after it, open in Search's chat, "
    'when it shows, '
    'then the flowchart shows as wide as the plain code does.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            '${Diagrams.block(Diagrams.broken)}\n'
            '\n'
            '```\n'
            '${Diagrams.broken}'
            '```',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      final copies = find.descendant(
        of: find.byType(ThreadView),
        matching: find.byWidgetPredicate(
          (widget) => widget is CopyButton && widget.label == 'Copy the code',
        ),
      );
      expect(
        tester.getRect(copies.at(0)).right,
        tester.getRect(copies.at(1)).right,
      );
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups and a sequence after it, open in Search's chat, "
    'when it shows, '
    'then it draws both as diagrams, the flowchart first.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            '${Diagrams.block(Diagrams.twoGroups)}\n'
            '\n'
            'And as it goes:\n'
            '\n'
            '${Diagrams.block(Diagrams.sending)}',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        [
          for (final diagram in diagramsIn(tester, find.byType(ThreadView)))
            groupsOf(diagram),
        ],
        [
          {'desk', 'server'},
          <String>{},
        ],
      );
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups asking for ELK in its front matter, open in Search's chat, "
    'when it shows, '
    "then it draws at the size dagre lays it out at, ELK's another (mermaid/p1 A).",
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([answer(Diagrams.block(Diagrams.twoGroupsOnElk))]),
      );

      await showChat(tester, ChatState.search.id);

      final drawn = diagramsIn(tester, find.byType(ThreadView)).single;
      final dagre = laidOutAt(Diagrams.twoGroups, mermaid.MermaidLayout.dagre);
      final elk = laidOutAt(Diagrams.twoGroups, mermaid.MermaidLayout.elk);
      expect(
        (drawn: sizeOf(drawn), elk: elk == dagre),
        (drawn: dagre, elk: false),
      );
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups asking for ELK in its front matter, its last line an init directive left open, open in Search's chat, "
    'when it shows, '
    'then it draws at the size dagre lays it out at (mermaid/p1 A).',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            Diagrams.block('${Diagrams.twoGroupsOnElk}%%{init: {"look":\n'),
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        sizeOf(diagramsIn(tester, find.byType(ThreadView)).single),
        laidOutAt(Diagrams.twoGroups, mermaid.MermaidLayout.dagre),
      );
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups whose front matter asks for mermaid's dark theme, open in Search's chat in the light theme, "
    'when it shows, '
    "then its words take the light theme's ink.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            Diagrams.block(
              '---\n'
              'config:\n'
              '  theme: dark\n'
              '---\n'
              '${Diagrams.twoGroups}',
            ),
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        inkOf(diagramsIn(tester, find.byType(ThreadView)).single),
        Palette.light.ink.toARGB32(),
      );
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups under a list item, open in Search's chat, "
    'when it shows, '
    'then it draws as its diagram, its two groups around their boxes.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            '- The parts:\n'
            '\n'
            '  ```mermaid\n'
            '  flowchart LR\n'
            '    subgraph desk [Your desk]\n'
            '      chat[Chat] --> page[Page]\n'
            '    end\n'
            '    subgraph server [The server]\n'
            '      store[(Store)] --> hooks[Hooks]\n'
            '    end\n'
            '    page -. reads .-> store\n'
            '  ```',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        [
          for (final diagram in diagramsIn(tester, find.byType(ThreadView)))
            groupsOf(diagram),
        ],
        [
          {'desk', 'server'},
        ],
      );
    },
  );

  testWidgets(
    "Given an answer quoting a flowchart of two groups, open in Search's chat, "
    'when it shows, '
    'then it draws as its diagram, its two groups around their boxes.',
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            [
              for (final line in Diagrams.block(Diagrams.twoGroups).split('\n'))
                '> $line',
            ].join('\n'),
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        [
          for (final diagram in diagramsIn(tester, find.byType(ThreadView)))
            groupsOf(diagram),
        ],
        [
          {'desk', 'server'},
        ],
      );
    },
  );

  testWidgets(
    "Given an answer quoting a flowchart whose arrow leads nowhere, open in Search's chat, "
    'when it shows, '
    "then its code shows, with the package's why under it, and no diagram.",
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([
          answer(
            '> ```mermaid\n'
            '> flowchart LR\n'
            '>   chat -->\n'
            '> ```',
          ),
        ]),
      );

      await showChat(tester, ChatState.search.id);

      final code = tester.getRect(wordsOf('chat -->'));
      final why = tester.getRect(find.text('Line 2: expected node id near ""'));
      expect(
        (
          under: why.top >= code.bottom,
          diagrams: diagramsIn(tester, find.byType(ThreadView)).length,
        ),
        (under: true, diagrams: 0),
      );
    },
  );

  group(
    "Given an answer holding a flowchart of two groups, open in Search's chat in the light theme,",
    () {
      Future<void> show(WidgetTester tester) async {
        setSystemBrightness(tester, Brightness.light);
        await pumpApp(
          tester,
          backend: searchWith([answer(Diagrams.block(Diagrams.twoGroups))]),
        );
        await showChat(tester, ChatState.search.id);
      }

      testWidgets('when the system turns dark, '
          "then through the turn it's laid out twice, once in each theme.", (
        tester,
      ) async {
        await show(tester);

        final frames = await turnTheme(
          tester,
          Brightness.dark,
          find.byType(ThreadView),
        );

        expect(
          Set<mermaid.RenderScene>.identity()
            ..addAll(frames.expand((frame) => frame)),
          hasLength(2),
        );
      });

      testWidgets(
        'when the system turns dark, '
        'then it cross-fades from its light drawing to its dark one, both drawn at once on the way.',
        (tester) async {
          await show(tester);

          final frames = await turnTheme(
            tester,
            Brightness.dark,
            find.byType(ThreadView),
          );

          final light = Palette.light.ink.toARGB32();
          final dark = Palette.dark.ink.toARGB32();
          expect([
            for (final frame in frames)
              if (frame.length == 2) [for (final scene in frame) inkOf(scene)],
          ], allOf(isNotEmpty, everyElement([light, dark])));
          expect([for (final scene in frames.last) inkOf(scene)], [dark]);
        },
      );

      testWidgets('when motion is reduced, and then the system turns dark, '
          'then its next frame draws its dark drawing alone (motion.md).', (
        tester,
      ) async {
        await show(tester);

        setReducedMotion(tester);
        await tester.pumpAndSettle();
        setSystemBrightness(tester, Brightness.dark);
        await tester.pump();

        expect(
          [
            for (final scene in diagramsIn(tester, find.byType(ThreadView)))
              inkOf(scene),
          ],
          [Palette.dark.ink.toARGB32()],
        );
      });
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups, shown in Search's chat, "
    'when Markdown builds the line "one two three", "two" an element tagged mermaid, '
    "then it builds it as one line, the answer having made mermaid none of the package's block tags.",
    (tester) async {
      await pumpApp(
        tester,
        backend: searchWith([answer(Diagrams.block(Diagrams.twoGroups))]),
      );
      await showChat(tester, ChatState.search.id);
      final context = tester.element(find.byType(ThreadView));

      final built =
          MarkdownBuilder(
            delegate: _Plain(context),
            selectable: false,
            styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)),
            imageDirectory: null,
            imageBuilder: null,
            checkboxBuilder: null,
            bulletBuilder: null,
            builders: const {},
            paddingBuilders: const {},
            listItemCrossAxisAlignment:
                MarkdownListItemCrossAxisAlignment.start,
          ).build([
            md.Element('p', [
              md.Text('one '),
              md.Element('mermaid', [md.Text('two')]),
              md.Text(' three'),
            ]),
          ]);

      expect((built.single as Column).children, hasLength(1));
    },
  );

  testWidgets(
    'Given Design pages open, its thread Done until Clear all open in the panel, '
    'when its agent replies there with a flowchart of two groups, '
    'then the reply draws it as its diagram, its two groups around their boxes.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.done));

      backend.writeToThread(Threaded.done.id, [
        AgentMessage(
          id: 'thread:3:m2',
          at: Threaded.at(15, 45),
          text: Diagrams.block(Diagrams.twoGroups),
        ),
      ]);
      await deliver(tester);

      expect(
        [
          for (final diagram in diagramsIn(tester, cardOf(Threaded.done)))
            groupsOf(diagram),
        ],
        [
          {'desk', 'server'},
        ],
      );
    },
  );

  testWidgets(
    'Given the decisions page given the window, your note n1 on it showing in the margin, '
    'when its agent replies in n1 with a flowchart of two groups, '
    'then the reply draws it as its diagram, its two groups around their boxes.',
    (tester) async {
      final backend = PagesPage.backend(view: PagesPage.v1);
      await startWithPage(tester, backend, webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n1'));

      backend.tellPage(
        PagesPage.id,
        PagesPage.v1.gained(
          PageEntry(
            kind: PageEntryKind.reply,
            at: DateTime(2026, 11, 6, 14, 3),
            id: 'n2',
            note: 'n1',
            words: Diagrams.block(Diagrams.twoGroups),
          ),
        ),
      );
      await letPageSettle(tester);

      expect(
        [
          for (final diagram in diagramsIn(tester, find.byType(PageMargin)))
            groupsOf(diagram),
        ],
        [
          {'desk', 'server'},
        ],
      );
    },
  );

  testWidgets(
    'Given P10, its context holding a mermaid diagram, '
    'when it opens on the phone, '
    'then the diagram draws as its diagram rather than its code (mermaid/p1 A).',
    (tester) async {
      await showPhoneDecision(tester, p10Embeds(), DecisionsPage.p10.id);

      expect(
        (
          code: find
              .textContaining('flowchart LR', findRichText: true)
              .evaluate()
              .length,
          diagrams: drawnDiagrams.evaluate().length,
        ),
        (code: 0, diagrams: 1),
      );
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups, open in Search's chat on the phone, "
    'when the diagram is dragged sideways, '
    'then it shows more of itself.',
    (tester) async {
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: searchWith([answer(Diagrams.block(Diagrams.twoGroups))]),
      );
      await showChat(tester, ChatState.search.id);
      final diagram = find.descendant(
        of: find.byType(ThreadView),
        matching: drawnDiagrams,
      );
      final before = tester.getTopLeft(diagram).dx;

      await tester.drag(diagram, const Offset(-120, 0));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(tester.getTopLeft(diagram).dx, lessThan(before));
    },
  );
}
