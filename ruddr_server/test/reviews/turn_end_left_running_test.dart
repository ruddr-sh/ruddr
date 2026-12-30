import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeTaskStarted,
        claudeTurnEnd,
        codexLeftRunning,
        codexSessionMeta,
        codexTurnEnd;
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart' show writeFiles;
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/review_repos.dart';
import 'support/work_events.dart';
import 'support/work_records.dart';

/// A review and a chat's row in Work show what its agent's commands wrote once
/// its turn ends, as the chats' list tells that end (S896): with a command left
/// running too, such as a server, though hc calls its agent at work till that
/// ends. The records are made up.
void main() {
  withServerpod(
    'What a turn wrote that left a command running',
    (sessionBuilder, _) {
      late DecisionWorld world;
      late String repository;

      /// "app" on the branch "picker", lib/picker.dart, "line 1" to "line 3",
      /// committed on it beyond main (mechanics only).
      Future<void> pickerBranch() async {
        world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
        repository = await gitRepository(name: 'app');
        await commitChanges(
          repository,
          'feat: Draw the picker',
          branch: 'picker',
          at: '2026-11-15T09:00:00Z',
          files: {'lib/picker.dart': numberedLines(3)},
        );
      }

      /// The lines review [pageId]'s lib/picker.dart adds once the device
      /// following it in [told] is told its code read again.
      Future<List<String>> addedOnceRead(
        int pageId,
        List<ReviewEvent> told,
      ) async {
        await until(
          () => told.any((event) => event.kind == ReviewEventKind.head),
          within: const Duration(seconds: 30),
          what: 'the review read again',
        );
        final read = await world.reviews.changes(pageId, 'lib/picker.dart');
        return [
          for (final change in read!.changes)
            for (final line in change.lines)
              if (line.kind == ReviewLineKind.added) line.text,
        ];
      }

      group(
        'Given a coordinator, a Claude, at work in "app" on the branch "picker", lib/picker.dart committed there, "line 1" to "line 3", '
        'and a device following the review of its work,',
        () {
          late Teammate coordinator;
          late String record;
          late int pageId;
          late List<ReviewEvent> told;

          setUp(() async {
            await pickerBranch();
            coordinator = await world.coordinatorInRepository(repository);
            record = await world.recordFor(coordinator, [
              claudeWrite(
                '$repository/lib/picker.dart',
                cwd: repository,
                at: DateTime.now().toUtc(),
              ),
            ], session: 's896-review');
            world.chats.terminals.status(coordinator.agent.id, 'working');
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
            told = await world.reviewViewing(pageId);
          });

          test(
            'when its agent starts `npm run dev` in the background, makes line 2 "short" with a command, and ends its turn, hc saying "1 shell still running", '
            'then the review has "short" there.',
            () async {
              final at = DateTime.now().toUtc();
              await writeFiles(repository, {
                'lib/picker.dart': 'line 1\nshort\nline 3\n',
              });
              await appendLines(record, [
                claudeBackgroundCall('server', 'npm run dev', at),
                claudeTaskStarted('server', at),
                claudeCommand(
                  "sed -i 's/line 2/short/' lib/picker.dart",
                  cwd: repository,
                  at: at,
                ),
                claudeTurnEnd('end', at),
              ]);
              world.chats.terminals.status(
                coordinator.agent.id,
                'working',
                msg: '1 shell still running',
              );
              final added = await addedOnceRead(pageId, told);

              expect(added, ['line 1', 'short', 'line 3']);
            },
          );

          test(
            'when its agent makes line 2 "short" with a command, starts its own tests, `dart test`, in the background, and ends its turn, hc saying "1 shell still running", '
            'then the review has "short" there.',
            () async {
              final at = DateTime.now().toUtc();
              await writeFiles(repository, {
                'lib/picker.dart': 'line 1\nshort\nline 3\n',
              });
              await appendLines(record, [
                claudeCommand(
                  "sed -i 's/line 2/short/' lib/picker.dart",
                  cwd: repository,
                  at: at,
                ),
                claudeBackgroundCall('tests', 'dart test', at),
                claudeTaskStarted('tests', at),
                claudeTurnEnd('end', at),
              ]);
              world.chats.terminals.status(
                coordinator.agent.id,
                'working',
                msg: '1 shell still running',
              );
              final added = await addedOnceRead(pageId, told);

              expect(added, ['line 1', 'short', 'line 3']);
            },
          );
        },
      );

      test(
        'Given a coordinator, a Codex, at work in "app" on the branch "picker", lib/picker.dart committed there, "line 1" to "line 3", '
        'and a device following the review of its work, '
        'when its agent starts `npm run dev`, makes line 2 "short" with a command, and ends its turn, hc calling it at work still, '
        'then the review has "short" there.',
        () async {
          await pickerBranch();
          final coordinator = await coordinatorIn(
            world.chats,
            kind: AgentKind.codex,
            cwd: repository,
          );
          final record = await world.recordFor(coordinator, [
            codexSessionMeta('s896-codex', DateTime.now().toUtc()),
          ], session: 's896-codex');
          world.chats.terminals.status(coordinator.agent.id, 'working');
          final pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          final told = await world.reviewViewing(pageId);

          final at = DateTime.now().toUtc();
          await writeFiles(repository, {
            'lib/picker.dart': 'line 1\nshort\nline 3\n',
          });
          await appendLines(record, [
            ...codexLeftRunning(7, 'npm run dev', at),
            codexTurnEnd(at),
          ]);
          final added = await addedOnceRead(pageId, told);

          expect(added, ['line 1', 'short', 'line 3']);
        },
      );

      test(
        'Given a coordinator, a Claude, at work in "app" on the branch "picker", lib/picker.dart alone committed there and no review, '
        'and the app following its project\'s work, '
        'when its agent starts `npm run dev` in the background, adds lib/sled.dart with a command, and ends its turn, hc saying "1 shell still running", '
        'then its row in Work holds the two files.',
        () async {
          await pickerBranch();
          final coordinator = await world.coordinatorInRepository(repository);
          final record = await world.recordFor(coordinator, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.now().toUtc(),
            ),
          ], session: 's896-work');
          world.chats.terminals.status(coordinator.agent.id, 'working');
          final events = await followingWork(
            world.reviews.work(world.projectOf(coordinator)),
          );
          int files() => rowsHeld(events).values.single.files;
          final before = files();

          final at = DateTime.now().toUtc();
          await File('$repository/lib/sled.dart').writeAsString('steer\n');
          await appendLines(record, [
            claudeBackgroundCall('server', 'npm run dev', at),
            claudeTaskStarted('server', at),
            claudeCommand(
              'echo steer > lib/sled.dart',
              cwd: repository,
              at: at,
            ),
            claudeTurnEnd('end', at),
          ]);
          world.chats.terminals.status(
            coordinator.agent.id,
            'working',
            msg: '1 shell still running',
          );
          await until(
            () => files() != before,
            within: const Duration(seconds: 30),
            what: 'its row read again',
          );

          expect((before, files()), (1, 2));
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
