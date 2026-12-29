import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show CodeOpened;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileMark;
import 'package:ruddr_flutter/src/shell/review_state.dart';
import 'package:ruddr_flutter/src/theme/highlight.dart';

import '../support/code_cursor.dart' show pathBarIn;
import '../support/calls.dart' show containerOf;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show historyListShown;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/system.dart';
import 'review_language_test.dart' show paletteOf;
import 'team_review_test.dart' show codeHeadOf, openTeamReview;

// Generated code in a review (S160; review-speed/p1, the first design's way):
// its files stand apart under Generated at the list's foot, folded, as do the
// commits and units of generated code alone until each of their changes is
// marked, saying so in their count's place; no count holds it, nor does Space's
// next; a generated file has one change, whose lines the review carries none
// of: they're asked of the server as it opens, from its row or its divider, and
// read by its grammar then; nothing generated opens by itself; in a lens over
// several files, a generated file stands after the others folded into one
// divider, which a click grows open; and Generated's heading marks all of them.

/// Generated's heading in the review's list.
Finder get generatedHead =>
    inReviewList(find.bySemanticsLabel(RegExp(r'^Generated, \d+$')));

/// The icon on Generated's heading that marks every generated change left.
Finder get markGenerated =>
    inReviewList(find.bySemanticsLabel('Mark generated files reviewed'));

/// chat_list_row.dart's divider in a lens, its 3 lines folded.
Finder get rowDivider =>
    inReviewCode(find.bySemanticsLabel('3 lines, generated'));

/// The line of chat_list_row.dart's that its divider folds first.
const rowClass = 'class ChatListRow {';

void main() {
  readsSemantics();

  group(
    "Given Sync v2's team's work of two units, nothing marked: S147, in review in round 1, whose patch changes lib/src/chats/chat_list.dart and the generated ruddr_client/lib/src/protocol/chats/chat_list_row.dart, and S150, passed in round 1, whose patch changes the generated ruddr_server/lib/src/generated/protocol.dart alone,",
    () {
      late FakeBackend backend;

      setUp(() {
        const s147 = 'c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1';
        const s150 = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';
        ReviewFolder unitFolder(String unit, String head) => ReviewFolder(
          key: unit,
          name: unit,
          branch: 'sync-v2',
          base: TeamReview.landed,
          head: head,
        );
        ReviewCommit patch(String unit, String sha, List<String> changes) =>
            ReviewCommit(
              sha: sha,
              key: '$unit@$sha',
              folderKey: unit,
              subject: '$unit, its patch',
              author: 'implementer',
              at: StatePage.at(17, 0),
              changes: changes,
            );
        backend = TeamReview.backend(
          review: TeamReview.reviewOf(
            folders: [
              const ReviewFolder(
                key: '',
                name: 'pebble_sync',
                branch: 'sync-v2',
                base: TeamReview.base,
                head: TeamReview.landed,
                started: true,
              ),
              unitFolder('S147', s147),
              unitFolder('S150', s150),
            ],
            units: const [
              ReviewUnit(
                key: 'S147',
                name: 'S147',
                title: 'One stream of every chat',
                member: 'implementer',
                reviewer: 'reviewer',
                status: UnitStatus.review,
                round: 1,
              ),
              ReviewUnit(
                key: 'S150',
                name: 'S150',
                title: 'The protocol regenerated',
                member: 'implementer',
                reviewer: 'reviewer',
                status: UnitStatus.passed,
                round: 1,
              ),
            ],
            files: [
              ReviewFile(
                path: 'S147/lib/src/chats/chat_list.dart',
                folderKey: 'S147',
                folderPath: 'lib/src/chats/chat_list.dart',
                changes: [
                  FoldersReview.added('l1', [
                    'final rows = chatList.rows;',
                  ], s147),
                ],
              ),
              ReviewFile(
                path:
                    'S147/ruddr_client/lib/src/protocol/chats/chat_list_row.dart',
                folderKey: 'S147',
                folderPath:
                    'ruddr_client/lib/src/protocol/chats/chat_list_row.dart',
                generated: true,
                changes: [
                  FoldersReview.added('g1', [
                    rowClass,
                    '  final int id;',
                    '}',
                  ], s147),
                ],
              ),
              ReviewFile(
                path: 'S150/ruddr_server/lib/src/generated/protocol.dart',
                folderKey: 'S150',
                folderPath: 'ruddr_server/lib/src/generated/protocol.dart',
                generated: true,
                changes: [
                  FoldersReview.added('g2', [
                    "export 'chats/chat_list_row.dart';",
                  ], s150),
                ],
              ),
            ],
            commits: [
              patch('S147', s147, const ['l1', 'g1']),
              patch('S150', s150, const ['g2']),
            ],
          ),
        );
      });

      testWidgets(
        'when its review opens given the window, '
        'then its list stands S147 to review with its 1 file, and Generated at its foot, folded, holding S150.',
        (tester) async {
          await openTeamReview(tester, backend);

          expect(reviewListed(tester), [
            '1 change to review',
            'Units',
            'Files',
            'Threads',
            'Commits',
            'TO REVIEW',
            '1',
            'S147 One stream of every chat',
            'implementer · in review, round 1 · 1 file',
            'GENERATED',
            '1',
          ]);
        },
      );

      testWidgets(
        'when its review opens given the window and Generated is clicked, '
        "then S150's row opens under it, saying generated in its files' count's place.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(generatedHead);
          await letPageSettle(tester);

          expect(reviewListed(tester).skip(9), [
            'GENERATED',
            '1',
            'S150 The protocol regenerated',
            'implementer · passed, round 1 · generated',
          ]);
        },
      );

      testWidgets('when its review opens given the window, '
          'then its bar counts its 2 units in flight and 1 file.', (
        tester,
      ) async {
        await openTeamReview(tester, backend);

        expect(
          inReview(find.text('2 units in flight · 1 file')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its review opens given the window, '
        "then no generated file's lines come with it, nor are they asked of the server.",
        (tester) async {
          await openTeamReview(tester, backend);

          final review = containerOf(
            tester,
          ).read(reviewProvider(TeamReview.id)).requireValue;
          expect(
            [
              for (final file in review.files)
                [
                  file.folderPath,
                  for (final change in file.changes) change.lines.length,
                ],
              backend.reviewChangesRead,
            ],
            [
              ['lib/src/chats/chat_list.dart', 1],
              ['ruddr_client/lib/src/protocol/chats/chat_list_row.dart', 0],
              ['ruddr_server/lib/src/generated/protocol.dart', 0],
              <String>[],
            ],
          );
        },
      );

      testWidgets(
        'when its list goes to Files, '
        "then chat_list.dart stands in S147's tree with its 1 change left, and Generated at its foot, folded, holding the 2 generated files.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);

          expect(reviewListed(tester).skip(5), [
            'In the review',
            '1 file · +1 −0',
            'S147',
            '· One stream of every chat',
            'lib/src/chats',
            '1',
            'chat_list.dart',
            '1',
            'GENERATED',
            '2',
          ]);
        },
      );

      testWidgets(
        'when its list goes to Files and Generated is clicked, '
        'then the 2 generated files open under it, by their units, each with its 1 change left.',
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          await tester.tap(generatedHead);
          await letPageSettle(tester);

          expect(reviewListed(tester).skip(13), [
            'GENERATED',
            '2',
            'S147',
            '· One stream of every chat',
            'chat_list_row.dart',
            '1',
            'S150',
            '· The protocol regenerated',
            'protocol.dart',
            '1',
          ]);
        },
      );

      testWidgets(
        'when its list goes to Files, Generated is clicked and chat_list_row.dart is clicked, '
        "then its lines are asked of the server, and the code shows its 3 lines, class in the keywords' colour by its grammar.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          await tester.tap(generatedHead);
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('chat_list_row.dart')));
          await letPageSettle(tester);

          expect(
            [
              backend.reviewChangesRead,
              codeShown(tester),
              colourOf(tester, codeTextOf(rowClass), 'class'),
            ],
            [
              ['S147/ruddr_client/lib/src/protocol/chats/chat_list_row.dart'],
              ['1 + $rowClass', '2 +   final int id;', '3 + }'],
              codeColorOf(CodeKind.keyword, paletteOf(tester)),
            ],
          );
        },
      );

      testWidgets(
        'when its list goes to Commits, '
        "then History's line reads S147's patch with its 1 change left, and S150's saying Generated in its count's place.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(historyListShown(tester), [
            ['left', 'S147, its patch', 'c1c1c1c', 'Nov 14', '1'],
            ['left', 'S150, its patch', 'c2c2c2c', 'Nov 14', 'Generated'],
          ]);
        },
      );

      testWidgets(
        "when S147's row is clicked, "
        "then the code shows chat_list.dart's change, then chat_list_row.dart's head and its 3 lines folded as generated.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);

          expect(codeShown(tester), [
            "lib/src/chats/chat_list.dart 1 change · round 1's patch",
            '1 + final rows = chatList.rows;',
            "ruddr_client/lib/src/protocol/chats/chat_list_row.dart 1 change · round 1's patch",
            '3 lines, generated',
          ]);
        },
      );

      testWidgets(
        "when S147's row is clicked, "
        "then the code's head counts its 1 file and 1 change, 1 left, and the pill 1 of 1.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);

          expect(
            (head: codeHeadOf(tester, 'S147'), pill: pillOf(tester)),
            (head: 'S147  chat_list.dart · 1 change, 1 left', pill: '1 of 1'),
          );
        },
      );

      testWidgets(
        "when S147's row is clicked, then chat_list.dart's change, and Space is pressed, "
        "then chat_list.dart's change alone is marked, and none is left to go to.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);
          await tester.tap(
            inReviewCode(find.text('final rows = chatList.rows;')),
          );
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await letPageSettle(tester);

          expect(
            [
              [for (final mark in backend.reviewMarks) mark.changes],
              reviewPill.evaluate().length,
            ],
            [
              [
                ['l1'],
              ],
              0,
            ],
          );
        },
      );

      testWidgets(
        'when its list goes to Files, chat_list.dart is clicked, then its change, and Space is pressed, '
        'then its change is marked, and the code stays on it, passing the generated files by.',
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('chat_list.dart')));
          await letPageSettle(tester);
          await tester.tap(
            inReviewCode(find.text('final rows = chatList.rows;')),
          );
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await letPageSettle(tester);

          expect(
            [
              [for (final mark in backend.reviewMarks) mark.changes],
              (
                path: pathBarIn(tester).join('/'),
                head: codeHeadOf(tester, '1 change, 0 left'),
              ),
            ],
            [
              [
                ['l1'],
              ],
              (
                path: 'S147/lib/src/chats/chat_list.dart',
                head: '1 change, 0 left',
              ),
            ],
          );
        },
      );

      testWidgets(
        "when S147's row is clicked and chat_list_row.dart's divider is clicked, "
        "then its 3 lines stand in its place, class in the keywords' colour by its grammar.",
        (tester) async {
          await openTeamReview(tester, backend);

          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);
          await tester.tap(rowDivider);
          await letPageSettle(tester);

          expect(
            [
              codeShown(tester).skip(2),
              colourOf(tester, codeTextOf(rowClass), 'class'),
            ],
            [
              [
                "ruddr_client/lib/src/protocol/chats/chat_list_row.dart 1 change · round 1's patch",
                '1 + $rowClass',
                '2 +   final int id;',
                '3 + }',
              ],
              codeColorOf(CodeKind.keyword, paletteOf(tester)),
            ],
          );
        },
      );

      testWidgets(
        "when S147's row is clicked and chat_list_row.dart's divider is clicked, the server holding its lines, "
        'then its divider stands still, its lines asked for once.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(held.complete);
          backend.reviewChangesWait.add(held.future);
          await openTeamReview(tester, backend);
          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);

          await tester.tap(rowDivider);
          await letPageSettle(tester);
          await tester.tap(rowDivider);
          await letPageSettle(tester);

          expect(
            [codeShown(tester).skip(2), backend.reviewChangesRead],
            [
              [
                "ruddr_client/lib/src/protocol/chats/chat_list_row.dart 1 change · round 1's patch",
                '3 lines, generated',
              ],
              ['S147/ruddr_client/lib/src/protocol/chats/chat_list_row.dart'],
            ],
          );
        },
      );

      testWidgets(
        "when S147's row is clicked, chat_list_row.dart's divider is clicked, the server holding its lines, chat_list.dart's change is clicked, and the lines then come, "
        "then chat_list_row.dart's divider stands folded.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          backend.reviewChangesWait.add(held.future);
          await openTeamReview(tester, backend);
          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);

          await tester.tap(rowDivider);
          await letPageSettle(tester);
          await tester.tap(
            inReviewCode(find.text('final rows = chatList.rows;')),
          );
          await letPageSettle(tester);
          held.complete();
          await letPageSettle(tester);

          expect(rowDivider, findsOneWidget);
        },
      );

      testWidgets(
        "when S147's row is clicked and chat_list_row.dart's divider is clicked, "
        'then midway its lines are growing open, cut short of their height.',
        (tester) async {
          await openTeamReview(tester, backend);
          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);
          final before = tester.getBottomLeft(rowDivider);

          await tester.tap(rowDivider);
          await tester.pump();
          await tester.pump(midMotion);
          // The foot of what grows open, its lines cut at it: its last
          // line's row, as tall as it has grown (A134).
          final midway = tester.getBottomLeft(
            find.ancestor(of: codeLine('}'), matching: find.byType(CodeOpened)),
          );
          await letPageSettle(tester);
          final after = tester.getBottomLeft(codeLine('}'));

          expect(midway.dy, inExclusiveRange(before.dy, after.dy));
        },
      );

      testWidgets(
        "when S147's row is clicked and chat_list_row.dart's divider is clicked, "
        "then within motion.md's limit its lines stand open.",
        (tester) async {
          await openTeamReview(tester, backend);
          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);

          await tester.tap(rowDivider);
          await tester.pump();
          await tester.pump();
          await tester.pump(motionLimit);
          final within = tester.getBottomLeft(codeLine('}'));
          await letPageSettle(tester);

          expect(within, tester.getBottomLeft(codeLine('}')));
        },
      );

      testWidgets(
        'when its list goes to Files and the pointer rests on Generated, '
        'then midway its mark is fading in.',
        (tester) async {
          await openTeamReview(tester, backend);
          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(pointer.removePointer);
          await pointer.addPointer(location: Offset.zero);

          await pointer.moveTo(tester.getCenter(generatedHead));
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester
                .widget<Opacity>(
                  find.ancestor(
                    of: markGenerated,
                    matching: find.byType(Opacity),
                  ),
                )
                .opacity,
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets(
        "when its list goes to Files, the pointer rests on Generated and its mark is clicked, "
        "then the generated files' changes are marked, and they stand under Generated still, checked.",
        (tester) async {
          await openTeamReview(tester, backend);
          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(pointer.removePointer);
          await pointer.addPointer(location: Offset.zero);
          await pointer.moveTo(tester.getCenter(generatedHead));
          await letPageSettle(tester);

          await tester.tap(markGenerated);
          await letPageSettle(tester);
          await tester.tap(generatedHead);
          await letPageSettle(tester);

          expect(
            [
              [for (final mark in backend.reviewMarks) mark.changes],
              reviewListed(tester).skip(13),
              [
                for (final mark in tester.widgetList<ReviewFileMark>(
                  inReviewList(find.byType(ReviewFileMark)),
                ))
                  mark.reviewed,
              ],
            ],
            [
              [
                ['g1', 'g2'],
              ],
              [
                'GENERATED',
                '2',
                'S147',
                '· One stream of every chat',
                'chat_list_row.dart',
                'S150',
                '· The protocol regenerated',
                'protocol.dart',
              ],
              [false, true, true],
            ],
          );
        },
      );

      testWidgets(
        "when reduced motion is on, S147's row is clicked and chat_list_row.dart's divider is clicked, "
        'then the frame its lines come in shows them whole, and nothing moves.',
        (tester) async {
          setReducedMotion(tester);
          await openTeamReview(tester, backend);
          await tester.tap(
            inReviewList(find.text('S147 One stream of every chat')),
          );
          await letPageSettle(tester);

          await tester.tap(rowDivider);
          await tester.pump();
          await tester.pump();

          expect(
            (
              lines: inReviewCode(find.text(rowClass)).evaluate().length,
              moving: moving(tester),
            ),
            (lines: 1, moving: false),
          );
        },
      );

      testWidgets(
        'when reduced motion is on, its list goes to Files and the pointer rests on Generated, '
        'then the frame after shows its mark whole, and nothing moves.',
        (tester) async {
          setReducedMotion(tester);
          await openTeamReview(tester, backend);
          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(pointer.removePointer);
          await pointer.addPointer(location: Offset.zero);

          await pointer.moveTo(tester.getCenter(generatedHead));
          await tester.pump();
          await tester.pump();

          expect(
            (
              opacity: tester
                  .widget<Opacity>(
                    find.ancestor(
                      of: markGenerated,
                      matching: find.byType(Opacity),
                    ),
                  )
                  .opacity,
              moving: moving(tester),
            ),
            (opacity: 1.0, moving: false),
          );
        },
      );

      testWidgets(
        'when the light theme is on, its list goes to Files, Generated opens, chat_list_row.dart is clicked, the pointer rests on Generated and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showGeneratedFile(tester, backend);

          final size = await captureWindow(
            tester,
            'review-generated-file.light',
          );

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        'when the dark theme is on, its list goes to Files, Generated opens, chat_list_row.dart is clicked, the pointer rests on Generated and the window is captured, '
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await showGeneratedFile(tester, backend);

          final size = await captureWindow(
            tester,
            'review-generated-file.dark',
          );

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        "when the light theme is on, Generated opens, S147's row is clicked and the window is captured, "
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await showGeneratedLens(tester, backend);

          final size = await captureWindow(
            tester,
            'review-generated-lens.light',
          );

          expect(size, desktopDrawing);
        },
      );

      testWidgets(
        "when the dark theme is on, Generated opens, S147's row is clicked and the window is captured, "
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await showGeneratedLens(tester, backend);

          final size = await captureWindow(
            tester,
            'review-generated-lens.dark',
          );

          expect(size, desktopDrawing);
        },
      );
    },
  );

  group(
    'Given the review of a branch whose only changed file is the generated lib/brake.g.dart, its one change holding two hunks, its line 2 made "class Brake { final int force; }" and line 11 added as "class Shoe {}", lines 3 to 9 between them,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend(
          review: reviewInFolders(
            page: ReviewPage.id,
            folders: const [
              ReviewFolder(
                key: '',
                name: 'brakes',
                branch: 'regen',
                base: ReviewPage.base,
                head: ReviewPage.second,
              ),
            ],
            files: const [
              ReviewFile(
                path: 'lib/brake.g.dart',
                generated: true,
                changes: [
                  ReviewChange(
                    id: 'g1',
                    commits: [ReviewPage.second],
                    lines: [
                      ReviewLine(
                        kind: ReviewLineKind.context,
                        oldLine: 1,
                        newLine: 1,
                        text: "part of 'brake.dart';",
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.removed,
                        oldLine: 2,
                        text: 'class Brake {}',
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 2,
                        text: 'class Brake { final int force; }',
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.context,
                        oldLine: 10,
                        newLine: 10,
                        text: 'class Pad {}',
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 11,
                        text: 'class Shoe {}',
                      ),
                    ],
                  ),
                ],
              ),
            ],
            commits: const [],
          ),
        );
      });

      testWidgets(
        'when its review opens given the window, '
        'then it opens on its list, Generated folded, no generated line shown nor asked of the server.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              reviewListed(tester),
              codeShown(tester),
              backend.reviewChangesRead,
            ],
            [
              ['Files', 'Threads', 'Commits', 'GENERATED', '1'],
              <String>[],
              <String>[],
            ],
          );
        },
      );

      testWidgets(
        'when its review opens given the window, Generated is clicked, brake.g.dart is clicked, the server holding its lines, and the review closes before they come, '
        'then their coming fails nothing.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(generatedHead);
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('brake.g.dart')));
          await letPageSettle(tester);

          await tester.pumpWidget(const SizedBox.shrink());
          held.complete();
          await tester.pumpAndSettle();

          expect(
            [backend.reviewChangesRead, tester.takeException()],
            [
              ['lib/brake.g.dart'],
              null,
            ],
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server's blame holding the commits of its lines, Generated is clicked and brake.g.dart is clicked, "
        'then its two hunks stand, the 7 lines between them folded, its commits asked after them (S517).',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewCommitsWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(generatedHead);
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('brake.g.dart')));
          await letPageSettle(tester);

          expect(
            [codeShown(tester), backend.reviewChangeCommitsRead],
            [
              [
                "1 part of 'brake.dart';",
                '2 − class Brake {}',
                '2 + class Brake { final int force; }',
                '7 lines',
                '10 class Pad {}',
                '11 + class Shoe {}',
              ],
              ['lib/brake.g.dart'],
            ],
          );
        },
      );

      testWidgets(
        'when its review opens given the window, Generated is clicked and brake.g.dart is clicked, '
        'then its two hunks stand, the 7 lines between them folded.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(generatedHead);
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('brake.g.dart')));
          await letPageSettle(tester);

          expect(codeShown(tester), [
            "1 part of 'brake.dart';",
            '2 − class Brake {}',
            '2 + class Brake { final int force; }',
            '7 lines',
            '10 class Pad {}',
            '11 + class Shoe {}',
          ]);
        },
      );
    },
  );

  group(
    "Given Sync v2's team's work of one unit, S150, passed in round 1, whose patch changes the generated ruddr_server/lib/src/generated/protocol.dart alone,",
    () {
      late FakeBackend backend;

      setUp(() {
        const s150 = 'c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2';
        backend = TeamReview.backend(
          review: TeamReview.reviewOf(
            folders: const [
              ReviewFolder(
                key: '',
                name: 'pebble_sync',
                branch: 'sync-v2',
                base: TeamReview.base,
                head: TeamReview.landed,
                started: true,
              ),
              ReviewFolder(
                key: 'S150',
                name: 'S150',
                branch: 'sync-v2',
                base: TeamReview.landed,
                head: s150,
              ),
            ],
            units: const [
              ReviewUnit(
                key: 'S150',
                name: 'S150',
                title: 'The protocol regenerated',
                member: 'implementer',
                reviewer: 'reviewer',
                status: UnitStatus.passed,
                round: 1,
              ),
            ],
            files: [
              ReviewFile(
                path: 'S150/ruddr_server/lib/src/generated/protocol.dart',
                folderKey: 'S150',
                folderPath: 'ruddr_server/lib/src/generated/protocol.dart',
                generated: true,
                changes: [
                  FoldersReview.added('g2', [
                    "export 'chats/chat_list_row.dart';",
                  ], s150),
                ],
              ),
            ],
            commits: [
              ReviewCommit(
                sha: s150,
                key: 'S150@$s150',
                folderKey: 'S150',
                subject: 'S150, its patch',
                author: 'implementer',
                at: StatePage.at(17, 0),
                changes: const ['g2'],
              ),
            ],
          ),
        );
      });

      testWidgets(
        'when its review opens given the window, '
        'then no unit opens: the code shows nothing, nothing generated is asked of the server, and S150 stands under Generated, folded.',
        (tester) async {
          await openTeamReview(tester, backend);

          expect(
            [
              reviewListed(tester),
              codeShown(tester),
              backend.reviewChangesRead,
            ],
            [
              ['Units', 'Files', 'Threads', 'Commits', 'GENERATED', '1'],
              <String>[],
              <String>[],
            ],
          );
        },
      );
    },
  );
}

/// Opens [backend]'s team's review given a desktop drawing's window, its
/// list on Files, Generated open, chat_list_row.dart shown, and the pointer
/// resting on Generated.
Future<void> showGeneratedFile(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await openTeamReview(tester, backend);
  await tester.tap(inReviewList(find.text('Files')));
  await letPageSettle(tester);
  await tester.tap(generatedHead);
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('chat_list_row.dart')));
  await letPageSettle(tester);
  final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(pointer.removePointer);
  await pointer.addPointer(location: Offset.zero);
  await pointer.moveTo(tester.getCenter(generatedHead));
  await letPageSettle(tester);
}

/// Opens [backend]'s team's review given a desktop drawing's window, its
/// list on Units, Generated open, S147's code shown.
Future<void> showGeneratedLens(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await openTeamReview(tester, backend);
  await tester.tap(generatedHead);
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('S147 One stream of every chat')));
  await letPageSettle(tester);
}
