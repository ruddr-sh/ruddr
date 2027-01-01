import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart' show RuddrApp;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentState;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show ProjectWork, WorkChip, WorkFaces;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/shell/review_state.dart'
    show ReviewUnitShows, reviewPlaceProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/work_mark.dart';

import '../support/app.dart' show deliver;
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart' show MadeUp, Projects;
import '../support/github_titles.dart' show lineOf;
import '../support/glances.dart' show glanced, shiftClick;
import '../support/harbor_code.dart';
import '../support/motion.dart' show midMotion;
import '../support/pages.dart' show letPageSettle;
import '../support/painted_ring.dart' show dashedIn;
import '../support/pull_requests.dart' show issueView;
import '../support/review_fixtures.dart' show TeamReview, TwoUnits;
import '../support/reviews.dart' show theReview;
import '../support/semantics.dart';
import '../support/side_lines.dart' show leaveWide;
import '../support/state_strip.dart' show showStatePage;
import 'code_door_test.dart' show codeDoor, openCodeDoor;
import 'new_page_test.dart' show livePagesIn;
import 'project_code_test.dart' show openCode, openReviewed, workListed;

// Code's rows lead with who, how far and what, in one mark (A800; review.md, *A
// row leads with who, how far and what, in one mark*, and the rules under it;
// beside-chat/p2 D; design page 161): the face of the agent whose it is, in the
// ring of its checks, with what it is at its corner. The issue a pull request
// closes hangs from its row, and a team's units from its own. The issues a chat is
// on are in work_issues_test.dart; the phone's in test/phone/work_mark_test.dart.

/// Harbor map's team, [units] in all, each `U<n>` in review with its member
/// berths, as many on its row as a server puts there, three at the most.
WorkRow _teamOf(int units) => HarborCode.team(
  shown: [
    for (var unit = 1; unit <= units && unit <= 3; unit++)
      WorkUnit(
        name: 'U$unit',
        title: 'Berth $unit',
        member: HarborCode.berths.id,
        status: UnitStatus.review,
      ),
  ],
  units: units,
);

void main() {
  readsSemantics();

  group(
    "Given Tide tables' work: PR #479, open, 3 of its 48 checks failed, which closes #472; #481, a draft, 31 of its 48 done, which closes #468; #476, open, its 48 passed; what it hasn't committed; and its review of the branch feat/tide-alarms,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TidesCode.backend());

      testWidgets(
        'when its own Code opens, '
        "then each PR's row wears its face, in the ring of its checks, with its state at its corner.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCodeDoor(tester, HarborCode.tides.id);

          expect(markOf(tester, 'docs: wasm in Safari'), (
            face: 'Tide tables',
            ring: (passed: 45, failed: 3, toGo: 0),
            isA: const WorkIs.pull(PullState.open),
          ));
          expect(markOf(tester, 'feat: A week of tides'), (
            face: 'Tide tables',
            ring: (passed: 31, failed: 0, toGo: 17),
            isA: const WorkIs.pull(PullState.draft),
          ));
          expect(markOf(tester, 'feat: Depths beside each'), (
            face: 'Tide tables',
            ring: (passed: 48, failed: 0, toGo: 0),
            isA: const WorkIs.pull(PullState.open),
          ));
        },
      );

      testWidgets(
        'when its own Code opens, '
        "then what it hasn't committed wears its face with a folder at its corner, and the branch's review with a branch, neither in a ring.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCodeDoor(tester, HarborCode.tides.id);

          expect(markOf(tester, 'not committed'), (
            face: 'Tide tables',
            ring: null,
            isA: WorkIs.folder,
          ));
          expect(markOf(tester, 'feat/tide-alarms'), (
            face: 'Tide tables',
            ring: null,
            isA: WorkIs.branch,
          ));
        },
      );

      testWidgets("when harbor's Code opens, "
          "then #481's row wears the same mark there.", (tester) async {
        await startOnHarbor(tester, backend);

        await openCode(tester);

        expect(markOf(tester, 'feat: A week of tides'), (
          face: 'Tide tables',
          ring: (passed: 31, failed: 0, toGo: 17),
          isA: const WorkIs.pull(PullState.draft),
        ));
      });

      testWidgets('when its own Code opens, '
          'then the issue each PR closes hangs from its row, with its title.', (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await openCodeDoor(tester, HarborCode.tides.id);

        expect(
          {
            for (final row in [
              'docs: wasm in Safari',
              'feat: A week of tides',
              'feat: Depths beside each',
            ])
              row: hungFrom(tester, row).join(', '),
          },
          {
            'docs: wasm in Safari': 'Safari shows no tides at all  #472',
            'feat: A week of tides': 'No tides without a signal  #468',
            'feat: Depths beside each': '',
          },
        );
      });

      testWidgets("when the issue that hangs from #479's row is clicked, "
          'then that issue opens.', (tester) async {
        await startOnHarbor(tester, backend);
        await openCodeDoor(tester, HarborCode.tides.id);

        await tester.tap(
          inRow(
            'docs: wasm in Safari',
            find.textContaining('Safari shows no tides'),
          ),
        );
        await letPageSettle(tester);

        expect(backend.issuesOpened, [(MadeUp.harbor.id, 472)]);
        expect(issueView, findsOneWidget);
      });

      testWidgets(
        "when the issue that hangs from #479's row is clicked with Shift, "
        'then that issue stands at a glance over the side panel (A808).',
        (tester) async {
          await startOnHarbor(tester, backend);
          await openCodeDoor(tester, HarborCode.tides.id);

          await shiftClick(
            tester,
            inRow(
              'docs: wasm in Safari',
              find.textContaining('Safari shows no tides'),
            ),
          );

          expect(glanced(tester), '#472 over the side panel');
        },
      );

      testWidgets("when #479's title is clicked, "
          'then its review opens, and no issue.', (tester) async {
        await startOnHarbor(tester, backend);
        await openCodeDoor(tester, HarborCode.tides.id);

        await tester.tap(
          inRow(
            'docs: wasm in Safari',
            find.textContaining('docs: wasm in Safari'),
          ),
        );
        await letPageSettle(tester);

        expect(tester.widget<ReviewPane>(theReview).page, const PageId(479));
        expect(backend.issuesOpened, isEmpty);
      });

      testWidgets(
        'when its own Code opens and is read aloud, '
        "then #481's row is heard by its title, its state, its checks, whose it is and what it is, each once, and its issue by itself.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCodeDoor(tester, HarborCode.tides.id);

          expect(
            screenReaderLabels().where(
              (label) =>
                  label.contains('A week of tides') ||
                  label.contains('No tides without a signal'),
            ),
            [
              'feat: A week of tides with no network\n'
                  'Its state on GitHub: Draft\n'
                  'harbor#481 · 31 of 48 checks done · 14 files +530 −71\n'
                  '13:30\n'
                  'No reviewer\n'
                  'Tide tables, pull request',
              'Open issue\nNo tides without a signal  #468',
            ],
          );
        },
      );

      testWidgets(
        "when harbor's Code opens and is read aloud, "
        "then whose #481 is is heard once, by its chat's name in its words.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCode(tester);

          final heard = screenReaderLabels().singleWhere(
            (label) => label.contains('A week of tides'),
          );
          expect('Tide tables'.allMatches(heard).length, 1);
        },
      );
    },
  );

  testWidgets("Given a chat's PR that no check has run on, "
      'when its own Code opens, '
      'then its row wears its face with no ring.', (tester) async {
    await startOnHarbor(
      tester,
      HarborCode.backend(
        rows: [
          HarborCode.pull(
            482,
            'docs: Name the tides',
            chat: HarborCode.tides,
            pull: pullOf(PullState.open),
          ),
        ],
      ),
    );

    await openCodeDoor(tester, HarborCode.tides.id);

    expect(markOf(tester, 'docs: Name the tides'), (
      face: 'Tide tables',
      ring: null,
      isA: const WorkIs.pull(PullState.open),
    ));
  });

  testWidgets(
    "Given a chat's PR that closes two issues, one of them closed already, "
    'when its own Code opens, '
    'then both hang from its row, in the order it names them, each heard as open or closed.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          rows: [
            HarborCode.pull(
              482,
              'docs: Name the tides',
              chat: HarborCode.tides,
              pull: pullOf(PullState.open),
              closes: const [
                WorkIssue(number: 471, title: 'What is a neap', open: false),
                WorkIssue(number: 465, title: 'Spring tides', open: true),
              ],
            ),
          ],
        ),
      );

      await openCodeDoor(tester, HarborCode.tides.id);

      expect(hungFrom(tester, 'docs: Name the tides'), [
        'What is a neap  #471',
        'Spring tides  #465',
      ]);
      expect(
        screenReaderLabels().where((label) => label.contains(' issue\n')),
        [
          'Closed issue\nWhat is a neap  #471',
          'Open issue\nSpring tides  #465',
        ],
      );
    },
  );

  group(
    "Given a chat's PR that closes harbor's #465 and #5 of harbor_docs, a repository none of your projects reads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborCode.backend(
          rows: [
            HarborCode.pull(
              482,
              'docs: Name the tides',
              chat: HarborCode.tides,
              pull: pullOf(PullState.open),
              closes: const [
                WorkIssue(number: 465, title: 'Spring tides', open: true),
                WorkIssue(
                  repository: 'harbor-dev/harbor_docs',
                  number: 5,
                  title: 'A page on the tides',
                  open: true,
                ),
              ],
            ),
          ],
        ),
      );

      testWidgets('when its own Code opens, '
          "then the other repository's says its name before its number.", (
        tester,
      ) async {
        await startOnHarbor(tester, backend);

        await openCodeDoor(tester, HarborCode.tides.id);

        expect(hungFrom(tester, 'docs: Name the tides'), [
          'Spring tides  #465',
          'A page on the tides  harbor_docs#5',
        ]);
      });

      testWidgets("when harbor_docs' is clicked in its own Code, "
          'then it opens on GitHub.', (tester) async {
        await startOnHarbor(tester, backend);
        await openCodeDoor(tester, HarborCode.tides.id);

        await tester.tap(
          inRow('docs: Name the tides', find.textContaining('harbor_docs#5')),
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
      });
    },
  );

  testWidgets(
    "Given a chat of harbor's that reviews harbor_docs' PR #482, which closes harbor_docs' own #5, "
    'when that issue is clicked in its own Code, '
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
      await startOnHarbor(tester, backend);
      await openCodeDoor(tester, HarborCode.tides.id);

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
    "Given Harbor map's team at work, with nothing new from any of its agents for an hour, "
    "when Harbor map's own Code opens, "
    'then none of the faces in it wears the dashed ring that its avatar does out of it.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          rows: MapCode.rows,
          chats: [
            for (final chat in HarborCode.chats)
              chat.copyWith(
                state: AgentState.working,
                latestAt: HarborCode.now.subtract(const Duration(hours: 1)),
              ),
          ],
        ),
      );

      await openCodeDoor(tester, HarborCode.map.id);

      expect(dashedIn(tester, find.byType(RuddrApp)), contains(true));
      expect(
        dashedIn(tester, find.byType(ProjectWork)),
        allOf(isNotEmpty, everyElement(isFalse)),
      );
    },
  );

  testWidgets("Given a chat's PR merged, "
      'when it stands in its own Code as you open its Reviewed, '
      'then its row has merged at its corner.', (tester) async {
    await startOnHarbor(
      tester,
      HarborCode.backend(
        rows: [
          HarborCode.pull(
            470,
            'fix: Read a tide table with an hour missing',
            chat: HarborCode.tides,
            pull: pullOf(PullState.merged),
            group: ReviewGroup.reviewed,
          ),
        ],
      ),
    );
    await openCodeDoor(tester, HarborCode.tides.id);

    await openReviewed(tester);

    expect(
      markOf(tester, 'fix: Read a tide table').isA,
      const WorkIs.pull(PullState.merged),
    );
  });

  group(
    "Given Harbor map's team's work: berths' PR #493, 3 of its 48 checks failed, and map-builder's #485, all passed; and five units, A110 in review, S125 with 31 of its 48 checks done and L167 passed on its row,",
    () {
      late FakeBackend backend;

      setUp(() => backend = MapCode.backend());

      testWidgets(
        "when Harbor map's own Code opens, "
        "then each PR's row wears its member's face, and its last line starts with the member's name.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCodeDoor(tester, HarborCode.map.id);

          expect(markOf(tester, 'share a berth'), (
            face: 'berths',
            ring: (passed: 45, failed: 3, toGo: 0),
            isA: const WorkIs.pull(PullState.open),
          ));
          expect(markOf(tester, 'Zoom keeps').face, 'map-builder');
          expect(
            workListed(tester).where((row) => row.contains('harbor#4')).take(2),
            [
              endsWith(
                ' / 11:52 / berths / Changes requested / Two berths share one number  #477',
              ),
              endsWith(' / Yesterday / map-builder · Approved · tvaldez'),
            ],
          );
        },
      );

      testWidgets(
        "when harbor's Code opens, "
        "then a member's PR's last line has its chat's name, then the member's.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCode(tester);

          expect(
            workListed(tester).singleWhere((row) => row.contains('harbor#485')),
            endsWith(
              ' / Yesterday / Harbor map · map-builder · Approved · tvaldez',
            ),
          );
        },
      );

      testWidgets(
        "when Harbor map's own Code opens, "
        "then the team's own row wears its two faces with its branch at their corner.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCodeDoor(tester, HarborCode.map.id);

          expect(teamMarkOf(tester, 'a team'), (
            faces: 'Harbor map map-builder',
            isA: WorkIs.branch,
          ));
        },
      );

      testWidgets(
        "when Harbor map's own Code opens, "
        "then each of the three units hangs from the team's row with its agent's face, its title and where it stands, in a ring while its checks run, then that there are 2 more.",
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCodeDoor(tester, HarborCode.map.id);

          expect(unitsOf(tester, 'a team'), [
            (
              says: 'A110  The map keeps its place / in review',
              face: 'map-builder',
              ring: null,
            ),
            (
              says: 'S125  Depths come with their chart / 31 of 48 checks',
              face: 'depths',
              ring: (passed: 31, failed: 0, toGo: 17),
            ),
            (
              says: 'L167  Words for an empty map / passed',
              face: 'berths',
              ring: null,
            ),
            (says: '2 more units', face: null, ring: null),
          ]);
        },
      );

      testWidgets(
        "when Harbor map's own Code opens and is read aloud, "
        'then each unit is heard by itself: whose it is, its name, its title and where it stands.',
        (tester) async {
          await startOnHarbor(tester, backend);

          await openCodeDoor(tester, HarborCode.map.id);

          expect(
            screenReaderLabels().where(
              (label) => label.contains(RegExp('A110|S125|L167')),
            ),
            [
              'map-builder\nA110  The map keeps its place\nin review',
              'depths\nS125  Depths come with their chart\n31 of 48 checks',
              'berths\nL167  Words for an empty map\npassed',
            ],
          );
        },
      );
    },
  );

  testWidgets("Given a team none of whose units has something to read, "
      'when its own Code opens, '
      'then nothing hangs from its row.', (tester) async {
    await startOnHarbor(tester, HarborCode.backend(rows: [_teamOf(0)]));

    await openCodeDoor(tester, HarborCode.map.id);

    expect(hungFrom(tester, 'a team'), isEmpty);
  });

  testWidgets('Given a team of one unit with something to read, '
      'when its own Code opens, '
      'then it alone hangs from its row.', (tester) async {
    await startOnHarbor(tester, HarborCode.backend(rows: [_teamOf(1)]));

    await openCodeDoor(tester, HarborCode.map.id);

    expect(hungFrom(tester, 'a team'), ['U1  Berth 1 / in review']);
  });

  testWidgets('Given a team of four units with something to read, '
      'when its own Code opens, '
      'then three hang from its row, and 1 more unit.', (tester) async {
    await startOnHarbor(tester, HarborCode.backend(rows: [_teamOf(4)]));

    await openCodeDoor(tester, HarborCode.map.id);

    expect(hungFrom(tester, 'a team'), [
      'U1  Berth 1 / in review',
      'U2  Berth 2 / in review',
      'U3  Berth 3 / in review',
      '1 more unit',
    ]);
  });

  testWidgets("Given a team of four units on its row's server, "
      'when it grows to sixty as its own Code shows, '
      'then its row takes no more room.', (tester) async {
    final backend = HarborCode.backend(rows: [_teamOf(4)]);
    await startOnHarbor(tester, backend);
    await openCodeDoor(tester, HarborCode.map.id);
    final four = tester.getSize(rowSaying('a team')).height;

    backend.tellWork(MadeUp.harbor.id, [_teamOf(60)]);
    await letPageSettle(tester);

    expect(hungFrom(tester, 'a team').last, '57 more units');
    expect(tester.getSize(rowSaying('a team')).height, four);
  });

  testWidgets(
    "Given a team with a unit that waits on you for its agent's answer, and one whose member's chat is gone, "
    'when its own Code opens, '
    'then the first says why it waits, and the second wears no face.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          rows: [
            HarborCode.team(
              shown: [
                WorkUnit(
                  name: 'U1',
                  title: 'Berth 1',
                  member: HarborCode.berths.id,
                  status: UnitStatus.review,
                  waits: WorkWaits.answer,
                ),
                const WorkUnit(
                  name: 'U2',
                  title: 'Berth 2',
                  status: UnitStatus.fixing,
                ),
              ],
              units: 2,
            ),
          ],
        ),
      );

      await openCodeDoor(tester, HarborCode.map.id);

      expect(unitsOf(tester, 'a team'), [
        (says: 'U1  Berth 1 / answered your note', face: 'berths', ring: null),
        (says: 'U2  Berth 2 / fixing its findings', face: null, ring: null),
      ]);
    },
  );

  testWidgets(
    "Given Sync v2's team's review of A110 and S128, both on its row, "
    "when S128 is clicked in Sync v2's own Code, "
    "then the team's review opens at S128's own changes.",
    (tester) async {
      final backend = TeamReview.backend(review: TwoUnits.review())
        ..tellWork(Projects.pebbleSync.id, [
          WorkRow(
            key: 'team:${TeamReview.chat.id.value}',
            kind: WorkKind.team,
            chat: TeamReview.chat.id,
            page: TeamReview.id,
            faces: [TeamReview.chat.id],
            units: const ['A110', 'S128'],
            files: 4,
            group: ReviewGroup.toReview,
            closes: const [],
            unitRows: const [
              WorkUnit(
                name: 'A110',
                title: 'A card opens around your pointer',
                status: UnitStatus.review,
              ),
              WorkUnit(
                name: 'S128',
                title: "The server's timing tests hold",
                status: UnitStatus.fixing,
              ),
            ],
          ),
        ]);
      await showStatePage(tester, backend, TeamReview.chat.id);
      await tester.tap(codeDoor);
      await letPageSettle(tester);

      await tester.tap(inRow('a team', find.textContaining('S128')));
      await letPageSettle(tester);

      expect(
        containerOf(tester).read(reviewPlaceProvider(TeamReview.id)).shows,
        const ReviewUnitShows('S128'),
      );
    },
  );

  testWidgets(
    "Given a chat's PR and the issue it closes, both titled longer than the panel is at its least width, "
    'when its own Code opens in it, '
    "then both titles are cut on one line, the issue's number whole after its own.",
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          rows: [
            HarborCode.pull(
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
            ),
          ],
        ),
      );
      leaveWide(tester, SideWidths.panelLeast);

      await openCodeDoor(tester, HarborCode.tides.id);

      final title = find.textContaining('feat: Say in every table');
      expect(lineOf(tester, inRow('harbor#482', title)).cut, isTrue);
      expect(
        hungFrom(tester, 'harbor#482').single,
        allOf(startsWith('Nobody can tell'), endsWith('…  #471')),
      );
    },
  );

  testWidgets(
    "Given a server from before S1027, which tells no row's issues, a chat's PR with 31 of its 48 checks done, and a team of two units, "
    "when harbor's Code opens, "
    'then each row leads with its faces, with no mark, and the units stand on their row as chips.',
    (tester) async {
      await startOnHarbor(
        tester,
        HarborCode.backend(
          rows: [
            HarborCode.pull(
              481,
              'feat: A week of tides with no network',
              chat: HarborCode.tides,
              pull: pullOf(PullState.draft, passed: 31, toGo: 17),
              closes: null,
            ),
            WorkRow(
              key: 'team:${HarborCode.map.id.value}',
              kind: WorkKind.team,
              chat: HarborCode.map.id,
              faces: [HarborCode.map.id, HarborCode.builder.id],
              folders: const [WorkFolder(name: 'harbor', branch: 'map')],
              units: const ['A110', 'S125'],
              files: 61,
              added: 3100,
              removed: 240,
              at: HarborCode.now,
              group: ReviewGroup.toReview,
            ),
          ],
        ),
      );

      await openCode(tester);

      List<String> facesOn(String words) => [
        for (final chat
            in tester
                .widget<WorkFaces>(inRow(words, find.byType(WorkFaces)))
                .chats)
          chat.name,
      ];
      expect(find.byType(WorkMark), findsNothing);
      expect(find.byType(TeamMark), findsNothing);
      expect(facesOn('feat: A week of tides'), ['Tide tables']);
      expect(facesOn('a team'), ['Harbor map', 'map-builder']);
      expect(
        [
          for (final chip in tester.widgetList<WorkChip>(
            inRow('a team', find.byType(WorkChip)),
          ))
            chip.label,
        ],
        ['A110', 'S125'],
      );
    },
  );

  testWidgets("Given a chat's PR whose checks run, 31 of 48 done, "
      'when they all pass as its own Code shows, '
      'then its ring is whole.', (tester) async {
    WorkRow running({required int passed}) => HarborCode.pull(
      481,
      'feat: A week of tides with no network',
      chat: HarborCode.tides,
      pull: pullOf(PullState.draft, passed: passed, toGo: 48 - passed),
    );
    final backend = HarborCode.backend(rows: [running(passed: 31)]);
    await startOnHarbor(tester, backend);
    await openCodeDoor(tester, HarborCode.tides.id);

    backend.tellWork(MadeUp.harbor.id, [running(passed: 48)]);
    await letPageSettle(tester);

    expect(markOf(tester, 'feat: A week of tides').ring, (
      passed: 48,
      failed: 0,
      toGo: 0,
    ));
  });

  testWidgets("Given a chat's PR that closes no issue, "
      'when one is linked to it as its own Code shows, '
      'then it opens in under the row over frames, not at once.', (
    tester,
  ) async {
    WorkRow closing(List<WorkIssue> issues) => HarborCode.pull(
      481,
      'feat: A week of tides with no network',
      chat: HarborCode.tides,
      pull: pullOf(PullState.draft, passed: 48),
      closes: issues,
    );
    final backend = HarborCode.backend(rows: [closing(const [])]);
    await startOnHarbor(tester, backend);
    await openCodeDoor(tester, HarborCode.tides.id);
    double height() => tester.getSize(rowSaying('harbor#481')).height;
    final before = height();

    backend.tellWork(MadeUp.harbor.id, [
      closing(const [
        WorkIssue(number: 468, title: 'No tides without a signal', open: true),
      ]),
    ]);
    await deliver(tester);
    await tester.pump(midMotion);
    final during = height();
    await letPageSettle(tester);

    expect(during, allOf(greaterThan(before), lessThan(height())));
  });
}
