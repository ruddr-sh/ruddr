import 'dart:io';

import 'package:ruddr_server/src/generated/endpoints.dart';
import 'package:ruddr_server/src/machine/disk_writes.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/timing/call_chat.dart';
import 'package:ruddr_server/src/timing/timed_database.dart';
import 'package:ruddr_server/src/timing/timed_endpoints.dart';
import 'package:serverpod/serverpod.dart' show MethodConnector;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../pages/support/saved_once.dart';
import '../reviews/support/pull_on_github.dart';
import '../support/scratch_files.dart' show newScratch;
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// What you wrote on an issue or a PR's review that your PC's disk took none
/// of (S749; loading.md, *A disk that takes no writes*): it's lost in the
/// chat it was for. GitHub is a stand-in, and so is the disk: it refuses a
/// thread's file as one that can only be read does, and the server's
/// database refuses its writes by the server's own way in, once it knows
/// that the disk takes none. The places in a chat, its decisions, pages and
/// files are machine/disk_refuses_words_test.dart's.
void main() {
  final turns = WriterTurns();
  // The disk of the test under way, once it takes no writes.
  DiskWrites? disk;

  withServerpod(
    'Words your PC\'s disk took none of',
    (sessionBuilder, _) {
      /// From now on the disk takes no writes, and the server knows it.
      Future<DiskWrites> takesNoWrites() async {
        const readOnly = FileSystemException('', null, OSError('', 30));
        final refuses = DiskWrites(folder: await newScratch('disk'))
          ..tries.add(() async => throw readOnly)
          ..failed(readOnly);
        addTearDown(refuses.close);
        await until(
          () => refuses.stop != null,
          what: 'the disk known to refuse',
        );
        addTearDown(() => disk = null);
        return disk = refuses;
      }

      /// Your app's call [name] with [params], as the server takes it with
      /// its disk [refuses], and what it was refused with.
      Future<Object?> calls(
        DiskWrites refuses,
        String name,
        Map<String, Object?> params,
      ) async {
        final session = asOwner(sessionBuilder).build();
        final endpoints = Endpoints()..initializeEndpoints(session.server);
        refuseOnDisk(endpoints, refuses, chatOf: chatOfCall);
        final [endpoint, method] = name.split('.');
        final call =
            endpoints.connectors[endpoint]!.methodConnectors[method]!
                as MethodConnector;
        try {
          await savedNever(() async => call.call(session, params));
          return null;
        } on Object catch (error) {
          return error;
        }
      }

      /// harbor, its issue #5 read from GitHub, and a coordinator at work in
      /// its folder.
      Future<({HarborPulls harbor, Teammate coordinator})> issue5() async {
        final harbor = await harborPulls(sessionBuilder, typesNotes: true);
        RuddrServices.decisions = harbor.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        final at = DateTime.utc(2026, 12, 2, 12);
        final issue = issueShape(
          repository: HarborPulls.repository,
          number: 5,
          title: 'Dredge the channel',
          author: 'mira',
          association: 'MEMBER',
          at: at,
          updated: at,
          body: 'Silt fills the north basin.',
        );
        harbor
          ..putRepoIssue(issue)
          ..putIssue(issue, modified: at);
        await harbor.watchIssues();
        return (
          harbor: harbor,
          coordinator: await harbor.world.coordinatorInRepository(
            harbor.checkout,
          ),
        );
      }

      group(
        'Given harbor\'s issue #5, which no chat answers on, a coordinator in harbor, and a disk that takes no writes,',
        () {
          late HarborPulls harbor;
          late Teammate coordinator;
          late DiskWrites refuses;

          setUp(() async {
            (:harbor, :coordinator) = await issue5();
            await harbor.world.reviews.openIssue(harbor.projectId, 5);
            refuses = await takesNoWrites();
          });

          test(
            'when you note it to the coordinator, '
            'then it\'s refused in words, and lost in the coordinator\'s chat.',
            () async {
              final refused = await calls(refuses, 'issues.noteTo', {
                'projectId': harbor.projectId,
                'number': 5,
                'chatId': coordinator.chatId,
                'element': 'issue',
                'text': 'Who books it?',
              });

              expect(
                ['$refused', refuses.stop!.lostIn.toList()],
                [
                  '${DiskWrites.refusal(full: false)}',
                  [coordinator.chatId],
                ],
              );
            },
          );
        },
      );

      group(
        'Given harbor\'s issue #5, its page held by the coordinator you gave it to, and a disk that takes no writes,',
        () {
          late HarborPulls harbor;
          late Teammate coordinator;
          late DiskWrites refuses;

          setUp(() async {
            (:harbor, :coordinator) = await issue5();
            await harbor.world.reviews.openIssue(harbor.projectId, 5);
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
            );
            refuses = await takesNoWrites();
          });

          test(
            'when you ask for a draft of your reply, '
            'then it\'s refused in words, and lost in the coordinator\'s chat.',
            () async {
              final refused = await calls(refuses, 'issues.askDraft', {
                'projectId': harbor.projectId,
                'number': 5,
                'note': null,
                'text': 'Say which month.',
              });

              expect(
                ['$refused', refuses.stop!.lostIn.toList()],
                [
                  '${DiskWrites.refusal(full: false)}',
                  [coordinator.chatId],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a PR\'s review, opened by a coordinator, with a note of yours, and a disk that takes no writes,',
        () {
          late PullOnGitHub pull;
          late String note;
          late DiskWrites refuses;

          setUp(() async {
            pull = await pullOnGitHub(
              sessionBuilder,
              author: 'mira',
              description: null,
              commits: [
                (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
              ],
            );
            RuddrServices.decisions = pull.world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            await pull.open();
            note = (await pull.world.pages.note(
              pull.pageId,
              version: 0,
              path: 'lib/sled.dart:2',
              element: '',
              address: pull.head,
              text: 'This name?',
            )).id!;
            refuses = await takesNoWrites();
          });

          test(
            'when you ask for its summary, '
            'then it\'s refused in words, and lost in that coordinator\'s chat.',
            () async {
              final refused = await calls(refuses, 'reviews.askSummary', {
                'pageId': pull.pageId,
                'text': 'Short, please.',
              });

              expect(
                ['$refused', refuses.stop!.lostIn.toList()],
                [
                  '${DiskWrites.refusal(full: false)}',
                  [pull.first.chatId],
                ],
              );
            },
          );

          test(
            'when you ask for a draft of your comment in that note, '
            'then it\'s refused in words, and lost in that coordinator\'s chat.',
            () async {
              final refused = await calls(refuses, 'reviews.askDraft', {
                'pageId': pull.pageId,
                'note': note,
                'text': 'Name a constant.',
              });

              expect(
                ['$refused', refuses.stop!.lostIn.toList()],
                [
                  '${DiskWrites.refusal(full: false)}',
                  [pull.first.chatId],
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
    databaseInterceptor: (_, database) =>
        TimedDatabase(database, turns, disk: disk),
  );
}
