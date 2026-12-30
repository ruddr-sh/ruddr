import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_files.dart';
import 'package:ruddr_flutter/src/demo/demo_script.dart';
import 'package:ruddr_flutter/src/demo/demo_work.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/work.dart' show WorkKind, WorkRows;

import 'demo_backend_test.dart' show beats, decisionOf, rowOf;

// What the demo answers wherever you press (A651; phone.md, *A demo*): a Find
// in a chat and in the decisions, a side thread and a State, each project's
// work and its files, a commit's files, the first message once a decision
// has settled, and what an agent has for you while you're elsewhere.

/// How long each answer of the demo's may take.
const answersIn = Duration(seconds: 10);

/// All a Find of [words] in [chat] tells, until it ends.
Future<List<ChatFound>> findOf(DemoBackend demo, ChatId chat, String words) =>
    demo.findInChat(chat, words).toList().timeout(answersIn);

/// The first that [stream] tells, its listening then let go of unawaited, as a
/// test may read more after it: a stream's own `first` waits for that to end,
/// which it does out of the test's clock, where nothing runs what comes next.
Future<T> firstOf<T>(Stream<T> stream) {
  final told = Completer<T>();
  final heard = stream.listen(
    (each) {
      if (!told.isCompleted) told.complete(each);
    },
    onError: (Object error, StackTrace stack) {
      if (!told.isCompleted) told.completeError(error, stack);
    },
  );
  return told.future
      .timeout(answersIn)
      .whenComplete(() => unawaited(heard.cancel()));
}

/// [project]'s work, as its Code lists it.
Future<WorkRows> workOf(DemoBackend demo, ProjectId project) =>
    firstOf(demo.watchWork(project));

/// The words of the agent's messages in [thread].
List<String> saidInThread(DemoBackend demo, ChatThreadId thread) => [
  for (final item in demo.threadItemsOf(thread).whereType<AgentMessage>())
    item.text,
];

void main() {
  final at = DateTime(2026, 12, 21, 14, 31);
  late DemoBackend demo;

  // A test that reads the demo while its agent's answer is still on its way
  // ends it itself, as the tester looks for what is left to run before any
  // teardown.
  setUp(() {
    demo = DemoBackend(clock: Clock.fixed(at));
    addTearDown(demo.end);
  });

  group('Given the demo opened at 14:31 on 21 December 2026,', () {
    testWidgets(
      'when tile tests is looked for in Map tiles, '
      'then its agent\'s words that hold both are found, and the Find ends.',
      (tester) async {
        final found = await findOf(demo, DemoWorld.mapTilesId, 'tile tests');

        expect(found.last.done, isTrue);
        expect(
          [for (final item in found.single.items) item.itemId],
          ['tiles-6'],
        );
      },
    );

    testWidgets('when you ask Search how fast it is and look for fast there, '
        'then your own words are found.', (tester) async {
      await demo.send(DemoWorld.searchId, 'Is it fast enough on a phone?');

      final found = await findOf(demo, DemoWorld.searchId, 'fast');
      demo.end();

      expect(
        [for (final item in found.single.items) (item.kind, item.text)],
        [(FoundKind.yours, 'Is it fast enough on a phone?')],
      );
    });

    testWidgets(
      "when a file's long path is sent to Search, and its last word looked for there, "
      'then what is found shows that word.',
      (tester) async {
        final path = 'src/${'search/' * 12}matcher.ts';
        await demo.send(DemoWorld.searchId, '$path is slow.');

        final found = await findOf(demo, DemoWorld.searchId, 'matcher');
        demo.end();

        expect(
          found.single.items
              .firstWhere((item) => item.kind == FoundKind.yours)
              .text,
          contains('matcher.ts is slow.'),
        );
      },
    );

    testWidgets('when berths is looked for in Map tiles, which never says it, '
        'then the Find ends with nothing.', (tester) async {
      final found = await findOf(demo, DemoWorld.mapTilesId, 'berths');

      expect(
        (found.length, found.last.done, found.last.items.length),
        (1, true, 0),
      );
    });

    testWidgets(
      "when sample layers is looked for among every chat's messages, "
      'then the chats that say it come, the latest first, each with its newest and how many.',
      (tester) async {
        final found = await demo
            .findInMessages('sample layers')
            .toList()
            .timeout(answersIn);

        expect(
          [
            for (final said in found.single.chats)
              (said.chat, said.newest.itemId, said.count),
          ],
          [
            (DemoWorld.implementerId, 'impl-4', 2),
            (DemoWorld.reviewerId, 'rev-7', 2),
            (DemoWorld.onboardingId, 'welcome-0c', 1),
          ],
        );
      },
    );

    testWidgets(
      "when a thread of Search's is answered, and capitals, which you wrote in it alone, is looked for there, "
      "then the thread's line is found, with your words.",
      (tester) async {
        final thread = await demo.startThread(
          DemoWorld.searchId,
          'Does the order matter?',
        );
        await beats(tester, 2);
        await demo.writeInThread(thread.id, 'And capitals?');
        await beats(tester, 2);

        final found = await findOf(demo, DemoWorld.searchId, 'capitals');

        expect(
          [
            for (final item in found.single.items)
              (item.itemId, item.kind, item.name, item.text),
          ],
          [
            (
              'thread:${thread.id.value}',
              FoundKind.thread,
              'T1',
              'And capitals?',
            ),
          ],
        );
      },
    );

    testWidgets(
      "when Tell me the order is written twice in one thread of Search's, and tell me is looked for there, "
      'then the thread is found once.',
      (tester) async {
        final thread = await demo.startThread(
          DemoWorld.searchId,
          'Tell me the order.',
        );
        await beats(tester, 2);
        await demo.writeInThread(thread.id, 'Tell me the order.');
        await beats(tester, 2);

        final found = await findOf(demo, DemoWorld.searchId, 'tell me');

        expect(
          [for (final item in found.single.items) item.itemId],
          ['thread:${thread.id.value}'],
        );
      },
    );

    testWidgets(
      "when capitals, which you wrote in a thread of Search's alone, is looked for among every chat's messages, "
      "then Search comes, with the thread's line, your words and their own time.",
      (tester) async {
        final thread = await demo.startThread(
          DemoWorld.searchId,
          'Does the order matter?',
        );
        await beats(tester, 2);
        await demo.writeInThread(thread.id, 'And capitals?');
        final written = demo.threadItemsOf(thread.id).last;

        final found = await demo
            .findInMessages('capitals')
            .toList()
            .timeout(answersIn);
        demo.end();

        final said = found.single.chats.single;
        expect(
          (
            chat: said.chat,
            item: said.newest.itemId,
            text: said.newest.text,
            by: said.by,
            at: said.at,
            count: said.count,
          ),
          (
            chat: DemoWorld.searchId,
            item: 'thread:${thread.id.value}',
            text: 'And capitals?',
            by: FoundKind.yours,
            at: written.at,
            count: 1,
          ),
        );
      },
    );

    testWidgets(
      "when a thread starts from a message of Search's agent, and the bench it speaks of is looked for among every chat's messages, "
      'then that message counts once.',
      (tester) async {
        await demo.startThread(
          DemoWorld.searchId,
          'Is that slow?',
          fromItem: 'search-0d',
        );

        final found = await demo
            .findInMessages('About 40 ms')
            .toList()
            .timeout(answersIn);
        demo.end();

        final said = found.single.chats.single;
        expect(
          (said.chat, said.newest.itemId, said.count),
          (DemoWorld.searchId, 'search-0d', 1),
        );
      },
    );

    testWidgets("when 2.4 is looked for in tide's decisions, "
        'then the layout\'s is found by its question.', (tester) async {
      final found = await demo.findDecisions('2.4', project: DemoWorld.tide.id);

      expect(found, const [
        DecisionMatch(
          decision: DemoWorld.releaseNotesLayoutId,
          where: MatchedIn.question,
          line: 'How should the 2.4 notes be laid out?',
        ),
      ]);
    });

    testWidgets("when any order is looked for in Search's decisions, "
        'then its own is found by the option that says it.', (tester) async {
      final found = await demo.findDecisions(
        'any order',
        project: DemoWorld.harbor.id,
        chat: DemoWorld.searchId,
      );

      expect(found, const [
        DecisionMatch(
          decision: DemoWorld.searchMatchId,
          where: MatchedIn.option,
          option: 'A',
          line: 'Every word, in any order',
        ),
      ]);
    });

    testWidgets('when a thread is started in Search and a beat passes, '
        'then its agent answers in it, and it waits on you.', (tester) async {
      final started = await demo.startThread(
        DemoWorld.searchId,
        'Does the order matter?',
      );
      await beats(tester, 2);

      final row = demo
          .threadsOf(DemoWorld.searchId)
          .singleWhere((each) => each.id == started.id);
      expect(
        (said: saidInThread(demo, started.id).join(), waits: row.waitsOnYou),
        (said: DemoScript.threads[DemoWorld.searchId], waits: true),
      );
    });

    testWidgets(
      'when a thread is started in Search, and written in again once it is answered, '
      'then the second answer says that it comes from a script.',
      (tester) async {
        final started = await demo.startThread(
          DemoWorld.searchId,
          'Does the order matter?',
        );
        await beats(tester, 2);

        await demo.writeInThread(started.id, 'And capitals?');
        await beats(tester, 2);

        expect(saidInThread(demo, started.id), [
          DemoScript.threads[DemoWorld.searchId],
          DemoScript.threadAgain,
        ]);
      },
    );

    testWidgets(
      'when a thread is started in Docs pass, at work as the demo opened, and four beats pass, '
      'then its turn has ended, and its agent answered in the thread.',
      (tester) async {
        final started = await demo.startThread(
          DemoWorld.docsPassId,
          'Which page is the oldest?',
        );
        await beats(tester, 4);

        expect(
          (
            state: rowOf(demo, DemoWorld.docsPassId).state,
            said: saidInThread(demo, started.id).length,
          ),
          (state: AgentState.idle, said: 1),
        );
      },
    );

    testWidgets(
      "when a note is left on a line of harbor's match.ts and a beat passes, "
      'then Search, which wrote it, answers under it.',
      (tester) async {
        final note = await demo.filesNote(
          DemoWorld.harbor.id,
          DemoWorld.harbor.folder,
          DemoWorld.matchFile,
          7,
          7,
          'Is this case-blind?',
        );
        await beats(tester, 2);

        expect(
          (chat: note.chat, said: saidInThread(demo, note.id).length),
          (chat: DemoWorld.searchId, said: 1),
        );
      },
    );

    testWidgets(
      "when a question is asked on Onboarding's Welcome flow and a beat passes, "
      'then its agent answers it there.',
      (tester) async {
        final asked = await demo.askState(
          DemoWorld.onboardingId,
          'welcome',
          'What is left?',
        );
        await beats(tester, 2);

        final answer = demo
            .stateOf(DemoWorld.onboardingId)
            .blockOf('welcome')!
            .thread
            .last;
        expect(
          (kind: answer.kind, to: answer.question, text: answer.text),
          (
            kind: StateEntryKind.answer,
            to: asked.id,
            text: DemoScript.stateAnswers['welcome'],
          ),
        );
      },
    );

    testWidgets(
      "when each project's work is read, "
      "then atlas has Map tiles' and Onboarding's team's, harbor Search's, which waits on you, and tide Pricing table's.",
      (tester) async {
        final work = {
          for (final project in DemoWorld.projects)
            project.name: [
              for (final row in (await workOf(demo, project.id)).rows)
                (row.kind, row.chat, row.files, row.group),
            ],
        };

        expect(work, {
          'atlas': [
            (WorkKind.chat, DemoWorld.mapTilesId, 1, ReviewGroup.toReview),
            (WorkKind.team, DemoWorld.onboardingId, 3, ReviewGroup.toReview),
          ],
          'harbor': [
            (WorkKind.chat, DemoWorld.searchId, 3, ReviewGroup.waitingOnYou),
          ],
          'tide': [
            (WorkKind.chat, DemoWorld.pricingTableId, 2, ReviewGroup.toReview),
          ],
        });
      },
    );

    testWidgets("when atlas's work is read, "
        "then the team's row shows its coordinator and its members.", (
      tester,
    ) async {
      final work = await workOf(demo, DemoWorld.atlas.id);

      expect(work.rows.singleWhere((row) => row.kind == WorkKind.team).faces, [
        DemoWorld.onboardingId,
        DemoWorld.implementerId,
        DemoWorld.reviewerId,
      ]);
    });

    testWidgets(
      "when atlas's work is read, "
      "then the team's row names the unit with a patch, and counts two in flight and one landed today.",
      (tester) async {
        final work = await workOf(demo, DemoWorld.atlas.id);

        final team = work.rows.singleWhere((row) => row.kind == WorkKind.team);
        expect(
          (
            units: team.units.join(' '),
            inFlight: team.inFlight,
            landedToday: team.landedToday,
          ),
          (units: 'A2', inFlight: 2, landedToday: 1),
        );
      },
    );

    testWidgets(
      "when each project's work is read, and no review was opened in the demo, "
      "then Search's row alone names a review, the one its chat holds.",
      (tester) async {
        final reviews = {
          for (final project in DemoWorld.projects)
            for (final row in (await workOf(demo, project.id)).rows)
              row.chat: row.page,
        };

        expect(reviews, {
          DemoWorld.mapTilesId: null,
          DemoWorld.onboardingId: null,
          DemoWorld.searchId: DemoWorld.searchReviewId,
          DemoWorld.pricingTableId: null,
        });
      },
    );

    testWidgets("when the review of Map tiles' work is opened, "
        "then its page is there to read, and atlas's work names it.", (
      tester,
    ) async {
      final page = await demo.openReview(DemoWorld.mapTilesId);

      final view = await firstOf(demo.watchAgentPage(page));
      final work = await workOf(demo, DemoWorld.atlas.id);
      final row = work.rows.singleWhere(
        (each) => each.chat == DemoWorld.mapTilesId,
      );
      expect((read: view.page, named: row.page), (read: page, named: page));
    });

    testWidgets(
      "when the review of Onboarding's team is opened, "
      'then it holds the hint that landed, and the sample layers in review as A2.',
      (tester) async {
        final page = await demo.openReview(DemoWorld.onboardingId);

        final review = demo.reviewOf(page)!;
        expect(
          [for (final file in review.files) (file.folderKey, file.folderPath)],
          [
            ('', DemoFiles.emptyMapHintFile),
            ('A2', DemoFiles.samplesFile),
            ('A2', DemoFiles.samplesTestFile),
          ],
        );
      },
    );

    testWidgets(
      "when Onboarding's team's review is narrowed to A2, "
      "then its two files, its patch's commit and its row are all it holds.",
      (tester) async {
        final page = await demo.openReview(DemoWorld.onboardingId);

        final unit = demo.reviewOf(page)!.scopedTo('A2');

        expect(
          (
            files: [for (final file in unit.files) file.path].join(' '),
            commits: [for (final each in unit.commits) each.subject].join(),
            unit: [
              for (final each in unit.units)
                '${each.title}, ${each.status.name}, round ${each.round}',
            ].join(),
          ),
          (
            files: 'A2/src/layers/samples.ts A2/test/layers/samples.test.ts',
            commits: 'A2 round 1: Sample layers',
            unit: 'Sample layers, review, round 1',
          ),
        );
      },
    );

    testWidgets(
      "when the sample layers' commit is opened in the team's review, "
      'then its two files come, and no other.',
      (tester) async {
        final page = await demo.openReview(DemoWorld.onboardingId);
        final commit = demo
            .reviewOf(page)!
            .commits
            .singleWhere((each) => each.folderKey == 'A2');

        final diff = await demo.reviewCommitDiff(page, commit.key);

        expect(
          [for (final file in diff.files) file.path],
          ['A2/${DemoFiles.samplesFile}', 'A2/${DemoFiles.samplesTestFile}'],
        );
      },
    );

    testWidgets(
      "when the file of Map tiles' review is marked reviewed, "
      "then atlas's work has it under Reviewed, and its team's to review still.",
      (tester) async {
        final page = await demo.openReview(DemoWorld.mapTilesId);

        await demo.markReviewFile(page, DemoFiles.cacheFile, true);
        final work = await workOf(demo, DemoWorld.atlas.id);

        expect(
          {for (final row in work.rows) row.chat: row.group},
          {
            DemoWorld.mapTilesId: ReviewGroup.reviewed,
            DemoWorld.onboardingId: ReviewGroup.toReview,
          },
        );
      },
    );

    testWidgets(
      "when the review of each work in atlas is opened, "
      "then git's status there names their files not on its branch yet, and not the one that landed.",
      (tester) async {
        final git = DemoFiles.git[DemoWorld.atlas.folder]!;
        final named = {...git.modified, ...git.untracked};

        final files = [
          for (final row in (await workOf(demo, DemoWorld.atlas.id)).rows)
            ...demo.reviewOf(await demo.openReview(row.chat))!.files,
        ];

        expect(
          {
            for (final file in files)
              file.folderPath: named.contains(file.folderPath),
          },
          {
            DemoFiles.cacheFile: true,
            DemoFiles.emptyMapHintFile: false,
            DemoFiles.samplesFile: true,
            DemoFiles.samplesTestFile: true,
          },
        );
      },
    );

    testWidgets("when the answer on Search's review is read, "
        'then its work waits on you no more.', (tester) async {
      await demo.readPageNote(DemoWorld.searchReviewId, 'n1');

      final work = await workOf(demo, DemoWorld.harbor.id);

      expect(work.rows.single.waitsOnYou, isFalse);
    });

    testWidgets("when Map tiles' Code opens its review, "
        "then the review holds the cache's change, not committed yet.", (
      tester,
    ) async {
      final page = await demo.openReview(DemoWorld.mapTilesId);

      final review = demo.reviewOf(page)!;
      expect(
        (
          page: page,
          files: [for (final file in review.files) file.path].single,
          lines: review.files.single.lines,
          uncommitted: review.commits.single.uncommitted,
        ),
        (
          page: DemoWork.tilesReviewId,
          files: DemoFiles.cacheFile,
          lines: (added: 2, removed: 2),
          uncommitted: true,
        ),
      );
    });

    testWidgets("when the commit of Search's review is opened, "
        'then its three files come.', (tester) async {
      final commit = demo.reviewOf(DemoWorld.searchReviewId)!.commits.single;

      final diff = await demo.reviewCommitDiff(
        DemoWorld.searchReviewId,
        commit.key,
      );

      expect(
        [for (final file in diff.files) file.path],
        [DemoWorld.matchFile, DemoWorld.wordsFile, DemoWorld.matchTestFile],
      );
    });

    testWidgets(
      "when every file a chat's calls name is read in its project's Files, "
      'then each is there.',
      (tester) async {
        final missing = <String>[];
        for (final chat in demo.chats) {
          for (final call in demo.itemsOf(chat.id).whereType<ToolCall>()) {
            for (final file in call.files ?? const <String>[]) {
              final path = file.substring(chat.folder!.length + 1);
              if (demo.fileAt(chat.folder!, path) == null) missing.add(file);
            }
          }
        }

        expect(missing, isEmpty);
      },
    );

    testWidgets("when src/tiles/cache.ts is named in Map tiles' words, "
        'then it names the file in Files.', (tester) async {
      final named = await demo.filesNamed(DemoWorld.mapTilesId, [
        (at: at, words: ['src/tiles/cache.ts', 'src/tiles/none.ts']),
      ]);

      expect(
        {
          for (final MapEntry(:key, :value) in named!.single.entries)
            key: value.files.single.path,
        },
        {'src/tiles/cache.ts': 'src/tiles/cache.ts'},
      );
    });

    testWidgets('when Docs pass has mended the setup guide, '
        'then Files shows the guide with its new line.', (tester) async {
      await demo.send(DemoWorld.docsPassId, 'Mend the guide.');
      await beats(tester, 8);

      final guide = demo.fileAt(DemoWorld.harbor.folder, DemoFiles.setupFile)!;
      expect(guide.lines.where((line) => line.contains('Start harbor')), [
        '2. Start harbor with `npm run dev`.',
      ]);
    });

    testWidgets(
      "when Release notes' decision is answered B and settles, and Go on. is sent, "
      'then its agent answers with the layout you picked, its notes in the changelog.',
      (tester) async {
        await demo.answerDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          options: const ['B'],
        );
        await beats(tester, 4);
        final settled = decisionOf(demo, DemoWorld.releaseNotesLayoutId).state;

        await demo.send(DemoWorld.releaseNotesId, 'Go on.');
        await beats(tester, 4);

        expect(
          (
            settled: settled,
            latest: rowOf(demo, DemoWorld.releaseNotesId).latest,
            sharing: demo
                .fileAt(DemoWorld.tide.folder, DemoFiles.changelogFile)!
                .lines
                .contains('### Sharing'),
          ),
          (
            settled: DecisionState.settled,
            latest:
                'The 2.4 notes are in CHANGELOG.md, grouped by area as you '
                'picked: maps, sharing and accounts.',
            sharing: true,
          ),
        );
      },
    );

    testWidgets(
      "when What is left? is sent to Release notes as its decision waits, the decision is answered A and settles, and Go on. is sent, "
      'then its agent answers with the list you picked, its notes in the changelog.',
      (tester) async {
        await demo.send(DemoWorld.releaseNotesId, 'What is left?');
        await beats(tester, 4);
        await demo.answerDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          options: const ['A'],
        );
        await beats(tester, 4);

        await demo.send(DemoWorld.releaseNotesId, 'Go on.');
        await beats(tester, 4);

        expect(
          (
            latest: rowOf(demo, DemoWorld.releaseNotesId).latest,
            written: demo
                .fileAt(DemoWorld.tide.folder, DemoFiles.changelogFile)!
                .lines
                .contains('- **Share a route with a link**'),
          ),
          (
            latest:
                'The 2.4 notes are in CHANGELOG.md, as the one list you '
                'picked, with the three changes you would notice on top.',
            written: true,
          ),
        );
      },
    );

    testWidgets(
      "when Release notes' decision settles on A, and Go on. and Anything else? are sent in turn, "
      'then the second answer says that it comes from a script.',
      (tester) async {
        await demo.answerDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          options: const ['A'],
        );
        await beats(tester, 4);
        await demo.send(DemoWorld.releaseNotesId, 'Go on.');
        await beats(tester, 4);

        await demo.send(DemoWorld.releaseNotesId, 'Anything else?');
        await beats(tester, 4);

        expect(
          rowOf(demo, DemoWorld.releaseNotesId).latest,
          DemoScript.again(AgentKind.claude).reply,
        );
      },
    );

    testWidgets(
      "when Release notes' first message is sent while its decision waits, "
      'then its agent answers that it waits on your pick.',
      (tester) async {
        await demo.send(DemoWorld.releaseNotesId, 'Go on.');
        await beats(tester, 4);

        expect(
          rowOf(demo, DemoWorld.releaseNotesId).latest,
          contains('Once you pick a layout in the decision'),
        );
      },
    );

    testWidgets('when a role is given to Docs pass at work, and its turn ends, '
        'then it holds the role, with none waiting.', (tester) async {
      await demo.setRole(DemoWorld.docsPassId, 'reviewer');
      final waiting = rowOf(demo, DemoWorld.docsPassId).takesRole != null;

      await demo.send(DemoWorld.docsPassId, 'What is left?');
      await beats(tester, 2);
      final row = rowOf(demo, DemoWorld.docsPassId);
      demo.end();

      expect(
        (waited: waiting, role: row.role, waits: row.takesRole != null),
        (waited: true, role: 'reviewer', waits: false),
      );
    });

    testWidgets('when a role is given to Search at rest, '
        'then it holds the role at once.', (tester) async {
      await demo.setRole(DemoWorld.searchId, 'reviewer');

      final row = rowOf(demo, DemoWorld.searchId);
      expect((row.role, row.takesRole), ('reviewer', null));
    });

    testWidgets("when each of Ruddr's roles is opened, "
        'then each says what it tells its agent.', (tester) async {
      final roles = await demo.roles();

      final bodies = [
        for (final role in roles)
          (await demo.roleFile(role.name, role.placed)).body.trim(),
      ];

      expect(bodies, [
        for (final role in roles) DemoScript.roles[role.name]!.trim(),
      ]);
    });

    testWidgets("when tide's chats are read, "
        'then Currency signs is archived among them.', (tester) async {
      expect(
        [
          for (final chat in demo.chats)
            if (chat.projectId == DemoWorld.tide.id && chat.archived) chat.name,
        ],
        ['Currency signs'],
      );
    });
  });

  group('Given the demo in front, on its list of chats,', () {
    late List<Call> calls;

    /// Says where the app is, as it does from its start: [front], its list of
    /// chats showing.
    Future<void> watchCalls(WidgetTester tester, {required bool front}) async {
      calls = [];
      final watch = demo
          .watchCalls(
            Stream.value(
              AppPlace(platform: TargetPlatform.android, front: front),
            ),
          )
          .listen((news) {
            if (news is Call) calls.add(news);
          });
      addTearDown(watch.cancel);
      await tester.pump();
    }

    testWidgets(
      "when Search's agent answers a message of yours, "
      'then one call comes, finished, for the toast alone, with its answer.',
      (tester) async {
        await watchCalls(tester, front: true);

        await demo.send(DemoWorld.searchId, 'Is it fast?');
        await beats(tester, 4);

        final call = calls.single;
        expect(
          (call.item.type, call.chat, call.showAs, call.title),
          (
            CallType.finished,
            DemoWorld.searchId,
            CallShow.toast,
            DemoScript.sends[DemoWorld.searchId]!.reply,
          ),
        );
      },
    );

    testWidgets(
      "when Release notes' agent replies to your note on its decision, "
      'then one call comes, a reply on that decision.',
      (tester) async {
        await watchCalls(tester, front: true);

        await demo.noteDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          pin: 'q',
          text: 'Keep it short.',
        );
        await beats(tester, 2);

        expect(
          (calls.single.item.type, calls.single.item.decision),
          (CallType.reply, DemoWorld.releaseNotesLayoutId),
        );
      },
    );

    testWidgets("when Onboarding's implementer answers a message of yours, "
        'then no call comes, as its coordinator hears it.', (tester) async {
      await watchCalls(tester, front: true);

      await demo.send(DemoWorld.implementerId, 'How far are you?');
      await beats(tester, 5);

      expect(calls, isEmpty);
    });

    testWidgets(
      "when the app goes behind, and Search's agent answers a message of yours, "
      'then no call comes.',
      (tester) async {
        await watchCalls(tester, front: false);

        await demo.send(DemoWorld.searchId, 'Is it fast?');
        await beats(tester, 4);

        expect(calls, isEmpty);
      },
    );
  });
}
