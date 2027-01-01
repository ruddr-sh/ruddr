import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_on.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart' show takeOffLabel;
import 'package:ruddr_flutter/src/shell/work_mark.dart';

import '../shell/new_page_test.dart' show livePagesIn;
import '../shell/project_code_test.dart' show openCode, workListed;
import '../support/github_titles.dart' show lineOf;
import '../support/harbor_code.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show largestText, setTextScale, setWindowSize;
import 'work_pull_titles_test.dart' show openOwnCodeOnPhone;

// Code's rows lead with who, how far and what on the phone as on the desktop (A800;
// test/shell/work_mark_test.dart and work_issues_test.dart).

void main() {
  group(
    "Given Tide tables' work on the phone: PR #479, open, 3 of its 48 checks failed, which closes #472; and it on #477, which Harbor map is on,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborCode.backend(
          rows: [TidesCode.rows.first],
          on: {
            HarborCode.tides: ChatOn(
              issues: [
                HarborCode.issue(
                  477,
                  'Two berths share one number',
                  on: HarborCode.map,
                  at: DateTime(2026, 11, 18, 17),
                ),
              ],
            ),
          },
        ),
      );

      testWidgets(
        'when its own Code opens, '
        "then each row wears the mark the desktop's does, and #472 hangs from the PR's.",
        (tester) async {
          await startOnHarborPhone(tester, backend);

          await openOwnCodeOnPhone(tester, HarborCode.tides.id);

          expect(markOf(tester, 'docs: wasm in Safari'), (
            face: 'Tide tables',
            ring: (passed: 45, failed: 3, toGo: 0),
            isA: const WorkIs.pull(PullState.open),
          ));
          expect(markOf(tester, 'Two berths share'), (
            face: 'Harbor map',
            ring: null,
            isA: const WorkIs.issue(open: true),
          ));
          expect(hungFrom(tester, 'docs: wasm in Safari'), [
            'Safari shows no tides at all  #472',
          ]);
        },
      );

      testWidgets("when harbor's Code opens, "
          'then it lists no issue of its own.', (tester) async {
        await startOnHarborPhone(tester, backend);

        await openCode(tester);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          startsWith('docs: wasm in Safari / '),
        ]);
      });
    },
  );

  testWidgets(
    "Given Harbor map's team's work on the phone, five units, three of them on its row, "
    "when harbor's Code opens, "
    'then each of the three hangs from its row with where it stands, then that there are 2 more.',
    (tester) async {
      await startOnHarborPhone(
        tester,
        HarborCode.backend(
          rows: [HarborCode.team(shown: MapCode.units, units: 5)],
        ),
      );

      await openCode(tester);

      expect(
        [
          for (final (:says, :face, ring: _) in unitsOf(tester, 'a team'))
            (_startOf(says), face),
        ],
        [
          ('A110', 'map-builder'),
          ('S125', 'depths'),
          ('L167', 'berths'),
          ('2', null),
        ],
      );
    },
  );

  testWidgets(
    "Given a chat of harbor's on the phone that reviews harbor_docs' PR #482, which closes harbor_docs' own #5, "
    'when that issue is tapped in its own Code, '
    "then harbor_docs' #5 opens on GitHub, and none of harbor's.",
    (tester) async {
      final backend = HarborCode.backend(
        rows: [
          HarborCode.pull(
            482,
            'docs: Name the tides',
            of: 'harbor-dev/harbor_docs',
            chat: HarborCode.tides,
            pull: pullOf(PullState.open),
            closes: const [
              WorkIssue(number: 5, title: 'A page on the tides', open: true),
            ],
          ),
        ],
      );
      await startOnHarborPhone(tester, backend);
      await openOwnCodeOnPhone(tester, HarborCode.tides.id);

      await tester.tap(
        inRow(
          'docs: Name the tides',
          find.textContaining('A page on the tides'),
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          issues: backend.issuesOpened.length,
          pages: livePagesIn(tester, HarborCode.tides.id).join(', '),
        ),
        (
          issues: 0,
          pages: 'https://github.com/harbor-dev/harbor_docs/issues/5',
        ),
      );
    },
  );

  testWidgets(
    "Given a chat's PR and the issue it closes, both titled longer than a phone 360 wide, "
    'when its own Code opens, '
    "then both titles are cut on one line, the issue's number whole after its own.",
    (tester) async {
      await startOnHarborPhone(tester, HarborCode.backend(rows: [_long]));
      setWindowSize(tester, const Size(360, 800));

      await openOwnCodeOnPhone(tester, HarborCode.tides.id);

      final title = find.textContaining('feat: Say in every table');
      expect(lineOf(tester, inRow('harbor#482', title)).cut, isTrue);
      expect(
        hungFrom(tester, 'harbor#482').single,
        allOf(startsWith('Nobody can tell'), endsWith('…  #471')),
      );
    },
  );

  testWidgets(
    "Given a chat's PR and the issue it closes, both with a long title, the phone's text twice as large, "
    'when its own Code opens, '
    "then the issue's title and its number stand whole, over lines.",
    (tester) async {
      setTextScale(tester, largestText);
      await startOnHarborPhone(tester, HarborCode.backend(rows: [_long]));

      await openOwnCodeOnPhone(tester, HarborCode.tides.id);

      expect(hungFrom(tester, 'harbor#482'), [
        'Nobody can tell from a table which of the tides of the week are spring tides  #471',
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    "Given a team's unit that waits on you, with a long title, the phone's text twice as large, "
    'when its own Code opens, '
    'then its title and why it waits stand whole, one under the other.',
    (tester) async {
      setTextScale(tester, largestText);
      await startOnHarborPhone(
        tester,
        HarborCode.backend(
          rows: [
            HarborCode.team(
              shown: [
                WorkUnit(
                  name: 'A110',
                  title:
                      'The map keeps its place as you go from berth to berth',
                  member: HarborCode.builder.id,
                  status: MapCode.units.first.status,
                  waits: WorkWaits.answer,
                ),
              ],
              units: 1,
            ),
          ],
        ),
      );

      await openOwnCodeOnPhone(tester, HarborCode.map.id);

      final title = inRow('a team', find.textContaining('A110'));
      final waits = inRow('a team', find.text('answered your note'));
      expect(hungFrom(tester, 'a team'), [
        'A110  The map keeps its place as you go from berth to berth / answered your note',
      ]);
      expect(
        tester.getRect(waits).top,
        greaterThanOrEqualTo(tester.getRect(title).bottom),
      );
    },
  );

  group(
    "Given a chat on two open issues on the phone: #499, which you linked, and #484, which its agent opened,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborCode.backend(
          rows: [TidesCode.rows.first],
          on: {
            HarborCode.tides: ChatOn(
              issues: [
                HarborCode.issue(
                  499,
                  'The legend shows no unit',
                  linked: true,
                  at: DateTime(2026, 11, 19, 13, 50),
                ),
                HarborCode.issue(
                  484,
                  'Tide times ignore summer time',
                  openedHere: true,
                  at: DateTime(2026, 11, 19, 13, 48),
                ),
              ],
            ),
          },
        ),
      );

      testWidgets(
        "when #499's row is pressed long and Take it off this chat is tapped, "
        'then the chat is on #484 alone.',
        (tester) async {
          await startOnHarborPhone(tester, backend);
          await openOwnCodeOnPhone(tester, HarborCode.tides.id);

          await tester.longPress(rowSaying('The legend'));
          await letPageSettle(tester);
          await tester.tap(find.text(takeOffLabel));
          await letPageSettle(tester);

          expect(backend.unlinked, [
            (HarborCode.tides.id, 'harbor-dev/harbor', 499),
          ]);
          expect(rowSaying('The legend'), findsNothing);
          expect(rowSaying('Tide times ignore'), findsOneWidget);
        },
      );

      testWidgets("when #484's row is pressed long, "
          'then no menu offers to take it off.', (tester) async {
        await startOnHarborPhone(tester, backend);
        await openOwnCodeOnPhone(tester, HarborCode.tides.id);

        await tester.longPress(rowSaying('Tide times ignore'));
        await letPageSettle(tester);

        expect(find.text(takeOffLabel), findsNothing);
      });
    },
  );
}

/// The first word of [says].
String _startOf(String says) => says.split(' ').first;

/// Tide tables' review of a PR titled longer than a phone's row, which closes an
/// issue titled as long.
final _long = HarborCode.pull(
  482,
  'feat: Say in every table which of the tides of the week are spring tides and which are neaps',
  chat: HarborCode.tides,
  pull: pullOf(PullState.open, passed: 48),
  closes: const [
    WorkIssue(
      number: 471,
      title:
          'Nobody can tell from a table which of the tides of the week are spring tides',
      open: true,
    ),
  ],
);
