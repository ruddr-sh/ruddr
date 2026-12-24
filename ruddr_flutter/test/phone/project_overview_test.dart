import 'package:flutter/widgets.dart' show Rect, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/team.dart' show teamNameOf;

import '../shell/projects_rail_test.dart' show projectView, viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/overview.dart';
import '../support/phone.dart';
import 'projects_test.dart' show tapAndSettle;

/// Opens the Overview of [backend]'s one project from Projects on the phone,
/// at the drawing's time: a phone [width] points wide, its text [scale]
/// times as large, and taller than any, so that a team of 26 stands on it
/// whole, whose rows out of sight aren't built.
Future<void> openOverview(
  WidgetTester tester,
  FakeBackend backend, {
  double width = 412,
  double scale = 1,
}) async {
  setWindowSize(tester, Size(width, 2400));
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(ProjectState.drawnAt),
  );
  await tapAndSettle(tester, viewLink('Projects'));
  await tapAndSettle(tester, projectView('Overview'));
}

/// The Overview's rows shown, by their agents' names.
List<String> namesShown(WidgetTester tester) => [
  for (final row in tester.widgetList<TreeRow>(find.byType(TreeRow)))
    switch (row.coordinator) {
      final coordinator? => teamNameOf(row.chat, coordinator),
      null => row.chat.name,
    },
];

/// The names cut short among the Overview's rows.
String namesCut(WidgetTester tester) => [
  for (final name in namesShown(tester))
    if (isCut(tester, name, name)) name,
].join(' / ');

/// The four that stopped, and what each says: why, and when it goes on.
const _stopped = {
  'navigator': ("Waits for Main's week", ' · goes on Sat 20:55'),
  'server-reviewer': ("Waits for Main's week", ' · goes on Sat 20:55'),
  'app-reviewer': ("Codex's usage limit ran out", ' · resumes Sat 20:55'),
  'server-reviewer-2': ("Codex's usage limit ran out", ' · resumes Sat 20:55'),
};

/// What each of the four that stopped says, by its name: as it's drawn, but
/// for a reason that ends short in …, which reads as … alone.
Map<String, String> stoppedRead(WidgetTester tester) => {
  for (final MapEntry(key: name, value: (why, goesOn)) in _stopped.entries)
    name: switch (rowTexts(tester, name).last) {
      final said when isCut(tester, name, said) => 'cut: $said',
      final said
          when said.endsWith('…$goesOn') &&
              why.startsWith(
                said.substring(0, said.length - '…$goesOn'.length),
              ) =>
        '…$goesOn',
      final said => said,
    },
};

/// The rows that don't say how long it has been so.
String untimed(WidgetTester tester) => [
  for (final name in namesShown(tester))
    if (!rowTexts(tester, name).any(RegExp(r'^\d+ (min|h|d)$').hasMatch)) name,
].join(' / ');

/// The rows whose words stand past their own top or foot.
String rowsRunOver(WidgetTester tester) => [
  for (final name in namesShown(tester))
    if ([
          for (final words in rowTexts(tester, name))
            lineOf(tester, name, words),
        ]
        case final lines)
      if (lines.any(
        (line) =>
            line.top < tester.getRect(treeRow(name)).top ||
            line.bottom > tester.getRect(treeRow(name)).bottom,
      ))
        name,
].join(' / ');

/// Where [text] stands in the Overview's row of [name].
Rect lineOf(WidgetTester tester, String name, String text) => tester.getRect(
  find.descendant(
    of: treeRow(name),
    matching: find.text(text, findRichText: true),
  ),
);

/// A project's Overview on the phone (shell.md, *A project's Overview*):
/// each agent's row its name and for how long, then, under them, what it's
/// on, or why it stopped and when it goes on (small-r5/p1 A).
void main() {
  group("Given Contagens, its headline \"The project's Overview, and a chat's menu, from your notes\", and its team of 26 at 14:31, "
      'and server-implementer on S600, app-implementer-7 at rest on S606, and server-reviewer-claude reviewing S596, '
      "and navigator out of Main's week until Saturday at 20:55, and app-reviewer, with one login alone, out of its limit until then,", () {
    late FakeBackend backend;

    setUp(() {
      backend = teamOf26();
    });

    testWidgets("when you open its project's Overview, "
        'then each row is its name and how long, then what it is on, or why it stopped and when it goes on (small-r5/p1 A).', (
      tester,
    ) async {
      await openOverview(tester, backend);

      expect(
        [
          rowTexts(tester, 'Contagens'),
          rowTexts(tester, 'server-implementer'),
          rowTexts(tester, 'app-implementer-7'),
          rowTexts(tester, 'server-reviewer-claude'),
          rowTexts(tester, 'navigator'),
          rowTexts(tester, 'app-reviewer'),
        ],
        [
          [
            'Contagens',
            '6 min',
            "The project's Overview, and a chat's menu, from your notes",
          ],
          [
            'server-implementer',
            '1 min',
            'S600  A moved chat reads what was said, and going back goes on where it left',
          ],
          [
            'app-implementer-7',
            '13 min',
            'S606  A moved chat reads what was said, and going back goes on where it left',
          ],
          [
            'server-reviewer-claude',
            '1 min',
            'S596  Reviews: The window you set for Claude holds in running chats',
          ],
          ['navigator', '16 h', "Waits for Main's week · goes on Sat 20:55"],
          [
            'app-reviewer',
            '16 h',
            "Codex's usage limit ran out · resumes Sat 20:55",
          ],
        ],
      );
    });

    testWidgets(
      "when you open its project's Overview, "
      "then each name, how long each has been so and each word of a stopped one stand whole.",
      (tester) async {
        await openOverview(tester, backend);

        expect(
          {
            'rows': namesShown(tester).length,
            'names cut': namesCut(tester),
            'no time': untimed(tester),
            ...stoppedRead(tester),
          },
          {
            'rows': 28,
            'names cut': '',
            'no time': '',
            'navigator': "Waits for Main's week · goes on Sat 20:55",
            'server-reviewer': "Waits for Main's week · goes on Sat 20:55",
            'app-reviewer': "Codex's usage limit ran out · resumes Sat 20:55",
            'server-reviewer-2':
                "Codex's usage limit ran out · resumes Sat 20:55",
          },
        );
      },
    );

    testWidgets(
      "when you open its project's Overview, "
      'then the words an agent is on start under its name, and end where how long it has been so ends.',
      (tester) async {
        await openOverview(tester, backend);

        final name = lineOf(tester, 'server-implementer', 'server-implementer');
        final time = lineOf(tester, 'server-implementer', '1 min');
        final on = lineOf(
          tester,
          'server-implementer',
          'S600  A moved chat reads what was said, and going back goes on where it left',
        );
        expect(
          {
            'starts': on.left,
            'ends': (on.right - time.right).abs() < .01,
            'under both': on.top >= name.bottom && on.top >= time.bottom,
          },
          {'starts': name.left, 'ends': true, 'under both': true},
        );
      },
    );

    testWidgets(
      "when you open its project's Overview on a phone 360 points wide, "
      "then each name, how long each has been so and when each stopped one goes on stand whole, Codex's usage limit ran out ending short before it.",
      (tester) async {
        await openOverview(tester, backend, width: 360);

        expect(
          {
            'names cut': namesCut(tester),
            'no time': untimed(tester),
            ...stoppedRead(tester),
          },
          {
            'names cut': '',
            'no time': '',
            'navigator': "Waits for Main's week · goes on Sat 20:55",
            'server-reviewer': "Waits for Main's week · goes on Sat 20:55",
            'app-reviewer': '… · resumes Sat 20:55',
            'server-reviewer-2': '… · resumes Sat 20:55',
          },
        );
      },
    );

    testWidgets("when you open its project's Overview, "
        "then navigator's words are all in one type, Main's name too.", (
      tester,
    ) async {
      await openOverview(tester, backend);

      expect(
        rowPieces(tester, 'navigator').last,
        "Waits for Main's week · goes on Sat 20:55",
      );
    });

    testWidgets(
      "when you open its project's Overview with the phone's text at 130 %, "
      'then each name and when each stopped one goes on stand whole, and no row runs into the next.',
      (tester) async {
        await openOverview(tester, backend, scale: 1.3);

        expect(
          {
            'names cut': namesCut(tester),
            'no time': untimed(tester),
            'rows run into the next': rowsRunOver(tester),
            ...stoppedRead(tester),
          },
          {
            'names cut': '',
            'no time': '',
            'rows run into the next': '',
            'navigator': '… · goes on Sat 20:55',
            'server-reviewer': '… · goes on Sat 20:55',
            'app-reviewer': '… · resumes Sat 20:55',
            'server-reviewer-2': '… · resumes Sat 20:55',
          },
        );
      },
    );

    testWidgets(
      "when you open its project's Overview on a phone 360 points wide with its text at 130 %, "
      'then each name and when each stopped one goes on stand whole, no row runs into the next, and how long gives way beside the longest name alone.',
      (tester) async {
        await openOverview(tester, backend, width: 360, scale: 1.3);

        expect(
          {
            'names cut': namesCut(tester),
            'no time': untimed(tester),
            'rows run into the next': rowsRunOver(tester),
            ...stoppedRead(tester),
          },
          {
            'names cut': '',
            'no time': 'server-reviewer-claude-2',
            'rows run into the next': '',
            'navigator': '… · goes on Sat 20:55',
            'server-reviewer': '… · goes on Sat 20:55',
            'app-reviewer': '… · resumes Sat 20:55',
            'server-reviewer-2': '… · resumes Sat 20:55',
          },
        );
      },
    );

    testWidgets(
      "when S600 lands as its project's Overview shows, server-implementer's last words \"S600 is in.\", "
      'then its row is its name, how long, and those words.',
      (tester) async {
        await openOverview(tester, backend);

        backend.chats = [
          for (final chat in backend.chats)
            chat.memberName == 'server-implementer'
                ? chat.copyWith(unit: null, latest: 'S600 is in.')
                : chat,
        ];
        await deliver(tester);

        expect(rowTexts(tester, 'server-implementer'), [
          'server-implementer',
          '1 min',
          'S600 is in.',
        ]);
      },
    );
  });

  testWidgets(
    'Given a project whose one chat, with no team and no headline, is named "The picker, its keys and its tip, once more from the start", its last words "Ready for you to look at.", '
    "when you open its project's Overview on the phone, "
    'then its name ends short, and its last words stand whole under it (small-r5/p1 A).',
    (tester) async {
      const name = 'The picker, its keys and its tip, once more from the start';

      await openOverview(
        tester,
        FakeBackend(
          projects: const [Projects.fieldNotebook],
          chats: [
            ChatState.contagens.copyWith(
              name: name,
              latest: 'Ready for you to look at.',
            ),
          ],
        ),
      );

      expect(
        (
          name: isCut(tester, name, name),
          words: isCut(tester, name, 'Ready for you to look at.'),
        ),
        (name: true, words: false),
      );
    },
  );
}
