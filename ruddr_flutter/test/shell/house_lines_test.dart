import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/project_menu.dart' show ProjectSwatch;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/fixtures.dart';
import 'from_agents_test.dart' show lineOf;
import 'team_lines_test.dart' show openThread, wordsOf;

// Your housekeeping, when you ask (SPEC §20; design page 46, house a;
// A237): each change an agent made on your ask is an information line of
// its run, the icon of the app's own way to make it, what it changed, "this
// chat" for its own, else the chat or project by the name it had, then
// "· on your ask".

/// Your ask, which starts each thread here, before the line it ends in.
final asked = YourMessage(
  id: 'asked',
  at: DateTime(2026, 12, 6, 14, 10),
  text: 'Tidy up, please.',
);

/// Opens Design pages, in kestrel, its thread your ask and then [change].
Future<void> showChange(WidgetTester tester, HouseChange change) => openThread(
  tester,
  ChatState.designPages.id,
  [asked, change],
  chats: ChatState.atRest,
);

/// The icon the thread's line that says [what] leads with, its one glyph.
GlyphData iconOf(WidgetTester tester, String what) => tester
    .widget<Glyph>(
      find.descendant(of: lineOf(what), matching: find.byType(Glyph)),
    )
    .data;

void main() {
  testWidgets(
    "Given Design pages' thread ending in its agent's rename of Design pages, its own chat, to Payments, "
    'when the chat opens, '
    'then the line reads Renamed this chat to “Payments” · on your ask, under the pen of Rename.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'renamed',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.renamedChat,
          toName: 'Design pages',
          toChat: ChatState.designPages.id,
          text: 'Payments',
        ),
      );

      expect(wordsOf(tester, 'Renamed this chat to “Payments”'), [
        'Renamed this chat to “Payments”',
        '· on your ask',
      ]);
      expect(iconOf(tester, 'Renamed this chat to “Payments”'), Glyphs.rename);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's rename of its own chat to Payments, naming none, "
    'when the chat opens, '
    'then the line reads Renamed this chat to “Payments”.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'renamed',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.renamedChat,
          text: 'Payments',
        ),
      );

      expect(lineOf('Renamed this chat to “Payments”'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's rename of the chat Payments review to Payments, "
    'when the chat opens, '
    'then the line reads Renamed “Payments review” to “Payments” · on your ask, under the pen of Rename.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'renamed',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.renamedChat,
          toName: 'Payments review',
          toChat: const ChatId(7),
          text: 'Payments',
        ),
      );

      expect(wordsOf(tester, 'Renamed “Payments review” to “Payments”'), [
        'Renamed “Payments review” to “Payments”',
        '· on your ask',
      ]);
      expect(
        iconOf(tester, 'Renamed “Payments review” to “Payments”'),
        Glyphs.rename,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's archive of the chat Payments review, "
    'when the chat opens, '
    'then the line reads Archived “Payments review” · on your ask, under the icon of Archive.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'archived',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.archivedChat,
          toName: 'Payments review',
          toChat: const ChatId(7),
          text: '',
        ),
      );

      expect(wordsOf(tester, 'Archived “Payments review”'), [
        'Archived “Payments review”',
        '· on your ask',
      ]);
      expect(iconOf(tester, 'Archived “Payments review”'), Glyphs.archive);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's archive of another chat, one with no name, "
    'when the chat opens, '
    'then the line reads Archived “New chat”, as the list named it.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'archived',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.archivedChat,
          toChat: const ChatId(42),
          text: '',
        ),
      );

      expect(lineOf('Archived “New chat”'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's delete of the chat Old parser, gone from the list, "
    'when the chat opens, '
    'then the line reads Deleted “Old parser” · on your ask, under the bin of Delete.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'deleted',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.deletedChat,
          toName: 'Old parser',
          toChat: const ChatId(41),
          text: '',
        ),
      );

      expect(wordsOf(tester, 'Deleted “Old parser”'), [
        'Deleted “Old parser”',
        '· on your ask',
      ]);
      expect(iconOf(tester, 'Deleted “Old parser”'), Glyphs.trash);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's new project Payments, in ~/code/payments, "
    'when the chat opens, '
    "then the line reads Made project “Payments” · on your ask, under Projects' +.",
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'made',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.madeProject,
          toName: '~/code/payments',
          text: 'Payments',
        ),
      );

      expect(wordsOf(tester, 'Made project “Payments”'), [
        'Made project “Payments”',
        '· on your ask',
      ]);
      expect(iconOf(tester, 'Made project “Payments”'), Glyphs.plus);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's new project in ~/code/payments, given no name, "
    'when the chat opens, '
    "then the line reads Made project “payments”, its folder's name.",
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'made',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.madeProject,
          toName: '~/code/payments',
          text: '',
        ),
      );

      expect(lineOf('Made project “payments”'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's rename of the project kestrel to Payments, "
    'when the chat opens, '
    'then the line reads Renamed project kestrel to “Payments” · on your ask, under the pen of Rename….',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'renamed',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.renamedProject,
          toName: 'kestrel',
          text: 'Payments',
        ),
      );

      expect(wordsOf(tester, 'Renamed project kestrel to “Payments”'), [
        'Renamed project kestrel to “Payments”',
        '· on your ask',
      ]);
      expect(
        iconOf(tester, 'Renamed project kestrel to “Payments”'),
        Glyphs.rename,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's new colour for the project kestrel, indigo, "
    'when the chat opens, '
    'then the line reads Recoloured project kestrel · on your ask, after a swatch of indigo.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'recoloured',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.recolouredProject,
          toName: 'kestrel',
          text: '#5160c8',
        ),
      );

      expect(wordsOf(tester, 'Recoloured project kestrel'), [
        'Recoloured project kestrel',
        '· on your ask',
      ]);
      expect(
        [
          for (final swatch in tester.widgetList<ProjectSwatch>(
            find.descendant(
              of: lineOf('Recoloured project kestrel'),
              matching: find.byType(ProjectSwatch),
            ),
          ))
            swatch.colour,
        ],
        [const Color(0xFF5160C8)],
      );
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's new colour for a project named ~/work/payments, "
    'when the chat opens, '
    'then the line reads Recoloured project ~/work/payments, the name it had.',
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'recoloured',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.recolouredProject,
          toName: '~/work/payments',
          text: '#5160c8',
        ),
      );

      expect(lineOf('Recoloured project ~/work/payments'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' thread ending in its agent's note Release plan on the project kestrel, "
    'when the chat opens, '
    "then the line reads Wrote “Release plan” in kestrel's notes · on your ask, under a note's icon.",
    (tester) async {
      await showChange(
        tester,
        HouseChange(
          id: 'noted',
          at: DateTime(2026, 12, 6, 14, 11),
          kind: HouseKind.wroteNote,
          toName: 'kestrel',
          text: 'Release plan',
        ),
      );

      expect(wordsOf(tester, "Wrote “Release plan” in kestrel's notes"), [
        "Wrote “Release plan” in kestrel's notes",
        '· on your ask',
      ]);
      expect(
        iconOf(tester, "Wrote “Release plan” in kestrel's notes"),
        Glyphs.note,
      );
    },
  );
}
